shader_type spatial;
render_mode unshaded,depth_draw_never;
void fragment(){
 ALBEDO=vec3(.041,.017,.047);
 ALPHA=.45*(1.-smoothstep(.09,.5,length(UV-.5)));
}
