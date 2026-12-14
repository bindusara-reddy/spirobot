extends SceneTree

var game

func _initialize():
	set_meta("quiet", true)
	call_deferred("run")

func wait_ticks(count: int):
	for i in count:
		await physics_frame

func motion(pixel: Vector2, delta := Vector2.ZERO):
	var event := InputEventMouseMotion.new()
	event.position = pixel
	event.relative = delta
	root.push_input(event, true)

func button(which: MouseButton, down: bool, pixel: Vector2):
	var event := InputEventMouseButton.new()
	event.position = pixel
	event.button_index = which
	event.pressed = down
	root.push_input(event, true)

func click(pixel: Vector2):
	motion(pixel)
	button(MOUSE_BUTTON_LEFT, true, pixel)
	button(MOUSE_BUTTON_LEFT, false, pixel)
	await wait_ticks(4)

func load_chapter(level: int):
	set_meta("chapter", level)
	game = load("res://kitchen/morning.tscn").instantiate()
	root.add_child(game)
	await wait_ticks(60)

func check_loose(prop: RigidBody3D):
	var start := prop.global_position
	var pixel: Vector2 = game.cam.unproject_position(start)
	await click(pixel)
	assert(game.pickups.held == prop and game.latched_grip and prop.freeze)
	await wait_ticks(30)
	assert(prop.global_position.y > start.y + .10)
	var yaw := prop.rotation.y
	button(MOUSE_BUTTON_RIGHT, true, pixel)
	motion(pixel + Vector2(40, 0), Vector2(40, 0))
	await wait_ticks(3)
	button(MOUSE_BUTTON_RIGHT, false, pixel)
	assert(is_equal_approx(angle_difference(yaw, prop.rotation.y), .48))
	pixel += Vector2(75, 32)
	motion(pixel)
	await wait_ticks(48)
	assert(prop.global_position.distance_to(start) > .3)
	var release_height := prop.global_position.y
	await click(pixel)
	assert(not game.holding and not prop.freeze and not game.latched_grip)
	await wait_ticks(55)
	assert(prop.global_position.y < release_height - .06)
	assert(game.stage == 0 and game.chores.index == 0)
	print("PASS: lift, turn, move and drop ", start, " -> ", prop.global_position)

func run():
	await load_chapter(0)
	var mug: Transform3D = game.room.mug.transform
	await check_loose(game.room.physics[3])
	assert(game.room.mug.transform == mug)
	await click(game.cam.unproject_position(game.room.mug.position + Vector3.UP * .1))
	assert(game.holding and not game.pickups.held)
	await click(game.cursor)
	game.actor.position = Vector3(0, 0, 1.1)
	await wait_ticks(80)
	var pot: Transform3D = game.room.pot.transform
	await click(game.cam.unproject_position(game.room.pot.position + Vector3.UP * .1))
	assert(game.pickups.held == game.room.pot)
	await click(game.cursor)
	assert(game.room.pot.transform == pot and game.stage == 0)
	print("PASS: mug remains selectable and early pot pickup preserves the chore")
	game.actor.drop("hat")
	await wait_ticks(240)
	var hat: RigidBody3D = game.actor.wardrobe.hat
	assert(not game.actor.worn.hat and hat.global_position.y >= 0.0)
	await click(game.cam.unproject_position(hat.global_position))
	assert(game.actor.worn.hat and not game.holding)
	print("PASS: click fallen hat to re-equip")
	game.queue_free()
	await process_frame
	await load_chapter(2)
	await check_loose(game.room.shop.props[0])
	assert(not game.chores.scanned)
	quit()
