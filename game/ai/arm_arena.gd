class_name ArmArena
extends Node3D
## Single SpiRobArm RL training arena supporting Stages 1 (Reach), 2 (Wrap), and 3 (Lift & Release).

const ARM_SCENE = preload("res://robot/arm.tscn")
const PolicyAScript = preload("res://ai/policy_a.gd")

var stage: int = 1
var rng := RandomNumberGenerator.new()
var arm: SpiRobArm
var counter: StaticBody3D
var mug: RigidBody3D

var target_pos := Vector3.ZERO
var lift_goal := Vector3.ZERO
var grasp_intent := 0.0
var prev_action := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var step_count: int = 0
var max_steps: int = 150
var hold_steps: int = 0
var phase: int = 0     # Stage 3: 0=wrap, 1=lift, 2=release
var ep_mode: int = 1   # 1=reach, 2=mug wrap, 3=mug wrap+lift (used by stage 4 multi-task)
var last_reward: float = 0.0
var done: bool = false

const ARM_MOUNT_LOCAL := Vector3(0.36, 1.25, 0.0)
const COUNTER_Y := 0.90
const MUG_H := 0.14
const MUG_R := 0.055

func setup(arena_stage: int, seed_val: int) -> void:
	stage = arena_stage
	rng.seed = seed_val
	max_steps = 150 if stage == 1 else (200 if stage == 2 else (260 if stage == 3 else 180))

	# Counter surface (used in Stages 2 & 3)
	counter = StaticBody3D.new()
	counter.position = Vector3(0.36, COUNTER_Y - 0.05, 0.35)
	counter.collision_layer = 1
	counter.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(1.8, 0.10, 1.2)
	cs.shape = cbox
	counter.add_child(cs)
	add_child(counter)
	if stage == 1:
		counter.collision_layer = 0

	# Grabbable mug cylinder (Stages 2 & 3)
	mug = RigidBody3D.new()
	mug.mass = 0.25
	mug.linear_damp = 1.5
	mug.angular_damp = 2.0
	mug.can_sleep = false
	mug.collision_layer = 1
	mug.collision_mask = 1 | 2
	var ms := CollisionShape3D.new()
	var mcyl := CylinderShape3D.new()
	mcyl.radius = MUG_R
	mcyl.height = MUG_H
	ms.shape = mcyl
	mug.add_child(ms)
	add_child(mug)
	if stage == 1:
		mug.freeze = true
		mug.collision_layer = 0
		mug.collision_mask = 0
		mug.position = Vector3(0, -10, 0)

	# SpiRobArm matching Arthur's right arm (unit = 0.18, hanging from shoulder)
	arm = ARM_SCENE.instantiate()
	arm.unit = 0.18
	arm.cad = false
	arm.position = ARM_MOUNT_LOCAL
	arm.rotation.z = PI - 0.27
	add_child(arm)
	for link in arm.links:
		link.collision_layer = 2
		link.collision_mask = 1

	reset_episode()

func _snap_arm_rest() -> void:
	arm.set_tension(0.0, 0.0)
	arm.set_shoulder_target(0.0, 0.0)
	arm.mount.rotation = Vector3.ZERO
	var y := 0.0
	for i in arm.links.size():
		var w := arm.unit * pow(SpiRobArm.Q, i)
		var pitch := 0.62 * w
		var link := arm.links[i]
		link.global_transform = arm.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, y + pitch * 0.5, 0.0))
		link.linear_velocity = Vector3.ZERO
		link.angular_velocity = Vector3.ZERO
		y += pitch

func reset_episode() -> void:
	_snap_arm_rest()
	step_count = 0
	hold_steps = 0
	phase = 0
	done = false
	last_reward = 0.0
	prev_action = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

	var root := arm.global_position
	var L := PolicyAScript.arm_length(arm)

	ep_mode = stage
	if stage == 4:
		var u := rng.randf()
		ep_mode = 1 if u < 0.45 else 2

	if ep_mode == 1:
		# Reachable hemisphere in front/below shoulder (mug parked out of way)
		counter.collision_layer = 0
		mug.freeze = true
		mug.collision_layer = 0
		mug.collision_mask = 0
		mug.global_transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, -10, 0))
		var yaw := rng.randf_range(-1.05, 1.05)
		var pitch := rng.randf_range(-0.45, 0.95)
		var rad := rng.randf_range(0.35 * L, 0.88 * L)
		var local_dir := Vector3(sin(yaw) * cos(pitch), -cos(pitch) * cos(yaw), sin(pitch) + 0.35).normalized()
		target_pos = root + local_dir * rad
		grasp_intent = 0.0
	else:
		# Place mug on counter within Arthur's arm reach
		counter.collision_layer = 1
		mug.freeze = false
		mug.collision_layer = 1
		mug.collision_mask = 1 | 2
		var mx := rng.randf_range(-0.22, 0.28)
		var mz := rng.randf_range(0.20, 0.52)
		var m_world := global_position + Vector3(ARM_MOUNT_LOCAL.x + mx, COUNTER_Y + MUG_H * 0.5 + 0.005, mz)
		mug.mass = rng.randf_range(0.18, 0.38)
		mug.global_transform = Transform3D(Basis.IDENTITY, m_world)
		mug.linear_velocity = Vector3.ZERO
		mug.angular_velocity = Vector3.ZERO
		target_pos = m_world
		lift_goal = m_world + Vector3(rng.randf_range(-0.18, 0.18), 0.24, rng.randf_range(-0.08, 0.08))
		grasp_intent = 1.0

func apply_policy_action(act: PackedFloat32Array) -> void:
	PolicyAScript.apply_action(arm, act, false, 1.0)
	var da := 0.0
	for i in 4:
		var d := clampf(act[i], -1.0, 1.0) - prev_action[i]
		da += d * d
	prev_action = PackedFloat32Array([
		clampf(act[0], -1.0, 1.0),
		clampf(act[1], -1.0, 1.0),
		clampf(act[2], -1.0, 1.0),
		clampf(act[3], -1.0, 1.0),
	])
	# Store smoothness penalty temporarily; full reward computed after physics repeat
	last_reward = -0.02 * da

func evaluate_step() -> void:
	step_count += 1
	var s := arm.get_state()
	var tip: Vector3 = s["tip"]
	var angles: PackedFloat32Array = s["angles"]
	var contacts: Array = s["contacts"]
	var L := PolicyAScript.arm_length(arm)

	# Count ONLY links actually contacting the target mug (never counter scraping!)
	var n_contacts := 0
	if ep_mode >= 2:
		for link in arm.links:
			if mug in link.get_colliding_bodies():
				n_contacts += 1

	var total_curl := 0.0
	for a in angles:
		total_curl += a

	var r := last_reward

	if ep_mode == 1:
		var d := tip.distance_to(target_pos) / L
		var energy := prev_action[0] * prev_action[0] + prev_action[1] * prev_action[1]
		r += -1.5 * d + 3.0 * exp(-6.0 * d * d) - 0.005 * energy
		if absf(total_curl) > PI:
			r -= 0.15   # empty-curl stealth penalty
		if d < 0.12:
			r += 3.0
			hold_steps += 1
			if hold_steps >= 15:
				r += 15.0
				done = true
		else:
			hold_steps = 0
	elif ep_mode == 2:
		target_pos = mug.global_position
		var d_obj := tip.distance_to(target_pos) / L
		var v_obj := mug.linear_velocity.length()
		r += -1.2 * d_obj + 2.5 * exp(-6.0 * d_obj * d_obj) + 0.60 * float(mini(n_contacts, 8)) - 0.20 * v_obj
		if n_contacts >= 3 and v_obj < 0.25:
			r += 2.5
			hold_steps += 1
			if hold_steps >= 20:
				r += 15.0
				done = true
		else:
			hold_steps = 0
		if mug.global_position.y < global_position.y + COUNTER_Y - 0.18:
			r -= 10.0
			done = true
	else:
		# Stage 3: 0=wrap, 1=lift, 2=release
		var obj_pos := mug.global_position
		var v_obj := mug.linear_velocity.length()
		var up_dot := mug.global_basis.y.dot(Vector3.UP)
		if phase == 0:
			grasp_intent = 1.0
			target_pos = obj_pos
			var d_obj := tip.distance_to(obj_pos) / L
			r += -0.8 * d_obj + 1.5 * exp(-6.0 * d_obj * d_obj) + 0.30 * float(mini(n_contacts, 8)) - 0.12 * v_obj
			if n_contacts >= 4 and v_obj < 0.30:
				r += 1.5
				hold_steps += 1
				if hold_steps >= 12:
					phase = 1
					hold_steps = 0
					r += 6.0
			else:
				hold_steps = 0
		elif phase == 1:
			grasp_intent = 1.0
			target_pos = lift_goal
			var d_goal := obj_pos.distance_to(lift_goal) / L
			var lifted := obj_pos.y > global_position.y + COUNTER_Y + MUG_H * 0.5 + 0.05
			r += 3.0 * exp(-6.0 * d_goal * d_goal) + 0.20 * float(mini(n_contacts, 8)) + 0.5 * maxf(0.0, up_dot)
			if lifted:
				r += 2.0
			if d_goal < 0.14 and n_contacts >= 2:
				hold_steps += 1
				if hold_steps >= 12:
					phase = 2
					hold_steps = 0
					r += 8.0
			else:
				hold_steps = 0
		else:
			grasp_intent = 0.0
			target_pos = lift_goal
			var d_goal := obj_pos.distance_to(lift_goal) / L
			r += -0.4 * float(n_contacts)
			if n_contacts == 0 and up_dot > 0.75 and d_goal < 0.22:
				r += 3.0
				hold_steps += 1
				if hold_steps >= 10:
					r += 20.0
					done = true
			else:
				hold_steps = 0
		if obj_pos.y < global_position.y + COUNTER_Y - 0.20:
			r -= 10.0
			done = true

	if step_count >= max_steps:
		done = true
	last_reward = r

func get_obs() -> PackedFloat32Array:
	var obj_vel := Vector3.ZERO if ep_mode == 1 else mug.linear_velocity
	return PolicyAScript.build_obs(arm, target_pos, grasp_intent, obj_vel, prev_action, false)
