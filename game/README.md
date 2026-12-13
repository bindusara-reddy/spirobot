# Coil & Collar

Open project.godot in Godot 4.7 and press F5. On Mac you can also use **Play Coil and Collar.command** in the parent folder.

## Morning Coffee

Move Arthur with WASD. Hold the mouse button on the white ring and drag to the gold ring. Walk as you drag to extend your reach. Switch hands with Q or right click. Use Shift to slow down, R/F or the wheel to adjust height, and Space to act normal. Backspace restarts.

1. Drag the orange mug to the teal coaster and let go.
2. Stand near the machine and drag the gold lever down. Wait three seconds.
3. Hold the pot above the mug until the coffee reaches 75%. Raising it too high knocks off your hat. Walk back to the hat and press Tab.
4. Carry the mug right with D and release over the serving tray. Avoid clattering while Mrs. Crump watches.

Manual mode uses assisted grabs and placement, and bends CAD links using curl angles sampled from Blender. The torso and arm controller expose the training interface described in docs/RL.md. No trained weights are required or enabled in this version.

## Checks

Run from game/ with Godot on PATH. Each check prints PASS.

```sh
godot --headless --import
godot --headless --quit-after 5 -- --test-kitchen
godot --headless --fixed-fps 120 --quit-after 250 --script res://robot/check.gd
godot --headless --fixed-fps 120 --quit-after 1810 main.tscn -- --test
```

Open main.tscn separately for the single-arm tension lab. Arrow keys pull opposing cables.
