extends Node2D

@onready var room = $Room
@onready var actor = $Arthur
@onready var cam = $Camera
const TASKS = ["Set the mug on the coaster","Pull the brass lever down","Wait for the coffee","Pour into the mug","Serve Mrs. Crump","Perfectly human!"]
const INK = Color("192b38")
const PAPER = Color("fff2d0")
const GOLD = Color("ffca55")
var stage = 0
var suspicion := 0.0
var clock := 0.0
var alarm := 0.0
var brewing := 0.0
const FULL_MUG := .75
const FLOW_START := deg_to_rad(26.0)
const MAX_TILT := deg_to_rad(72.0)
var fill := 0.0
var pot_tilt := 0.0
var missing_mug := false
var holding := false
var pickups = preload("res://kitchen/pickups.gd").new()
var grabbed_y := 0.0
var offset_y := 0.0
var warning := ""
var warning_time := 0.0
var watched := false
var started := false
var pointer_engaged := false
var orienting_prop := false
var aim_pointer := Vector2.ZERO
var prop_turn_delta := 0.0
var lost := false
var testing := false
var cursor := Vector2.ZERO
var target := Vector3.ZERO
var skins = []
var arms_target = [Vector3.ZERO,Vector3.ZERO]
var hand_speed = [Vector3.ZERO,Vector3.ZERO]
var ankle_mode = false
var step_side = -1
var foot_start = Vector2.ZERO
var foot_motion = Vector2.ZERO
var lean = Vector2.ZERO
var angular = Vector2.ZERO
var kick = 0.
var wobble = 0.
var trip_cd = 0.
var hold_time = 0.
var input_pose = 0.
var policy_calls = 0
var shadow=MeshInstance3D.new()
var camera_ready := false
var camera_center := Vector3.ZERO
var tracked_player := Vector3.ZERO
var applied_wide_view := false
var wide_view := false
const READY_GRIP = Color("a8edb0")
const LEVER_TOP = Vector3(.619, 1.5, .472)
const MUG_SNAP_RADIUS := .34
const MUG_REACH := 1.52 * SpiRobBody.GRAB_ARM_REACH_SCALE
var sfx = preload("res://story/foley.gd").new()
var chores = preload("res://story/chores.gd").new()
var chapter = 0
var choosing = false
var showing_controls := false
const CONTROLS = preload("res://story/controls.gd")
var camera_button := 0
var orbit_drag := Vector2.ZERO
var manual_view := false
var orbit := Vector2.ZERO
var zoom := 0.0
var changing_view := false
var left_grab_time := -1
var left_grab_pos := Vector2.ZERO
var drop_click := false
var choice = 0
var menu_hover = -1
var loading_next := -2
var loading_time := 0.0
var loading_frames := 0
var policy
var ticks = 0
var replay=preload("res://story/replay.gd").new() if "--replay" in OS.get_cmdline_user_args() else null
var last_stage = 0
var saved = ConfigFile.new()
var finished = false
var acting = preload("res://kitchen/acting.gd").new()
var momentum := Vector3.ZERO
enum MugControl { AIM, CARRY, HANDOFF }
var mug_control := MugControl.AIM
var carry_position := Vector3.ZERO
var carry_cursor := Vector2.ZERO
var previous_grip := false
var latched_grip := false
var peak := 0.
var spills := 0
var gaze_cd := 0.0
var stream
var curl = JSON.parse_string(FileAccess.get_file_as_string("res://kitchen/curl.json"))
var blend_frame := 0.0

func _ready():
	saved.load("user://household.cfg")
	aim_pointer = get_global_mouse_position()
	chapter = get_tree().get_meta("chapter",0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="): chapter=clampi(int(arg.right(1))-1,0,4)
	add_child(sfx)
	sfx.muted = get_tree().get_meta("quiet",false) or DisplayServer.get_name()=="headless" or "--photo" in OS.get_cmdline_user_args()
	if chapter:
		room.hide()
		remove_child(room)
		room.queue_free()
		room = preload("res://story/places.gd").new()
		add_child(room)
		room.build(chapter)
		chores.init(self,room,chapter)
		if chapter==2:
			actor.position=Vector3(-1.28,0,.62)
			actor.active_arm=0
			cam.fov=57
		if chapter==3: actor.position.x=-2.02
	pickups.setup(self)
	if FileAccess.file_exists("res://ai/policy_a_weights.json"):
		policy = load("res://ai/policy_a.gd").new()
		add_child(policy)
	shadow.mesh=PlaneMesh.new()
	shadow.mesh.size=Vector2(1.16,.834)
	shadow.material_override=ShaderMaterial.new()
	shadow.material_override.shader=preload("res://story/shade.gdshader")
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	add_child(acting)
	acting.setup(actor)
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("392f34")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe6da")
	env.ambient_light_energy = .34
	cam.environment = env
	preload("res://story/lighting.gd").setup(self)
	if not chapter:
		stream = room.box(0,0,0,.027,.28,.027,"6d3622")
		stream.visible = false
	for i in 6:
		var skin = preload("res://robot/mechanism.gd").new()
		skin.arm = actor.arms[i]
		skin.subdivisions = 2
		skin.radius_scale = .56 if i<2 else .65
		add_child(skin)
		skins.append(skin)
		if i<2: arms_target[i]=actor.arms[i].global_position+Vector3.DOWN*.59
	if "--test-kitchen" in OS.get_cmdline_user_args():
		testing = true
		run_checks()
	if "--check-story" in OS.get_cmdline_user_args():
		testing = true
		load("res://story/check.gd").new().run(self)
	if "--photo" in OS.get_cmdline_user_args():
		if not chapter: room.neighbor.rotation.x = -.12
		await get_tree().create_timer(.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../morning.png" if not chapter else "res://../chapter%d.png"%chapter))
		get_tree().quit()

func sleeve(i, end):
	var origin = actor.arms[i].global_position
	var v = end-origin
	var axis = v.normalized()
	var side = axis.cross(Vector3.UP)
	if side.length_squared()<.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var bow = Vector3(.14 if i else -.14,-.19,.074)
	var spine = PackedVector3Array([origin])
	var reach = (started or pointer_engaged) and not ankle_mode and actor.active_arm == i
	var coiling = not reach or Input.is_key_pressed(KEY_SPACE)
	var sign_x = -1 if i==0 else 1
	var swing = sin(acting.timer*2.1+i*PI+.39)
	# Retarget the last twelve links of the Blender curl around a carried handle.
	var pose = curl[int(blend_frame)] if actor.active_arm==i else curl[0]
	var grip = blend_frame/105.0 if actor.active_arm==i else 0.0
	var loop = Vector3.ZERO
	var offsets = []
	for k in 22:
		if k>=10:
			var a = pose[k]-pose[9]
			loop += Vector3(-cos(a),0,sin(a))*.046*pow(.91,k-10)
		offsets.append(loop)

	for j in 22:
		var t = (1-pow(.8911952581,j+1))/(1-pow(.8911952581,22))
		var p = origin+v*t+4*bow*t*(1-t)
		if grip>0:
			var blend = minf(t/.745,1)
			var wrapped = origin+v*blend+bow*sin(PI*blend)+offsets[j]
			p = p.lerp(wrapped,grip)
		if coiling:
			var f = (j+1)/22.
			var theta = maxf(0,f-.43)*8.8
			var magnitude = (.159+.04*swing)*(1.-maxf(0,f-.65)*1.5)
			var xx = sign_x*(.268*sin(f*PI)+.133*swing*f + magnitude*(1.-cos(theta)))
			var yy = -minf(.52,f*1.22)+(.55*f if i==1 else 0.)+sin(theta)*-.129+swing*.067*f
			p = origin + Vector3(xx,yy,.131*f+sin(f*PI)*.093) - actor.velocity*(f*.103)
		elif policy and policy.is_ready():
			var actual = actor.arms[i].links[j].global_position
			var influence = sin(PI*t)*(.46 if holding else .64)
			p += (actual-p).limit_length(.491)*influence
		if holding and reach and not coiling:
			# Keep the hinge line on the moving handle even during a fast swing.
			var anchor=target
			if not pickups.held and not chapter and stage in [0,3,4]:
				anchor=item().to_global(Vector3(.151 if stage==3 else .131,.11,.022))
			var joint=clampf((t-.79)/.21,0.,1.)
			var bend=joint*4.4*grip
			var hook=anchor+Vector3(-.052*cos(bend),.049*sin(bend),.038*cos(bend))
			if pickups.held:
				var radius: float = pickups.sizes[pickups.held]
				hook = anchor + Vector3(-cos(bend), .14 * sin(bend), sin(bend)) * radius
			var guide=origin.lerp(hook,minf(1.,t/.79))+Vector3(.128*sign_x,-.144,.219)*sin(PI*minf(1.,t/.79))
			p=guide+(p-guide).limit_length(.128)*(1.-smoothstep(.28,.79,t))
		spine.append(p)
	skins[i].override_points=spine

func change(i):
	if testing:
		get_tree().set_meta("chapter",i)
		get_tree().call_deferred("reload_current_scene")
		return
	if loading_next != -2: return
	loading_next = i
	loading_time = 0.0
	loading_frames = 0
	choosing = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	sfx.play_note(420, 680, 0.14)
	queue_redraw()

func go_title():
	if loading_next != -2: return
	loading_next = -1
	loading_time = 0.0
	loading_frames = 0
	choosing = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	sfx.play_note(310, 460, 0.10)
	queue_redraw()

func pause_rect(idx: int) -> Rect2:
	if idx == 8:
		return Rect2(256, 603, 640, 46)
	if idx < 5:
		return Rect2(256, 152 + idx * 74, 640, 64)
	return Rect2(256 + (idx - 5) * 220, 540, 200, 48)

func _process(dt):
	if loading_next != -2:
		loading_time += dt
		loading_frames += 1
		queue_redraw()
		if loading_frames >= 7:
			var target_ch := loading_next
			loading_next = -2
			if target_ch == -1:
				get_tree().change_scene_to_file("res://story/cover.tscn")
			else:
				get_tree().set_meta("chapter", target_ch)
				get_tree().reload_current_scene()

func _input(e):
	if loading_next != -2: return
	if showing_controls:
		var clicked_back = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and CONTROLS.BACK.has_point(e.position)
		if clicked_back or e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_accept"):
			showing_controls = false
			queue_redraw()
		return
	if e.is_action_pressed("ui_cancel"):
		camera_button = 0
		left_grab_time = -1
		drop_click = false
		orienting_prop = false
		prop_turn_delta = 0.0
		pot_tilt = 0.0
		choosing=not choosing
		choice=chapter
		menu_hover=-1
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
		queue_redraw()
		return
	if choosing:
		if e is InputEventMouseMotion or e is InputEventMouseButton:
			var hit := -1
			for idx in 9:
				if pause_rect(idx).has_point(e.position):
					hit = idx
					break
			if hit != menu_hover:
				menu_hover = hit
				if hit >= 0 and hit < 5:
					choice = hit
				DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND if hit >= 0 else DisplayServer.CURSOR_ARROW)
				queue_redraw()
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and hit >= 0:
				if hit < 5: change(hit)
				elif hit == 5:
					choosing = false
					DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
					queue_redraw()
				elif hit == 6:
					sfx.muted = not sfx.muted
					get_tree().set_meta("quiet", sfx.muted)
					queue_redraw()
				elif hit == 7: go_title()
				elif hit == 8:
					showing_controls = true
					DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
					queue_redraw()
			return
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode in [KEY_UP,KEY_W]: choice=posmod(choice-1,5)
			elif e.keycode in [KEY_DOWN,KEY_S]: choice=posmod(choice+1,5)
			elif e.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: change(choice)
			elif e.keycode==KEY_X: go_title()
			elif e.keycode==KEY_M:
				sfx.muted = not sfx.muted
				get_tree().set_meta("quiet",sfx.muted)
			elif e.keycode>=KEY_1 and e.keycode<=KEY_5: change(e.keycode-KEY_1)
			queue_redraw()
		return
	if e is InputEventMouseMotion and camera_button != 0:
		orbit_drag += e.relative.abs()
		if orbit_drag.length() >= 5.0:
			if not manual_view:
				var direction = (cam.position - camera_center).normalized()
				orbit = Vector2(atan2(direction.x, direction.z), asin(direction.y))
			manual_view = true
			orbit.x = clampf(orbit.x - e.relative.x * .006, -1.13, 1.13)
			orbit.y = clampf(orbit.y + e.relative.y * .005, .22, 1.06)
			changing_view = true
		return
	if e is InputEventMouseMotion:
		if not orienting_prop:
			aim_pointer = e.position
		pointer_engaged = not ankle_mode
		if orienting_prop:
			prop_turn_delta += e.relative.x
			if not chapter and stage == 3 and not pickups.held:
				pot_tilt = clampf(pot_tilt + e.relative.y * .012, 0.0, MAX_TILT)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_T:
			ankle_mode=not ankle_mode
			step_side=-1
			foot_motion=Vector2.ZERO
			notice("Step mode: drag left or right foot" if ankle_mode else "Hands free")
		if e.keycode==KEY_M:
			sfx.muted = not sfx.muted
			get_tree().set_meta("quiet",sfx.muted)
		if stage==5 and e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
			change((chapter+1)%5)
			return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_E and not ankle_mode:
			latched_grip = not latched_grip and not holding
		if e.keycode in [KEY_BACKSPACE,KEY_F5]:
			change(chapter)
		if e.keycode == KEY_TAB:
			if not actor.worn.hat and not actor.can_equip("hat"):
				notice("Walk back to your hat, then press Tab")
			actor.equip("hat")
			actor.equip("coat")
		if e.physical_keycode == KEY_Q and not holding:
			actor.active_arm = 1-actor.active_arm
		if e.physical_keycode == KEY_C:
			if manual_view or zoom != 0.0:
				manual_view = false
				zoom = 0.0
				wide_view = false
				changing_view = true
				notice("Camera reset")
			else:
				wide_view = not wide_view
				notice("Wide view  •  C to return" if wide_view else "Follow view  •  C for wide view")
	if ankle_mode and e is InputEventMouseButton and e.button_index in [1,2]:
		aim_pointer = e.position
		if e.pressed:
			step_side = e.button_index-1
			foot_start = e.position
		elif step_side==e.button_index-1:
			angular += foot_motion * .79
			step_side=-1
			foot_motion=Vector2.ZERO
		return
	if not e is InputEventMouseButton:
		return
	if e.button_index == MOUSE_BUTTON_LEFT:
		if not orienting_prop:
			aim_pointer = e.position
		if e.pressed:
			drop_click = latched_grip and holding
			if drop_click:
				latched_grip = false
			elif can_carry() or pickups.find_prop(self, e.position):
				left_grab_time = Time.get_ticks_msec()
				left_grab_pos = e.position
		else:
			if left_grab_time >= 0 and Time.get_ticks_msec() - left_grab_time < 260 and left_grab_pos.distance_to(e.position) < 10.0:
				latched_grip = true
			left_grab_time = -1
			drop_click = false
		return
	if not e.pressed and camera_button == e.button_index:
		if camera_button == MOUSE_BUTTON_RIGHT and orbit_drag.length() < 5.0 and not holding:
			actor.active_arm = 1 - actor.active_arm
		camera_button = 0
		return
	if e.pressed and (e.button_index == MOUSE_BUTTON_MIDDLE or (e.button_index == MOUSE_BUTTON_RIGHT and not holding)):
		camera_button = e.button_index
		orbit_drag = Vector2.ZERO
		return
	if e.button_index == MOUSE_BUTTON_RIGHT:
		if e.pressed and can_carry():
			aim_pointer = e.position
			orienting_prop = true
		elif orienting_prop:
			orienting_prop = false
			pot_tilt = 0.0
			if not chapter and holding and not pickups.held and stage in [0, 4]:
				carry_position = room.mug.position
				mug_control = MugControl.HANDOFF
		return
	if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var direction = 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		if not holding or camera_button == MOUSE_BUTTON_MIDDLE:
			zoom = clampf(zoom - direction * 3.0, -13.0, 15.0)
			changing_view = true
		else:
			offset_y = clampf(offset_y + direction * .08, -.2, .55)

func can_carry() -> bool:
	if pickups.held:
		return true
	return chores.can_turn_held_prop() if chapter else stage in [0, 3, 4]

func item():
	return room.pot if stage==3 else (room.handle if stage==1 else room.mug)

func pointer_target(origin: Vector3, focus: Vector3, reach: float) -> Vector3:
	var view = cam.global_basis
	var ahead = -view.z
	var depth = (origin - cam.global_position).dot(ahead) + .30
	if not cam.is_position_behind(focus):
		var cursor_distance = cam.unproject_position(focus).distance_to(cursor)
		var object_depth = (focus - cam.global_position).dot(ahead)
		depth = lerpf(depth, object_depth, 1.0 - smoothstep(26.0, 80.0, cursor_distance))
	var aim = cam.project_position(cursor, maxf(cam.near, depth))
	aim.y = maxf(.17, aim.y + offset_y)
	return origin + (aim - origin).limit_length(reach * SpiRobBody.GRAB_ARM_REACH_SCALE)

func grip_state(aim_point: Vector3, radius: float, reach_point: Vector3, reach: float) -> int:
	if cam.is_position_behind(aim_point) or cursor.distance_to(cam.unproject_position(aim_point)) >= radius:
		return 0
	return 2 if hand_in_reach(reach_point, reach) >= 0 else 1

func hand_in_reach(point: Vector3, reach: float) -> int:
	var current: int = actor.active_arm
	var alternate := 1 - current
	var limit := reach * SpiRobBody.GRAB_ARM_REACH_SCALE
	if actor.arms[current].global_position.distance_to(point) < limit:
		return current
	if actor.arms[alternate].global_position.distance_to(point) < limit:
		return alternate
	return -1

func kitchen_grip_state() -> int:
	var center: Vector3 = item().position
	return grip_state(center + Vector3.UP * (0.0 if stage == 1 else .1), 54.0, center, 1.36)

func draw_grip(state: int, point: Vector3):
	if state == 0 or holding or ankle_mode or Input.is_physical_key_pressed(KEY_SPACE):
		return
	var pixel = cam.unproject_position(point)
	draw_arc(pixel, 16.0, 0.0, TAU, 32, INK, 5.0, true)
	draw_arc(pixel, 16.0, 0.0, TAU, 32, READY_GRIP if state == 2 else GOLD, 2.0, true)
	if state == 1:
		text_at(pixel.x + 22, pixel.y + 6, "Move closer", 18, GOLD)

func mug_on_destination() -> bool:
	var error: Vector3 = room.mug.position - goal()
	return Vector2(error.x, error.z).length() < MUG_SNAP_RADIUS and absf(error.y) < .28

func mug_destination(raw: Vector3, origin: Vector3) -> Vector3:
	var dock: Vector3 = goal()
	var pixel = cam.unproject_position(dock + Vector3.UP * .08)
	var pointer_distance = pixel.distance_to(cursor)
	var reach_weight = 1.0 - smoothstep(MUG_REACH - .25, MUG_REACH, origin.distance_to(dock))
	var pointer_weight = 1.0 - smoothstep(30.0, 68.0, pointer_distance)
	var height_weight = 1.0 - smoothstep(.1, .2, absf(offset_y))
	return raw.lerp(dock + Vector3.UP * .09, reach_weight * pointer_weight * height_weight)

func mug_carry_target(aim: Vector3, origin: Vector3, dt: float) -> Vector3:
	var walking: Vector2 = actor.walking
	var velocity: Vector3 = actor.velocity
	if walking.length_squared() > .01 or Vector2(velocity.x, velocity.z).length_squared() > .018:
		# Keep the cup in a stable spot at Arthur's side, clear of his turning torso.
		var side = -1.0 if actor.active_arm == 0 else 1.0
		var forward = cam.global_basis.z
		forward.y = 0.0
		var right = cam.global_basis.x
		right.y = 0.0
		carry_position = actor.position + right.normalized() * (.48 * side) + forward.normalized() * .29
		carry_position.y = clampf(1.13 + offset_y, .98, 1.42)
		carry_cursor = cursor
		mug_control = MugControl.CARRY
		return carry_position

	if mug_control == MugControl.CARRY:
		var dock: Vector3 = goal()
		var dock_cursor = cam.unproject_position(dock + Vector3.UP * .08)
		var targeting_dock = (
			origin.distance_to(dock) < MUG_REACH
			and not cam.is_position_behind(dock)
			and cursor.distance_to(dock_cursor) < 35.0
		)
		if not targeting_dock and cursor.distance_squared_to(carry_cursor) < 100.0:
			carry_position.y = clampf(1.13 + offset_y, .98, 1.42)
			return carry_position
		mug_control = MugControl.HANDOFF

	var destination = mug_destination(aim, origin)
	if mug_control == MugControl.HANDOFF:
		# Rejoin pointer aim gradually when the cursor and cup are far apart.
		carry_position = carry_position.move_toward(destination, dt * 3.0)
		if carry_position != destination:
			return carry_position
		mug_control = MugControl.AIM
	return destination

func goal():
	if stage==0: return room.pad
	if stage==1: return Vector3(.555,1.27,.47)
	if stage==3: return room.mug.position + Vector3(.29, .47, 0)
	return room.tray

func notice(s):
	warning = s
	warning_time = 1.6

func noise():
	sfx.play_note(980,175,.31)
	alarm = 3
	suspicion += 10
	notice("Clatter!  Hold Space to look casual.")

func release():
	holding = false
	mug_control = MugControl.AIM
	offset_y = 0
	if stage==1:
		room.handle.position.y = 1.5
		return
	if stage==3:
		room.pot.position = room.POT_REST
		room.pot.rotation = Vector3.ZERO
		pot_tilt = 0.0
		missing_mug = false
		stream.hide()
		if fill >= FULL_MUG:
			stage = 4
			room.coffee.hide()
		return
	if stage in [0,4]:
		room.mug.rotation.x = 0.0
		room.mug.rotation.z = 0.0
		if stage==4 and fill<.7:
			room.mug.position = room.pad+Vector3.UP*.03
			stage = 3
			room.coffee.show()
			notice("Too much spilled. Top it up.")
			return
		if mug_on_destination():
			if stage==4 and not actor.worn.hat:
				room.mug.position = room.tray+Vector3.UP*.03
				notice("Tab to put your hat back on")
				return
			room.mug.position = goal()+Vector3.UP*.03
			stage = 1 if stage==0 else 5
			warning_time = 0
		else:
			if room.mug.position.z>.73 or room.mug.position.x>1.:
				room.mug.position=room.pad+Vector3.UP*.034 if stage==4 else Vector3(-1.477,.984,.34)
			else: room.mug.position.y = .99
			noise()

func update_drink():
	var fraction = fill / FULL_MUG
	room.drink.visible = fill > 0.0
	room.drink.position.y = lerpf(.05, .186, fraction)
	var width = lerpf(.88, 1.0, fraction)
	room.drink.scale = Vector3(width, 1.0, width)

func over_mug(outlet: Vector3) -> bool:
	var offset: Vector3 = outlet - room.mug.position
	return offset.y > .20 and Vector2(offset.x, offset.z).length() < .112

func pour_coffee(dt: float):
	var pot = room.pot
	pot.rotation.z = move_toward(pot.rotation.z, pot_tilt, 5.5 * dt)
	var flow = smoothstep(FLOW_START, MAX_TILT, pot.rotation.z)
	if flow <= 0.0 or not orienting_prop or fill >= FULL_MUG:
		stream.hide()
		missing_mug = false
		if fill >= FULL_MUG and (pot.rotation.z <= FLOW_START or not orienting_prop):
			release()
		return

	var outlet: Vector3 = pot.to_global(room.SPOUT)
	var aligned = over_mug(outlet)
	var landing: float = room.drink.global_position.y if aligned else .96
	var length = maxf(0.0, outlet.y - landing)
	var width = lerpf(.35, 1.16, sqrt(flow))
	stream.visible = length > 0.0
	stream.position = outlet - Vector3.UP * length * .5
	stream.scale = Vector3(width, length / .28, width)
	if aligned:
		fill = minf(FULL_MUG, fill + dt * flow * .62)
		update_drink()
		if fill >= FULL_MUG:
			stream.hide()
			sfx.play_note(660, 990, .18)
	elif not missing_mug:
		spills += 1
		sfx.play_note(270, 107, .12)
	missing_mug = not aligned

func gaze_risk(focus_pos: Vector3, active_action: bool, tuck: bool) -> Dictionary:
	var fwd := Vector2(actor.global_basis.z.x, actor.global_basis.z.z)
	var to_obj := Vector2(focus_pos.x - actor.global_position.x, focus_pos.z - actor.global_position.z)
	var look_risk := 0.0
	var blind_tell := 0.0
	if active_action and fwd.length_squared() > 0.001 and to_obj.length() > 0.22:
		var alignment := fwd.normalized().dot(to_obj.normalized())
		if alignment < 0.25:
			var away := clampf((0.25 - alignment) / 1.25, 0.0, 1.0)
			look_risk = 14.0 * away
			if alignment < -0.15:
				blind_tell = 4.0 * away
	# Exposed mechanical curl > 180 deg while empty (matches DESIGN.md)
	var curl_risk := 0.0
	if not holding and not tuck and actor.arms.size() > actor.active_arm:
		var angles: PackedFloat32Array = actor.arms[actor.active_arm].get_state()["angles"]
		var total_curl := 0.0
		for a in angles:
			total_curl += a
		if absf(total_curl) > PI:
			curl_risk = 5.0
	return {"watched_risk": look_risk + curl_risk, "blind_tell": blind_tell, "looking_away": look_risk > 3.5}

func play(dt,pressed,tuck):
	var origin = actor.arms[actor.active_arm].global_position
	var ray = cam.project_ray_origin(cursor)
	var dir = cam.project_ray_normal(cursor)
	var point = ray+dir*((.31-ray.z)/minf(-.01, dir.z))
	point.y += offset_y
	clock += dt
	alarm = maxf(0,alarm-dt)
	warning_time -= dt
	watched = fmod(clock,9.5)>=6 or alarm>0
	room.neighbor.rotation.x = move_toward(room.neighbor.rotation.x,.18 if watched else -.22,dt*4)
	if stage==2:
		brewing += dt
		stream.visible = true
		stream.position = Vector3(.23,1.33,.395)
		if brewing>=3:
			stage = 3
			room.coffee.show()
			stream.hide()
	var grab_edge = pressed and not previous_grip
	previous_grip = pressed
	if pickups.handle(self, dt, pressed, grab_edge and not tuck):
		update_suspicion(dt, pressed, tuck)
		return
	if holding and not pressed:
		release()
	if stage==5:
		actor.grasp_intent = 0
		return
	if grab_edge and not holding and stage != 2 and not tuck:
		var grip = kitchen_grip_state()
		if grip == 2:
			actor.active_arm = hand_in_reach(item().position, 1.36)
			origin = actor.arms[actor.active_arm].global_position
			holding = true
			mug_control = MugControl.AIM
			momentum = Vector3.ZERO
			if stage == 1:
				grabbed_y = cursor.y - cam.unproject_position(LEVER_TOP).y
			offset_y = 0
		elif grip == 1:
			notice("Move closer with WASD or swap arms with Q")
	target = origin+Vector3(0,-.38,.28)
	if not tuck:
		var focus = pickups.center(self, pickups.hovered) if pickups.hovered else item().position + Vector3.UP * (.08 if stage != 1 else 0.0)
		target = pointer_target(origin, focus, .98)
	if holding:
		if stage==1:
			# Measure the pull against the lever so camera motion cannot move it.
			var top = cam.unproject_position(LEVER_TOP).y
			var bottom = cam.unproject_position(LEVER_TOP - Vector3.UP * .26).y
			var pull = (cursor.y - top - grabbed_y) / maxf(bottom - top, 1.0)
			room.handle.position.y = clampf(1.5 - .26 * pull + offset_y, 1.24, 1.5)
			target = room.handle.position
			if target.y<1.3:
				stage = 2
				holding = false
				offset_y = 0
		else:
			var lateral_reach := .89 * SpiRobBody.GRAB_ARM_REACH_SCALE
			var x = clampf(point.x, origin.x - lateral_reach, origin.x + lateral_reach)
			var y = clampf(point.y-.1,1.03,1.68)
			var destination = Vector3(clampf(x,-2.1,2.13),y,.31)
			if stage == 3:
				# Give the spout clearance when aiming at the mug or the guide above it.
				var guide = cam.unproject_position(goal() + Vector3.UP * .1)
				var rim = cam.unproject_position(room.mug.position + Vector3.UP * .2)
				var distance = cursor.distance_to(Geometry2D.get_closest_point_to_segment(cursor, rim, guide))
				if origin.distance_to(goal()) < MUG_REACH:
					destination = destination.lerp(goal() + Vector3.UP * offset_y, 1.0 - smoothstep(18.0, 52.0, distance))
			if stage==4:
				var height=clampf(1.15+offset_y,1.05,1.66)
				var aim=ray+dir*((height-ray.y)/minf(-.01,dir.y))
				var lateral=Vector2(aim.x-origin.x,aim.z-origin.z).limit_length(1.35 * SpiRobBody.GRAB_ARM_REACH_SCALE)
				destination=Vector3(origin.x+lateral.x,height,origin.z+lateral.y)
			if stage in [0, 4]:
				destination = mug_carry_target(destination, origin, dt)
			# Dampen near a landing so the mug settles before release.
			var prop = item()
			turn_held_prop(prop)
			var repositioning = orienting_prop or camera_button != 0 or changing_view
			var returning_upright = stage == 3 and room.pot.rotation.z > 0.0
			if (repositioning or returning_upright) and actor.walking.is_zero_approx():
				destination = prop.position
				momentum = Vector3.ZERO
			var steady = Input.is_key_pressed(KEY_SHIFT)
			var guided_carry = mug_control != MugControl.AIM
			var damping := 21.0 if steady or guided_carry else 14.0
			if stage in [0, 4] and destination.distance_to(goal()) < .26:
				damping = 21.0
			var steps = maxi(1,ceili(dt*120))
			var step_time = dt / steps
			for step in steps:
				momentum += ((destination - prop.position) * 113.0 - momentum * damping) * step_time
				prop.position += momentum * step_time
			y = prop.position.y
			if stage!=3:
				var sway := .06 if guided_carry else .13
				room.mug.rotation.z = clampf(-momentum.x * sway, -.62, .62)
				room.mug.rotation.x = clampf(momentum.z * sway, -.62, .62)
				var horizontal_speed = Vector2(momentum.x, momentum.z).length()
				if stage == 4 and not guided_carry and horizontal_speed > 3.85 and not mug_on_destination():
					spills += 1
					suspicion += 9
					alarm = 3
					momentum *= .2
					fill = maxf(0,fill-.1)
					update_drink()
					notice("Coffee on the carpet! Slow down with Shift.")
			target = item().position+Vector3(.12,.12,0)
			if y>1.62 and actor.worn.hat:
				actor.drop("hat")
				noise()
			if stage == 3:
				pour_coffee(dt)
	actor.reach_target = target
	actor.grasp_intent = float(holding)
	update_suspicion(dt, pressed, tuck)

func update_suspicion(dt, pressed, tuck):
	gaze_cd = maxf(0.0, gaze_cd - dt)
	var g_info := gaze_risk(item().position if holding and not pickups.held else target, holding or (pressed and not tuck), tuck)
	var risk = 0.0
	if not actor.worn.hat: risk += 8
	if holding: risk += 12
	if actor.velocity.length()>1: risk += 5
	risk += float(g_info["watched_risk"])
	if watched and risk>0:
		suspicion += risk*dt*(.25 if tuck else 1)
		if g_info["looking_away"] and gaze_cd <= 0.0:
			gaze_cd = 2.5
			notice("Look at what you're doing! Face the counter.")
	elif float(g_info["blind_tell"]) > 0.0:
		# Reaching/pouring completely behind your back raises suspicion even when distracted
		suspicion += float(g_info["blind_tell"]) * dt
		if gaze_cd <= 0.0:
			gaze_cd = 2.5
			notice("Reaching blind looks suspicious! Face the coffee.")
	elif alarm==0:
		suspicion -= 4*dt
	suspicion = clampf(suspicion,0,100)
	peak = maxf(peak,suspicion)
	lost = suspicion>=100

func balance(dt):
	trip_cd = maxf(0,trip_cd-dt)
	shadow.position=Vector3(actor.position.x,.014,actor.position.z)
	var velocity=actor.velocity
	var impulse=Vector2(velocity.x,velocity.z)
	var offset=actor.reach_target-actor.position
	var tilt=Vector2(offset.x,offset.z).limit_length()*(.174 if holding else (.097 if started else 0.))
	if step_side>=0:
		tilt+=foot_motion*.21
	var target_lean = impulse*.133 + tilt
	angular += ((target_lean-lean)*41.-angular*6.)*dt
	lean = (lean+angular*dt).limit_length(.61)
	wobble = lerpf(wobble,clampf(velocity.length()*.64,0,1),dt*8.)
	actor.rotation.z = -.084-lean.x + sin(acting.beat)*.123*wobble
	actor.rotation.x = lean.y + sin(acting.timer*1.8)*.029
	actor.position.y = -.036+(abs(sin(acting.beat))*.118-.053)*wobble-lean.length()*.086
	for i in 4:
		var side = -1 if i%2==0 else 1
		var toe = acting.shoes[i]
		var base=actor.arms[i+2].global_position
		var stride=sin(acting.beat+PI*float(i in [1,2]))
		var step=Vector3(velocity.x,0,velocity.z)*stride*.257
		var end = actor.position + Vector3(.187*side,0,.179 if i<2 else -.187)+step
		end.y=.101+maxf(0,cos(acting.beat+PI*float(i in [1,2])))*.198*wobble
		if step_side==i%2:
			end+=Vector3(foot_motion.x,.53,foot_motion.y)*.68
		toe.position=toe.position.lerp(end,clampf(dt*26,0,1))
		var pts=PackedVector3Array([base.lerp(actor.position+Vector3.UP*.83,.54)])
		for j in 12:
			var t=(j+1)/12.
			var mid=base.lerp(toe.position,t)
			var real=actor.arms[i+2].links[j].global_position
			mid+=(real-mid).limit_length(.31)*sin(t*PI)*.32
			mid+=sin(t*PI)*Vector3(.104*side,.029,.187+stride*.091)
			pts.append(mid)
		skins[i+2].override_points=pts
	if trip_cd<=0 and lean.length()>.465 and actor.worn.hat:
		actor.drop("hat")
		trip_cd=3.
		noise()
		notice("Easy there! Tab to retrieve your hat.")

func turn_held_prop(prop: Node3D):
	if not is_zero_approx(prop_turn_delta):
		prop.rotation.y = wrapf(prop.rotation.y + prop_turn_delta * .012, -PI, PI)
		prop_turn_delta = 0.0

func movement_key(physical: Key, arrow: Key) -> int:
	return int(Input.is_physical_key_pressed(physical) or Input.is_key_pressed(arrow))

func _physics_process(dt):
	if testing or choosing or loading_next != -2:
		actor.walking=Vector2.ZERO
		return
	frame_view(dt)
	if replay and stage==5 and not finished:
		print("PASS delivery, policy calls ",policy_calls," spills ",spills)
	if stage==5 and not finished:
		finished=true
		sfx.play_note(566,1170,.69)
		var stars = 1+int(peak<40)+int(peak<40 and spills==0)
		saved.set_value("stars",str(chapter),maxi(stars,saved.get_value("stars",str(chapter),0)))
		if not replay: saved.save("user://household.cfg")
	if lost or stage==5:
		actor.walking = Vector2.ZERO
		queue_redraw()
		return
	cursor = aim_pointer
	var sample=replay.sample(self,dt) if replay else []
	pickups.hovered = pickups.find_prop(self, cursor)
	var focus = chores.focus() if chapter else item().position
	if pickups.held or pickups.hovered:
		focus = pickups.center(self, pickups.held if pickups.held else pickups.hovered)
	var input_direction = Vector2(
		movement_key(KEY_D, KEY_RIGHT) - movement_key(KEY_A, KEY_LEFT),
		movement_key(KEY_S, KEY_DOWN) - movement_key(KEY_W, KEY_UP)
	).limit_length()
	var right = cam.global_basis.x
	var screen_right = Vector2(right.x, right.z).normalized()
	var screen_down = Vector2(-screen_right.y, screen_right.x)
	var walk = screen_right * input_direction.x + screen_down * input_direction.y
	var pressed = (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not drop_click) or latched_grip
	var tuck = Input.is_key_pressed(KEY_SPACE)
	if replay:
		walk=sample[0]
		pressed=sample[1]
	if ankle_mode:
		latched_grip = false
		pressed=false
		if step_side>=0:
			foot_motion=((cursor-foot_start)/136.).limit_length()
			walk=screen_right * foot_motion.x + screen_down * foot_motion.y
	if walk or pressed: started = true
	var precision_walk = Input.is_key_pressed(KEY_SHIFT) or tuck
	actor.walking = walk * (.34 if precision_walk else 1.)
	var concentrating = pickups.held != null or (pressed and pickups.hovered != null)
	if not chapter and not pickups.held and not pickups.hovered:
		concentrating = mug_control == MugControl.AIM and (holding or pressed and kitchen_grip_state() == 2)
	concentrating = concentrating and not tuck
	acting.update(dt,cam,cursor if started or pointer_engaged else cam.unproject_position(focus),focus,watched,concentrating)
	if not chapter:
		room.update(self,dt)
	if chapter==2:
		actor.position.x=clampf(actor.position.x,-3.81,3.81)
		actor.position.z=clampf(actor.position.z,-1.64,4.88)
		room.shop.update(self,dt)
	else:
		var side_limit = 3.64 if not chapter else 3.42
		actor.position.x = clampf(actor.position.x, -side_limit, side_limit)
		actor.position.z = clampf(actor.position.z, .98, 4.22)
	offset_y = clampf(offset_y+dt*(int(Input.is_physical_key_pressed(KEY_R))-int(Input.is_physical_key_pressed(KEY_F))),-.3,.55)
	if started:
		var before = watched
		var grip = holding
		if chapter:
			chores.play(dt,pressed,tuck)
		else:
			play(dt,pressed,tuck)
			if stage!=last_stage:
				sfx.play_note(462,734,.24)
				last_stage=stage
			if stage==2 and ticks%24==0: sfx.play_note(109,230,.128)
		if not holding:
			latched_grip = false
			orienting_prop = false
			prop_turn_delta = 0.0
		if grip!=holding: sfx.play_note(180,350 if holding else 99,.12)
		if watched and not before: sfx.play_note(1237,1110,.4)
	elif pointer_engaged and not ankle_mode and not tuck:
		var origin: Vector3 = actor.arms[actor.active_arm].global_position
		target = pointer_target(origin, focus, .98)
		actor.reach_target = target
	ticks+=1
	balance(dt)
	blend_frame = move_toward(blend_frame,105.0 if holding else 0.0,dt*180)
	for i in 2:
		var arm = actor.arms[i]
		var active = (started or pointer_engaged) and not ankle_mode and i == actor.active_arm
		var tip = target if active else arm.global_position+Vector3(.14 if i else -.14,-.58,.28)
		if active and policy and policy.is_ready():
			if ticks%4==0:
				policy_calls+=1
				policy.step_arm(arm,actor.reach_target,actor.grasp_intent,momentum,i==0)
			var inferred = arm.get_state().tip
			if inferred.is_finite():
				tip += (inferred-tip).limit_length(.51)*(.21 if holding else .08)
		else:
			arm.set_shoulder_target(0,0)
			arm.set_tension(.6 if active and holding else .12,.08)
		var tracking_cursor = active and not holding
		var spring := 235.0 if tracking_cursor else (150.0 if holding else 75.0)
		var damping := 29.0 if tracking_cursor else 14.0
		hand_speed[i] += ((tip - arms_target[i]) * spring - hand_speed[i] * damping) * dt
		arms_target[i]+=hand_speed[i]*dt
		sleeve(i,arms_target[i])
	queue_redraw()

func frame_view(dt):
	var player: Vector3 = actor.position
	var angle: float = [.57, .33, .15, .05, .23][chapter]
	var distance: float = [4.55, 4.65, 4.45, 4.55, 4.65][chapter]
	var height := 2.03
	var focus: Vector3 = chores.focus() if chapter else item().position
	if not chapter:
		height = 2.14
	if pickups.held:
		focus = player + Vector3.UP
	elif holding and not chapter and stage != 1:
		focus = goal()
	elif holding and chapter:
		focus = chores.drop_zone()

	# Let the body move within the frame before panning. Hold a settled shot while the hand works.
	if not camera_ready:
		tracked_player = Vector3(player.x, 0.0, player.z)
	var floor_position = Vector3(player.x, 0.0, player.z)
	var tracking_error = floor_position - tracked_player
	var tracking_radius := .21 if holding else .15
	tracked_player = floor_position - tracking_error.limit_length(tracking_radius)
	var moved = tracking_error.length() > tracking_radius + .001
	if holding and camera_ready and not moved and applied_wide_view == wide_view and not changing_view:
		return
	applied_wide_view = wide_view

	var player_center = tracked_player + Vector3.UP * 1.03
	var separation = Vector2(focus.x - player.x, focus.z - player.z).length()
	var task_weight = 1.0 - smoothstep(1.4, 4.0, separation)
	var look_ahead: Vector3 = actor.velocity.limit_length(1.65) * .24
	var center = player_center + (focus - player_center).limit_length(1.65) * (.49 * task_weight)
	center += look_ahead * (1.0 - .7 * task_weight)
	var base_fov = 48.0 if chapter != 2 else 54.0
	var desired_fov = base_fov + smoothstep(1.1, 3.2, separation) * 6.0 + (9.0 if wide_view else 0.0)
	# Move to the side of the counter during brewing, before the player aims.
	if not chapter and stage in [2, 3]:
		var counter = Vector3(-.15, 1.12, .46)
		var near_counter = 1.0 - smoothstep(1.3, 2.5, floor_position.distance_to(Vector3(-.15, 0, .46)))
		center = center.lerp(counter, near_counter)
		angle = lerpf(angle, -.76, near_counter)
		height = lerpf(height, 3.04, near_counter)
		distance = lerpf(distance, 3.35, near_counter)
		desired_fov = lerpf(desired_fov, 39.0 + (9.0 if wide_view else 0.0), near_counter)
	if wide_view:
		height += .58
		distance += .48

	if manual_view:
		var radius = Vector2(distance, height).length()
		angle = orbit.x
		height = radius * sin(orbit.y)
		distance = radius * cos(orbit.y)
	desired_fov = clampf(desired_fov + zoom, 30.0, 75.0)
	var from = center + Vector3(sin(angle) * distance, height, cos(angle) * distance)
	from.x = clampf(from.x, -3.67, 3.67)
	var speed = 19.0 if changing_view else 5.2
	var position_blend = 1.0 - exp(-dt * speed) if camera_ready else 1.0
	var aim_blend = 1.0 - exp(-dt * 6.4) if camera_ready else 1.0
	cam.position = cam.position.lerp(from, position_blend)
	camera_center = camera_center.lerp(center, aim_blend)
	cam.look_at(camera_center, Vector3.UP)
	cam.fov = lerpf(cam.fov, desired_fov, position_blend)
	if cam.position.distance_to(from) < .008 and absf(cam.fov - desired_fov) < .05:
		changing_view = false
	camera_ready = true

const LETTER=preload("res://art/BarlowCondensed-SemiBold.ttf")
const HEAD=preload("res://art/Bangers-Regular.ttf")
func text_at(x,y,s,size,c=PAPER):
	draw_string(HEAD if size>=28 else LETTER,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func panel(rect,color):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	draw_style_box(style,rect)

func ink(x,y,s,size,col=PAPER):
	draw_string_outline(HEAD if size>=28 else LETTER,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,7,Color("312033"))
	text_at(x,y,s,size,col)

func draw_star(center: Vector2, r_out: float, r_in: float, col: Color):
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		var r := r_out if i % 2 == 0 else r_in
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)

func draw_starburst(center: Vector2, r_long: float, r_short: float, rays: int, rot: float, col: Color):
	var pts := PackedVector2Array()
	for i in rays * 2:
		var a := rot + i * PI / float(rays)
		var r := r_long if i % 2 == 0 else r_short
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, col)

func _draw_loading_card():
	draw_rect(Rect2(0,0,1152,720),Color(0.03,0.07,0.13,0.82))
	var x0 := 316.0
	var y0 := 262.0
	var cw := 520.0
	var ch := 196.0
	draw_colored_polygon(PackedVector2Array([Vector2(x0+8,y0+10),Vector2(x0+cw+12,y0+4),Vector2(x0+cw-2,y0+ch+8),Vector2(x0-6,y0+ch+12)]),Color("e04726"))
	draw_colored_polygon(PackedVector2Array([Vector2(x0,y0+4),Vector2(x0+cw,y0),Vector2(x0+cw-12,y0+ch-4),Vector2(x0-12,y0+ch)]),Color("0c1c30"))
	draw_rect(Rect2(x0-2,y0+4,8,ch-8),GOLD)
	draw_starburst(Vector2(x0+62,y0+90),32,13,8,loading_time*4.2,GOLD)
	draw_circle(Vector2(x0+62,y0+90),8,Color("0c1c30"))
	var dots := ".".repeat(1+(int(loading_time*4.0)%3))
	if loading_next == -1:
		text_at(x0+112,y0+54,"BOT NEXT DOOR",20,GOLD)
		text_at(x0+112,y0+100,"TITLE SCREEN",40,PAPER)
		text_at(x0+112,y0+132,"Returning to the kitchen"+dots,20,Color("c9b99b"))
	else:
		text_at(x0+112,y0+54,"LOADING CHAPTER 0%d"%(loading_next+1),20,GOLD)
		text_at(x0+112,y0+100,chores.CHAPTERS[clampi(loading_next,0,4)].to_upper(),40,PAPER)
		text_at(x0+112,y0+132,"Getting into character"+dots,20,Color("c9b99b"))
	var bx := x0+112.0
	var by := y0+150.0
	var bw := cw-150.0
	draw_rect(Rect2(bx,by,bw,10),Color("142b47"))
	draw_rect(Rect2(bx,by,bw*clampf(0.22+loading_time*0.9,0.22,0.92),10),GOLD)

func _draw():
	if loading_next != -2:
		_draw_loading_card()
		return
	if showing_controls:
		CONTROLS.draw(self)
		return
	if choosing:
		draw_rect(Rect2(0,0,1152,720),Color(0.03,0.07,0.13,0.82))
		# Mid-century navy chapter card frame
		draw_colored_polygon(PackedVector2Array([Vector2(220,44),Vector2(944,36),Vector2(930,682),Vector2(206,688)]),Color("e04726"))
		draw_colored_polygon(PackedVector2Array([Vector2(212,38),Vector2(936,30),Vector2(922,674),Vector2(198,680)]),Color("0c1c30"))
		draw_rect(Rect2(208,38,8,638),GOLD)
		text_at(256,102,"BOT NEXT DOOR",52,PAPER)
		text_at(256,128,"SELECT A CHAPTER  (CLICK OR PRESS ENTER)",19,GOLD)
		for i in 5:
			var r := pause_rect(i)
			var is_sel: bool = (choice == i)
			draw_colored_polygon(PackedVector2Array([
				Vector2(r.position.x, r.position.y+2), Vector2(r.position.x+r.size.x, r.position.y),
				Vector2(r.position.x+r.size.x-10, r.position.y+r.size.y-2), Vector2(r.position.x-6, r.position.y+r.size.y)
			]), Color("e04726") if is_sel else Color("132842"))
			draw_colored_polygon(PackedVector2Array([
				Vector2(r.position.x, r.position.y+2), Vector2(r.position.x+56, r.position.y+1),
				Vector2(r.position.x+50, r.position.y+r.size.y-1), Vector2(r.position.x-6, r.position.y+r.size.y)
			]), GOLD if is_sel else Color("183454"))
			text_at(r.position.x+12, r.position.y+44, "0%d"%(i+1), 29, Color("0c1c30") if is_sel else GOLD)
			text_at(r.position.x+72, r.position.y+44, chores.CHAPTERS[i], 30, Color("fffdf6") if is_sel else PAPER)
			var stars := int(saved.get_value("stars",str(i),0))
			for s in 3:
				draw_star(Vector2(r.position.x+r.size.x-84+s*26, r.position.y+32), 10, 4.5, GOLD if s < stars else Color(1,1,1,0.22 if is_sel else 0.14))
		var btn_labels := ["RESUME (ESC)", "SOUND: " + ("OFF (M)" if sfx.muted else "ON (M)"), "TITLE (X)"]
		for b in 3:
			var br := pause_rect(5+b)
			var bh: bool = (menu_hover == 5+b)
			draw_colored_polygon(PackedVector2Array([
				Vector2(br.position.x, br.position.y+2), Vector2(br.position.x+br.size.x, br.position.y),
				Vector2(br.position.x+br.size.x-8, br.position.y+br.size.y-2), Vector2(br.position.x-6, br.position.y+br.size.y)
			]), Color("e04726") if bh else Color("183454"))
			text_at(br.position.x+18, br.position.y+32, btn_labels[b], 21, Color("fffdf6") if bh else PAPER)
		draw_rect(pause_rect(8), Color("e04726") if menu_hover == 8 else Color("183454"))
		text_at(444,634,"CONTROLS    /    KEYBOARD & MOUSE",22,PAPER)
		return
	if lost or stage==5:
		draw_rect(Rect2(0,0,1152,720),Color(.07,.04,.1,.68))
		ink(188,244,"Cover blown!" if lost else ("Nothing to see here, human." if chapter==4 else "Perfectly ordinary."),43,GOLD)
		ink(188,300,"One too many elbows." if lost else (chores.LINES[chapter] if chapter else "“Coffee, just how I like it.”"),24)
		ink(188,362,"Peak suspicion  %d%%      Spills  %d"%[peak,spills],22)
		if not lost:
			ink(188,444,"Enter   /   "+("Play again" if chapter==4 else chores.CHAPTERS[chapter+1]),26,GOLD)
		ink(188,503,"Backspace   Retry       Esc   Chapters",20)
		return
	if ankle_mode:
		ink(33,626,"STEP MODE    Drag either mouse button to swing a foot    /    T to use hands",17,GOLD)
	if chapter:
		chores.draw()
		return
	var look = "Watching!" if watched else ("Heads up!" if fmod(clock,9.5)>5 else "Distracted")
	mission("Morning Coffee",TASKS[stage],look)
	if pickups.draw(self):
		return
	if stage == 0 or (stage == 4 and holding):
		var dock = cam.unproject_position(goal() + Vector3.UP * .023)
		var can_release = holding and mug_on_destination()
		draw_set_transform(dock, 0.0, Vector2(1.0, .41))
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 54, INK, 8.0, true)
		draw_arc(Vector2.ZERO, 44.0, 0.0, TAU, 54, READY_GRIP if can_release else GOLD, 4.0, true)
		draw_set_transform(Vector2.ZERO)
		if can_release:
			ink(dock.x - 29.0, dock.y + 43.0, "Click to drop" if latched_grip else "Release", 20, READY_GRIP)
	var help = ["Click the mug, walk to the coaster, then click on green.","Pull down on the gold lever.","Brewing…","Grab the coffee pot and aim at the mug.","Walk to the tray, then set the mug down on green."][stage]
	if holding and stage == 3:
		help = "Aim at the mug. Right-drag down to pour, up to stop."
		if missing_mug:
			help = "Stream off target! Let go of right-click and aim at the mug."
		elif fill >= FULL_MUG:
			help = "Full! Tilt back up or release right-click."
		var rim = cam.unproject_position(room.mug.position + Vector3.UP * .2)
		var aligned = over_mug(room.pot.to_global(room.SPOUT))
		draw_set_transform(rim, 0.0, Vector2(1.0, .45))
		draw_arc(Vector2.ZERO, 26.0, 0, TAU, 40, READY_GRIP if aligned else GOLD, 3.0, true)
		draw_set_transform(Vector2.ZERO)
		ink(rim.x - 22, rim.y + 47, "%d%%" % int(100.0 * fill / FULL_MUG), 22)
	elif holding and stage in [0, 4]:
		help += "    Right-drag   Turn"
	if not started:
		help = "WASD   Walk     Click   Pick up     Right-drag   Camera     Scroll   Zoom"
	hint_line(warning if warning_time > 0 and not (stage == 3 and holding) else help)
	if stage != 2 and not (stage == 3 and holding):
		draw_grip(kitchen_grip_state(), item().position + Vector3.UP * (0.0 if stage == 1 else .1))
		var point = goal() if holding else item().position+Vector3.UP*.17
		var p = cam.unproject_position(point)
		if p.is_finite():
			p=p.clamp(Vector2(34,155),Vector2(1118,648))
			p.y -= 28+5*sin(acting.timer*4)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-15,-16),p+Vector2(15,-16),p+Vector2(0,5)]),INK)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-10,-12),p+Vector2(10,-12),p]),GOLD)

func click_at(p,down=true,dt=.01):
	cursor = cam.unproject_position(p)
	play(dt,down,false)

func run_checks():
	click_at(room.mug.position)
	assert(holding)
	blend_frame = 105
	sleeve(actor.active_arm,target)
	assert(skins[actor.active_arm].override_points[-1].is_finite())
	click_at(room.mug.position,false)
	assert(alarm>0 and suspicion>=10)
	actor.active_arm = 0
	actor.position.x = -.65
	click_at(room.mug.position)
	click_at(room.pad+Vector3.UP*.2,true,.65)
	room.mug.rotation.y = .65
	click_at(room.pad,false)
	assert(stage==1 and is_equal_approx(room.mug.rotation.y, .65))
	actor.active_arm = 1
	actor.position.x = 0
	click_at(room.handle.position)
	cursor.y += 55
	play(.05,true,false)
	assert(stage==2)
	play(3.1,false,false)
	assert(stage==3)
	click_at(room.pot.position)
	var mouse = preload("res://story/replay.gd").new()
	click_at(goal() + Vector3.UP * .1, true, .7)
	assert(stage == 3 and fill == 0.0 and not stream.visible)
	mouse.tilt_button(self, true)
	mouse.drag_pot(self, 90)
	play(.24, true, false)
	assert(fill > 0.0 and fill < FULL_MUG and stream.visible)
	var partial = fill
	mouse.drag_pot(self, -90)
	play(.25, true, false)
	assert(fill == partial and not stream.visible)
	mouse.tilt_button(self, false)
	click_at(Vector3(.18, 1.54, .31), true, .7)
	mouse.tilt_button(self, true)
	mouse.drag_pot(self, 95)
	play(.25, true, false)
	assert(fill == partial and stream.visible and missing_mug and spills == 1)
	mouse.tilt_button(self, false)
	play(.3, true, false)
	assert(not stream.visible and room.pot.rotation.z == 0.0)
	click_at(goal() + Vector3.UP * .1, true, .7)
	mouse.tilt_button(self, true)
	mouse.drag_pot(self, 110)
	for i in 16:
		play(.1, true, false)
	assert(fill == FULL_MUG and stage == 3 and not stream.visible)
	mouse.tilt_button(self, false)
	play(.01, true, false)
	assert(stage == 4 and not holding)
	print("PASS: manual pour, pause, miss, resume and full mug")
	click_at(room.mug.position,false)
	actor.active_arm = 0
	click_at(room.mug.position)
	assert(holding)
	blend_frame = 105
	sleeve(actor.active_arm,target)
	assert(skins[actor.active_arm].override_points[-1].is_finite())
	for i in 20:
		actor.position.x += .095
		var carry_point=Vector3(actor.position.x-.36,1.15,.31+.067*i)
		click_at(carry_point,true,.1)
	click_at(room.tray,true,.5)
	click_at(room.tray,false)
	assert(stage==5 and not lost)
	# Verify looking away from the coffee while holding raises more suspicion than facing it
	stage = 0
	lost = false
	holding = true
	clock = 7.0   # watched window (fmod(7.0, 9.5) >= 6)
	alarm = 0.0
	actor.position = Vector3(0.0, 0.0, 1.2)
	room.mug.position = Vector3(0.0, 1.0, 0.31)
	actor.rotation.y = PI   # facing -Z (directly toward the mug)
	suspicion = 0.0
	play(0.5, true, false)
	var facing_susp := suspicion
	actor.rotation.y = 0.0  # facing +Z (looking directly away from the mug)
	suspicion = 0.0
	play(0.5, true, false)
	var away_susp := suspicion
	assert(away_susp > facing_susp + 4.0, "Expected look-away suspicion penalty (facing=%.2f away=%.2f)" % [facing_susp, away_susp])
	stage = 0
	holding = false
	suspicion = 99
	alarm = 3
	actor.drop("hat")
	play(.2,false,false)
	assert(lost)
	# The same check drives the release cue and the actual landing.
	room.mug.position = room.pad + Vector3.UP * .1
	assert(mug_on_destination())
	room.mug.position.y += .45
	assert(not mug_on_destination())
	frame_view(.016)
	holding = true
	var grab_camera = cam.transform
	room.mug.position.x += .5
	frame_view(.016)
	assert(cam.transform.is_equal_approx(grab_camera))
	actor.position.x += .5
	frame_view(.016)
	assert(not cam.transform.is_equal_approx(grab_camera))
	print("PASS: settled grab camera and height-aware release")
	cursor = Vector2(10, 10)
	actor.walking = Vector2.RIGHT
	var origin: Vector3 = actor.arms[actor.active_arm].global_position
	var aim = Vector3(-1.5, 1.13, .31)
	var carry_start = mug_carry_target(aim, origin, .016)
	actor.position.x += .5
	cursor += Vector2(40, 0)
	var carry_end = mug_carry_target(aim, origin, .016)
	assert(is_equal_approx(carry_end.x - carry_start.x, .5))
	actor.walking = Vector2.ZERO
	assert(mug_carry_target(aim, origin, .016).is_equal_approx(carry_end))
	cursor += Vector2(15, 0)
	var handoff = mug_carry_target(aim, origin, .016)
	assert(handoff.distance_to(carry_end) <= .049)
	for step in 120:
		handoff = mug_carry_target(aim, origin, .016)
	assert(handoff.is_equal_approx(aim) and mug_control == MugControl.AIM)
	print("PASS: walking carry, stable stop, and smooth pointer handoff")
	origin = actor.arms[actor.active_arm].global_position
	var within_extension = origin + Vector3.RIGHT * 1.5
	cursor = cam.unproject_position(within_extension)
	assert(grip_state(within_extension, 54.0, within_extension, 1.36) == 2)
	var beyond_extension = origin + Vector3.RIGHT * 2.5
	cursor = cam.unproject_position(beyond_extension)
	assert(grip_state(beyond_extension, 54.0, beyond_extension, 1.36) == 1)
	print("PASS: extended reach and out-of-range feedback")
	var aim_point = origin + cam.global_basis.x * .28 - cam.global_basis.z * .30
	cursor = cam.unproject_position(aim_point)
	var tip = pointer_target(origin, aim_point, .98)
	assert(cam.unproject_position(tip).distance_to(cursor) < .01)
	cursor = Vector2(-4000, 200)
	tip = pointer_target(origin, aim_point, .98)
	assert(is_equal_approx(tip.distance_to(origin), .98 * SpiRobBody.GRAB_ARM_REACH_SCALE))
	print("PASS: cursor alignment and reach limit")
	var alternate: int = 1 - actor.active_arm
	var other_origin: Vector3 = actor.arms[alternate].global_position
	var fallback_point = other_origin + (other_origin - origin).normalized() * 1.35
	assert(hand_in_reach(fallback_point, 1.36) == alternate)
	holding = false
	var key = InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	_input(key)
	assert(latched_grip)
	_input(key)
	assert(not latched_grip)
	print("PASS: alternate-arm assist and keyboard latch")
	holding = true
	var right_button = InputEventMouseButton.new()
	right_button.button_index = MOUSE_BUTTON_RIGHT
	right_button.position = cam.unproject_position(room.mug.position)
	right_button.pressed = true
	_input(right_button)
	var drag = InputEventMouseMotion.new()
	drag.relative = Vector2(40.0, 0.0)
	_input(drag)
	var mug_position: Vector3 = room.mug.position
	var mug_yaw: float = room.mug.rotation.y
	cursor = aim_pointer
	play(.016, true, false)
	assert(orienting_prop and room.mug.position.is_equal_approx(mug_position))
	assert(is_equal_approx(angle_difference(mug_yaw, room.mug.rotation.y), .48))
	right_button.pressed = false
	_input(right_button)
	assert(not orienting_prop and mug_control == MugControl.HANDOFF)
	print("PASS: right-drag rotation with stationary mug and smooth handoff")
	holding = false
	var original_hand: int = actor.active_arm
	right_button.pressed = true
	_input(right_button)
	drag.relative = Vector2(75, 40)
	_input(drag)
	right_button.pressed = false
	_input(right_button)
	assert(manual_view and camera_button == 0 and actor.active_arm == original_hand)
	var wheel = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	_input(wheel)
	assert(zoom < 0.0)
	key.physical_keycode = KEY_C
	_input(key)
	assert(not manual_view and zoom == 0.0)
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = cam.unproject_position(room.mug.position)
	click.pressed = true
	_input(click)
	click.pressed = false
	_input(click)
	assert(latched_grip and aim_pointer == click.position)
	holding = true
	click.pressed = true
	_input(click)
	assert(not latched_grip and drop_click)
	click.pressed = false
	_input(click)
	assert(not drop_click)
	print("PASS: camera drag, zoom, reset and click pickup/release")
	print("PASS: clatter, coaster, lever, brew, pour, delivery, gaze penalty (%.1f vs %.1f), suspicion loss" % [away_susp, facing_susp])
	get_tree().quit()

func strip(x,y,w,h,c):
	draw_colored_polygon(PackedVector2Array([Vector2(x,y+4),Vector2(x+w,y),Vector2(x+w-17,y+h-3),Vector2(x-8,y+h)]),c)

func mission(title,objective,status):
	var navy=Color("10243a")
	var w=maxf(HEAD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,35).x+58,LETTER.get_string_size(objective,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+54)
	strip(0,16,w+5,85,Color("d94528"))
	strip(0,12,w,84,navy)
	text_at(24,53,title,35,GOLD)
	text_at(24,81,objective,23)
	strip(922,18,264,69,Color("c43f28") if watched else navy)
	var eye=Vector2(950,53)
	draw_circle(eye,20,GOLD)
	draw_circle(eye,16,navy)
	draw_circle(eye,13,PAPER)
	draw_circle(eye+Vector2(-4 if watched else 5,0),7,navy)
	if not watched:draw_arc(eye,13,PI,TAU,24,navy,9,true)
	text_at(980,52,status,24)
	draw_rect(Rect2(981,62,142,7),Color("57716e"))
	draw_rect(Rect2(981,62,maxf(4,142*suspicion/100),7),GOLD)

func hint_line(line):
	var w=LETTER.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	strip(0,650,w+58,50,Color(.04,.096,.17,.89))
	text_at(24,683,line,22,GOLD if warning_time>0 else PAPER)
