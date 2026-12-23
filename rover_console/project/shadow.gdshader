shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
void fragment() {
	vec2 p = (UV - vec2(.5))*vec2(1.28,1.72);
	vec2 q = vec2(abs(p.x)-.385,min(abs(p.y-.014),abs(abs(p.y)-.495)));
	float contact = exp(-dot(q,q)*140.0);
	ALBEDO = vec3(.018,.02,.024);
	ALPHA = min(.9,.72*contact + .82*exp(-dot(p,p)*5.8));
}
