extends RefCounted

# Portable props share the hand controls, but only the current task owns progress.
const REACH := 1.36
var sizes := {}
var hovered: Node3D
var held: Node3D
var home: Transform3D
var grab_cursor: Vector2
var carry_anchor: Vector3
var plane_height: float

func setup(g):
	sizes[g.actor.wardrobe.hat] = .29
	if not g.chapter:
		for tin in g.room.physics:
			sizes[tin] = .10
		sizes[g.room.mug] = .15
		sizes[g.room.pot] = .20
	else:
		for id in ["parcel", "orange", "milk", "eggs", "cup", "spool0", "spool1", "tea"]:
			if g.room.pieces.has(id):
				sizes[g.room.pieces[id]] = .22
		if g.chapter == 2:
			for fruit in g.room.shop.props:
				sizes[fruit] = .12

func center(g, prop: Node3D) -> Vector3:
	if not g.chapter and prop in [g.room.mug, g.room.pot]:
		return prop.global_position + Vector3.UP * .1
	return prop.global_position

func find_prop(g, pixel: Vector2) -> Node3D:
	if g.holding or g.ankle_mode:
		return null
	var task = g.room.pieces.get(g.chores.key()) if g.chapter else g.item()
	var nearest: Node3D
	var best := INF
	# Resolve overlapping click areas by distance to the visible center.
	if task and (g.chapter or g.stage != 2):
		best = pixel.distance_to(g.cam.unproject_position(center(g, task)))
	for prop in sizes:
		if prop == g.actor.wardrobe.hat and g.actor.worn.hat:
			continue
		if prop == task or not prop.is_visible_in_tree():
			continue
		if not g.chapter and g.stage == 2 and prop == g.room.pot:
			continue
		var point := center(g, prop)
		if g.cam.is_position_behind(point):
			continue
		var screen: Vector2 = g.cam.unproject_position(point)
		var distance := screen.distance_to(pixel)
		var edge: Vector2 = g.cam.unproject_position(point + g.cam.global_basis.x * sizes[prop])
		if distance < best and distance <= maxf(16.0, screen.distance_to(edge) + 5.0):
			best = distance
			nearest = prop
	return nearest

func label(g, prop: Node3D) -> String:
	if prop is RigidBody3D:
		return "fruit" if g.chapter else "spice tin"
	if not g.chapter:
		return "coffee pot" if prop == g.room.pot else "mug"
	var key: String = g.room.pieces.find_key(prop)
	return "spool" if key.begins_with("spool") else ("teapot" if key == "tea" else key)

func carry_side(g) -> Vector3:
	var side := -.56 if g.actor.active_arm == 0 else .56
	return g.actor.position + g.cam.global_basis.x * side + g.cam.global_basis.z * .29

func handle(g, dt: float, down: bool, grab_edge: bool) -> bool:
	if not held:
		if not grab_edge or not hovered or g.holding:
			return false
		if hovered == g.actor.wardrobe.hat:
			if g.actor.can_equip("hat"):
				g.actor.equip("hat")
				g.warning_time = 0.0
				hovered = null
			else:
				g.notice("Walk closer to your hat")
			return true
		var arm: int = g.hand_in_reach(hovered.global_position, REACH)
		if arm < 0:
			g.notice("Move closer with WASD")
			return true
		g.actor.active_arm = arm
		held = hovered
		hovered = null
		home = held.global_transform
		grab_cursor = g.cursor
		carry_anchor = home.origin
		# Bring a pickup hidden behind the torso into view beside the player.
		var local: Vector3 = g.cam.global_basis.inverse() * (home.origin - g.actor.position - Vector3.UP * 1.22)
		if local.z < 0 and absf(local.x) < .45:
			carry_anchor = carry_side(g)
		plane_height = clampf(home.origin.y, .9, 1.25)
		if held is RigidBody3D:
			held.freeze = true
			held.linear_velocity = Vector3.ZERO
			held.angular_velocity = Vector3.ZERO
		g.holding = true
		g.momentum = Vector3.ZERO
		g.offset_y = 0.0
	if not down:
		if held is RigidBody3D:
			held.freeze = false
			held.sleeping = false
		else:
			# Keep puzzle items available at their stations until their turn.
			held.global_transform = home
		held = null
		g.holding = false
		g.offset_y = 0.0
		g.actor.grasp_intent = 0.0
		return true

	g.turn_held_prop(held)
	var origin: Vector3 = g.actor.arms[g.actor.active_arm].global_position
	var goal := held.global_position
	if not g.actor.walking.is_zero_approx():
		carry_anchor = carry_side(g)
		grab_cursor = g.cursor
		goal = carry_anchor
	elif g.orienting_prop or g.camera_button or g.changing_view:
		carry_anchor = held.global_position
		grab_cursor = g.cursor
	else:
		# Lift vertically first. Fade in pointer control so floor pickups don't jump sideways.
		var ray: Vector3 = g.cam.project_ray_origin(g.cursor)
		var aim: Vector3 = g.cam.project_ray_normal(g.cursor)
		var point := ray + aim * ((plane_height - ray.y) / minf(-.01, aim.y))
		goal = carry_anchor.lerp(point, smoothstep(4.0, 38.0, grab_cursor.distance_to(g.cursor)))
	goal.y = clampf(1.22 + g.offset_y, 1.10, 1.75)
	goal = origin + (goal - origin).limit_length(REACH * SpiRobBody.GRAB_ARM_REACH_SCALE)
	held.global_position = held.global_position.lerp(goal, 1.0 - exp(-16.0 * dt))
	g.target = center(g, held)
	g.actor.reach_target = g.target
	g.actor.grasp_intent = 1.0
	return true

func draw(g) -> bool:
	if held:
		var action := "Click" if g.latched_grip else "Release"
		var result := "drop" if held is RigidBody3D else "return to its spot"
		g.hint_line("%s to %s    •    Right-drag to turn    •    Scroll to lift" % [action, result])
		return true
	if hovered == g.actor.wardrobe.hat:
		var nearby: bool = g.actor.can_equip("hat")
		g.draw_grip(2 if nearby else 1, hovered.global_position)
		g.hint_line("Click to put your hat back on" if nearby else "Walk closer to your hat")
		return true
	if hovered:
		var state := 2 if g.hand_in_reach(hovered.global_position, REACH) >= 0 else 1
		g.draw_grip(state, center(g, hovered))
		g.hint_line("Click to pick up the " + label(g, hovered) if state == 2 else "Walk closer with WASD")
		return true
	return false
