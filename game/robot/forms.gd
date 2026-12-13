extends RefCounted

static func make(parent, pos:Vector3, size:Vector3, color:String, kind="box"):
	var node = MeshInstance3D.new()
	if kind=="box":
		node.mesh = BoxMesh.new()
		node.mesh.size = size
	elif kind=="ring":
		node.mesh = TorusMesh.new()
		node.mesh.outer_radius = size.x
		node.mesh.inner_radius = size.y
		node.rotation.x = PI/2
	else:
		node.mesh = CylinderMesh.new()
		node.mesh.top_radius = size.x/2
		node.mesh.bottom_radius = size.z/2
		node.mesh.height = size.y
	var material = StandardMaterial3D.new()
	material.albedo_color = Color(color)
	node.material_override = material
	node.position = pos
	parent.add_child(node)
	return node

static func collider(parent,pos,size):
	var col = CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = size
	col.position = pos
	parent.add_child(col)
	return col
