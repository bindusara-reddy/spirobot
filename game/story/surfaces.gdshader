shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 dye: source_color;
uniform int finish=0;
varying vec3 pos;
varying vec3 obj_n;
float hash(vec2 p) {
	vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p){
	vec2 i=floor(p),t=fract(p); t=t*t*(3.-2.*t);
	return mix(mix(hash(i),hash(i+vec2(1,0)),t.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),t.x),t.y);
}
void vertex(){
	pos=VERTEX;
	obj_n=NORMAL;
}
void fragment(){
	vec3 n=abs(normalize(obj_n));
	vec2 p=(n.z>.52)? pos.xy : ((n.y>.52)?pos.xz:pos.zy);
	float grain=noise2(p*325.);
	float clouds=noise2(p*5.);
	float shift=1.+.035*(grain-.5)+.046*(clouds-.5);
	ROUGHNESS=.74;
	SPECULAR=.28;
	if(finish==1){
		float ripple=noise2(p*vec2(2.1,14.));
		float rings=sin(p.y*161.+ripple*8.+clouds*11.);
		shift+=.072*rings+.14*(ripple-.5)+.083*(noise2(p*vec2(8,216))-.5);
		ROUGHNESS=.48;
	}
	if(finish==2){
		shift+=.05*sin(p.y*197.)*sin(p.x*203.);
		ROUGHNESS=.97;
		RIM=.22; RIM_TINT=.38;
	}
	if(finish==3){
		ROUGHNESS=.24;
		SPECULAR=.54;
	}
	ALBEDO=dye.rgb*shift;
}
