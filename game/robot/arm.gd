class_name SpiRobArm
extends Node3D

const Q = 0.8911952580955961
const LIMIT = 0.37787
var links: Array[RigidBody3D] = []
var joints: Array[HingeJoint3D] = []
var tension := Vector2.ZERO

func set_tension(left: float, right: float):
	tension = Vector2(clampf(left,0,1),clampf(right,0,1))

func _ready():
	var prev: PhysicsBody3D = StaticBody3D.new()
	add_child(prev)
	var y := 0.0
	for i in 22:
		var w = pow(Q,i)
		var pitch = 0.62*w
		var body = RigidBody3D.new()
		body.mass = maxf(0.1,w)
		body.gravity_scale = 0
		body.can_sleep = false
		body.contact_monitor = true
		body.max_contacts_reported = 8
		body.angular_damp = 3
		body.position.y = y+pitch/2
		add_child(body)
		links.append(body)
		var shape = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(w,0.64*pitch,0.6*w)
		body.add_child(shape)
		var mesh = MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = shape.shape.size
		var mat = StandardMaterial3D.new()
		mat.albedo_color = Color("ffaf49").lerp(Color("ff4376"),i/21.0)
		mesh.material_override = mat
		body.add_child(mesh)
		var hinge = HingeJoint3D.new()
		hinge.position.y = y
		add_child(hinge)
		hinge.node_a = hinge.get_path_to(prev)
		hinge.node_b = hinge.get_path_to(body)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,-LIMIT)
		hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,LIMIT)
		hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
		hinge.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR,true)
		hinge.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE,2*w*w)
		joints.append(hinge)
		prev = body
		y += pitch

func _physics_process(_dt):
	var parent_basis = global_basis
	for i in links.size():
		var basis_i = links[i].global_basis
		var angle = (parent_basis.inverse()*basis_i).get_euler().z
		var error = (tension.x-tension.y)*LIMIT-angle
		joints[i].set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY,clampf(-error*4,-1,1))
		parent_basis = basis_i

func get_state() -> Dictionary:
	var angles := PackedFloat32Array()
	var contacts: Array[bool] = []
	var prev := global_basis
	for link in links:
		angles.append((prev.inverse()*link.global_basis).get_euler().z)
		prev = link.global_basis
		contacts.append(link.get_contact_count() > 0)
	var tip = links[-1].to_global(Vector3.UP * 0.31 * pow(Q,21))
	return {"angles":angles, "contacts":contacts, "tip":tip}
