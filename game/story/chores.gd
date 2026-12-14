extends RefCounted
const CHAPTERS = ["Morning Coffee","Special Delivery","Express Lane","Employee of the Month","Routine Inspection"]
const LINES = ["","“Sign anywhere. Preferably on the paper.”","“You brought your own arms. Good.”","“You seem very attached to your work.”","“A perfectly ordinary number of elbows.”"]
const IDS = [[],["lock","parcel","slip","slip"],["orange","milk","eggs"],["stapler","cup","cup","wave"],["spool0","spool1","tea","hand"]]
const GOALS = [[],
	["Turn the deadbolt","Bring the parcel inside","Sign for it","Return the clipboard"],
	["Scan the orange","Scan the milk","Careful with the eggs"],
	["Staple the report","Fill the paper cup","Serve the boss","Wave like a person"],
	["Hide the spare spool","Get the other one","Tea for the inspector","A normal, firm handshake"]]
const HINTS = [[],
	["Grab the knob and twist clockwise.","Carry the box to the gold mat on the far left.","Hold and scribble across the dotted line.","Hand it back to the courier on the right."],
	["Pass the fruit over the scanner. Drop it in the red basket.","Slide the milk across the scanner, then into the basket.","Hold Shift and move slowly. Eggs crack if you rush."],
	["Pump the stapler down three times.","Keep the cup under the blue tap.","Leave the water on the navy tray.","Hold click and sweep the arm side to side."],
	["Put the spool into the black compartment.","Hide it beside the first one.","Hold the teapot above the small cup.","Hold the hand and follow the gentle up-and-down rhythm."]]
var g
var place
var chapter
var index = 0
var progress = 0.
var start = Vector2.ZERO
var previous = Vector2.ZERO
var scanned = false
var rest = {}
var direction = 1
var cooldown = 0.
var last_cat = -5.
var cat_phase = 0.
var sign_points = PackedVector2Array()
var wave_pos = Vector3(1.14,1.53,.29)
var signature
var shake_time = 0.
var prompt = ""
var notified = false
var was_held = false

func init(game,environment,level):
	g=game
	place=environment
	chapter=level
	for id in place.pieces:
		rest[id]=place.pieces[id].position
	if chapter==1:
		signature=Node3D.new()
		place.clipboard.add_child(signature)
func key():
	return IDS[chapter][index]
func focus():
	return wave_pos if key()=="wave" else place.pieces[key()].position
func drop_zone():
	match key():
		"parcel": return Vector3(-1.896,1.141,.3)
		"slip": return Vector3(1.61,1.24,.3)
		"orange","milk","eggs": return Vector3(2.458+index*.349,1.112,-.44) if scanned else Vector3(1.369,1.163,-.514)
		"cup": return Vector3(.21,1.107,.3) if index==1 else Vector3(1.56,1.125,.3)
		"spool0","spool1": return Vector3(-1.609,1.16,.28)
		"tea": return Vector3(.92,1.43,.3)
	return focus()
func advance():
	g.holding=false
	progress=0
	scanned=false
	direction=1
	g.momentum=Vector3.ZERO
	g.warning_time=0
	g.sfx.play_note(655,925,.19)
	if index+1==IDS[chapter].size():
		g.stage=5
		g.actor.grasp_intent=0.
		return
	index+=1

func mistake(line):
	g.holding=false
	if key()!="wave":
		place.pieces[key()].position=rest[key()]
		place.pieces[key()].rotation=Vector3.ZERO
	scanned=false
	if chapter==2:
		place.lamp.material_override.set_shader_parameter("dye",Color(place.RED))
	g.noise()
	g.notice(line)

func play(dt,down,tuck):
	g.clock+=dt
	g.alarm=maxf(0,g.alarm-dt)
	g.warning_time-=dt
	cooldown=maxf(0,cooldown-dt)
	var time=g.clock
	g.watched=chapter==1 or fmod(time,7)<2.8 or g.alarm>0
	place.visitor.rotation.y=lerp_angle(place.visitor.rotation.y,clampf((g.actor.position.x-1.5)*.43,-.85,.38) if g.watched else .98,dt*6)
	if chapter==4:
		place.customer.position.x=1.52+.209*sin(time*1.9)
		var a=place.customer.position+Vector3(.31,1.25,.11)
		var b=place.pieces.hand.position
		place.elbow.position=(a+b)/2
		place.elbow.look_at(b,Vector3.UP)
		place.elbow.scale.z=a.distance_to(b)
	place.cat.position.x=2.64*cos(time*.81)
	place.cat.position.y=.112+.039*abs(sin(time*8))
	place.cat.rotation.y=0 if sin(time*.81)>0 else PI
	if place.cat.visible and abs(place.cat.position.x-g.actor.position.x)<.34 and absf(place.cat.position.z-g.actor.position.z)<.44 and time-last_cat>4:
		last_cat=time
		g.actor.drop("hat")
		g.noise()
		g.notice("Biscuit!  Press Tab to retrieve your hat.")
	var g_info: Dictionary = g.gaze_risk(g.target if g.pickups.held else focus(), g.holding or (down and not tuck), tuck)
	var danger = (8. if not g.actor.worn.hat else 0.)+(6. if g.holding else 0.)+(9. if not g.actor.worn.coat else 0.)+float(g_info["watched_risk"])
	var delta_s := -4.0
	if g.watched and danger > 0.0:
		delta_s = danger * (.21 if tuck else 1.)
	elif float(g_info["blind_tell"]) > 0.0:
		delta_s = float(g_info["blind_tell"])
	g.suspicion = clampf(g.suspicion + delta_s * dt, 0, 100)
	g.peak=maxf(g.peak,g.suspicion)
	if g.suspicion>=100:
		g.lost=true
		return
	var grab_edge = down and not was_held and not tuck
	was_held = down
	if g.pickups.handle(g, dt, down, grab_edge):
		return
	var origin=g.actor.arms[g.actor.active_arm].global_position
	var cursor=g.cursor
	var ray=g.cam.project_ray_origin(cursor)
	var aim=g.cam.project_ray_normal(cursor)
	var world=ray+aim*((.28-ray.z)/minf(-.01, aim.z))
	world.y+=g.offset_y
	var obj=key()
	var node=place.pieces.get(obj)
	var aim_point = g.pickups.center(g, g.pickups.hovered) if g.pickups.hovered else focus()
	g.target = g.pointer_target(origin, aim_point, 1.02) if not tuck else origin + Vector3(0,-.31,.26)
	if grab_edge:
		var grip: int = 2 if obj == "wave" else g.grip_state(focus(), 63.0, focus(), 1.42)
		if grip == 2:
			if obj != "wave":
				g.actor.active_arm = g.hand_in_reach(focus(), 1.42)
				origin = g.actor.arms[g.actor.active_arm].global_position
			g.holding=true
			start=cursor
			previous=cursor
			g.momentum=Vector3.ZERO
			g.offset_y=0
			if obj=="hand":
				shake_time=0
				progress=0
		elif grip == 1:
			g.notice("Step closer or swap hands with Q.")
	g.actor.grasp_intent=float(g.holding)
	if not g.holding:
		g.actor.reach_target=g.target
		return
	var delta=cursor-start
	var motion=cursor-previous
	previous=cursor
	if not down:
		g.holding=false
		g.offset_y=0
		match obj:
			"lock","stapler","wave","hand":
				if node!=null:
					node.position=rest[obj]
				return
			"slip":
				if index==2: return
			"tea":
				node.position=rest[obj]
				node.rotation.z=0
				return
			"cup":
				if index==1:
					node.position=rest[obj]
					place.lamp.hide()
					return
		if chapter==2 and not scanned:
			mistake("Listen for the scanner beep first.")
		elif abs(node.position.x-drop_zone().x)<.34 and abs(node.position.z-drop_zone().z)<.46:
			node.position=drop_zone()
			node.rotation.z=0
			if chapter==4: node.hide()
			if obj=="parcel": node.position.x=-1.957
			if obj=="slip": node.position.x=1.41
			if chapter==2:
				node.position.y=rest[obj].y+.04
				place.lamp.material_override.set_shader_parameter("dye",Color(place.RED))
			advance()
		else:
			mistake("Butterfingers! Try again.")
		return
	match obj:
		"lock":
			var center=g.cam.unproject_position(focus())
			var current=cursor-center
			if current.length()>9:
				progress=clampf(progress+clampf((current-motion).angle_to(current),-.4,.4),0,2.5)
			node.rotation.z=-progress
			if progress>=2.2:
				advance()
				return
		"stapler":
			var depth=clampf(delta.y/47.,0.,1.)
			node.position.y=1.273-.171*depth
			if depth>.88 and direction==1:
				progress+=1
				direction=-1
				g.sfx.play_note(145,41,.09)
				place.o(-1.59+.098*progress,1.034,.436,.065,.018,.026,place.NAVY)
			if depth<.27: direction=1
			if progress>=3:
				node.position=rest[obj]
				advance()
				return
		"wave":
			wave_pos=g.target
			if delta.x*direction>89:
				direction*=-1
				start=cursor
				progress+=1
				g.sfx.play_note(420+progress*62,612,.1)
			if progress>=4:
				advance()
				return
		"hand":
			shake_time+=dt
			var displacement=clampf(-delta.y/180.,-.28,.28)
			node.position.y=rest.hand.y+displacement
			var desired=sin(shake_time*4.8)*.137
			progress=clampf(progress+dt*(1 if abs(displacement-desired)<.082 else -.72),0,2.6)
			if abs(displacement)>.23 and cooldown<=0:
				cooldown=1
				g.actor.drop("coat")
				g.noise()
				g.notice("Too eager! Tab to fix your coat.")
			if progress>=2.3 and g.actor.worn.hat and g.actor.worn.coat:
				advance()
				return
		_:
			if obj=="slip" and index==2:
				var p=place.clipboard.to_local(world)
				if abs(p.x)<.277 and abs(p.y)<.195 and motion.length()>1:
					if signature.get_child_count()<165:
						place.F.oval(signature,Vector3(p.x,p.y,.06),Vector3(.021,.02,.012),place.NAVY)
					progress+=minf(9,motion.length())
					g.target=world
				if progress>169:
					advance()
				return
			g.turn_held_prop(node)
			var lateral_reach := .93 * SpiRobBody.GRAB_ARM_REACH_SCALE
			var desired=Vector3(clampf(world.x,origin.x-lateral_reach,origin.x+lateral_reach),clampf(world.y,1.064,1.67),.28)
			if chapter==2:
				var height=clampf(1.199+g.offset_y,1.08,1.65)
				var projected=ray+aim*((height-ray.y)/minf(-.005,aim.y))
				var relative=Vector2(projected.x-origin.x,projected.z-origin.z).limit_length(1.19 * SpiRobBody.GRAB_ARM_REACH_SCALE)
				desired=Vector3(origin.x+relative.x,height,origin.z+relative.y)
			else:
				desired.x=clampf(desired.x,-2.17,2.09)
			if (g.orienting_prop or g.camera_button != 0 or g.changing_view) and g.actor.walking.is_zero_approx():
				desired = node.position
				g.momentum = Vector3.ZERO
			var n=maxi(1,ceili(dt*120))
			for step in n:
				g.momentum+=((desired-node.position)*88.-g.momentum*14.)*dt/n
				node.position+=g.momentum*dt/n
			node.rotation.z=clampf(-g.momentum.x*.123,-.59,.59)
			if chapter==2:
				if obj=="eggs" and g.momentum.length()>2.25:
					g.spills+=1
					mistake("Cracked! Carry the next carton slowly.")
					return
				if not scanned and abs(node.position.x-1.369)<.32 and abs(node.position.z+.514)<.41 and node.position.y<1.43:
					scanned=true
					place.lamp.material_override.set_shader_parameter("dye",Color("68ff85"))
					g.sfx.play_note(1280,1280,.113)
					g.notice("Scanned! Place it in the red basket.")
			elif obj=="cup" and index==1 or obj=="tea":
				var in_zone=abs(node.position.x-drop_zone().x)<.19 and abs(node.position.y-drop_zone().y)<.18
				if obj=="tea":
					node.rotation.z=-1.08 if in_zone else 0.
				else: place.lamp.visible=in_zone
				if in_zone: progress+=dt
				if progress>1.55:
					if obj=="tea":
						node.position=rest[obj]
						node.rotation.z=0
					else:
						place.lamp.hide()
						place.F.make(node,Vector3.UP*.15,Vector3(.177,.015,.177),"49b4ff","tube")
					advance()
					return
	g.target=focus()
	g.actor.reach_target=g.target

func can_turn_held_prop() -> bool:
	return key() not in ["lock", "stapler", "wave", "hand"] and not (key() == "slip" and index == 2)

func draw():
	g.mission(CHAPTERS[chapter],GOALS[chapter][index],"Watching!" if g.watched else "Distracted")
	if g.pickups.draw(g):
		return
	var p=g.cam.unproject_position(focus())
	var dest=g.cam.unproject_position(drop_zone())
	if key()=="hand" and g.holding:
		g.draw_circle(g.cam.unproject_position(rest.hand+Vector3.UP*sin(shake_time*4.8)*.137),14,g.GOLD,false,4,true)
	elif key()=="wave":
		g.ink(467,148,"←" if direction<0 else "→",50)
	elif not g.holding or dest.distance_to(p)>22:
		if g.holding: p=dest
		p=p.clamp(Vector2(44,163),Vector2(1108,642))
		p.y-=47+6*sin(g.clock*4)
		g.draw_colored_polygon(PackedVector2Array([p+Vector2(-11,-13),p+Vector2(11,-13),p]),g.GOLD)
	if key() != "wave":
		g.draw_grip(g.grip_state(focus(), 63.0, focus(), 1.42), focus())
	var hint=HINTS[chapter][index]
	if chapter==2:
		var d = g.actor.global_position.distance_to(drop_zone() if g.holding else focus())
		if d>1.75: hint="WASD to approach  •  "+hint
		if scanned: hint="Place it in the red basket."

	if progress>0:
		var max_value=2.2 if key()=="lock" else (3. if key()=="stapler" else (170. if key()=="slip" else (4. if key()=="wave" else (2.3 if key()=="hand" else 1.55))))
		g.panel(Rect2(35,632,255,13),g.INK)
		g.panel(Rect2(38,635,clampf(249*progress/max_value,4,249),7),g.GOLD)
	if g.holding and can_turn_held_prop():
		hint += "    Right-drag   Turn"
	g.hint_line(g.warning if g.warning_time>0 else hint)
