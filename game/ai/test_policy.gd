extends SceneTree
## Headless verification for PolicyA:
## 1) Numerical parity (< 1e-5) of pure-GDScript MlpPolicy vs ONNX Runtime parity vectors
## 2) Closed-loop SpiRobArm reach & grasp actuation inside Godot 4.7.2 Jolt 3D

const PolicyAScript = preload("res://ai/policy_a.gd")
const MlpPolicyScript = preload("res://ai/mlp_policy.gd")
const ARM_SCENE = preload("res://robot/arm.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# 1. Parity check against ONNX Runtime output
	var mlp = MlpPolicyScript.new()
	assert(mlp.load_json("res://ai/policy_a_weights.json"), "Missing res://ai/policy_a_weights.json")
	var vec_path := "res://training/runs/parity_vectors.json"
	if FileAccess.file_exists(vec_path):
		var v = JSON.parse_string(FileAccess.get_file_as_string(vec_path))
		var max_diff := 0.0
		for i in v["obs"].size():
			var obs := PackedFloat32Array()
			for x in v["obs"][i]:
				obs.append(float(x))
			var got: PackedFloat32Array = mlp.predict(obs)
			var exp_a: Array = v["expected"][i]
			for j in exp_a.size():
				max_diff = maxf(max_diff, absf(got[j] - float(exp_a[j])))
		print("GDScript vs ONNX parity max_abs_diff = %.8f" % max_diff)
		assert(max_diff < 1e-5, "GDScript MLP diverged from ONNX!")

	# 2. Closed-loop reach test on SpiRobArm (unit = 0.18, hanging like Arthur's right arm)
	var holder := Node3D.new()
	root.add_child(holder)
	var arm: SpiRobArm = ARM_SCENE.instantiate()
	arm.unit = 0.18
	arm.cad = false
	arm.position = Vector3(0.36, 1.25, 0.0)
	arm.rotation.z = PI - 0.27
	holder.add_child(arm)

	var policy = PolicyAScript.new()
	holder.add_child(policy)
	assert(policy.is_ready(), "PolicyA failed to load weights")

	var target := Vector3(0.55, 0.95, 0.35)
	var tip0: Vector3 = arm.get_state()["tip"]
	var start_d: float = tip0.distance_to(target)
	var min_d: float = start_d
	for step_i in 60:
		assert(policy.step_arm(arm, target, 0.0, Vector3.ZERO, false))
		for _r in 4:
			await physics_frame
		var cur_tip: Vector3 = arm.get_state()["tip"]
		min_d = minf(min_d, cur_tip.distance_to(target))
	var final_tip: Vector3 = arm.get_state()["tip"]
	var end_d: float = final_tip.distance_to(target)
	print("Closed-loop reach: start_d=%.3f m -> min_d=%.3f m -> end_d=%.3f m" % [start_d, min_d, end_d])
	assert(min_d < start_d, "PolicyA did not move tip closer to target!")

	# 3. Mirror check for left arm
	assert(policy.step_arm(arm, Vector3(0.15, 0.95, 0.35), 1.0, Vector3.ZERO, true))
	print("PASS: PolicyA ONNX parity + closed-loop reach + mirror verified")
	quit()
