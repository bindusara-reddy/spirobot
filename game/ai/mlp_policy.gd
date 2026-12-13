class_name MlpPolicy
extends RefCounted
## Pure-GDScript deterministic MLP forward pass (Tanh hidden layers, linear+clamped output).
## Loads weights exported alongside ONNX by game/training/export_onnx.py (<0.08 ms/step).

var layers: Array = []   # Array of {"w": Array[PackedFloat32Array], "b": PackedFloat32Array, "act": String}
var obs_dim: int = 0
var act_dim: int = 0
var loaded: bool = false

func load_json(path: String) -> bool:
	loaded = false
	layers.clear()
	if not FileAccess.file_exists(path):
		return false
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY or not data.has("layers"):
		return false
	obs_dim = int(data.get("obs_dim", 66))
	act_dim = int(data.get("act_dim", 4))
	for raw_layer in data["layers"]:
		var rows: Array = []
		for row in raw_layer["w"]:
			var pf := PackedFloat32Array()
			pf.resize(row.size())
			for j in row.size():
				pf[j] = float(row[j])
			rows.append(pf)
		var b_arr: Array = raw_layer["b"]
		var bias := PackedFloat32Array()
		bias.resize(b_arr.size())
		for i in b_arr.size():
			bias[i] = float(b_arr[i])
		layers.append({
			"w": rows,
			"b": bias,
			"act": String(raw_layer.get("act", "linear")),
		})
	loaded = layers.size() > 0
	return loaded

func predict(obs: PackedFloat32Array) -> PackedFloat32Array:
	var x := obs
	for layer in layers:
		var w: Array = layer["w"]
		var b: PackedFloat32Array = layer["b"]
		var act: String = layer["act"]
		var out_n := b.size()
		var out := PackedFloat32Array()
		out.resize(out_n)
		for i in out_n:
			var row: PackedFloat32Array = w[i]
			var s := b[i]
			for j in row.size():
				s += row[j] * x[j]
			if act == "tanh":
				s = tanh(s)
			elif act == "relu":
				s = maxf(0.0, s)
			elif act == "clamp":
				s = clampf(s, -1.0, 1.0)
			out[i] = s
		x = out
	return x
