class_name SpiRobBody
extends CharacterBody3D

const F = preload("res://robot/forms.gd")
const ARM = preload("res://robot/arm.tscn")
const GRAB_ARM_REACH_SCALE := 1.22
var arms: Array[SpiRobArm] = []
var active_arm := 0
var reach_target := Vector3.ZERO
var grasp_intent := 0.0
var worn = {}
var mounts = {}
var wardrobe = {}
var walking := Vector2.ZERO

func garment(id, p):
	var g = RigidBody3D.new()
	g.freeze = true
	g.name = id
	g.position = p
	add_child(g)
	g.collision_layer = 0
	g.collision_mask = 0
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

func can_equip(id) -> bool:
	return not worn[id] and wardrobe[id].global_position.distance_to(global_position) <= 2.0

func equip(id):
	var g = wardrobe[id]
	if not can_equip(id):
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
	F.turned(self,Vector3(0,1.57,0),[[0,-.197],[.246,-.197],[.266,-.172],[.268,.064],[.239,.159],[.179,.202],[.079,.229],[0,.234]],"276273",.898)
	for side in [-1,1]:
		F.oval(self,Vector3(.264*side,1.566,0),Vector3(.114,.196,.169),"ed933c")
		F.oval(self,Vector3(.127*side,1.57,.245),Vector3(.252,.252,.102),"fffbea")
		var eye = F.oval(self,Vector3(.117*side,1.57,.299),Vector3(.084,.099,.048),"17223c")
		eye.name = "EyeL" if side<0 else "EyeR"
		F.oval(eye,Vector3(-.16,.20,.44),Vector3(.27,.23,.32),"ffffff")
		F.make(self,Vector3(.11*side,1.704,.218),Vector3(.14,.026,.041),"203048").rotation.z = -.24*side
		F.oval(self,Vector3(.1*side,1,.175),Vector3(.16,.16,.066),"efd6aa")
	for slot in 3:
		F.make(self,Vector3((slot-1)*.039,1.419,.244),Vector3(.016,.054,.016),"061a27")
	for x in [-1,1]:
		F.oval(self,Vector3(.18*x,1.428,.183),Vector3(.027,.027,.027),"e9be7a")
	var coat = garment("coat", Vector3(0,.99,0))
	F.collider(coat, Vector3.ZERO, Vector3(.55,.79,.44))
	F.turned(coat,Vector3.ZERO,[[0,-.41],[.4,-.41],[.423,-.38],[.29,-.17],[.306,.09],[.394,.27],[.32,.34],[.19,.397],[0,.4]],"273553",.78)
	F.turned(coat,Vector3.ZERO,[[.375,-.41],[.418,-.4],[.414,-.37]],"162b47",.78)
	F.oval(coat,Vector3(0,.25,.226),Vector3(.3,.34,.125),"fff5d7")
	for side in [-1,1]:
		F.make(coat,Vector3(.316*side,.233,.0),Vector3(.203,.224,.253),"273553").rotation.z=.359*side
		lapel(coat,side,[[.04,.038],[.169,.35],[.351,.385],[.232,.249],[.31,.218]],"4b5c79")
		lapel(coat,side,[[.04,.038],[.232,.249],[.31,.218]],"384769")
		lapel(coat,side,[[.004,.332],[.152,.395],[.126,.265]],"cb3022")
		F.oval(coat,Vector3(.078*side,.335,.302),Vector3(.162,.111,.074),"cc2438").rotation.z = .39*side
		for h in 3:
			F.oval(coat,Vector3(.072*side,.02-.133*h,.245+h*h*.011),Vector3(.042,.042,.032),"ffba45")
		F.make(coat,Vector3(.23*side,-.219,.213),Vector3(.139,.052,.035),"547598").rotation.z = .18*side
	F.oval(coat,Vector3(0,.335,.325),Vector3(.079,.076,.066),"881a38")
	var hat = garment("hat", Vector3(0,1.78,0))
	hat.angular_damp = 1.6
	hat.linear_damp = .4
	hat.rotation.z = -.125
	var fedora = F.turned(hat,Vector3.ZERO,[[0,-.02],[.316,-.02],[.385,.003],[.382,.024],[.249,.02],[.191,.231],[.17,.25],[.125,.181],[0,.159]],"813b24",.93)
	# The hat pivots at the brim. Use the mesh so the crown supports an upside-down landing.
	var hat_collision = CollisionShape3D.new()
	hat_collision.shape = fedora.mesh.create_convex_shape()
	hat.add_child(hat_collision)
	F.make(hat,Vector3.UP*.061,Vector3(.476,.082,.473),"342333","tube")
	for f in 4:
		F.oval(hat,Vector3(.223+.018*f,.126+.035*f,.111),Vector3(.036,.142,.017),"ffae29").rotation.z=-.32-.178*f
	var specs = garment("glasses", Vector3(0,1.57,.271))
	F.collider(specs, Vector3.ZERO, Vector3(.4,.16,.04))
	for side in [-1,1]:
		F.make(specs,Vector3(.129*side,0,0),Vector3(.143,.116,0),"ffbe4f","ring")
	F.make(specs,Vector3.ZERO,Vector3(.06,.022,.02),"20161f")
	for i in 6:
		var a = ARM.instantiate()
		a.name = ["arm_L","arm_R","leg_FL","leg_FR","leg_BL","leg_BR"][i]
		var side = -1 if i%2==0 else 1
		a.unit = .18 * GRAB_ARM_REACH_SCALE if i < 2 else .14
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
	# Pick up steps briskly and brake harder when input is released.
	var braking := desired.is_zero_approx() or velocity.dot(desired) < 0.0
	var acceleration := 16.0 if braking else 10.0
	velocity = velocity.move_toward(desired, dt * acceleration)
	if velocity.length_squared()>0.00001:
		move_and_slide()

func lapel(parent,side,points,c):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(1,points.size()-1):
		for k in [0,j,j+1]:
			var p=points[k]
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(side*p[0],p[1],.339 if c=="cb3022" else .296-.125*p[0]))
	var n=F.make(parent,Vector3.ZERO,Vector3.ONE,c)
	n.mesh=st.commit()
	n.material_override.cull_mode=BaseMaterial3D.CULL_DISABLED
