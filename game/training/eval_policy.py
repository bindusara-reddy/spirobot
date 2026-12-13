#!/usr/bin/env python3
"""Evaluate trained Policy A (ONNX) vs Zero and Random baselines in live Godot 4.7.2 Jolt 3D."""
import argparse
import os
import numpy as np
import onnxruntime as ort

from train_ppo import GodotBoxVecEnv, GAME_DIR


def eval_controller(stage: int, mode: str, n_episodes: int, port: int, onnx_path: str, n_envs: int = 4) -> dict:
    sess = ort.InferenceSession(onnx_path, providers=["CPUExecutionProvider"]) if mode == "onnx" else None
    rng = np.random.default_rng(777)
    env = GodotBoxVecEnv(stage=stage, n_envs=n_envs, port=port, seed=777)
    try:
        obs = env.reset()
        ep_rets: list[float] = []
        ep_lens: list[int] = []
        ep_min_dist: list[float] = []
        ep_max_contacts: list[float] = []

        cur_min_d = np.full(n_envs, 1e9, dtype=np.float64)
        cur_max_c = np.zeros(n_envs, dtype=np.float64)

        while len(ep_rets) < n_episodes:
            # obs[50:53] = target_rel_tip (normalized by arm length)
            dists = np.linalg.norm(obs[:, 50:53], axis=1)
            contacts = np.sum(obs[:, 22:44], axis=1)
            cur_min_d = np.minimum(cur_min_d, dists)
            cur_max_c = np.maximum(cur_max_c, contacts)

            if mode == "zero":
                acts = np.zeros((n_envs, 4), dtype=np.float32)
            elif mode == "random":
                acts = rng.uniform(-1.0, 1.0, size=(n_envs, 4)).astype(np.float32)
            else:
                acts = sess.run(["actions"], {"obs": obs.astype(np.float32)})[0]

            env.step_async(acts)
            obs, _, dones, infos = env.step_wait()
            for i in range(n_envs):
                if dones[i] and "episode" in infos[i]:
                    ep_rets.append(infos[i]["episode"]["r"])
                    ep_lens.append(infos[i]["episode"]["l"])
                    ep_min_dist.append(float(cur_min_d[i]))
                    ep_max_contacts.append(float(cur_max_c[i]))
                    cur_min_d[i] = 1e9
                    cur_max_c[i] = 0.0
                    if len(ep_rets) >= n_episodes:
                        break
        return {
            "mean_reward": float(np.mean(ep_rets)),
            "std_reward": float(np.std(ep_rets)),
            "mean_len": float(np.mean(ep_lens)),
            "mean_min_dist_norm": float(np.mean(ep_min_dist)),
            "mean_max_contacts": float(np.mean(ep_max_contacts)),
        }
    finally:
        env.close()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--onnx", default=os.path.join(GAME_DIR, "ai", "policy_a.onnx"))
    p.add_argument("--episodes", type=int, default=16)
    p.add_argument("--port", type=int, default=11030)
    args = p.parse_args()

    port = args.port
    for stage, label in [(1, "Stage 1 (Reach)"), (2, "Stage 2 (Spiral Wrap)")]:
        print(f"\n=== Evaluation: {label} ({args.episodes} episodes) ===", flush=True)
        for mode in ("zero", "random", "onnx"):
            res = eval_controller(stage, mode, args.episodes, port, args.onnx)
            port += 1
            print(
                f"  {mode:6s} | reward={res['mean_reward']:+7.2f} ± {res['std_reward']:5.2f} "
                f"| len={res['mean_len']:5.1f} | min_dist/L={res['mean_min_dist_norm']:.3f} "
                f"| max_contacts={res['mean_max_contacts']:.2f}",
                flush=True,
            )


if __name__ == "__main__":
    main()
