# Coil & Collar

Open project.godot in Godot 4.7 and press F5. On Mac you can also use **Play Coil and Collar.command** in the parent folder.

Select Play or choose any of five chapters. The porch needs a clockwise twist and a scribbled signature. Scan three groceries at the market, help the boss at the office, then hide the robot parts before the inspection. Best star ratings save locally.

Esc opens the chapter selector. Use 1–5 to jump, X for the title or M for sound. Enter advances after a win. T switches to manual footwork, where dragging the left or right button swings a foot. Tap T again to handle objects.

## Morning Coffee

Move Arthur with WASD. Hold the mouse button on the marked object and drag toward the destination. Walk as you drag to extend your reach. Switch hands with Q or right click. Use Shift to slow down, R/F or the wheel to adjust height, and Space to act normal. Backspace restarts.

1. Drag the orange mug to the teal coaster and let go.
2. Stand near the machine and drag the gold lever down. Wait three seconds.
3. Hold the pot above the mug until the coffee reaches 75%. Raising it too high knocks off your hat. Walk back to the hat and press Tab.
4. Carry the mug toward the booth with D and S and release over the serving tray. Avoid clattering while Mrs. Crump watches.

Each limb uses 22 CAD links. The grip follows angles sampled from the Blender animation. A trained policy runs at 30 Hz on the active arm. Mouse aiming, spring motion and handle alignment assist the reach. The player chooses every action. See [training](training/README.md) for the learning setup.

## Checks

Run from game/ with Godot on PATH. The replay feeds simulated input through the kitchen and leaves ratings untouched.

```sh
godot --headless --import
godot --headless --quit-after 10 -- --test-kitchen
godot --headless --fixed-fps 30 --quit-after 420 -- --replay
godot --headless --fixed-fps 120 --quit-after 310 --script res://ai/test_policy.gd
for i in 2 3 4 5; do godot --headless --quit-after 10 -- --level=$i --check-story; done
godot --headless --fixed-fps 120 --quit-after 250 --script res://robot/check.gd
godot --headless --fixed-fps 120 --quit-after 1810 main.tscn -- --test
```

Open main.tscn separately for the single-arm tension lab. Arrow keys pull opposing cables.
