#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
VENV=".venv/bin/python"
if [ ! -x "$VENV" ]; then
  uv venv --python 3.12 .venv
  uv pip install --python "$VENV" torch stable-baselines3 gymnasium onnx onnxruntime godot-rl
fi
"$VENV" train_ppo.py "$@"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path .. -s res://ai/test_policy.gd
