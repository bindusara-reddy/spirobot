extends Node3D

var testing = "--test" in OS.get_cmdline_user_args()
var tick = 0
func _physics_process(_delta):
	if not testing:
		$Arm.set_tension(Input.get_action_strength("ui_left"),Input.get_action_strength("ui_right"))
		return
	tick += 1
	if tick == 1:
		$Arm.set_tension(1,0)
	if tick in [240,480,1200]:
		print(tick," ",$Arm.links[-1].position," ",$Arm.links[0].rotation.z)
		if tick == 240:
			assert($Arm.links[-1].position.x < -1)
			$Arm.set_tension(0,1)
		elif tick == 480:
			assert($Arm.links[-1].position.x > 1)
			$Arm.set_tension(0,0)
		else:
			assert($Arm.links[-1].position.y > 4.9)
			print("PASS: left, right, release")
			get_tree().quit()
