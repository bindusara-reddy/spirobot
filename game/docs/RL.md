# Coil & Collar — Reinforcement Learning Specification (T2)

**Target Stack:** Godot 4.7+ (Jolt Physics 3D @ `120 Hz`), **Godot RL Agents** (`godot_rl_agents` addon + `godot-rl` Python package), **Stable-Baselines3 PPO**, exported to **ONNX** (with an optional zero-dependency GDScript MLP fallback for frictionless macOS playback).  
**Hardware Target:** Apple Silicon Mac (CPU-bound physics + small MLP policy → fast local iteration).

---

## 1. Architecture: Decoupled Hierarchical Policies

Training a single end-to-end policy across a 6-arm, 132-link articulated body and full kitchen chores would be sample-inefficient on one machine. Instead, we decouple control into **two compact, reusable policies** that consume the player's high-level intent from `DESIGN.md`:

| Policy | File | Scope | Priority | Unblocks |
| --- | --- | --- | --- | --- |
| **Policy A (Manipulator Arm)** | `game/policies/spirob_arm.onnx` | Single `SpiRobArm` + 2-DOF shoulder mount (shared by `arm_L` and `arm_R` via X-mirroring) | **P0 (Build first)** | T6, T7, **T8 Kitchen** |
| **Policy B (Tentacle Locomotion)** | `game/policies/spirob_crawl.onnx` | 4 lower-body `SpiRobArm`s tracking torso walk intent `(vx, vz, yaw_rate)` while keeping disguise upright | **P1 (After Kitchen MVP)** | Full-body physics walk |

> **Integration shortcut for T5 / T8:** While Policy B is pending, T5's torso moves via a spring-damped upright character controller + procedural leg curl wobble, while **Policy A** drives the hero reach/wrap/lift/pour manipulation in the Kitchen level.

---

## 2. `SpiRobArm` Physics & State Contract (Codex T4/T5 ↔ Claude T6)

This confirms and extends the interface discussed in `swarm/to_claude.md` and `swarm/to_codex.md`, anchored to `game/robot/arm.gd` (`N = 22`, `Q = 0.8911952580955961`, `LIMIT = 0.37787 rad ≈ 21.65°`).

### 2.1 Action Interface
1. **Cable tensions (existing API):** `arm.set_tension(left: float, right: float)` where `left, right ∈ [0.0, 1.0]`.
   - **Recommended co-contraction upgrade in `arm.gd`** (2 lines, makes both `left` and `right` physically meaningful rather than collapsing to 1 DOF):
     ```gdscript
     var net := tension.x - tension.y                         # target curl in [-1, 1]
     var stiffness := 0.25 + 0.75 * clampf(tension.x + tension.y, 0.0, 1.0)
     # ... inside per-link loop:
     joints[i].set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, 2.0 * w * w * stiffness)
     ```
     - `(0, 0)` → limp/compliant; `(0.5, 0.5)` → stiff straight; `(1, 0)` / `(0, 1)` → high-torque full spiral curl.
2. **Shoulder gimbal (for 3D reaching in T5/T6):** Mount each manipulator arm on a 2-DOF shoulder pivot (`yaw ∈ [-90°, +90°]`, `pitch ∈ [-60°, +75°]`) exposing:
   - `arm.set_shoulder_vel(yaw_rate: float, pitch_rate: float)` (clamped to `±MAX_SHOULDER_SPEED = 2.5 rad/s`), or direct `set_shoulder_target(yaw, pitch)`.
   - `arm.get_shoulder_angles() -> Vector2` (`Vector2(yaw, pitch)` in radians).

### 2.2 Observation Readout (`get_state() -> Dictionary`)
Codex's proposed keys (`angles`, `tip`, `contacts`) are confirmed as the exact core contract, with `tip_vel` added (read directly from `links[-1].linear_velocity`):

```gdscript
func get_state() -> Dictionary:
    # Requires contact_monitor = true, max_contacts_reported = 4 on each link RigidBody3D
    return {
        "angles": PackedFloat32Array,  # length 22, relative hinge angles in radians [-LIMIT, +LIMIT]
        "tip": Vector3,                # global_position of links[-1]
        "tip_vel": Vector3,            # linear_velocity of links[-1] (global)
        "contacts": Array[bool],       # length 22, true if links[i].get_contact_count() > 0
    }
```

> **Performance note for parallel RL training:** Keep `N = 22` as the default for Policy A (22 rigid bodies × 4–8 parallel envs = 88–176 bodies, well within Jolt 3D budget at 120 Hz). For Policy B (4 legs), expose `@export var link_count: int = 22` on `SpiRobArm` so training envs can optionally test `link_count = 10` on hidden trouser legs if CPU FPS drops below 120× speedup.

---

## 3. Policy A — Manipulator Arm (`spirob_arm.onnx`)

### 3.1 Timing & Control Rate
- **Physics step:** `120 Hz` (`dt = 1/120 s`, matching `project.godot` + Jolt `velocity_steps = 96`, `position_steps = 12`).
- **Policy step:** `action_repeat = 4` → **`30 Hz`** (`dt_policy = 33.3 ms`).
- **Episode horizon:**
  - Stage 1 (Reach): `150` policy steps (`5.0 s`)
  - Stage 2 (Wrap): `240` policy steps (`8.0 s`)
  - Stage 3 (Grasp + Lift + Release): `360` policy steps (`12.0 s`)

### 3.2 Observation Space (`66` floats, `float32`, clipped to `[-5.0, 5.0]`)
All spatial vectors are expressed in the **arm root's local coordinate frame** (`root_xform_inv = arm_root.global_basis.inverse()`) and normalized by `ARM_LENGTH` (`≈ 5.25 * arm_scale`), making the policy completely invariant to robot world position and heading!

| Slice | Dim | Name | Formula / Normalization |
| --- | --- | --- | --- |
| `0..21` | 22 | `angles_norm` | `state.angles[i] / LIMIT` ∈ `[-1, 1]` |
| `22..43` | 22 | `contacts` | `1.0` if `state.contacts[i]` else `0.0` |
| `44..46` | 3 | `tip_rel_root` | `root_xform_inv * (state.tip - root_pos) / ARM_LENGTH` |
| `47..49` | 3 | `tip_vel_local` | `root_xform_inv * state.tip_vel / (2.0 * ARM_LENGTH)` |
| `50..52` | 3 | `target_rel_tip` | `root_xform_inv * (target_pos - state.tip) / ARM_LENGTH` |
| `53..55` | 3 | `target_rel_root` | `root_xform_inv * (target_pos - root_pos) / ARM_LENGTH` |
| `56..57` | 2 | `shoulder_angles` | `[yaw / MAX_YAW, pitch / MAX_PITCH]` ∈ `[-1, 1]` |
| `58..61` | 4 | `prev_action` | Previous policy output in `[-1, 1]` (suppresses oscillation) |
| `62` | 1 | `grasp_intent` | `0.0` (reach / release) or `1.0` (spiral-wrap & hold) |
| `63..65` | 3 | `obj_vel_local` | `root_xform_inv * obj.linear_velocity / 2.0` (`(0,0,0)` in Stage 1) |

- **Mirroring for `arm_L` vs `arm_R`:** Train on a canonical right arm; at inference for the left arm, negate local `X` in `tip_rel_root`, `tip_vel_local`, `target_rel_tip`, `target_rel_root`, `obj_vel_local`, negate `angles_norm` and `yaw`, and swap `(left_tension, right_tension)` + negate `yaw_cmd` on output. Zero extra training required.

### 3.3 Action Space (`4` continuous floats in `[-1.0, 1.0]`)
| Index | Semantic | Mapping to Godot |
| --- | --- | --- |
| `a[0]` | Left cable tension | `left = (clampf(a[0], -1, 1) + 1.0) * 0.5` ∈ `[0, 1]` |
| `a[1]` | Right cable tension | `right = (clampf(a[1], -1, 1) + 1.0) * 0.5` ∈ `[0, 1]` |
| `a[2]` | Shoulder yaw velocity | `yaw_rate = clampf(a[2], -1, 1) * MAX_SHOULDER_SPEED` |
| `a[3]` | Shoulder pitch velocity | `pitch_rate = clampf(a[3], -1, 1) * MAX_SHOULDER_SPEED` |

*(If T6 begins with a single fixed-root `SpiRobArm` before the shoulder gimbal is added in T5, run a 2D planar warm-up by setting `a[2] = a[3] = 0` or training a 2-action `[left, right]` smoke test first.)*

### 3.4 Reward Design & 3-Stage Curriculum

All distance terms use normalized distance $d = \|\mathbf{p}_{\text{tip}} - \mathbf{p}_{\text{target}}\| / L_{\text{arm}}$, action delta $\Delta \mathbf{a} = \mathbf{a}_t - \mathbf{a}_{t-1}$, and active link contact count $n_c = \sum_{i=0}^{21} \text{contacts}[i]$.

#### Stage 1 — Reach (`0 → 150k` steps)
- **Setup:** Static target point sampled uniformly inside the reachable workspace shell ($r \in [0.25 L, 0.90 L]$, front hemisphere). `grasp_intent = 0.0`.
- **Per-step reward:**
  $$r_1 = -1.0\, d + 2.0 \exp(-8 d^2) - 0.02 \|\Delta \mathbf{a}\|^2 - 0.005 \|\mathbf{a}_{0:2}\|^2 - 0.25\,\mathbb{I}\!\left(\left|\sum \theta_i\right| > \pi\right) + 3.0\,\mathbb{I}(d < 0.08)$$
  - The empty-curl penalty ($|\sum \theta_i| > 180^\circ$ while `grasp_intent = 0`) mirrors the kitchen suspicion trigger in `DESIGN.md`, teaching Arthur to keep his arm looking natural while reaching!
- **Done:** Horizon reached (`150` steps) or `d < 0.08` held for `20` consecutive steps (`+15.0` terminal bonus).
- **Promotion gate:** `>= 85%` reach success over 50 eval episodes.

#### Stage 2 — Contact-Limited Spiral Wrap (`150k → 450k` steps)
- **Setup:** Rigid cylinder/mug/ball (radius randomized $0.05 L$–$0.14 L$, mass `0.15`–`0.50 kg`, friction `0.7`) placed on a counter surface inside workspace. `grasp_intent = 1.0`.
- **Per-step reward** (directly echoes contact-limited wrapping in `grasp_sim.py`):
  $$r_2 = -0.8\, d_{\text{obj}} + 1.5 \exp(-6 d_{\text{obj}}^2) + 0.30 \min(n_c, 8) + 2.0\,\mathbb{I}(n_c \ge 4 \land v_{\text{obj}} < 0.25) - 0.15\, v_{\text{obj}} - 0.02 \|\Delta \mathbf{a}\|^2$$
  - Penalizing `v_obj` prevents the classic RL exploit of *slapping* the mug to score brief contact ticks.
  - Requiring $n_c \ge 4$ encourages true multi-link logarithmic-spiral enveloping rather than single-link poking.
- **Early termination:** Object knocked off counter (`obj.y < counter_y - 0.2`) → `-10.0` penalty and reset.
- **Promotion gate:** `>= 75%` episodes achieve $n_c \ge 4$ stably for `30` consecutive steps (`1.0 s`).

#### Stage 3 — Grasp, Lift, Carry & Clean Release (`450k → 1.0M` steps)
- **Setup:** Three-phase episode driven by `target_pos` and `grasp_intent`:
  1. **Wrap phase** (`grasp_intent = 1.0`, `target_pos = obj.pos`): wrap the mug ($n_c \ge 4$ for `15` steps).
  2. **Lift & move phase** (`grasp_intent = 1.0`, `target_pos = lift_goal` raised `+0.25 L` and shifted laterally to coaster): lift mug off counter (`obj.y > counter_y + 0.05`) and move toward coaster (`d_goal = ||obj.pos - goal|| / L`).
  3. **Release phase** (`grasp_intent = 0.0` once `d_goal < 0.10` for `15` steps): uncoil cleanly (`n_c == 0`) while leaving the mug upright on the coaster!
- **Per-step reward:**
  - Wrap phase: `r_2`
  - Lift phase: $+3.0 \exp(-6 d_{\text{goal}}^2) + 2.0\,\mathbb{I}(\text{lifted}) + 0.20 \min(n_c, 8) + 0.5\,\text{up\_dot}_{\text{obj}} - 0.02 \|\Delta \mathbf{a}\|^2$
  - Release phase: $+3.0\,\mathbb{I}(n_c == 0 \land \text{up\_dot}_{\text{obj}} > 0.85 \land d_{\text{goal}} < 0.12) - 0.5\, n_c$
  - **Terminal bonus:** `+25.0` when mug rests upright on coaster with `n_c == 0` for `15` steps.
  - **Drop/shatter penalty:** `-12.0` if mug falls off counter or impacts above shatter impulse threshold.

### 3.5 Domain Randomization (for Kitchen transfer)
Apply per-episode randomization in Stages 2 & 3 so the policy handles mug, carafe, and sugar cube seamlessly:
- Object mass `× Uniform(0.6, 1.8)`, radius `× Uniform(0.7, 1.3)`, friction `Uniform(0.5, 1.0)`
- Counter height `±0.03 m`, spawn jitter `±0.15 m` in XZ
- Motor impulse scale `× Uniform(0.85, 1.15)` (makes policy robust to slight physics/scale tweaks in T5/T8)

---

## 4. Policy B — Tentacle Crawl / Walk (`spirob_crawl.onnx`, P1)

Once T5's full body and T8's Kitchen MVP are playable, Policy B replaces the procedural leg controller with learned tentacle locomotion:
- **Actuators:** 4 lower `SpiRobArm`s (`leg_FL, leg_FR, leg_BL, leg_BR`), each with `set_tension(left, right)` (+ optional hip pitch) → **`8`–`12` continuous actions** in `[-1, 1]`.
- **Observations (`~56` floats):** Torso local linear velocity (`3`), torso local angular velocity (`3`), torso up-vector (`3`), player walk command `[vx_cmd, vz_cmd, yaw_cmd]` (`3`), hat-on-head flag (`1`), per-leg subsampled joint angles (every 3rd link = `7 × 4 = 28`), per-leg foot-zone contact bools (`4`), previous action (`8`–`12`).
- **Reward:**
  $$r_{\text{crawl}} = 2.0 \exp\!\left(-2 \|\mathbf{v}_{xz} - \mathbf{v}_{\text{cmd}}\|^2\right) + 1.0\,\text{up}_y + 0.5\,\mathbb{I}(\text{hat\_on}) - 0.05 \|\boldsymbol{\omega}_{\text{roll,pitch}}\|^2 - 0.01 \|\Delta \mathbf{a}\|^2$$
- **Termination:** Torso falls (`up_y < 0.45`) or torso hits floor (`-10.0`).

---

## 5. Godot RL Agents & Training Pipeline Spec (Claude T6 / T7)

### 5.1 Godot Scene Structure (`game/training/`)
- `game/addons/godot_rl_agents/` — official `godot_rl_agents` plugin (`Sync` node + `AIController3D`).
- `game/training/spirob_ai_controller.gd` — extends `AIController3D`:
  - `control_mode = ControlModes.TRAINING` during SB3 runs; switches to `ONNX_INFERENCE` (or GDScript MLP) in gameplay.
  - Implements `get_obs() -> Dictionary` (`{"obs": obs_array}`), `get_reward() -> float`, `get_action_space() -> Dictionary` (`{"arm_action": {"size": 4, "action_type": "continuous"}}`), `set_action(action)`, `reset()`.
- `game/training/training_env.tscn`:
  - Root `Node3D` containing 1 `Sync` node (`action_repeat = 4`, `speed_up = 8`) + **4 tiled arena copies** spaced `15 m` apart (zero cross-arena collision, `n_envs = 4`).
  - Reads CLI flags `--stage=1|2|3` so the same scene serves all 3 curriculum stages cleanly.

### 5.2 Stable-Baselines3 PPO Hyperparameters (`game/training/train_ppo.py`)
```python
PPO(
    policy="MlpPolicy",
    env=vec_env,
    learning_rate=3e-4,          # linear schedule -> 5e-5
    n_steps=2048,                # per env (8192 total with n_envs=4)
    batch_size=256,
    n_epochs=10,
    gamma=0.99,
    gae_lambda=0.95,
    clip_range=0.2,
    ent_coef=0.005,              # encourages spiral exploration in Stage 2
    vf_coef=0.5,
    max_grad_norm=0.5,
    policy_kwargs=dict(
        net_arch=dict(pi=[128, 128], vf=[128, 128]),
        activation_fn=torch.nn.Tanh,
    ),
    device="cpu",                # CPU is faster than MPS for 128x128 MLPs in SB3
)
```
- **Expected Apple Silicon wall time:**
  - Stage 1 (`150k` steps @ ~600–1000 SPS with 4 envs): **~3–5 min**
  - Stage 2 (`300k` steps, warm-started from Stage 1 checkpoint): **~6–10 min**
  - Stage 3 (`550k` steps, warm-started from Stage 2 checkpoint): **~12–18 min**
- **Checkpointing:** Save `best_model.zip` every `25k` steps via `EvalCallback` + TensorBoard logs under `game/training/runs/` (gitignored).

### 5.3 ONNX Export & Zero-Friction Godot Inference
1. **ONNX export (`game/training/export_onnx.py`):**
   - Wrap `model.policy` deterministic actor (`obs → mlp_extractor.policy_net → action_net → clamp(-1, 1)`).
   - Export with `opset_version=17`, input name `"obs"` (`shape [1, 66]`), output name `"actions"` (`shape [1, 4]`).
   - **Mandatory verification:** Run `onnxruntime` on 64 random observations and assert `max(|onnx_out - sb3_predict_deterministic|) < 1e-5`.
2. **GDScript MLP fallback (`game/policies/mlp_policy.gd` — recommended safety net!):**
   - Because `godot_rl_agents` ONNX runtime uses C#/Mono builds on Godot 4, also dump the tiny `66 → 128 (Tanh) → 128 (Tanh) → 4 (clamp)` weights to `game/policies/spirob_arm_weights.json` (~100 KB).
   - A 35-line pure-GDScript forward pass takes `< 0.08 ms` per 30 Hz step in standard (non-Mono) Godot 4.7.2 macOS builds with **zero** C# or GDExtension dependency! Use ONNX when Mono/ORT is installed, and the JSON weights identically in standard Godot builds.
