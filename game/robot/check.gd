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
	# Land crown-first. A brim-centered box lets most of the hat sink through the floor.
	var ground := StaticBody3D.new()
	root.add_child(ground)
	SpiRobBody.F.collider(ground, Vector3(0, -.05, 0), Vector3(12, .1, 12))
	b.drop("hat")
	var hat: RigidBody3D = b.wardrobe.hat
	hat.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), b.position + Vector3.UP * .65)
	hat.linear_velocity = Vector3.ZERO
	hat.angular_velocity = Vector3.ZERO
	for i in 150:
		await physics_frame
	assert(hat.global_basis.y.y < -.95)
	assert(hat.to_global(Vector3.UP * .25).y >= -.015 and hat.global_position.y < .29)
	b.equip("hat")
	assert(b.worn.hat)
	print("PASS: 132 links, movement, observations and upside-down hat landing")
	quit()
