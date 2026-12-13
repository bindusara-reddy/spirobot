extends Node3D
## Retarget the same FreeCAD parts and two cable channels to a sampled path.
## The solver's bodies retain their original shapes and hinge limits.
const F=preload("res://robot/forms.gd")
var arm
var radius_scale=.47
var subdivisions=2
var override_points=PackedVector3Array()
var plates=[]
var fittings=[]
var lines=[]
var rig=JSON.parse_string(FileAccess.get_file_as_string("res://robot/cad/rig.json"))
var unit=.18
var deck=false

func _ready():
	unit=arm.unit*1.17 if arm else unit
	for i in 22:
		var source=arm.links[i].get_child(1) if arm else null
		if source: source.hide()
		var plate=MeshInstance3D.new()
		plate.mesh=source.mesh if source else load("res://robot/cad/Link%02d.obj"%i)
		var finish=StandardMaterial3D.new()
		finish.albedo_color=Color("ffb329").lerp(Color("e84536"),i/21.)
		finish.metallic=.18
		finish.roughness=.335
		plate.material_override=finish
		plates.append(plate)
		add_child(plate)
		if i<11:
			var boss=F.make(self,Vector3.ZERO,Vector3(.31,.765,.31),"344358","tube")
			var pin=F.make(boss,Vector3.UP*.382,Vector3(.152,.037,.152),"fcde9f","tube")
			fittings.append(boss)
	for j in 2:
		var bundle=MultiMeshInstance3D.new()
		bundle.multimesh=MultiMesh.new()
		bundle.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		var mesh=CylinderMesh.new()
		mesh.radial_segments=7
		mesh.top_radius=.5
		mesh.bottom_radius=.5
		mesh.height=1
		bundle.multimesh.mesh=mesh
		bundle.multimesh.instance_count=22
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color("29223a")
		bundle.material_override=mat
		add_child(bundle)
		lines.append(bundle.multimesh)

func _process(_dt):
	var path=override_points
	if path.size()<2:return
	var lengths=PackedFloat32Array([0.])
	for i in range(1,path.size()):
		lengths.append(lengths[-1]+path[i].distance_to(path[i-1]))
	if lengths[-1]<.001: return
	var previous=path[0]
	var axis=Vector3.BACK
	var cable=[Vector3.ZERO,Vector3.ZERO]
	var idx=1
	for i in 22:
		var z0=rig.pivots[i][2]
		var z1=rig.pivots[i+1][2] if i<21 else rig.length_mm
		var stop=lengths[-1]*z1/rig.length_mm
		while idx<path.size()-1 and lengths[idx]<stop:idx+=1
		var tip=path[idx-1].lerp(path[idx],clampf((stop-lengths[idx-1])/maxf(.00001,lengths[idx]-lengths[idx-1]),0,1))
		var span=tip-previous
		if span.length()<.00001:continue
		var z=span.normalized()
		var x=axis.cross(z)
		if x.length()<.01:x=Vector3.RIGHT.cross(z)
		x=x.normalized()
		axis=z.cross(x).normalized()
		var mm=unit/40.
		var width=unit*pow(rig.q,i)
		var along=span.length()/(z1-z0)
		var basis=Basis(x*mm,axis*mm,z*along)
		plates[i].transform=Transform3D(basis,previous-z*z0*along)
		if i<fittings.size():
			fittings[i].transform=Transform3D(Basis(x,axis,z).scaled(Vector3.ONE*width),previous.lerp(tip,.5))
		for j in 2:
			var end=tip+x*width*.36*rig.q*(-1 if j==0 else 1)
			if i==0:cable[j]=previous+x*width*.36*(-1 if j==0 else 1)
			var delta=end-cable[j]
			var radius=maxf(.003,width*.095)
			var t=Transform3D(Basis(x*radius,delta,-axis*radius),(end+cable[j])*.5)
			lines[j].set_instance_transform(i,t)
			cable[j]=end
		previous=tip
