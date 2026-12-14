extends "res://kitchen/set.gd"

const FINE="293954"
const IVORY="ffedcd"
const SAGE="5b9a8a"
const POPPY="c94738"
var walls
var spills=[]
var physics=[]
var head
var arm
var pupil=[]
var window_panels=[]
var teacup
var t=0.
var kettle
var beans=[]
var seat
var flash
var steam=[]
var coaster
const POT_REST := Vector3(.23, 1.033, .395)
const SPOUT := Vector3(-.225, .213, 0)

func oval(x,y,z,w,h,d,c):
	return F.oval(self,Vector3(x,y,z),Vector3(w,h,d),c)
func fixed(p,size,c):
	var n=F.make(self,p,size,c)
	F.collider(walls,p,size)
	return n
func lettering(p,s,size,c):
	var n=Label3D.new()
	add_child(n)
	n.position=p
	n.font=load("res://art/BarlowCondensed-SemiBold.ttf")
	n.text=s
	n.font_size=70
	n.pixel_size=size/70.
	n.modulate=Color(c)
	n.outline_size=0
	return n
func chrome(x,y,z,s):
	return oval(x,y,z,s,s,s,"cfb98a")

func _ready():
	walls=StaticBody3D.new()
	add_child(walls)
	walls.collision_layer=1
	walls.collision_mask=16
	details()
	tray=Vector3(2.213,.932,1.731)
	pad=Vector3(-.469,.976,.314)
	box(0,-.088,2.2,10,.14,11,"624b44")
	# The tiles sit on top of the subfloor.
	F.collider(walls, Vector3(0,-.07,2.2), Vector3(10,.14,11))
	for i in 16:
		for j in 17:
			var x=(i-7.5)*.574
			var z=(j-4.5)*.574
			box(x,-.021,z,.572,.039,.572,"c68c62" if (i+j)%2 else "efc591")
			if i%2==j%2:
				box(x+.287,.002,z+.287,.117,.005,.117,"784336").rotation.y=.785
	# Mint and cream wallpaper, dado and picture rails.
	box(0,1.814,-2.287,9.61,4.32,.178,"f8d687")
	for side in [-1,1]:
		box(side*4.33,1.628,1.98,.139,4.58,8.55,"f7d491")
		box(side*4.201,.564,1.98,.101,1.129,8.55,SAGE)
		box(side*4.189,1.168,1.98,.201,.09,8.55,IVORY)
		for j in 35:
			box(side*4.25,2.225,-2.09+j*.241,.026,2.092,.051,"eab97c")
	for j in 28:
		var x=-4.31+.317*j
		box(x,1.979,-2.187,.067,3.331,.025,"facd83")
		for k in 3:
			box(x,1.17+k*.357,-2.147,.31,.35,.056,"87b8a3" if (j+k)%3 else "9bc8b6")
	box(0,.451,-2.126,8.77,.994,.17,SAGE)
	box(0,2.115,-2.109,8.62,.044,.118,IVORY)
	# Window with painted mid-century morning neighborhood vista and gathered gingham drapes.
	box(-.665,1.898,-1.948,2.436,1.792,.118,WOOD)
	var vista:=MeshInstance3D.new()
	var qm:=QuadMesh.new()
	qm.size=Vector2(2.32,1.69)
	vista.mesh=qm
	vista.position=Vector3(-.665,1.915,-1.72)
	var vm:=StandardMaterial3D.new()
	vm.albedo_texture=preload("res://art/window_vista.png")
	vm.albedo_color=Color(0.95,0.95,0.95)
	vm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	vm.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	vista.material_override=vm
	add_child(vista)
	for j in 3:
		box(-1.795+j*1.132,1.926,-1.494,.076,1.736,.142,IVORY)
	for y in [1.092,1.923,2.756]:
		box(-.665,y,-1.48,2.418,.067,.149,IVORY)
	box(-.665,1.138,-1.313,2.646,.102,.433,WOOD)
	for i in 12:
		var x=-1.91+i*.228
		box(x,2.687,-1.369,.229,.213,.083,POPPY if i%2 else IVORY)
		oval(x,2.611,-1.36,.224,.221,.096,POPPY if i%2 else IVORY)
	for side in [-1,1]:
		for j in 4:
			var x=-.665+side*(1.041+j*.101)
			var fold=oval(x,1.99,-1.338,.193,1.644,.148,["df5d47","c54238"][j%2])
			fold.rotation.z=side*(.071+j*.017)
			box(x,1.863,-1.243,.126,.119,.044,"e99850")
	# Back cabinets, china, radio and tall icebox.
	for j in 8:
		var x=-3.82+j*.697
		box(x,.474,-1.617,.681,.929,.777,"347975")
		box(x,.492,-1.197,.606,.782,.06,SAGE)
		box(x,.78,-1.148,.153,.038,.046,WOOD)
		if j in [0,1,2,7]:
			box(x,2.253,-1.819,.672,1.352,.496,"39726d")
			box(x,2.25,-1.54,.605,1.241,.064,SAGE)
			box(x,2.25,-1.496,.489,1.122,.028,"74ad92")
			chrome(x+.164,1.814,-1.462,.062)
	box(-1.39,.964,-1.664,5.61,.095,.942,IVORY)
	for j in 3:
		var x=-2.96+j*.34
		var h=.22+.074*j
		F.turned(self,Vector3(x,1.021,-1.466),[[0,0],[.128,0],[.141,.034],[.141,h],[.105,h+.043],[0,h+.043]],["d9764b","ffc158","1e6863"][j])
		oval(x,1.084+h,-1.466,.249,.061,.249,WOOD)
		chrome(x,1.13+h,-1.466,.069)
	box(1.965,1.222,-1.532,1.117,2.497,1.033,"336d76")
	for y in [.861,2.114]:
		box(1.968,y,-.96,1.112,1.658 if y<1 else .789,.224,"90cfc3")
		box(1.556,1.514 if y<1 else 1.93,-.801,.289,.055,.087,"ebd6ad")
	lettering(Vector3(2.109,2.262,-.821),"Frosty",.124,FINE)
	for i in 3:
		box(1.945+.189*i,1.186+.195*sin(i),-.828,.236,.297,.014,["ffe09a","efb29d","fff7dd"][i]).rotation.z=sin(i)*.241
		oval(1.959+.189*i,1.295+.195*sin(i),-.81,.047,.047,.024,RED)
	# Freestanding island with a narrow pass on the right.
	fixed(Vector3(-.874,.46,.139),Vector3(3.644,.897,.827),"205655")
	for j in 4:
		var x=-2.202+j*.882
		box(x,.488,.578,.845,.752,.087,TEAL)
		box(x,.487,.636,.728,.63,.041,"458b7c")
		box(x,.716,.682,.269,.032,.054,"fac75d")
		box(x,.589,.663,.81,.022,.035,"245e5c")
	fixed(Vector3(-.871,.916,.172),Vector3(3.838,.086,1.036),"ffdfab")
	box(-.874,.884,.691,3.816,.035,.035,WOOD)
	box(-1.713,.965,.249,1.049,.02,.674,"ce6148")
	for j in 11:
		box(-2.181+j*.091,.98,.25,.034,.008,.661,"ea966d")
	mug=Node3D.new()
	add_child(mug)
	mug.position=Vector3(-1.477,.96,.34)
	var ceramic = F.turned(mug, Vector3.ZERO, [
		[0.0, .012], [.088, .012], [.105, .028], [.121, .166], [.123, .198],
		[.109, .204], [.102, .189], [.089, .044], [0.0, .044]
	], "e74a1f", .93)
	ceramic.material_override.roughness = .29
	var lip = F.make(mug, Vector3.UP * .197, Vector3(.124, .111, 0), IVORY, "ring")
	lip.rotation.x = 0
	lip.scale.z = .93
	var handle_mesh = F.make(mug, Vector3(.135, .113, 0), Vector3(.076, .051, 0), "e74a1f", "ring")
	handle_mesh.scale.y = 1.19
	for i in 5:
		F.oval(mug,Vector3(.109*cos(.25+i*.511),.1,.109*sin(.25+i*.511)),Vector3(.04,.04,.04),IVORY)
	drink=F.make(mug,Vector3(0,.207,0),Vector3(.201,.014,.184),"4e2c1f","tube")
	drink.hide()
	coaster=F.make(self,pad,Vector3(.481,.028,.481),"2b8878","tube")
	F.make(self,pad+Vector3.UP*.018,Vector3(.201,.191,0),"ffdb71","ring").rotation.x=0
	box(.23,1.267,.018,.567,.648,.164,POPPY)
	box(.23,1.572,.261,.604,.211,.636,POPPY)
	box(.23,1.564,.591,.491,.125,.036,FINE)
	for i in 3:
		oval(.12+i*.104,1.559,.624,.053,.053,.027,["fb7437","a2dc62","ffe099"][i])
	box(.23,.994,.306,.598,.069,.608,FINE)
	box(.23,1.425,.372,.169,.091,.166,FINE)
	handle=box(.619,1.5,.472,.253,.086,.116,GOLD_K)
	pot=cup(.23,.395,.297,FINE)
	pot.position = POT_REST
	# The tapered lip and the stream share the same local outlet.
	var neck := Vector3(-.125, .158, 0)
	var spout = F.make(pot, (neck + SPOUT) * .5, Vector3(.054, neck.distance_to(SPOUT), .095), FINE, "tube")
	spout.rotation.z = Vector3.UP.signed_angle_to(SPOUT - neck, Vector3.BACK)
	F.oval(pot, SPOUT, Vector3(.043, .037, .057), "cfb98a")
	F.oval(pot,Vector3.UP*.109,Vector3(.338,.228,.334),"758997")
	F.make(pot,Vector3.UP*.215,Vector3(.325,.04,.325),FINE,"tube")
	coffee=F.make(pot,Vector3.UP*.113,Vector3(.349,.117,.349),"643120","tube")
	coffee.hide()
	# A little breakfast nook across the floor, separate from the machine.
	fixed(Vector3(2.543,.86,1.387),Vector3(1.714,.117,1.135),WOOD)
	for side in [-1,1]:
		for back in [-1,1]:
			box(2.54+side*.691,.417,1.393+back*.429,.094,.851,.094,WOOD).rotation.z=side*.085
	box(2.55,.925,1.39,.521,.012,1.144,"e48b49")
	box(tray.x,.938,tray.z,.652,.034,.417,"8f3c2f")
	box(tray.x,.959,tray.z,.588,.018,.364,"e6b554")
	box(2.574,.665,.453,1.799,1.285,.286,"98434a")
	box(2.572,.494,.793,1.799,.256,.707,"cc6651")
	for j in 6:
		chrome(1.882+j*.273,1.113,.608,.046)
	seat=Node3D.new()
	seat.position=Vector3(2.477,0,.764)
	add_child(seat)
	F.turned(seat,Vector3(0,.933,0),[[.361,-.315],[.31,-.177],[.385,.159],[.305,.325],[.164,.374]],"a23a60",.737)
	for sign_x in [-1,1]:
		F.oval(seat,Vector3(.304*sign_x,1.091,.174),Vector3(.186,.374,.214),"c34764")
		F.oval(seat,Vector3(.266*sign_x,1.09,.326),Vector3(.132,.156,.169),"de9563")
	neighbor=Node3D.new()
	neighbor.position=Vector3(0,1.573,0)
	seat.add_child(neighbor)
	F.oval(neighbor,Vector3.ZERO,Vector3(.517,.584,.5),"f4b780")
	for i in 11:
		var a=i*TAU/11
		F.oval(neighbor,Vector3(.226*cos(a),.184+.039*sin(i*3),.186*sin(a)),Vector3(.21,.208,.221),"e2d5cc")
	F.oval(neighbor,Vector3(.013,.359,-.029),Vector3(.311,.266,.323),"faf0dc")
	for side in [-1,1]:
		F.oval(neighbor,Vector3(.106*side,.008,.227),Vector3(.144,.131,.063),IVORY)
		pupil.append(F.oval(neighbor,Vector3(.109*side,.014,.258),Vector3(.061,.081,.031),FINE))
		F.make(neighbor,Vector3(.105*side,.007,.274),Vector3(.105,.089,0),"572a41","ring")
		F.oval(neighbor,Vector3(.157*side,-.066,.203),Vector3(.088,.053,.036),"dc7560")
	F.oval(neighbor,Vector3(0,-.037,.273),Vector3(.09,.084,.088),"d9855e")
	F.oval(neighbor,Vector3(0,-.134,.231),Vector3(.072,.023,.032),"8c3733")
	box(2.464,1.161,1.145,.609,.367,.019,IVORY)
	for i in 9:
		for j in 5:
			if (i*7+j*5)%8<3: box(2.22+i*.058,1.032+j*.054,1.162,.051,.049,.009,FINE)
	for x in [2.61,-.55]:
		box(x,3.229,1.077,.023,1.182,.023,FINE)
		F.turned(self,Vector3(x,2.669,1.077),[[0,0],[.341,0],[.34,.045],[.242,.178],[.074,.26],[.055,.302],[0,.31]],POPPY)
		oval(x,2.673,1.077,.148,.133,.148,"ffe081")
	# A woven runner marks the wider aisle between the worktop and breakfast nook.
	for layer in 3:
		box(-.43,.005+layer*.004,3.21,2.86-layer*.13,.006,1.28-layer*.13,["304c58","e8b876","36776d"][layer])
	for stripe in 8:
		box(-1.5+stripe*.30,.019,3.21,.022,.004,1.01,"70a395")
	for i in 4:
		var p=Vector3(-2.329+.153*i,1.146,.314+.144*sin(i))
		loose(p)
	for i in 3:
		var p=Vector3(-.867+.153*i,1.102,.089)
		loose(p)

const GOLD_K="ffb22b"
func loose(p):
	var body=RigidBody3D.new()
	body.mass=.101
	body.position=p
	body.collision_layer=16
	body.collision_mask=17
	add_child(body)
	F.collider(body,Vector3.ZERO,Vector3(.127,.184,.121))
	F.make(body,Vector3.ZERO,Vector3(.133,.183,.133),["a0433c","287269","e49d2c"][physics.size()%3],"tube")
	F.make(body,Vector3.ZERO,Vector3(.138,.099,.138),IVORY,"tube")
	F.make(body,Vector3(0,.012,.072),Vector3(.026,.020,0),"2f5d55","ring")
	F.make(body,Vector3(0,-.032,.072),Vector3(.066,.009,.006),WOOD)
	F.make(body,Vector3.UP*.103,Vector3(.137,.036,.137),WOOD,"tube")
	physics.append(body)
func update(g,dt):
	t+=dt
	neighbor.rotation.y=lerp_angle(neighbor.rotation.y,clampf((g.actor.position.x-2.47)*.365,-.98,.26) if g.watched else -.17,dt*4.)
	for eye in pupil:eye.scale.y=.013 if fmod(t,4.36)<.109 else .081
	if not g.started:return
	for body in physics:
		if body.freeze or body == g.pickups.hovered or g.hand_speed[g.actor.active_arm].length() < .65:
			continue
		if body.position.distance_to(g.arms_target[g.actor.active_arm])<.169 and body.linear_velocity.length()<.27:
			body.apply_central_impulse(Vector3(.063,.102,.14))
			if g.alarm<=0:g.noise()

func details():
	# Enamel dial and trim
	box(.23,1.475,.577,.574,.022,.042,"ffc468")
	oval(.427,1.562,.629,.095,.095,.021,IVORY)
	box(.435,1.573,.643,.009,.048,.009,FINE).rotation.z=-.58
	lettering(Vector3(.244,1.644,.589),"M O K A",.043,IVORY)
	for j in 6:
		box(.522,1.558,.165+j*.044,.018,.088,.013,"8d3530")
	# Windowsill basil and a starburst kitchen clock
	F.turned(self,Vector3(-1.297,1.19,-1.226),[[.072,0],[.097,.158],[.111,.161],[.11,.191],[0,.191]],"cd6035")
	for i in 11:
		var a=i*2.4
		var l=oval(-1.297+.096*cos(a),1.431+.064*sin(a*3),-1.226+.083*sin(a),.098,.299,.043,["397258","739742","386b43"][i%3])
		l.rotation=Vector3(.79*sin(a),0,-1.04*cos(a))
	var at=Vector3(-4.171,1.719,-.097)
	for i in 12:
		var a=i*PI/6
		var h=F.make(self,at+Vector3(0,.309*cos(a),.309*sin(a)),Vector3(.029,.317,.014),FINE)
		h.rotation.x=a
		F.oval(self,at+Vector3(0,.472*cos(a),.472*sin(a)),Vector3.ONE*.066,POPPY if i%3==0 else WOOD)
	F.oval(self,at,Vector3(.109,.522,.522),IVORY)
	for a in [-1.13,.56]:
		F.make(self,at+Vector3(.066,.101*cos(a),.101*sin(a)),Vector3(.033,.223,.022),FINE).rotation.x=a
