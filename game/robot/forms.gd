extends RefCounted

static func make(parent, pos:Vector3, size:Vector3, color:String, kind="box"):
	var node = MeshInstance3D.new()
	if kind=="box":
		node.mesh = soft_box(size)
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

static var cache = {}
static func soft_box(size:Vector3):
	if cache.has(size): return cache[size]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half=size*.5
	var r=minf(.038,minf(half.x,minf(half.y,half.z))*.55)
	var inner=half-Vector3.ONE*r
	for axis in 3:
		var u=(axis+1)%3
		var v=(axis+2)%3
		for sg in [-1,1]:
			var xs=[-half[u],-inner[u],inner[u],half[u]]
			var ys=[-half[v],-inner[v],inner[v],half[v]]
			for i in 3:
				for j in 3:
					for d in [0,2,3,0,3,1]:
						var p=Vector3.ZERO
						p[axis]=sg*half[axis]
						p[u]=sg*xs[i+(d%2)]
						p[v]=ys[j+(d>>1)]
						var q=p.clamp(-inner,inner)
						var normal=(p-q).normalized()
						st.set_normal(normal)
						st.add_vertex(q+normal*r)
	st.index()
	cache[size]=st.commit()
	return cache[size]

static func decorate(root):
	for m in root.find_children("*","MeshInstance3D",true,false):
		if not m.material_override is StandardMaterial3D: continue
		var mat=m.material_override
		var color=mat.albedo_color
		var hex=color.to_html(false)
		var finish=0
		if hex in ["874731","974a2b","d8985e","bf8053","b97646","efb772","b3623c","d88a40","fed794","ddbd93","b58259","b3754a","ffdfab"]:
			finish=1
		elif hex in ["244366","304d71","507395","9b4526","162b47","cc2438","234366","243455"]:
			finish=2
		elif hex in ["ffb22b","ffba45","fc6b34","df4825","f7b63b","587480","ffce81","91adbc","d73c37","eb9d4d","ff760a","d6e5ef","419ed0"]:
			finish=3
		if finish==0: continue
		var paint=ShaderMaterial.new()
		paint.shader=preload("res://story/surfaces.gdshader")
		paint.set_shader_parameter("dye",color)
		paint.set_shader_parameter("finish",finish)
		m.material_override=paint
