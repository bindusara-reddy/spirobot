#!/usr/bin/env python3
"""Export a trained Stable-Baselines3 PPO Policy A to ONNX + pure-GDScript JSON weights,
and verify numerical parity (< 1e-5) against SB3 deterministic predictions."""
import argparse
import json
import os
import numpy as np
import torch
import torch.nn as nn
import onnxruntime as ort
from stable_baselines3 import PPO


class DeterministicActor(nn.Module):
    def __init__(self, policy):
        super().__init__()
        self.mlp = policy.mlp_extractor.policy_net
        self.action_net = policy.action_net

    def forward(self, obs: torch.Tensor) -> torch.Tensor:
        return torch.clamp(self.action_net(self.mlp(obs)), -1.0, 1.0)


def extract_json_layers(actor: DeterministicActor, obs_dim: int, act_dim: int) -> dict:
    layers = []
    seq = list(actor.mlp)
    i = 0
    while i < len(seq):
        mod = seq[i]
        if isinstance(mod, nn.Linear):
            act_name = "linear"
            if i + 1 < len(seq):
                nxt = seq[i + 1]
                if isinstance(nxt, nn.Tanh):
                    act_name = "tanh"
                    i += 1
                elif isinstance(nxt, nn.ReLU):
                    act_name = "relu"
                    i += 1
            layers.append({
                "w": mod.weight.detach().cpu().numpy().astype(float).tolist(),
                "b": mod.bias.detach().cpu().numpy().astype(float).tolist(),
                "act": act_name,
            })
        i += 1
    layers.append({
        "w": actor.action_net.weight.detach().cpu().numpy().astype(float).tolist(),
        "b": actor.action_net.bias.detach().cpu().numpy().astype(float).tolist(),
        "act": "clamp",
    })
    return {"obs_dim": obs_dim, "act_dim": act_dim, "layers": layers}


def export_model(model_path: str, onnx_out: str, json_out: str, check_vec_out: str | None = None):
    model = PPO.load(model_path, device="cpu")
    obs_dim = int(model.observation_space.shape[0])
    act_dim = int(model.action_space.shape[0])

    actor = DeterministicActor(model.policy).eval()
    dummy = torch.zeros((1, obs_dim), dtype=torch.float32)

    os.makedirs(os.path.dirname(os.path.abspath(onnx_out)), exist_ok=True)
    torch.onnx.export(
        actor,
        dummy,
        onnx_out,
        input_names=["obs"],
        output_names=["actions"],
        dynamic_axes={"obs": {0: "batch"}, "actions": {0: "batch"}},
        opset_version=17,
        dynamo=False,
    )

    weights_dict = extract_json_layers(actor, obs_dim, act_dim)
    with open(json_out, "w") as f:
        json.dump(weights_dict, f, separators=(",", ":"))

    # Verify parity between SB3 deterministic predict and ONNX Runtime
    rng = np.random.default_rng(1234)
    sample_obs = rng.uniform(-1.0, 1.0, size=(64, obs_dim)).astype(np.float32)
    sb3_acts = np.array([model.predict(o, deterministic=True)[0] for o in sample_obs], dtype=np.float32)

    sess = ort.InferenceSession(onnx_out, providers=["CPUExecutionProvider"])
    onnx_acts = sess.run(["actions"], {"obs": sample_obs})[0]
    max_diff = float(np.max(np.abs(sb3_acts - onnx_acts)))
    print(f"Exported ONNX ({os.path.getsize(onnx_out)} B) & JSON ({os.path.getsize(json_out)} B)")
    print(f"Parity check (64 samples): max_abs_diff = {max_diff:.2e}")
    assert max_diff < 1e-5, f"ONNX parity mismatch: {max_diff}"

    if check_vec_out:
        with open(check_vec_out, "w") as f:
            json.dump({
                "obs": sample_obs[:8].tolist(),
                "expected": onnx_acts[:8].tolist(),
            }, f)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--model", required=True)
    p.add_argument("--onnx", default="../ai/policy_a.onnx")
    p.add_argument("--json", default="../ai/policy_a_weights.json")
    p.add_argument("--check-vec", default=None)
    args = p.parse_args()
    export_model(args.model, args.onnx, args.json, args.check_vec)
