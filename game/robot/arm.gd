class_name SpiRobArm
extends Node3D

const Q = 0.8911952580955961
const LIMIT = 0.37787
@export var unit := 1.0
@export var cad := false
var mount: AnimatableBody3D
var shoulder := Vector2.ZERO
var rates := Vector2.ZERO
const MAX_SHOULDER_SPEED = 2.5

func set_shoulder_vel(yaw_rate: float, pitch_rate: float):
	rates = Vector2(yaw_rate,pitch_rate).clamp(Vector2.ONE*-2.5, Vector2.ONE*2.5)

func set_shoulder_target(yaw: float, pitch: float):
	rates = Vector2.ZERO
	shoulder = Vector2(clampf(yaw,-PI/2,PI/2),clampf(pitch,-PI/3,deg_to_rad(75)))

func get_shoulder_angles() -> Vector2:
	return shoulder

var links: Array[RigidBody3D] = []
var joints: Array[HingeJoint3D] = []
var tension := Vector2.ZERO

func set_tension(left: float, right: float):
	tension = Vector2(clampf(left,0,1),clampf(right,0,1))

func _ready():
	mount = AnimatableBody3D.new()
	mount.sync_to_physics = false
	add_child(mount)
	var prev: PhysicsBody3D = mount
	var y := 0.0
	for i in 22:
		var w = unit*pow(Q,i)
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
		body.top_level = true
		links.append(body)
		var shape = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(w,0.64*pitch,0.6*w)
		body.add_child(shape)
		var mesh = MeshInstance3D.new()
		if cad:
			mesh.mesh = load("res://robot/cad/Link%02d.obj" % i)
			mesh.rotation.x = -PI/2
			mesh.scale = Vector3.ONE*unit/40
			mesh.position.y = -y-pitch/2
		else:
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
	var saved = rates
	set_shoulder_target(shoulder.x+rates.x*_dt,shoulder.y+rates.y*_dt)
	rates = saved
	mount.rotation = Vector3(shoulder.y,shoulder.x,0)
	var parent_basis = mount.global_basis
	var stiffness = .25+.75*minf(1,tension.x+tension.y)
	for i in links.size():
		var width = unit*pow(Q,i)
		joints[i].set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE,2*width*width*stiffness)
		var basis_i = links[i].global_basis
		var angle = (parent_basis.inverse()*basis_i).get_euler().z
		var error = (tension.x-tension.y)*LIMIT-angle
		joints[i].set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY,clampf(-error*4,-1,1))
		parent_basis = basis_i

func get_state() -> Dictionary:
	var angles := PackedFloat32Array()
	var contacts: Array[bool] = []
	var prev := mount.global_basis
	for link in links:
		angles.append((prev.inverse()*link.global_basis).get_euler().z)
		prev = link.global_basis
		contacts.append(link.get_contact_count() > 0)
	var tip = links[-1].global_position
	return {"angles":angles, "contacts":contacts, "tip":tip, "tip_vel":links[-1].linear_velocity}
