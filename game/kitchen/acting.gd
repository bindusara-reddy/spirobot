extends Node

var shoes = []
var eyes = []
var beat = 0.
var timer = 0.
var occluders = []
var avatar
var facing_yaw := 0.0
const F = preload("res://robot/forms.gd")

func setup(body):
	avatar = body
	avatar.active_arm = 1
	for part in avatar.find_children("*","MeshInstance3D",true,false):
		if not part.get_parent() is RigidBody3D or part.get_parent() in avatar.wardrobe.values():
			occluders.append(part)
	for i in 4:
		var shoe = Node3D.new()
		add_child(shoe)
		shoes.append(shoe)
		F.oval(shoe,Vector3(0,0,.04),Vector3(.169,.106,.29),"351d30")
		F.oval(shoe,Vector3(0,.035,.082),Vector3(.16,.098,.197),"83422c")
		F.oval(shoe,Vector3(0,.05,-.02),Vector3(.127,.127,.137),"59252a")
		for j in 2:
			F.make(shoe,Vector3(0,.096,.028+j*.031),Vector3(.095,.019,.015),"f6cc81")
	eyes = [avatar.get_node("EyeL"),avatar.get_node("EyeR")]

func update(dt,camera,pointer,focus,watching,concentrating = false):
	timer += dt
	var speed = avatar.velocity.length()
	beat += speed*dt*7
	var stride = minf(1,speed)
	for i in 4:
		var phase = beat+PI*float(i in [1,2])
		var foot = avatar.arms[i+2].links[-1].global_position
		foot.y = .081+maxf(0,sin(phase))*.13*stride
		if shoes[i].position==Vector3.ZERO: shoes[i].position=foot
		shoes[i].rotation = Vector3(.31*cos(phase)*stride, .24*(-1 if i%2==0 else 1),0)
	var nod = sin(timer*2.7)*.007 + stride*.027*abs(sin(beat))
	var offset = (pointer-camera.unproject_position(avatar.global_position+Vector3.UP*1.57)).limit_length(140)/140
	for i in 2:
		eyes[i].position.x = (-.117 if i==0 else .117)+offset.x*.033
		eyes[i].position.y = 1.57-offset.y*.028
		eyes[i].scale.y = (.135 if watching else .095)*(.1 if fmod(timer,3.8)<.105 else 1.)
	if avatar.worn.hat:
		var hat = avatar.wardrobe.hat
		hat.rotation.z = lerp_angle(hat.rotation.z,.185-.24*avatar.velocity.x+sin(beat)*stride*.135,dt*7)
		hat.position.y = 1.787+nod
	if avatar.worn.coat:
		avatar.wardrobe.coat.rotation.z = -.063*avatar.velocity.x
		avatar.wardrobe.coat.position.y = .99+nod
	var move_xz := Vector2(avatar.velocity.x, avatar.velocity.z)
	var target_yaw := facing_yaw + clampf(offset.x * 0.28, -0.35, 0.35)
	if absf(move_xz.y) > 0.15:
		facing_yaw = atan2(move_xz.x, move_xz.y)
		target_yaw = facing_yaw
	elif absf(move_xz.x) > 0.12:
		# Keep current front/back orientation while strafing along the counter
		var base_yaw := PI if cos(facing_yaw) < 0.0 else 0.0
		var strafe_sign := -1.0 if cos(facing_yaw) < 0.0 else 1.0
		target_yaw = base_yaw + clampf(move_xz.x * 0.32 * strafe_sign + offset.x * 0.22, -0.68, 0.68)
	if concentrating and speed < .52:
		var to_task: Vector3 = focus - avatar.global_position
		if Vector2(to_task.x, to_task.z).length_squared() > .07:
			facing_yaw = atan2(to_task.x, to_task.z)
			target_yaw = facing_yaw
	avatar.rotation.y = lerp_angle(avatar.rotation.y, target_yaw, 1.0 - exp(-dt * 9.0))
