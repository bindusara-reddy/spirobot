# Spirobot Lab

Open project.godot in Godot 4.7. Left and right tension the two sides of a simulated arm. Release to relax. This physics sandbox is separate from the playable Spiro Reach in ../reach.

Instantiate robot/arm.tscn at unit scale. Call set_tension(left, right) with normalized inputs. Local +Y is the resting axis and the hinge axes are local Z. The base is static. The simulation uses scaled dimensions, simplified box collisions and torque control. It has no learned policy yet.
