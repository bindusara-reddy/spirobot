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

static func oval(parent,pos,size,c):
	var n = make(parent,pos,Vector3.ONE,c)
	n.mesh = SphereMesh.new()
	n.scale = size
	return n

static func turned(parent,pos,profile,c,depth=1.0):
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(1,profile.size()):
		for k in 32:
			for ij in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var a = TAU*(k+ij.x)/32
				var p = profile[j-1+int(ij.y)]
				st.add_vertex(Vector3(cos(a)*p[0],p[1],sin(a)*p[0]*depth))
	st.generate_normals()
	var n = make(parent,pos,Vector3.ONE,c)
	n.mesh = st.commit()
	n.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	return n
