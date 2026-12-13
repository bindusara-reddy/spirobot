extends Node3D
## Native godot-rl v0.8.1 TCP Sync environment running N parallel ArmArenas in lockstep.
## Launch headless:
##   godot --headless --path game res://ai/training_env.tscn -- --port=11008 --stage=1 --n_envs=4

const PolicyAScript = preload("res://ai/policy_a.gd")
const ArmArenaScript = preload("res://ai/arm_arena.gd")

var port: int = 11008
var stage: int = 1
var n_envs: int = 4
var action_repeat: int = 4
var seed_base: int = 42

var peer := StreamPeerTCP.new()
var connected: bool = false
var arenas: Array = []
var repeat_left: int = 0
var waiting_for_step_reply: bool = false
var smoke_test: bool = false

func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
		elif arg.begins_with("--stage="):
			stage = int(arg.substr(8))
		elif arg.begins_with("--n_envs="):
			n_envs = int(arg.substr(9))
		elif arg.begins_with("--action_repeat="):
			action_repeat = int(arg.substr(16))
		elif arg.begins_with("--seed="):
			seed_base = int(arg.substr(7))
		elif arg == "--smoke":
			smoke_test = true

func _ready() -> void:
	_parse_args()
	Engine.time_scale = 8.0
	Engine.max_physics_steps_per_frame = 64
	for i in n_envs:
		var a = ArmArenaScript.new()
		a.name = "Arena_%d" % i
		a.position = Vector3(float(i) * 15.0, 0.0, 0.0)
		add_child(a)
		a.setup(stage, seed_base + i * 1009)
		arenas.append(a)

	if smoke_test:
		call_deferred("_run_smoke")
		return

	_connect_tcp()

func _run_smoke() -> void:
	for step_i in 10:
		for a in arenas:
			var obs: PackedFloat32Array = a.get_obs()
			assert(obs.size() == PolicyAScript.OBS_DIM)
			a.apply_policy_action(PackedFloat32Array([0.5, -0.5, 0.2, 0.1]))
		for _r in action_repeat:
			await get_tree().physics_frame
		for a in arenas:
			a.evaluate_step()
	print("PASS: training_env smoke stage=%d n_envs=%d obs_dim=%d" % [stage, n_envs, PolicyAScript.OBS_DIM])
	get_tree().quit()

func _connect_tcp() -> void:
	var err := peer.connect_to_host("127.0.0.1", port)
	if err != OK:
		push_error("rl_sync connect_to_host failed: %d" % err)
		get_tree().quit(1)
		return
	var tries := 0
	while tries < 300:
		peer.poll()
		if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			connected = true
			break
		OS.delay_msec(20)
		tries += 1
	if not connected:
		push_error("rl_sync failed to connect to 127.0.0.1:%d" % port)
		get_tree().quit(1)
		return
	# Handle initial handshake + env_info + first reset before stepping
	_handle_control_messages()

func _send_json(dict: Dictionary) -> void:
	var body := JSON.stringify(dict).to_utf8_buffer()
	var buf := PackedByteArray()
	buf.resize(4)
	buf.encode_u32(0, body.size())
	buf.append_array(body)
	peer.put_data(buf)

func _recv_json() -> Dictionary:
	while true:
		peer.poll()
		var st := peer.get_status()
		if st != StreamPeerTCP.STATUS_CONNECTED:
			get_tree().quit(0)
			return {}
		if peer.get_available_bytes() >= 4:
			break
		OS.delay_msec(1)
	var len_res := peer.get_data(4)
	if len_res[0] != OK:
		get_tree().quit(0)
		return {}
	var msg_len := (len_res[1] as PackedByteArray).decode_u32(0)
	var payload := PackedByteArray()
	while payload.size() < msg_len:
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			get_tree().quit(0)
			return {}
		var avail := peer.get_available_bytes()
		if avail > 0:
			var need := mini(avail, msg_len - payload.size())
			var chunk := peer.get_data(need)
			if chunk[0] != OK:
				get_tree().quit(0)
				return {}
			payload.append_array(chunk[1] as PackedByteArray)
		else:
			OS.delay_msec(1)
	var parsed = JSON.parse_string(payload.get_string_from_utf8())
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}

func _collect_obs() -> Array:
	var out: Array = []
	for a in arenas:
		var pf: PackedFloat32Array = a.get_obs()
		var arr: Array = []
		arr.resize(pf.size())
		for i in pf.size():
			arr[i] = pf[i]
		out.append({"obs": arr})
	return out

func _handle_control_messages() -> void:
	while connected:
		var msg := _recv_json()
		if msg.is_empty():
			return
		var t: String = msg.get("type", "")
		if t == "handshake":
			continue
		elif t == "env_info":
			var act_spaces: Array = []
			var obs_spaces: Array = []
			var policy_names: Array = []
			for _i in n_envs:
				act_spaces.append({"arm_action": {"size": PolicyAScript.ACT_DIM, "action_type": "continuous"}})
				obs_spaces.append({"obs": {"size": [PolicyAScript.OBS_DIM], "space": "box"}})
				policy_names.append("shared_policy")
			_send_json({
				"type": "env_info",
				"n_agents": n_envs,
				"action_space": act_spaces,
				"observation_space": obs_spaces,
				"agent_policy_names": policy_names,
			})
		elif t == "reset":
			for a in arenas:
				a.reset_episode()
			_send_json({"type": "reset", "obs": _collect_obs()})
		elif t == "action":
			var acts: Array = msg["action"]
			for i in n_envs:
				var a_vec: Array = acts[i]["arm_action"]
				var pf := PackedFloat32Array([float(a_vec[0]), float(a_vec[1]), float(a_vec[2]), float(a_vec[3])])
				arenas[i].apply_policy_action(pf)
			repeat_left = action_repeat
			waiting_for_step_reply = true
			return
		elif t == "close":
			get_tree().quit(0)
			return

func _physics_process(_dt: float) -> void:
	if smoke_test or not connected:
		return
	if waiting_for_step_reply:
		repeat_left -= 1
		if repeat_left <= 0:
			waiting_for_step_reply = false
			var rewards: Array = []
			var dones: Array = []
			for a in arenas:
				a.evaluate_step()
				rewards.append(a.last_reward)
				dones.append(a.done)
				if a.done:
					a.reset_episode()
			_send_json({
				"type": "step",
				"obs": _collect_obs(),
				"reward": rewards,
				"done": dones,
			})
			_handle_control_messages()
