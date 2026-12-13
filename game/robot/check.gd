extends SceneTree

func _initialize():
	call_deferred("check")

func check():
	var b = load("res://robot/body.tscn").instantiate()
	root.add_child(b)
	assert(b.arms.size()==6)
	b.walking = Vector2.RIGHT
	b.arms[0].set_shoulder_vel(0,1)
	b.drop("hat")
	for i in 40:
		await physics_frame
	assert(not b.worn.hat)
	b.equip("hat")
	assert(b.worn.hat)
	b.walking = Vector2.ZERO
	b.arms[0].set_shoulder_target(0,.65)
	for i in 180:
		await physics_frame
	for arm in b.arms:
		var s = arm.get_state()
		print(arm.name," ",s.tip," ",s.angles[0])
		assert(s.angles.size()==22 and s.contacts.size()==22)
		assert(s.tip.distance_to(arm.global_position)<1.2)
	assert(b.arms[0].get_shoulder_angles().y > .2)
	assert(b.arms[0].get_state().tip.z > .02)
	assert(b.position.x>0)
	print("PASS: 132 links, movement, observations and hat")
	quit()
