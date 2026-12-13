#!/usr/bin/env python3
"""Train Policy A (66-float obs -> 4-float action) via Stable-Baselines3 PPO against
Godot 4.7.2 Jolt 3D physics using the godot-rl TCP protocol, across Stages 1 -> 2 -> 3."""
import argparse
import os
import subprocess
import sys
import time
import numpy as np
import torch
from gymnasium import spaces
from stable_baselines3 import PPO
from stable_baselines3.common.vec_env import VecEnv
from godot_rl.core.godot_env import GodotEnv

from export_onnx import export_model

GODOT_BIN = os.environ.get("GODOT_BIN", "/Applications/Godot.app/Contents/MacOS/Godot")
GAME_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
RUNS_DIR = os.path.join(os.path.dirname(__file__), "runs")


class GodotBoxVecEnv(VecEnv):
    """Launches headless Godot training_env.tscn and wraps godot-rl GodotEnv as a flat Box VecEnv."""

    def __init__(self, stage: int, n_envs: int, port: int, seed: int, action_repeat: int = 4):
        self.proc = None
        self.godot_env = None
        self._actions = None

        cmd = [
            GODOT_BIN,
            "--headless",
            "--path", GAME_DIR,
            "res://ai/training_env.tscn",
            "--",
            f"--port={port}",
            f"--stage={stage}",
            f"--n_envs={n_envs}",
            f"--action_repeat={action_repeat}",
            f"--seed={seed}",
        ]
        # Start Godot slightly delayed? No: GodotEnv._start_server listens first, so launch Godot in a tiny helper
        # after bind? Actually Godot retries connect_to_host for 6 seconds, so starting Godot immediately works cleanly!
        self.proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.godot_env = GodotEnv(
            env_path=None,
            port=port,
            convert_action_space=True,
            seed=seed,
        )
        obs_dim = int(self.godot_env.observation_space["obs"].shape[0])
        act_dim = int(self.godot_env.action_space.shape[0])
        obs_space = spaces.Box(low=-5.0, high=5.0, shape=(obs_dim,), dtype=np.float32)
        act_space = spaces.Box(low=-1.0, high=1.0, shape=(act_dim,), dtype=np.float32)
        super().__init__(self.godot_env.num_envs, obs_space, act_space)
        self.ep_rewards = np.zeros(self.num_envs, dtype=np.float64)
        self.ep_lengths = np.zeros(self.num_envs, dtype=np.int64)
        self.completed_rewards: list[float] = []

    def _unpack_obs(self, raw_obs) -> np.ndarray:
        return np.asarray([o["obs"] for o in raw_obs], dtype=np.float32)

    def reset(self):
        raw_obs, _ = self.godot_env.reset()
        self.ep_rewards[:] = 0.0
        self.ep_lengths[:] = 0
        return self._unpack_obs(raw_obs)

    def step_async(self, actions: np.ndarray):
        self._actions = np.clip(actions, -1.0, 1.0).astype(np.float32)

    def step_wait(self):
        raw_obs, rewards, dones, _, infos = self.godot_env.step(self._actions, order_ij=False)
        obs = self._unpack_obs(raw_obs)
        rew = np.asarray(rewards, dtype=np.float32)
        done = np.asarray(dones, dtype=bool)
        self.ep_rewards += rew
        self.ep_lengths += 1
        out_infos = []
        for i in range(self.num_envs):
            info = {}
            if done[i]:
                ep_r = float(self.ep_rewards[i])
                ep_l = int(self.ep_lengths[i])
                info["episode"] = {"r": ep_r, "l": ep_l}
                self.completed_rewards.append(ep_r)
                self.ep_rewards[i] = 0.0
                self.ep_lengths[i] = 0
            out_infos.append(info)
        return obs, rew, done, out_infos

    def close(self):
        try:
            if self.godot_env is not None:
                self.godot_env.close()
                self.godot_env = None
        except Exception:
            pass
        if self.proc is not None:
            try:
                self.proc.wait(timeout=3)
            except Exception:
                self.proc.kill()
            self.proc = None

    def get_attr(self, attr_name, indices=None): return [None] * self.num_envs
    def set_attr(self, attr_name, value, indices=None): pass
    def env_method(self, method_name, *method_args, indices=None, **method_kwargs): return [None] * self.num_envs
    def env_is_wrapped(self, wrapper_class, indices=None): return [False] * self.num_envs


def linear_schedule(initial_lr: float, final_lr: float = 5e-5):
    def fn(progress_remaining: float) -> float:
        return final_lr + progress_remaining * (initial_lr - final_lr)
    return fn


def run_stage(stage: int, steps: int, n_envs: int, port: int, seed: int, init_model: str | None) -> str:
    os.makedirs(RUNS_DIR, exist_ok=True)
    print(f"\n=== Stage {stage}: {steps} steps, n_envs={n_envs}, port={port} ===", flush=True)
    t0 = time.time()
    env = GodotBoxVecEnv(stage=stage, n_envs=n_envs, port=port, seed=seed)
    try:
        n_steps = min(512, max(128, steps // max(n_envs * 4, 1)))
        if init_model and os.path.exists(init_model):
            model = PPO.load(init_model, env=env, device="cpu")
            model.learning_rate = linear_schedule(2e-4, 5e-5)
            model.ent_coef = 0.005 if stage < 3 else 0.003
        else:
            model = PPO(
                policy="MlpPolicy",
                env=env,
                learning_rate=linear_schedule(3e-4, 5e-5),
                n_steps=n_steps,
                batch_size=min(256, n_steps * n_envs),
                n_epochs=10,
                gamma=0.99,
                gae_lambda=0.95,
                clip_range=0.2,
                ent_coef=0.005,
                vf_coef=0.5,
                max_grad_norm=0.5,
                policy_kwargs=dict(
                    net_arch=dict(pi=[128, 128], vf=[128, 128]),
                    activation_fn=torch.nn.Tanh,
                ),
                device="cpu",
                seed=seed,
                verbose=1,
            )
        model.learn(total_timesteps=steps, reset_num_timesteps=(init_model is None))
        out_zip = os.path.join(RUNS_DIR, f"policy_a_stage{stage}.zip")
        model.save(out_zip)
        dt = time.time() - t0
        recent = env.completed_rewards[-20:] if env.completed_rewards else []
        mean_r = float(np.mean(recent)) if recent else float("nan")
        print(f"Stage {stage} finished in {dt:.1f}s ({steps/dt:.0f} SPS) | episodes={len(env.completed_rewards)} | last20_mean_reward={mean_r:.2f}", flush=True)
        return out_zip
    finally:
        env.close()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--s1", type=int, default=60000, help="Stage 1 Reach timesteps")
    p.add_argument("--s2", type=int, default=60000, help="Stage 2 Spiral Wrap timesteps")
    p.add_argument("--s3", type=int, default=0, help="Stage 3 Lift & Release timesteps")
    p.add_argument("--s4", type=int, default=80000, help="Stage 4 Joint Reach + Mug-Wrap timesteps")
    p.add_argument("--init", type=str, default=None, help="Optional initial SB3 .zip checkpoint")
    p.add_argument("--n-envs", type=int, default=8)
    p.add_argument("--port", type=int, default=11008)
    p.add_argument("--seed", type=int, default=42)
    args = p.parse_args()

    ckpt = args.init
    for idx, (st, steps) in enumerate([(1, args.s1), (2, args.s2), (3, args.s3), (4, args.s4)]):
        if steps > 0:
            ckpt = run_stage(st, steps, args.n_envs, args.port + idx, args.seed + st * 100, ckpt)

    assert ckpt is not None, "At least one stage must have > 0 timesteps"
    onnx_path = os.path.join(GAME_DIR, "ai", "policy_a.onnx")
    json_path = os.path.join(GAME_DIR, "ai", "policy_a_weights.json")
    check_path = os.path.join(GAME_DIR, "ai", "parity_vectors.json")
    export_model(ckpt, onnx_path, json_path, check_path)


if __name__ == "__main__":
    main()
