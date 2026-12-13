# Coil & Collar — SpiRobot

![Coil & Collar](media/cover.png)

A 3D mid-century spy-comedy game built in **Godot 4.7** around a real parametric **SpiRobot** — a 22-link logarithmic-spiral cable-driven mechanism modeled in **FreeCAD**, animated in **Blender**, and controlled in-game by a **PPO reinforcement learning policy** trained with **Godot RL Agents + Stable-Baselines3**.

Play as **Arthur Vane**, a dressed-up robot with six visibly mechanical SpiRob limbs trying to finish everyday chores across five chapters without blowing his cover.

![Morning Coffee Gameplay](media/kitchen.png)

---

## Play

- **In Browser (GitHub Pages):** https://bindusara-reddy.github.io/spirobot/
- **macOS (one click):** Double-click `Play Coil and Collar.command` (requires Godot 4.7+ in `/Applications/Godot.app`).
- **Any desktop:** Open `game/project.godot` in Godot 4.7+ and press **F5** (or run `godot --path game`).

| Input | Action |
| --- | --- |
| `WASD` | Walk |
| `Hold Click` / `E` | Reach & grab |
| `Q` / `Right Click` | Swap active mechanical arm |
| `Scroll` / `R` / `F` | Adjust reach height |
| `Shift` | Slow / careful pouring |
| `Space` | Act normal (reduces suspicion) |
| `T` | Toggle footwork |
| `Tab` | Re-equip hat / disguise |
| `Esc` | Chapters & pause menu |
| `Backspace` | Restart chapter |

---

## 3-String SpiRob CAD & Animation

Parametric FreeCAD source ([`cad/spirobs_build.FCMacro`](cad/spirobs_build.FCMacro), [`cad/SpiRobs.FCStd`](cad/SpiRobs.FCStd)) builds the **3-string (3-cable, 120°) 3D conical SpiRob** — 22 scalloped axisymmetric conical links, a central circular elastic spine, 3 taper-aligned cable channels at `0°/120°/240°`, and a 3-bay cylindrical base housing 3 spoked spools — exporting directly into [`game/robot/cad/`](game/robot/cad/).

The Blender Bullet rigid-body physics simulation ([`cad/spirobs_animate.py`](cad/spirobs_animate.py), [`cad/spirobs_anim.blend`](cad/spirobs_anim.blend)) mounts the 3-string SpiRob **upside down on an open-front 2D XY overhead gantry**: it glides to the pickup dock, bends orthogonally into the horizontal plane to wrap **~243° flush around the ball's equator** using all 3 cables, hoists it high, cruises horizontally across both X and Y rails, and uncoils radially (`vz = 0`) so the ball drops cleanly under true Earth gravity (`1800 Hz` Bullet substeps, `e_eff ≈ 0.82`, rebounding to ~61% of drop height) off the optical workbench and lands inside the ceramic cup.

![3-String SpiRob Bounce-Into-Cup Physics Animation](media/spirobs_3string.gif)

Full-resolution 720p render: [`media/spirobs_curl.mp4`](media/spirobs_curl.mp4)

---

## Repo Layout

```
spirobot/
├── Play Coil and Collar.command   # macOS launcher
├── game/                          # Godot 4.7.2 project + trained RL Policy A
│   ├── ai/                        # PolicyA, pure-GDScript MLP, ONNX/JSON weights, RL training env
│   ├── art/                       # Cover art & licensed fonts
│   ├── docs/                      # DESIGN.md & RL.md
│   ├── kitchen/                   # Chapter 1 (Morning Coffee) & character acting
│   ├── robot/                     # 22-link SpiRobArm, Arthur body & canonical FreeCAD OBJs (cad/)
│   ├── story/                     # Chapters 2–5, title menu, shaders & procedural foley
│   └── training/                  # SB3 PPO trainer, ONNX exporter & baseline evaluator
├── cad/                           # Parametric FreeCAD macro, .FCStd, & Blender animation scenes
└── media/                         # Cover art, gameplay shot, & 3-string Blender physics animation
```

---

## Reinforcement Learning (Policy A)

Arthur's mechanical arm policy (`66` root-local observations → `4` continuous actions: left/right cable tension + 2-DOF shoulder velocity at `30 Hz` over `120 Hz` Jolt 3D physics) is exported to both `game/ai/policy_a.onnx` and `game/ai/policy_a_weights.json` (zero-dependency GDScript inference, `max_abs_diff = 2.1e-7` vs ONNX Runtime).

| Benchmark (16 deterministic eps) | Zero Baseline | Random Baseline | Trained Policy A |
| --- | ---: | ---: | ---: |
| **Stage 1 — Reach** (reward / `min_dist/L`) | `-72.46` / `0.649` | `-103.95` / `0.155` | **`+43.51`** / **`0.148`** |
| **Stage 2 — Mug Wrap** (reward / `min_dist/L`) | `-181.47` / `0.781` | `-143.89` / `0.419` | **`+188.84`** / **`0.196`** |

To retrain locally on Apple Silicon:
```bash
cd game/training && ./run.sh
```

---

## Verify Locally

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path game -s res://robot/check.gd
$GODOT --headless --path game -s res://ai/test_policy.gd
$GODOT --headless --path game res://kitchen/morning.tscn -- --test-kitchen
for lv in 2 3 4 5; do
  $GODOT --headless --path game res://kitchen/morning.tscn -- --level=$lv --check-story
done
```
