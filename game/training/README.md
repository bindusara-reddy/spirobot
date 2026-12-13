# Policy A Training Pipeline (T7)

Trains **Policy A** (`66` root-local observations → `4` continuous actions: `left_tension`, `right_tension`, `shoulder_yaw_vel`, `shoulder_pitch_vel`) for Arthur's 22-link `SpiRobArm` using **Godot RL Agents (`godot-rl` TCP protocol)** + **Stable-Baselines3 PPO** against headless Godot 4.7.2 (Jolt 3D @ `120 Hz`, `action_repeat = 4` → `30 Hz`).

## Quick Start (macOS Apple Silicon)

```bash
cd game/training
chmod +x run.sh
./run.sh                    # runs Stage 1 -> Stage 2 -> Stage 3, exports ONNX + JSON, runs Godot parity test
```

Custom step counts:

```bash
.venv/bin/python train_ppo.py --s1 40000 --s2 60000 --s3 60000 --n-envs 4
```

## Outputs
- `game/ai/policy_a.onnx` — ONNX opset 17 actor (`obs: [1, 66]` → `actions: [1, 4]`), verified `< 1e-5` against SB3 `predict(deterministic=True)` via `onnxruntime`.
- `game/ai/policy_a_weights.json` — Identical `66 → 128 (Tanh) → 128 (Tanh) → 4 (clamp)` weights for zero-dependency pure-GDScript inference (`game/ai/mlp_policy.gd`) in standard non-Mono Godot 4.7 builds.
- `game/training/runs/` — SB3 `.zip` checkpoints and parity test vectors (gitignored).
