shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene:hint_screen_texture,filter_linear,repeat_disable;
float grain(vec2 p) {
 vec3 t=fract(p.xyx*vec3(.1031,.1030,.0973));
 t+=dot(t,t.yzx+33.33);
 return fract((t.x+t.y)*t.z);
}
vec3 sample_at(vec2 uv){
 return textureLod(scene,uv,0.).rgb;
}
void fragment(){
 vec2 p=FRAGCOORD.xy;
 vec2 uv=SCREEN_UV;
 float rough=grain(floor(p));
 float tooth=grain(floor(p*.47));
 vec2 dx=vec2(SCREEN_PIXEL_SIZE.x,0.)*(1.+.4*tooth);
 vec2 dy=vec2(0.,SCREEN_PIXEL_SIZE.y)*(1.+.4*tooth);
 vec3 c=sample_at(uv);
 vec3 diff=4.*c-sample_at(uv+dx)-sample_at(uv-dx)-sample_at(uv+dy)-sample_at(uv-dy);
 float edge=smoothstep(.19,.97,length(diff))*.50;
 float l=dot(c,vec3(.29,.59,.12));
 vec3 ink=vec3(.044,.097,.176);
 vec3 cream=vec3(1.,.91,.73);
 vec3 plate=mix(ink,cream,l)+(c-vec3(l))*vec3(1.19,1.04,.91);
 plate+=.044*(smoothstep(.44,.5,fract(l*5.))-.5);
 float dots=sin(p.x*1.44+p.y*.82)*sin(p.y*1.44-p.x*.82);
 plate-=smoothstep(.48,.74,dots)*.032*(1.-l);
 plate=mix(plate,ink,edge);
 plate+=.032*(rough-.5)+.022*(tooth-.5);
 vec2 corner=(uv-.5)*vec2(1.1,1.);
 plate*=1.09-.39*dot(corner,corner);
 COLOR=vec4(plate,1.);
}
