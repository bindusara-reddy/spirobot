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
var fill := 0.0
var holding := false
var grabbed_y := 0.0
var offset_y := 0.0
var warning := ""
var warning_time := 0.0
var watched := false
var started := false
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
var camera_ready=false
var sfx = preload("res://story/foley.gd").new()
var chores = preload("res://story/chores.gd").new()
var chapter = 0
var choosing = false
var choice = 0
var policy
var ticks = 0
var last_stage = 0
var saved = ConfigFile.new()
var finished = false
var acting = preload("res://kitchen/acting.gd").new()
var momentum := Vector3.ZERO
var previous_grip := false
var peak := 0.
var spills := 0
var stream
var curl = JSON.parse_string(FileAccess.get_file_as_string("res://kitchen/curl.json"))
var blend_frame := 0.0

func _ready():
	saved.load("user://household.cfg")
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
	if FileAccess.file_exists("res://ai/policy_a_weights.json"):
		policy = load("res://ai/policy_a.gd").new()
		add_child(policy)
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
	var reach = started and actor.active_arm==i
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
			var xx = sign_x*(.223*sin(f*PI)+.066*swing*f + magnitude*(1.-cos(theta)))
			var yy = -minf(.57,f*1.22)+sin(theta)*-.129+swing*.067*f
			p = origin + Vector3(xx,yy,.131*f+sin(f*PI)*.093) - actor.velocity*(f*.103)
		elif policy and policy.is_ready():
			var actual = actor.arms[i].links[j].global_position
			var influence = sin(PI*t)*(.46 if holding else .64)
			p += (actual-p).limit_length(.491)*influence
		spine.append(p)
	skins[i].override_points=spine

func change(i):
	get_tree().set_meta("chapter",i)
	get_tree().call_deferred("reload_current_scene")

func _input(e):
	if e.is_action_pressed("ui_cancel"):
		choosing=not choosing
		choice=chapter
		queue_redraw()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_T:
			ankle_mode=not ankle_mode
			step_side=-1
			foot_motion=Vector2.ZERO
			notice("Step mode: drag left or right foot" if ankle_mode else "Hands free")
		if e.keycode==KEY_M:
			sfx.muted = not sfx.muted
			get_tree().set_meta("quiet",sfx.muted)
		if choosing:
			if e.keycode in [KEY_UP,KEY_W]: choice=posmod(choice-1,5)
			if e.keycode in [KEY_DOWN,KEY_S]: choice=posmod(choice+1,5)
			if e.keycode==KEY_ENTER: change(choice)
			if e.keycode==KEY_X: get_tree().quit()
			if e.keycode>=KEY_1 and e.keycode<=KEY_5: change(e.keycode-KEY_1)
			queue_redraw()
			return
		if stage==5 and e.keycode==KEY_ENTER:
			change((chapter+1)%5)
			return
	if choosing: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_BACKSPACE,KEY_F5]:
			get_tree().reload_current_scene()
		if e.keycode == KEY_TAB:
			if not actor.worn.hat and actor.wardrobe.hat.global_position.distance_to(actor.global_position)>2:
				notice("Walk back to your hat, then press Tab")
			actor.equip("hat")
			actor.equip("coat")
		if e.keycode == KEY_Q:
			actor.active_arm = 1-actor.active_arm
	if ankle_mode and e is InputEventMouseButton and e.button_index in [1,2]:
		if e.pressed:
			step_side = e.button_index-1
			foot_start = e.position
		elif step_side==e.button_index-1:
			angular += foot_motion * .79
			step_side=-1
			foot_motion=Vector2.ZERO
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			actor.active_arm = 1-actor.active_arm
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			offset_y = clampf(offset_y+(.08 if e.button_index==4 else -.08),-.2,.55)

func item():
	return room.pot if stage==3 else (room.handle if stage==1 else room.mug)

func goal():
	if stage==0: return room.pad
	if stage==1: return Vector3(.555,1.27,.47)
	if stage==3: return room.mug.position+Vector3(.15,.43,0)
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
	offset_y = 0
	if stage==1:
		room.handle.position.y = 1.5
		return
	if stage==3:
		room.pot.position = Vector3(.23,1.023,.395)
		room.pot.rotation.z = 0
		stream.hide()
		return
	if stage in [0,4]:
		room.mug.rotation.z = 0
		if stage==4 and fill<.7:
			room.mug.position = room.pad+Vector3.UP*.03
			stage = 3
			room.coffee.show()
			notice("Too much spilled. Top it up.")
			return
		if abs(room.mug.position.x-goal().x)<.24:
			if stage==4 and not actor.worn.hat:
				room.mug.position = room.tray+Vector3.UP*.03
				notice("Tab to put your hat back on")
				return
			room.mug.position = goal()+Vector3.UP*.03
			stage = 1 if stage==0 else 5
			warning_time = 0
		else:
			room.mug.position.y = .99
			noise()

func play(dt,pressed,tuck):
	var origin = actor.arms[actor.active_arm].global_position
	var ray = cam.project_ray_origin(cursor)
	var dir = cam.project_ray_normal(cursor)
	var point = ray+dir*((.31-ray.z)/dir.z)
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
	if holding and not pressed:
		release()
	if stage==5:
		actor.grasp_intent = 0
		return
	var grab_edge = pressed and not previous_grip
	previous_grip = pressed
	if grab_edge and not holding and stage!=2 and not tuck:
		if cursor.distance_to(cam.unproject_position(item().position+Vector3.UP*(0 if stage==1 else .1)))<54:
			if origin.distance_to(item().position)<1.36:
				holding = true
				momentum = Vector3.ZERO
				grabbed_y = cursor.y
				offset_y = 0
			else:
				notice("Move closer with WASD or swap arms with Q")
	target = origin+Vector3(0,-.38,.28)
	if not tuck:
		target = origin+origin.direction_to(point)*minf(.98,origin.distance_to(point))
	if holding:
		if stage==1:
			room.handle.position.y = clampf(1.5-(cursor.y-grabbed_y)/200+offset_y,1.24,1.5)
			target = room.handle.position
			if target.y<1.3:
				stage = 2
				holding = false
				offset_y = 0
		else:
			var x = clampf(point.x,origin.x-.89,origin.x+.89)
			var y = clampf(point.y-.1,1.03,1.68)
			var destination = Vector3(clampf(x,-2.1,2.13),y,.31)
			# A spring carries momentum through the wrist. Rushing a full cup spills it.
			var steps = maxi(1,ceili(dt*120))
			var h = dt/steps
			for step in steps:
				momentum += ((destination-item().position)*92.0-momentum*13.0)*h
				item().position += momentum*h
			x = item().position.x
			y = item().position.y
			if stage!=3:
				room.mug.rotation.z = clampf(-momentum.x*.157,-.75,.75)
				if stage==4 and abs(momentum.x)>3.45:
					spills += 1
					suspicion += 9
					alarm = 3
					momentum *= .2
					fill = maxf(0,fill-.1)
					notice("Coffee on the carpet! Slow down with Shift.")
			target = item().position+Vector3(.12,.12,0)
			if y>1.62 and actor.worn.hat:
				actor.drop("hat")
				noise()
			if stage==3:
				var pouring = abs(x-goal().x)<.2 and y>=1.28
				room.pot.rotation.z = move_toward(room.pot.rotation.z,1.1 if pouring else 0,dt*4)
				stream.visible = pouring
				stream.position = room.mug.position+Vector3(0,.33,0)
				if pouring:
					fill += dt*.55
					room.drink.show()
					if fill>=.75:
						release()
						stage = 4
						room.coffee.hide()
	actor.reach_target = target
	actor.grasp_intent = float(holding)
	var risk = 0.0
	if not actor.worn.hat: risk += 8
	if holding: risk += 12
	if actor.velocity.length()>1: risk += 5
	if watched and risk>0:
		suspicion += risk*dt*(.25 if tuck else 1)
	elif alarm==0:
		suspicion -= 4*dt
	suspicion = clampf(suspicion,0,100)
	peak = maxf(peak,suspicion)
	lost = suspicion>=100

func balance(dt):
	trip_cd = maxf(0,trip_cd-dt)
	var velocity=actor.velocity
	var impulse=Vector2(velocity.x,velocity.z)
	var offset=actor.reach_target-actor.position
	var tilt=Vector2(offset.x,offset.z).limit_length()*(.23 if holding else (.097 if started else 0.))
	if step_side>=0:
		tilt+=foot_motion*.21
	var target_lean = impulse*.133 + tilt
	angular += ((target_lean-lean)*41.-angular*6.)*dt
	lean = (lean+angular*dt).limit_length(.61)
	wobble = lerpf(wobble,clampf(velocity.length()*.64,0,1),dt*8.)
	actor.rotation.z = -.037-lean.x + sin(acting.beat)*.123*wobble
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

func _physics_process(dt):
	if testing or choosing:
		actor.walking=Vector2.ZERO
		return
	frame_view(dt)
	if stage==5 and not finished:
		finished=true
		sfx.play_note(566,1170,.69)
		var stars = 1+int(peak<40)+int(peak<40 and spills==0)
		saved.set_value("stars",str(chapter),maxi(stars,saved.get_value("stars",str(chapter),0)))
		saved.save("user://household.cfg")
	if lost or stage==5:
		actor.walking = Vector2.ZERO
		queue_redraw()
		return
	cursor = get_global_mouse_position()
	var focus = chores.focus() if chapter else item().position
	var dropping = chores.drop_zone() if chapter else goal()
	acting.update(dt,cam,cursor,focus if not holding else dropping,watched)
	var walk = Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	var pressed = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_E)
	var tuck = Input.is_key_pressed(KEY_SPACE)
	if ankle_mode:
		pressed=false
		if step_side>=0:
			foot_motion=((cursor-foot_start)/136.).limit_length()
			walk=foot_motion
	if walk or pressed: started = true
	actor.walking = walk*(.34 if Input.is_key_pressed(KEY_SHIFT) or tuck else 1.)
	if chapter==2:
		actor.position.x=clampf(actor.position.x,-3.81,3.81)
		actor.position.z=clampf(actor.position.z,-1.64,4.88)
		room.shop.update(self,dt)
	else:
		actor.position.x = clampf(actor.position.x,-2.13,2.18)
		actor.position.z = clampf(actor.position.z,.98,2.66)
	offset_y = clampf(offset_y+dt*(int(Input.is_key_pressed(KEY_R))-int(Input.is_key_pressed(KEY_F))),-.3,.55)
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
		if grip!=holding: sfx.play_note(180,350 if holding else 99,.12)
		if watched and not before: sfx.play_note(1237,1110,.4)
	ticks+=1
	balance(dt)
	blend_frame = move_toward(blend_frame,105.0 if holding else 0.0,dt*180)
	for i in 2:
		var arm = actor.arms[i]
		var active = started and i==actor.active_arm
		var tip = target if active else arm.global_position+Vector3(.14 if i else -.14,-.58,.28)
		if active and policy and policy.is_ready():
			if ticks%4==0:
				policy_calls+=1
				policy.step_arm(arm,actor.reach_target,actor.grasp_intent,momentum,i==0)
			var inferred = arm.get_state().tip
			if inferred.is_finite():
				tip += (inferred-tip).limit_length(.51)*(.21 if holding else .54)
		else:
			arm.set_shoulder_target(0,0)
			arm.set_tension(.6 if active and holding else .12,.08)
		hand_speed[i]+=((tip-arms_target[i])*(150. if holding else 75.)-hand_speed[i]*14.)*dt
		arms_target[i]+=hand_speed[i]*dt
		sleeve(i,arms_target[i])
	queue_redraw()

func frame_view(dt):
	var p=actor.position
	var angle=[-.14,.33,.15,-.32,.23][chapter]
	var distance=[4.34,4.68,4.09,4.34,4.52][chapter]
	var center=Vector3(p.x*.38,1.014,.63+(p.z-1.)*.45)
	var high=1.65
	if chapter==2:
		high=2.19
		center=Vector3(p.x*.7,.946,p.z-.39)
		angle=-.19+p.x*.041
		if started:
			var mark=chores.drop_zone() if holding else chores.focus()
			center+=(mark-center).limit_length(1.42)*.36
	var from=center+Vector3(sin(angle)*distance,high,cos(angle)*distance)
	var blend=1.-exp(-dt*3.6) if camera_ready else 1.
	cam.position=cam.position.lerp(from,blend)
	cam.rotation=cam.rotation.lerp(Transform3D(Basis.IDENTITY,from).looking_at(center,Vector3.UP).basis.get_euler(),blend)
	camera_ready=true

func text_at(x,y,s,size,c=PAPER):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func panel(rect,color):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(14)
	draw_style_box(style,rect)

func ink(x,y,s,size,col=PAPER):
	draw_string_outline(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,7,Color("312033"))
	text_at(x,y,s,size,col)

func _draw():
	if choosing:
		draw_rect(Rect2(0,0,1152,720),Color(.12,.075,.19,.83))
		ink(302,120,"COIL & COLLAR",57,GOLD)
		for i in 5:
			ink(316,208+i*69,("%d   "%(i+1))+chores.CHAPTERS[i],30,GOLD if choice==i else PAPER)
			ink(742,208+i*69,"★".repeat(saved.get_value("stars",str(i),0)),24,GOLD)
		ink(175,602,"↑ ↓   Select      Enter   Play      Esc   Resume      X   Quit      M   Sound "+("off" if sfx.muted else "on"),20)
		ink(174,654,"WASD   Walk        Hold click   Reach        Q   Swap        Shift   Slow        Tab   Disguise",18)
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
	ink(32,49,"Morning Coffee",30,GOLD)
	ink(32,83,TASKS[stage],21)
	var look = "Watching!" if watched else ("Heads up!" if fmod(clock,9.5)>5 else "Distracted")
	ink(953,48,look,22,Color("ff9567") if watched else PAPER)
	panel(Rect2(950,60,159,14),INK)
	panel(Rect2(954,64,maxf(6,151*suspicion/100),6),Color("ff7741") if suspicion>45 else GOLD)
	var help = ["Grab the orange mug. Set it on the green coaster.","Pull down on the gold lever.","Brewing…","Hold the pot over the cup   %d%%"%int(fill*100),"Walk right with the cup and serve it on the tray."][stage]
	if not started:
		help = "WASD   Walk       Hold click   Grab       T   Footwork       Esc   Chapters"
	ink(32,686,warning if warning_time>0 else help,19,GOLD if warning_time>0 else PAPER)
	if stage!=2:
		var point = goal() if holding else item().position+Vector3.UP*.17
		var p = cam.unproject_position(point)
		if not started or cursor.distance_to(p)<85 or holding:
			p.y -= 32+5*sin(clock*4)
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
	click_at(room.pad,false)
	assert(stage==1)
	actor.active_arm = 1
	actor.position.x = 0
	click_at(room.handle.position)
	cursor.y += 55
	play(.05,true,false)
	assert(stage==2)
	play(3.1,false,false)
	assert(stage==3)
	click_at(room.pot.position)
	for i in 16:
		click_at(goal()+Vector3.UP*.1,true,.1)
	assert(stage==4)
	click_at(room.mug.position,false)
	actor.active_arm = 0
	click_at(room.mug.position)
	assert(holding)
	blend_frame = 105
	sleeve(actor.active_arm,target)
	assert(skins[actor.active_arm].override_points[-1].is_finite())
	for i in 20:
		actor.position.x += .095
		click_at(Vector3(actor.position.x-.36,1.2,.31),true,.1)
	click_at(room.tray+Vector3.UP*.1,true,.5)
	click_at(room.tray,false)
	assert(stage==5 and not lost)
	stage = 0
	suspicion = 99
	alarm = 3
	actor.drop("hat")
	play(.2,false,false)
	assert(lost)
	print("PASS: clatter, coaster, lever, brew, pour, delivery, suspicion loss")
	get_tree().quit()
