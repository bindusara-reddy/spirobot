class_name SpiRobBody
extends CharacterBody3D

const F = preload("res://robot/forms.gd")
const ARM = preload("res://robot/arm.tscn")
var arms: Array[SpiRobArm] = []
var active_arm := 0
var reach_target := Vector3.ZERO
var grasp_intent := 0.0
var worn = {}
var mounts = {}
var wardrobe = {}
var walking := Vector2.ZERO

func garment(id,p,s):
	var g = RigidBody3D.new()
	g.freeze = true
	g.name = id
	g.position = p
	add_child(g)
	g.collision_layer = 0
	g.collision_mask = 0
	F.collider(g,Vector3.ZERO,s)
	wardrobe[id] = g
	mounts[id] = p
	worn[id] = true
	return g

func drop(id):
	if not worn[id]:
		return
	worn[id] = false
	var g = wardrobe[id]
	g.top_level = true
	g.global_transform = global_transform * Transform3D(Basis.IDENTITY,mounts[id])
	g.collision_layer = 4
	g.collision_mask = 1
	g.freeze = false
	g.linear_velocity = velocity + Vector3(0.6,1,0.45)
	g.angular_velocity = Vector3(2,1,3)

func equip(id):
	var g = wardrobe[id]
	if worn[id] or g.global_position.distance_to(global_position)>2:
		return
	g.freeze = true
	g.collision_layer = 0
	g.collision_mask = 0
	g.top_level = false
	g.transform = Transform3D(Basis.IDENTITY,mounts[id])
	worn[id] = true

func _ready():
	collision_layer = 8
	collision_mask = 1
	F.collider(self,Vector3(0,1,0),Vector3(.46,.65,.32))
	F.make(self,Vector3(0,1,0),Vector3(.42,.65,.32),"8193a4")
	F.oval(self,Vector3(0,1.57,0),Vector3(.51,.44,.46),"195566")
	for side in [-1,1]:
		F.oval(self,Vector3(.244*side,1.566,0),Vector3(.071,.17,.142),"ed933c")
		F.oval(self,Vector3(.117*side,1.57,.173),Vector3(.229,.251,.186),"fffbea")
		var eye = F.oval(self,Vector3(.117*side,1.57,.266),Vector3(.098,.134,.048),"17223c")
		eye.name = "EyeL" if side<0 else "EyeR"
		F.oval(eye,Vector3(-.16,.20,.44),Vector3(.27,.23,.32),"ffffff")
		F.make(self,Vector3(.11*side,1.704,.2),Vector3(.14,.026,.041),"203048").rotation.z = -.24*side
		F.oval(self,Vector3(.1*side,1,.175),Vector3(.16,.16,.066),"efd6aa")
	F.oval(self,Vector3(0,1.48,.251),Vector3(.086,.056,.091),"e57d34")
	var coat = garment("coat",Vector3(0,.99,0),Vector3(.55,.79,.44))
	F.turned(coat,Vector3.ZERO,[[0,-.41],[.4,-.41],[.413,-.38],[.33,-.17],[.31,.09],[.367,.27],[.32,.34],[.19,.397],[0,.4]],"244366",.78)
	F.turned(coat,Vector3.ZERO,[[.375,-.41],[.418,-.4],[.414,-.37]],"162b47",.78)
	F.oval(coat,Vector3(0,.25,.226),Vector3(.3,.34,.125),"fff5d7")
	for side in [-1,1]:
		F.oval(coat,Vector3(.323*side,.241,.0),Vector3(.22,.23,.25),"304d71")
		F.make(coat,Vector3(.116*side,.209,.248),Vector3(.087,.315,.043),"507395").rotation.z = -.43*side
		F.oval(coat,Vector3(.078*side,.335,.302),Vector3(.162,.111,.074),"cc2438").rotation.z = .39*side
		for h in 3:
			F.oval(coat,Vector3(.072*side,.02-.133*h,.245+h*h*.011),Vector3(.042,.042,.032),"ffba45")
		F.make(coat,Vector3(.23*side,-.219,.213),Vector3(.139,.052,.035),"547598").rotation.z = .18*side
	F.oval(coat,Vector3(0,.335,.325),Vector3(.079,.076,.066),"881a38")
	var hat = garment("hat",Vector3(0,1.78,0),Vector3(.53,.16,.53))
	hat.rotation.z = -.125
	F.turned(hat,Vector3.ZERO,[[0,-.02],[.316,-.02],[.385,.003],[.382,.024],[.249,.02],[.231,.167],[.2,.203],[.125,.182],[0,.19]],"9b4526",.93)
	F.make(hat,Vector3.UP*.061,Vector3(.493,.072,.51),"342333","tube")
	F.make(hat,Vector3(.18,.113,.175),Vector3(.052,.15,.018),"ffb627").rotation.z=-.5
	var specs = garment("glasses",Vector3(0,1.57,.25),Vector3(.4,.16,.04))
	for side in [-1,1]:
		F.make(specs,Vector3(.12*side,0,0),Vector3(.124,.104,0),"201930","ring")
	F.make(specs,Vector3.ZERO,Vector3(.06,.022,.02),"20161f")
	for i in 6:
		var a = ARM.instantiate()
		a.name = ["arm_L","arm_R","leg_FL","leg_FR","leg_BL","leg_BR"][i]
		var side = -1 if i%2==0 else 1
		a.unit = .18 if i<2 else .14
		a.cad = true
		a.position = Vector3(.36*side,1.25,0) if i<2 else Vector3(.16*side,.74,.14 if i<4 else -.14)
		a.rotation.z = PI - side*(.27 if i<2 else .1)
		add_child(a)
		arms.append(a)
		for link in a.links:
			link.collision_layer = 2
			link.collision_mask = 1

func _physics_process(dt):
	var desired = Vector3(walking.x,0,walking.y).limit_length()*1.65
	velocity = velocity.move_toward(desired,dt*6)
	if velocity.length_squared()>0.00001:
		move_and_slide()
