extends Node2D

const LEVELS = [[39,55,75], [86,64,78,57], [30,83,41,70,20]]
const NAMES = ["First Curl", "Coil Garden", "Unfurl"]
const MINT = Color("51f5ce")
const DIM = Color("92aec9")
const GOLD = Color("ffba61")
var data = JSON.parse_string(FileAccess.get_file_as_string("res://motion.json"))
var parts = {}
var path: Array[Vector2] = []
var pos := 0.0
var speed := 0.0
var stage := 0
var index := 0
var left := 30.0
var running := false
var result := ""
var flash := 0.0
var hit := false

func _ready():
	var cam = Camera3D.new()
	add_child(cam)
	cam.set_orthogonal(320, 1, 1000)
	cam.position = Vector3(20,-400,88)
	cam.rotation.x = PI/2
	var light = DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(56,-25,0)
	light.light_energy = 0.88
	var world = Environment.new()
	world.background_mode = Environment.BG_COLOR
	world.background_color = Color("071122")
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.ambient_light_color = Color("adbfdc")
	world.ambient_light_energy = 0.4
	cam.environment = world
	for id in data.pivots.keys() + ["Base"]:
		var piece = MeshInstance3D.new()
		piece.mesh = load("res://parts/"+id+".obj")
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color("516487") if id=="Base" else Color("daeaff")
		if id.begins_with("Link"):
			mat.albedo_color = GOLD.lerp(Color("ff5078"),float(id.right(2))/21)
		piece.material_override = mat
		add_child(piece)
		parts[id] = piece
	for f in data.frames:
		var p = f.Link21
		var tip = Vector2(p[0],p[1]) + Vector2(sin(p[2]),cos(p[2]))*(data.length-data.pivots.Link21[2])
		path.append(Vector2(531,558)+tip*Vector2(2.25,-2.25))
	pose()
	if "--test" in OS.get_cmdline_user_args():
		test()
	if "--preview" in OS.get_cmdline_user_args():
		pos = 48
		running = true
		pose()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://../reach.png")
		get_tree().quit()

func pose():
	var i := int(pos)
	var j := mini(i+1,path.size()-1)
	for id in data.pivots:
		var a = data.frames[i][id]
		var b = data.frames[j][id]
		var pivot = data.pivots[id]
		var part = parts[id]
		part.rotation.y = lerp_angle(a[2],b[2],pos-i)
		part.position = Vector3(lerp(a[0],b[0],pos-i),0,lerp(a[1],b[1],pos-i))-part.basis*Vector3(pivot[0],0,pivot[2])
	queue_redraw()

func tip_at(x: float):
	return path[int(x)].lerp(path[mini(int(x)+1,path.size()-1)],x-int(x))

func target():
	return path[LEVELS[stage][index]]

func radius():
	return 24-stage*4

func reset():
	stage = 0
	index = 0
	left = 30
	result = ""
	running = false
	pos = 0
	speed = 0
	flash = 0
	pose()

func _unhandled_key_input(e):
	if e.pressed and not e.echo:
		if e.keycode == KEY_R:
			reset()
		elif e.keycode == KEY_SPACE and result == "":
			grab()

func grab():
	running = true
	hit = tip_at(pos).distance_to(target()) <= radius()
	flash = 0.32
	if not hit:
		left = maxf(0,left-2)
		if left <= 0:
			result = "Time up"
		return
	index += 1
	if index == LEVELS[stage].size():
		index = 0
		if stage == 2:
			result = "All 12 caught!"
		else:
			stage += 1
			left += 10

func _process(dt):
	flash = maxf(0,flash-dt)
	if result == "":
		var direction = Input.get_axis("ui_left","ui_right")
		if direction != 0:
			running = true
		if running:
			left = maxf(0,left-dt)
			if left <= 0:
				result = "Time up"
		speed = move_toward(speed,direction*(10 if Input.is_key_pressed(KEY_SHIFT) else 42),dt*340)
		pos = clampf(pos+speed*minf(dt,0.05),0,path.size()-1)
		pose()
	queue_redraw()

func label(x,y,s,size,c=Color.WHITE):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func _draw():
	for x in range(350,820,24):
		for y in range(40,670,24):
			draw_circle(Vector2(x,y),1,Color("739bce",0.23))
	label(52,78,"SPIRO",48)
	label(52,128,"REACH",48,MINT)
	label(55,238,"STAGE   0%d   /   03"%(stage+1),16,DIM)
	label(54,282,NAMES[stage],32)
	for i in LEVELS[stage].size():
		draw_circle(Vector2(64+i*33,322),8,MINT if i<index or result=="All 12 caught!" else Color("324967"))
	label(55,435,"TIME LEFT",16,DIM)
	label(52,493,"%.1f s"%left,46,GOLD if left<6 else Color.WHITE)
	label(864,211,"CONTROLS",16,MINT)
	for i in 5:
		label(864,253+i*36,["←   →     Move arm","Shift     Fine control","Space   Catch","R           Restart","Miss      −2 seconds"][i],18,DIM)
	label(864,497,"Line up the tip",20)
	label(864,525,"with the ring.",20)
	label(53,659,result+"   /   R to replay" if result else ("Move to start" if not running else "Clear a stage for +10 s"),21,MINT)
	if result != "":
		return
	for i in range(24,94,2):
		draw_circle(path[i],2,DIM)
	var aligned = tip_at(pos).distance_to(target()) <= radius()
	draw_circle(target(),radius()+5,Color(MINT,0.14))
	draw_circle(target(),radius(),MINT if aligned else GOLD,false,3,true)
	draw_circle(tip_at(pos),6,Color.WHITE)
	if aligned:
		label(858,607,"SPACE   /   Catch",20,MINT)
	if flash>0:
		label(54,552,"Caught!" if hit else "Miss   −2 s",19,MINT if hit else GOLD)

func test():
	assert(parts.size()==25)
	for part in parts.values():
		assert(part.mesh != null)
	grab()
	assert(left==28 and index==0)
	for level in LEVELS:
		for goal in level:
			var action = "ui_right" if goal > pos else "ui_left"
			Input.action_press(action)
			for tick in 300:
				_process(1.0/60)
				if target().distance_to(tip_at(pos)) < radius():
					break
			Input.action_release(action)
			assert(target().distance_to(tip_at(pos)) < radius())
			assert(result == "")
			grab()
	assert(result=="All 12 caught!")
	reset()
	assert(stage==0 and index==0 and left==30 and not running)
	_process(31)
	assert(result=="")
	running = true
	_process(31)
	assert(result=="Time up")
	reset()
	print("PASS: 25 meshes, 12 catches, miss and restart")
	get_tree().quit()
