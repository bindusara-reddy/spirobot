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
	F.make(self,Vector3(0,1.52,0),Vector3(.39,.38,.39),"254255","tube")
	for sign_x in [-1,1]:
		var spool = F.make(self,Vector3(.1*sign_x,1,.17),Vector3(.15,.05,.15),"efd6aa","tube")
		spool.rotation.x = PI/2
		F.make(self,Vector3(.088*sign_x,1.55,.182),Vector3(.057,.075,.04),"89fff6")
	var coat = garment("coat",Vector3(0,.99,0),Vector3(.55,.79,.44))
	F.make(coat,Vector3.ZERO,Vector3(.56,.79,.75),"c18040","tube")
	for side in [-1,1]:
		F.make(coat,Vector3(.093*side,.205,.3),Vector3(.12,.28,.036),"ffce83").rotation.z = -.39*side
		F.make(coat,Vector3(.055*side,.34,.33),Vector3(.1,.07,.05),"9d233b").rotation.z = .32*side
		for h in 3:
			F.make(coat,Vector3(.066*side,.02-.13*h,.352),Vector3(.035,.035,.03),"422839")
	var hat = garment("hat",Vector3(0,1.735,0),Vector3(.53,.16,.53))
	F.make(hat,Vector3.ZERO,Vector3(.61,.035,.61),"612f24","tube")
	F.make(hat,Vector3.UP*.096,Vector3(.35,.18,.44),"884329","tube")
	F.make(hat,Vector3.UP*.043,Vector3(.44,.054,.45),"2c1f2d","tube")
	var specs = garment("glasses",Vector3(0,1.55,.22),Vector3(.4,.16,.04))
	for side in [-1,1]:
		F.make(specs,Vector3(.099*side,0,0),Vector3(.095,.072,0),"20161f","ring")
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
