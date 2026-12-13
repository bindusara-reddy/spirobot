extends Node2D

const HEAD = preload("res://art/Bangers-Regular.ttf")
const TYPE = preload("res://art/BarlowCondensed-SemiBold.ttf")
const LIST = preload("res://story/chores.gd").CHAPTERS
const MORNING_SCENE = "res://kitchen/morning.tscn"

const NAVY = Color("0c1c30")
const NAVY_MID = Color("142b47")
const NAVY_CARD = Color("132842")
const NAVY_CARD_HI = Color("1b3759")
const PAPER = Color("fff2d4")
const PAPER_DIM = Color("c9b99b")
const POPPY = Color("e04726")
const GOLD = Color("ffca55")
const TEAL = Color("2e8f82")
const INK = Color("07111e")

const SUBTITLES = [
	"Brew coffee while Mrs. Crump peeks in",
	"Sign for a parcel — hide the extra elbows",
	"Survive checkout without cracking the eggs",
	"Staple, pour, and wave like a normal human",
	"Stash the spare spools before inspection"
]

const LOAD_LINES = [
	"Warming up the espresso machine",
	"Straightening the fedora",
	"Checking egg fragility",
	"Practicing a normal human wave",
	"Hiding the spare cable spools"
]

const CONTROLS_LIST = [
	["W A S D", "Walk around the room"],
	["SHIFT", "Move slowly and carefully"],
	["HOLD CLICK / E", "Grab and drag objects"],
	["Q / RIGHT CLICK", "Switch active SpiRob arm"],
	["SCROLL / R / F", "Raise or lower hand"],
	["SPACE", "Tuck arms and act normal"],
	["TAB", "Put hat and coat back on"],
	["T", "Step mode (drag feet manually)"],
	["ESC / M", "Pause menu  /  Toggle sound"]
]

@onready var room = $Room
@onready var actor = $Arthur
@onready var cam = $Camera

var page := 0          # 0 = Title, 1 = Chapters, 2 = Controls
var index := 0
var time := 0.0
var panel_w := 436.0
var sel_y := 358.0
var hover_anim := 0.0
var pointer := Vector2(760, 320)
var sound = preload("res://story/foley.gd").new()
var acting = preload("res://kitchen/acting.gd").new()
var shadow = MeshInstance3D.new()
var skins = []
var saved = ConfigFile.new()

var loading := false
var loading_level := 0
var loading_time := 0.0
var loading_frames := 0
var load_requested := false
var instant_start := false

func _ready():
	saved.load("user://household.cfg")
	add_child(sound)
	sound.muted = get_tree().get_meta("quiet", false)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level=") or arg in ["--photo", "--replay", "--test-kitchen", "--check-story"]:
			instant_start = true
			get_tree().set_meta("chapter", 0)
			get_tree().call_deferred("change_scene_to_file", MORNING_SCENE)
			return
	_setup_stage()
	if "--cover-photo" in OS.get_cmdline_user_args():
		for arg in OS.get_cmdline_user_args():
			if arg == "--chapters-photo": page = 1
			elif arg == "--controls-photo": page = 2
			elif arg == "--loading-photo":
				page = 1
				loading = true
				loading_level = 0
				loading_time = 0.45
		panel_w = 436.0 if page == 0 else 612.0
		sel_y = row(index).position.y
		for k in 14:
			_animate_stage(0.033)
			await get_tree().process_frame
		queue_redraw()
		await RenderingServer.frame_post_draw
		var out_name := "cover_view.png"
		if "--chapters-photo" in OS.get_cmdline_user_args(): out_name = "chapters_view.png"
		elif "--controls-photo" in OS.get_cmdline_user_args(): out_name = "controls_view.png"
		elif "--loading-photo" in OS.get_cmdline_user_args(): out_name = "loading_view.png"
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../" + out_name))
		get_tree().quit()

func _setup_stage():
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("392f34")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe6da")
	env.ambient_light_energy = 0.34
	cam.environment = env
	preload("res://story/lighting.gd").setup(self)
	shadow.mesh = PlaneMesh.new()
	shadow.mesh.size = Vector2(1.16, 0.834)
	shadow.material_override = ShaderMaterial.new()
	shadow.material_override.shader = preload("res://story/shade.gdshader")
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	add_child(acting)
	acting.setup(actor)
	for i in 6:
		var skin = preload("res://robot/mechanism.gd").new()
		skin.arm = actor.arms[i]
		skin.subdivisions = 2
		skin.radius_scale = 0.56 if i < 2 else 0.65
		add_child(skin)
		skins.append(skin)
	for body in room.physics:
		body.freeze = true
	room.neighbor.rotation.x = -0.10
	sel_y = row(0).position.y

func _animate_stage(dt):
	time += dt
	var target_w := 436.0 if page == 0 else 612.0
	panel_w = lerpf(panel_w, target_w, minf(1.0, dt * 10.5))
	var r: Rect2 = row(index)
	sel_y = lerpf(sel_y, r.position.y, minf(1.0, dt * 16.0))
	hover_anim = lerpf(hover_anim, 1.0, minf(1.0, dt * 10.0))

	# Gentle camera breathing + subtle pointer parallax + page framing shift
	var px := clampf((pointer.x - 576.0) / 576.0, -1.0, 1.0)
	var py := clampf((pointer.y - 360.0) / 360.0, -1.0, 1.0)
	var page_shift := 0.0 if page == 0 else -0.46
	var ch_shift := (float(index - 2) * 0.05) if (page == 1 and index < 5) else 0.0
	var cam_pos := Vector3(
		-1.98 + page_shift + sin(time * 0.42) * 0.06 + px * 0.09,
		1.78 + cos(time * 0.55) * 0.03 - py * 0.05,
		4.68 + sin(time * 0.31) * 0.05
	)
	var look_at_pt := Vector3(
		-1.36 + page_shift * 0.85 + ch_shift + px * 0.05,
		1.16 + cos(time * 0.48) * 0.02 - py * 0.03,
		0.22
	)
	cam.position = cam.position.lerp(cam_pos, minf(1.0, dt * 4.5))
	var aim_rot = Transform3D(Basis.IDENTITY, cam.position).looking_at(look_at_pt, Vector3.UP).basis.get_euler()
	cam.rotation = cam.rotation.lerp(aim_rot, minf(1.0, dt * 4.5))

	# Live interactive Arthur: tracks mouse, blinks, gently waves 3-string arms
	var alert := (page == 1 and index == 4) or loading
	acting.update(dt, cam, pointer, room.mug.position, alert)
	shadow.position = Vector3(actor.position.x, 0.02, actor.position.z + 0.04)

	# Animate Mrs. Crump peeking gently from the nook
	if room.neighbor:
		room.neighbor.rotation.y = lerp_angle(room.neighbor.rotation.y, -0.35 + sin(time * 0.8) * 0.16, dt * 3.0)
	for eye in room.pupil:
		eye.scale.y = 0.013 if fmod(time, 4.3) < 0.105 else 0.081

	# Procedural 3-string SpiRob arm poses (left arm relaxed curl, right arm friendly wave)
	for i in 2:
		var origin: Vector3 = actor.arms[i].global_position
		var spine := PackedVector3Array()
		var n: int = actor.arms[i].links.size() + 1
		if i == 0:
			var sway := sin(time * 1.4) * 0.06
			var end_p := origin + Vector3(-0.30 + sway, -0.46 + cos(time * 1.1) * 0.04, 0.24)
			for j in n:
				var t := float(j) / maxf(1.0, float(n - 1))
				var curl_a := t * 2.15 + sin(time * 1.5) * 0.12
				var p := origin.lerp(end_p, t)
				p += Vector3(-sin(t * PI) * 0.16, -sin(t * PI) * 0.06, sin(t * PI) * 0.12)
				if t > 0.62:
					var u := (t - 0.62) / 0.38
					p += Vector3(0.07 * sin(curl_a) * u, 0.06 * (1.0 - cos(curl_a)) * u, 0.05 * u)
				spine.append(p)
		else:
			var wave := sin(time * 2.7) * 0.12
			var lift := 0.24 if page == 0 else (0.14 + float(index % 3) * 0.05)
			var end_p := origin + Vector3(0.28 + wave, lift + cos(time * 2.1) * 0.05, 0.30)
			for j in n:
				var t := float(j) / maxf(1.0, float(n - 1))
				var p := origin.lerp(end_p, t)
				p += Vector3(sin(t * PI) * 0.14, -sin(t * PI) * 0.22, sin(t * PI) * 0.14)
				if t > 0.68:
					var u := (t - 0.68) / 0.32
					var ang := u * 2.4 + wave * 2.2
					p += Vector3(-0.06 * sin(ang) * u, 0.06 * (1.0 - cos(ang)) * u, 0.04 * u)
				spine.append(p)
		skins[i].override_points = spine

	# Grounded 4-leg SpiRob stance & vintage brown shoes
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var toe: Node3D = acting.shoes[i]
		var base: Vector3 = actor.arms[i + 2].global_position
		var end_foot: Vector3 = actor.position + Vector3(0.20 * side, 0.085, 0.19 if i < 2 else -0.17)
		toe.position = end_foot
		var pts := PackedVector3Array([base.lerp(actor.position + Vector3.UP * 0.83, 0.54)])
		for j in 12:
			var t := float(j + 1) / 12.0
			var mid: Vector3 = base.lerp(end_foot, t)
			mid += sin(t * PI) * Vector3(0.11 * side, 0.03, 0.15)
			pts.append(mid)
		skins[i + 2].override_points = pts

func _process(dt):
	if instant_start:
		return
	_animate_stage(dt)
	if loading:
		loading_time += dt
		loading_frames += 1
		if not load_requested and loading_frames >= 2:
			load_requested = true
			ResourceLoader.load_threaded_request(MORNING_SCENE)
		elif load_requested and loading_frames >= 8 and not ("--loading-photo" in OS.get_cmdline_user_args()):
			var st := ResourceLoader.load_threaded_get_status(MORNING_SCENE)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				var packed = ResourceLoader.load_threaded_get(MORNING_SCENE)
				get_tree().set_meta("chapter", loading_level)
				if packed:
					get_tree().change_scene_to_packed(packed)
				else:
					get_tree().change_scene_to_file(MORNING_SCENE)
				return
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				get_tree().set_meta("chapter", loading_level)
				get_tree().change_scene_to_file(MORNING_SCENE)
				return
	queue_redraw()

func start(level):
	if loading:
		return
	loading = true
	loading_level = level
	loading_time = 0.0
	loading_frames = 0
	load_requested = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	sound.play_note(420, 680, 0.14)
	queue_redraw()

func show_page(n):
	page = n
	index = 0
	hover_anim = 0.0
	sound.play_note(310, 480, 0.08)
	queue_redraw()

func menu_items() -> Array[String]:
	var items: Array[String] = ["Play", "Chapters", "Controls", "Sound: " + ("Off" if sound.muted else "On")]
	if not OS.has_feature("web"):
		items.append("Quit")
	return items

func choose():
	if loading:
		return
	if page == 2:
		show_page(0)
	elif page == 1:
		if index == 5:
			show_page(0)
		else:
			start(index)
	else:
		match index:
			0: start(0)
			1: show_page(1)
			2: show_page(2)
			3:
				sound.muted = not sound.muted
				get_tree().set_meta("quiet", sound.muted)
				if not sound.muted:
					sound.play_note(380, 560, 0.09)
				queue_redraw()
			4:
				if not OS.has_feature("web"):
					get_tree().quit()

func row(i) -> Rect2:
	if page == 0:
		return Rect2(44, 344 + i * 62, 290, 52)
	if page == 1:
		if i == 5:
			return Rect2(44, 598, 200, 50)
		return Rect2(44, 134 + i * 86, 488, 76)
	return Rect2(44, 606, 200, 50)

func _input(e):
	if loading or instant_start:
		return
	var count: int = [menu_items().size(), 6, 1][page]
	var old := index
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		pointer = e.position
		var hovered := false
		for i in count:
			if row(i).has_point(e.position):
				index = i
				hovered = true
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					choose()
				break
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND if hovered else DisplayServer.CURSOR_ARROW)
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_UP, KEY_W: index = posmod(index - 1, count)
			KEY_DOWN, KEY_S: index = posmod(index + 1, count)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: choose()
			KEY_ESCAPE:
				if page != 0:
					show_page(0)
			KEY_M:
				sound.muted = not sound.muted
				get_tree().set_meta("quiet", sound.muted)
				queue_redraw()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				if page == 1:
					start(e.keycode - KEY_1)
	if index != old:
		hover_anim = 0.0
		sound.play_note(348 + index * 22, 513 + index * 24, 0.065)
		queue_redraw()

func label(x, y, s, size, font = HEAD, c = PAPER):
	draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func label_shadow(x, y, s, size, font = HEAD, c = PAPER, sh = INK, ox = 3.0, oy = 3.0):
	draw_string(font, Vector2(x + ox, y + oy), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, sh)
	draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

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

func draw_chevron(center: Vector2, sz: float, col: Color, dir: float = 1.0):
	var pts := PackedVector2Array([
		center + Vector2(-sz * 0.45 * dir, -sz * 0.65),
		center + Vector2(sz * 0.65 * dir, 0.0),
		center + Vector2(-sz * 0.45 * dir, sz * 0.65),
		center + Vector2(-sz * 0.1 * dir, 0.0)
	])
	draw_colored_polygon(pts, col)

func draw_keycap(x: float, y: float, text: String) -> float:
	var tw := TYPE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var w := maxf(40.0, tw + 22.0)
	draw_rect(Rect2(x, y + 3, w, 30), Color("07111e"))
	draw_rect(Rect2(x, y, w, 30), PAPER)
	draw_rect(Rect2(x + 2, y + 2, w - 4, 24), Color("fff7e3"))
	draw_string(TYPE, Vector2(x + (w - tw) * 0.5, y + 21), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, NAVY)
	return w

func total_stars() -> int:
	var n := 0
	for i in 5:
		n += int(saved.get_value("stars", str(i), 0))
	return n

func _draw():
	# Soft cinematic edge vignette so the right 3D kitchen pops cleanly
	draw_rect(Rect2(0, 668, 1152, 52), Color(0.03, 0.07, 0.13, 0.58))

	# Mid-century angled navy left panel with gold + vermilion diagonal trim
	var top_x := panel_w + 54.0
	var bot_x := panel_w - 42.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(top_x + 15, 0), Vector2(top_x + 24, 0),
		Vector2(bot_x + 24, 720), Vector2(bot_x + 15, 720)
	]), Color(0.02, 0.05, 0.1, 0.42))
	draw_colored_polygon(PackedVector2Array([
		Vector2(top_x + 6, 0), Vector2(top_x + 15, 0),
		Vector2(bot_x + 15, 720), Vector2(bot_x + 6, 720)
	]), GOLD)
	draw_colored_polygon(PackedVector2Array([
		Vector2(top_x - 4, 0), Vector2(top_x + 7, 0),
		Vector2(bot_x + 7, 720), Vector2(bot_x - 4, 720)
	]), POPPY)
	draw_colored_polygon(PackedVector2Array([
		Vector2.ZERO, Vector2(top_x, 0),
		Vector2(bot_x, 720), Vector2(0, 720)
	]), Color(NAVY.r, NAVY.g, NAVY.b, 0.94))

	# Subtle animated mid-century atomic starburst watermark inside the navy panel
	draw_starburst(Vector2(66, 78), 78, 22, 10, time * 0.16, Color(1.0, 0.85, 0.45, 0.06))

	if page == 0:
		_draw_title_page()
	elif page == 1:
		_draw_chapters_page()
	else:
		_draw_controls_page()

	# Bottom subtle hint bar
	if page == 0:
		label(44, 701, "W/S  SELECT    ENTER / CLICK  OK    M  SOUND", 16, TYPE, Color(PAPER.r, PAPER.g, PAPER.b, 0.72))
	else:
		label(44, 701, "ESC  BACK TO TITLE    ENTER / CLICK  SELECT", 16, TYPE, Color(PAPER.r, PAPER.g, PAPER.b, 0.72))

	if loading:
		_draw_loading_overlay()

func _draw_title_page():
	# Stylized stacked retro title lockup: "BOT" / "NEXT DOOR"
	label_shadow(44, 146, "BOT", 104, HEAD, PAPER, POPPY, 5, 5)
	label_shadow(46, 224, "NEXT DOOR", 76, HEAD, GOLD, Color("8b2514"), 4, 4)

	# Tagline ribbon pill
	draw_colored_polygon(PackedVector2Array([
		Vector2(44, 248), Vector2(362, 244), Vector2(352, 280), Vector2(38, 284)
	]), NAVY_MID)
	draw_colored_polygon(PackedVector2Array([
		Vector2(44, 248), Vector2(54, 248), Vector2(48, 284), Vector2(38, 284)
	]), TEAL)
	label(64, 272, "ACT NORMAL.  HIDE THE ELBOWS.", 20, TYPE, PAPER)

	# Animated sliding highlight bar behind selected menu item
	var items := menu_items()
	var hy := sel_y
	draw_colored_polygon(PackedVector2Array([
		Vector2(34, hy + 5), Vector2(332, hy),
		Vector2(316, hy + 48), Vector2(26, hy + 52)
	]), POPPY)
	draw_colored_polygon(PackedVector2Array([
		Vector2(34, hy + 5), Vector2(45, hy + 4),
		Vector2(37, hy + 52), Vector2(26, hy + 52)
	]), GOLD)

	for i in items.size():
		var r := row(i)
		var is_sel := (i == index)
		var nudge := 12.0 * hover_anim if is_sel else 0.0
		if is_sel:
			draw_chevron(Vector2(54, r.position.y + 26), 8.5, GOLD, 1.0)
		var col := Color("fffdf6") if is_sel else PAPER_DIM
		label_shadow(64 + nudge, r.position.y + 39, items[i], 38, HEAD, col, INK, 2, 2)

	# Small star progress badge if player earned any stars
	var earned := total_stars()
	if earned > 0:
		draw_star(Vector2(58, 650), 11, 5, GOLD)
		label(76, 657, "%d / 15 STARS" % earned, 19, TYPE, GOLD)

func _draw_chapters_page():
	label_shadow(44, 86, "CHAPTERS", 62, HEAD, PAPER, POPPY, 4, 4)
	var earned := total_stars()
	draw_star(Vector2(390, 66), 12, 5.5, GOLD)
	label(410, 74, "%d / 15" % earned, 24, TYPE, GOLD)

	for i in 5:
		var r := row(i)
		var is_sel := (i == index)
		var nudge := 8.0 * hover_anim if is_sel else 0.0
		var x := r.position.x + nudge
		var y := r.position.y
		var w := r.size.x
		var h := r.size.y
		# Card background
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, y + 3), Vector2(x + w, y),
			Vector2(x + w - 12, y + h - 2), Vector2(x - 6, y + h)
		]), POPPY if is_sel else NAVY_CARD)
		# Number badge
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, y + 3), Vector2(x + 54, y + 2),
			Vector2(x + 48, y + h - 1), Vector2(x - 6, y + h)
		]), GOLD if is_sel else NAVY_MID)
		label(x + 12, y + 48, "0%d" % (i + 1), 30, HEAD, NAVY if is_sel else GOLD)
		# Title & subtitle
		label_shadow(x + 68, y + 37, LIST[i], 29, HEAD, Color("fffdf6") if is_sel else PAPER, INK, 2, 2)
		label(x + 68, y + 61, SUBTITLES[i], 18, TYPE, Color("fff0d4") if is_sel else PAPER_DIM)
		# 3 vector stars
		var stars := int(saved.get_value("stars", str(i), 0))
		for s in 3:
			var sc := GOLD if s < stars else Color(1.0, 1.0, 1.0, 0.22 if is_sel else 0.14)
			draw_star(Vector2(x + w - 82 + s * 24, y + 32), 9.5, 4.3, sc)

	_draw_back_button(row(5), index == 5)

func _draw_controls_page():
	label_shadow(44, 86, "CONTROLS", 62, HEAD, PAPER, POPPY, 4, 4)
	for i in CONTROLS_LIST.size():
		var y := 124.0 + i * 50.0
		draw_rect(Rect2(44, y - 4, 492, 42), Color(1.0, 1.0, 1.0, 0.045 if i % 2 == 0 else 0.02))
		var kw := draw_keycap(54, y + 2, CONTROLS_LIST[i][0])
		label(maxf(218.0, 68.0 + kw), y + 23, CONTROLS_LIST[i][1], 21, TYPE, PAPER)

	_draw_back_button(row(0), true)

func _draw_back_button(r: Rect2, is_sel: bool):
	var x := r.position.x + (6.0 * hover_anim if is_sel else 0.0)
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	draw_colored_polygon(PackedVector2Array([
		Vector2(x, y + 3), Vector2(x + w, y),
		Vector2(x + w - 12, y + h - 2), Vector2(x - 6, y + h)
	]), POPPY if is_sel else NAVY_MID)
	draw_chevron(Vector2(x + 26, y + h * 0.5), 8.0, GOLD if is_sel else PAPER, -1.0)
	label_shadow(x + 48, y + 36, "BACK", 32, HEAD, Color("fffdf6") if is_sel else PAPER, INK, 2, 2)

func _draw_loading_overlay():
	draw_rect(Rect2(0, 0, 1152, 720), Color(0.03, 0.07, 0.13, 0.78))
	var cx := 576.0
	var cy := 360.0
	var cw := 520.0
	var ch := 196.0
	var x0 := cx - cw * 0.5
	var y0 := cy - ch * 0.5

	# Offset gold + poppy frame & navy loading card
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0 + 8, y0 + 10), Vector2(x0 + cw + 12, y0 + 4),
		Vector2(x0 + cw - 2, y0 + ch + 8), Vector2(x0 - 6, y0 + ch + 12)
	]), POPPY)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x0, y0 + 4), Vector2(x0 + cw, y0),
		Vector2(x0 + cw - 12, y0 + ch - 4), Vector2(x0 - 12, y0 + ch)
	]), NAVY)
	draw_rect(Rect2(x0 - 2, y0 + 4, 8, ch - 8), GOLD)

	# Spinning atomic starburst indicator
	draw_starburst(Vector2(x0 + 62, cy - 8), 32, 13, 8, loading_time * 4.2, GOLD)
	draw_circle(Vector2(x0 + 62, cy - 8), 8, NAVY)

	var dots := ".".repeat(1 + (int(loading_time * 4.0) % 3))
	var ch_name: String = LIST[clampi(loading_level, 0, LIST.size() - 1)]
	var line: String = LOAD_LINES[clampi(loading_level, 0, LOAD_LINES.size() - 1)]
	label(x0 + 112, y0 + 54, "LOADING CHAPTER 0%d" % (loading_level + 1), 20, TYPE, GOLD)
	label_shadow(x0 + 112, y0 + 100, ch_name.to_upper(), 40, HEAD, PAPER, INK, 2, 2)
	label(x0 + 112, y0 + 132, line + dots, 20, TYPE, PAPER_DIM)

	# Animated progress bar
	var bx := x0 + 112.0
	var by := y0 + 150.0
	var bw := cw - 150.0
	draw_rect(Rect2(bx, by, bw, 10), NAVY_MID)
	var prog := clampf(0.18 + loading_time * 0.85, 0.18, 0.92)
	var pulse := fmod(loading_time * 1.4, 1.0)
	draw_rect(Rect2(bx, by, bw * prog, 10), GOLD)
	var shimmer_x := bx + bw * pulse * 0.72
	draw_rect(Rect2(shimmer_x, by, minf(bw * 0.28, bx + bw - shimmer_x), 10), Color(1.0, 0.98, 0.88, 0.55))
