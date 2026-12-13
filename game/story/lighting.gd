extends RefCounted
const F=preload("res://robot/forms.gd")
static func setup(g):
	var sun=g.get_node("Sun")
	sun.rotation_degrees=Vector3(-46,-46,0)
	sun.light_color=Color("fff1d6")
	sun.light_energy=1.18
	sun.shadow_blur=2.4
	sun.directional_shadow_max_distance=15
	sun.shadow_opacity=.72
	var env=g.cam.environment
	env.ambient_light_color=Color("cedefc")
	env.ambient_light_energy=.51
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.77
	env.tonemap_white=5.2
	env.ssao_enabled=true
	env.ssao_radius=.48
	env.ssao_intensity=3.1
	env.ssao_light_affect=.52
	env.ssao_detail=1.35
	env.adjustment_enabled=true
	env.adjustment_saturation=.95
	env.adjustment_contrast=1.04
	for i in 2:
		var light=OmniLight3D.new()
		light.position=Vector3(-2.45,2.27,.14) if i==0 else Vector3(1.21,2.74,-.91)
		light.omni_range=4.3
		light.light_color=Color("ffc387" if i==0 else "c1eaff")
		light.light_energy=.64 if i==0 else .78
		g.add_child(light)
	F.decorate(g.room)
	F.decorate(g.actor)
	var paper=ColorRect.new()
	paper.size=Vector2(1152,720)
	paper.z_index=-5
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.material=ShaderMaterial.new()
	paper.material.shader=preload("res://story/print.gdshader")
	g.add_child(paper)
