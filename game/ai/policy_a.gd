class_name PolicyA
extends Node
## Policy A: trained manipulator controller for a single SpiRobArm (shared obs/action contract).
## Reads arm.get_state() + shoulder angles + reach_target + grasp_intent, outputs 4 continuous actions
## (left_tension, right_tension, shoulder_yaw_vel, shoulder_pitch_vel) at 30 Hz (action_repeat = 4).

const MlpPolicyScript = preload("res://ai/mlp_policy.gd")
const OBS_DIM := 66
const ACT_DIM := 4
const MAX_YAW := PI * 0.5
const MAX_PITCH := deg_to_rad(75.0)
const ARM_LENGTH_UNIT := 5.246272   # 0.62 * (1 - Q^22) / (1 - Q)
const DEFAULT_WEIGHTS_PATH := "res://ai/policy_a_weights.json"

@export var weights_path: String = DEFAULT_WEIGHTS_PATH
@export var action_repeat: int = 4
@export var auto_drive_body: bool = false

var mlp = MlpPolicyScript.new()
var prev_actions: Dictionary = {}   # arm instance_id -> PackedFloat32Array(4)
var _tick: int = 0

func _ready() -> void:
	reload()

func reload() -> bool:
	return mlp.load_json(weights_path)

func is_ready() -> bool:
	return mlp.loaded

static func arm_length(arm: SpiRobArm) -> float:
	return maxf(0.05, arm.unit * ARM_LENGTH_UNIT)

static func build_obs(
	arm: SpiRobArm,
	target_pos: Vector3,
	grasp_intent: float,
	obj_vel: Vector3 = Vector3.ZERO,
	prev_action: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0]),
	mirror_x: bool = false
) -> PackedFloat32Array:
	var s := arm.get_state()
	var angles: PackedFloat32Array = s["angles"]
	var contacts: Array = s["contacts"]
	var tip: Vector3 = s["tip"]
	var tip_vel: Vector3 = s["tip_vel"]
	var sh := arm.get_shoulder_angles()
	var root_pos := arm.global_position
	var inv_b := arm.global_basis.inverse()
	var L := arm_length(arm)
	var mx := -1.0 if mirror_x else 1.0

	var tip_rel := inv_b * (tip - root_pos) / L
	var tip_vel_l := inv_b * tip_vel / (2.0 * L)
	var tgt_rel_tip := inv_b * (target_pos - tip) / L
	var tgt_rel_root := inv_b * (target_pos - root_pos) / L
	var obj_vel_l := inv_b * obj_vel / 2.0

	if mirror_x:
		tip_rel.x = -tip_rel.x
		tip_vel_l.x = -tip_vel_l.x
		tgt_rel_tip.x = -tgt_rel_tip.x
		tgt_rel_root.x = -tgt_rel_root.x
		obj_vel_l.x = -obj_vel_l.x

	var obs := PackedFloat32Array()
	obs.resize(OBS_DIM)
	var k := 0
	for i in 22:
		obs[k] = clampf((angles[i] * mx) / SpiRobArm.LIMIT, -5.0, 5.0)
		k += 1
	for i in 22:
		obs[k] = 1.0 if contacts[i] else 0.0
		k += 1
	for v in [tip_rel, tip_vel_l, tgt_rel_tip, tgt_rel_root]:
		obs[k] = clampf(v.x, -5.0, 5.0); k += 1
		obs[k] = clampf(v.y, -5.0, 5.0); k += 1
		obs[k] = clampf(v.z, -5.0, 5.0); k += 1
	obs[k] = clampf((sh.x * mx) / MAX_YAW, -5.0, 5.0); k += 1
	obs[k] = clampf(sh.y / MAX_PITCH, -5.0, 5.0); k += 1
	for i in 4:
		var pa := prev_action[i] if i < prev_action.size() else 0.0
		obs[k] = clampf(pa, -1.0, 1.0); k += 1
	obs[k] = clampf(grasp_intent, 0.0, 1.0); k += 1
	obs[k] = clampf(obj_vel_l.x, -5.0, 5.0); k += 1
	obs[k] = clampf(obj_vel_l.y, -5.0, 5.0); k += 1
	obs[k] = clampf(obj_vel_l.z, -5.0, 5.0); k += 1
	return obs

static func apply_action(arm: SpiRobArm, action: PackedFloat32Array, mirror_x: bool = false, tension_scale: float = 1.0) -> void:
	var a0 := clampf(action[0], -1.0, 1.0)
	var a1 := clampf(action[1], -1.0, 1.0)
	var a2 := clampf(action[2], -1.0, 1.0)
	var a3 := clampf(action[3], -1.0, 1.0)
	var left_t := (a0 + 1.0) * 0.5 * tension_scale
	var right_t := (a1 + 1.0) * 0.5 * tension_scale
	var yaw_rate := a2 * SpiRobArm.MAX_SHOULDER_SPEED * tension_scale
	var pitch_rate := a3 * SpiRobArm.MAX_SHOULDER_SPEED * tension_scale
	if mirror_x:
		var tmp := left_t
		left_t = right_t
		right_t = tmp
		yaw_rate = -yaw_rate
	arm.set_tension(left_t, right_t)
	arm.set_shoulder_vel(yaw_rate, pitch_rate)

func step_arm(
	arm: SpiRobArm,
	target_pos: Vector3,
	grasp_intent: float,
	obj_vel: Vector3 = Vector3.ZERO,
	mirror_x: bool = false,
	tension_scale: float = 1.0
) -> bool:
	if not mlp.loaded:
		return false
	var aid := arm.get_instance_id()
	var prev: PackedFloat32Array = prev_actions.get(aid, PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))
	var obs := build_obs(arm, target_pos, grasp_intent, obj_vel, prev, mirror_x)
	var act := mlp.predict(obs)
	prev_actions[aid] = act
	apply_action(arm, act, mirror_x, tension_scale)
	return true

func _physics_process(_dt: float) -> void:
	if not auto_drive_body or not mlp.loaded:
		return
	_tick += 1
	if _tick % action_repeat != 0:
		return
	var body := get_parent()
	if body == null or not ("arms" in body) or body.arms.size() < 2:
		return
	var idx: int = clampi(int(body.active_arm), 0, 1)
	var arm: SpiRobArm = body.arms[idx]
	step_arm(arm, body.reach_target, float(body.grasp_intent), Vector3.ZERO, idx == 0)
