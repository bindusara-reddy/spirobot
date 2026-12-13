# Spirobot • Coil & Collar

Help Arthur Vane make coffee without revealing he is a six-limbed robot. Then sign for a parcel, scan groceries, survive the office and face an inspector. Mouse controls guide a trained arm policy through five short slapstick challenges.

**[Play Coil & Collar](game/README.md)** · [Design](game/docs/DESIGN.md) · [Training specification](game/docs/RL.md)

On macOS with Godot 4.7, open **Play Coil and Collar.command**. On other desktops import game/project.godot and press F5.

![Morning Coffee](morning.png)

## Earlier prototype • Spiro Reach

Drive a 22-link spiral gripper through three timed stages. Line up the white tip with the ring and catch all 12 targets.

![Spiro Reach in Godot](reach.png)

### Play Spiro Reach

On macOS with Godot installed in Applications, double-click **Play Spiro Reach.command**. On any desktop, import [reach/project.godot](reach/project.godot) in Godot 4.7 and press F5. Tested with Godot 4.7.2.

| Key | Action |
| --- | --- |
| Left / Right | Unwind / curl |
| Shift + arrow | Fine control |
| Space | Catch when the ring turns green |
| R | Restart |

You start with 30 seconds. Each miss costs two seconds. Clearing either of the first two stages adds ten seconds.

## From CAD to gameplay

[SpiRobs.FCStd](SpiRobs.FCStd) contains the parametric gripper. The FreeCAD macro exports 22 tapered links, two spools, a housing and rig metadata in millimetres. [The Blender scene](spirobs_anim.blend) animates the assembly. The game uses the actual OBJ meshes and samples the Blender curl in both directions. The tendons and cinematic camera remain in Blender. This is a kinematic game, not a load or stress simulation.

![Blender curl](preview_115.png)

The included [animation clip](spirobs_curl_0001-0240.mp4) shows the eight-second cycle. To rebuild, work in a copy. The authoring scripts overwrite generated files.

1. Set OUT in spirobs_build.FCMacro and DIR in spirobs_animate.py to your checkout directory. Both default to ~/skunkworks/spirobot.
2. Run the macro in FreeCAD. Run the animation script in a fresh Blender 5.3 scene. It clears the scene and saves spirobs_anim.blend.
3. Run the following from the checkout with Blender and Godot on PATH. Skip the Blender command to use the committed game assets.

```sh
blender -b spirobs_anim.blend --python-exit-code 1 -P bake_reach.py
godot --headless --path reach --import
godot --headless --path reach --quit-after 3 -- --test
```

The bake copies the meshes and records frames 15–120 in reach/motion.json. The test moves the arm through all targets, checks the mesh imports, and exercises misses, timeout and restart. Look for PASS.

## Other experiments

- Open [the lab scene](game/main.tscn) to test a separate rigid-body arm with two tension inputs. Run its checks with `godot --headless --path game --fixed-fps 120 --quit-after 1810 main.tscn -- --test`.
- [Ball grasp](spirobs_grab.blend) shows a curl, lift and release. The source includes grasp_sim.py (NumPy), grasp.json and spirobs_grasp.py.
