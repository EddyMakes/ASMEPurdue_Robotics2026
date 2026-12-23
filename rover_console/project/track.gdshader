shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform vec2 area;
uniform float length_m;
uniform bool turn;
float stripe(float d, float w) {
	float edge = max(.001,fwidth(d)*.75);
	return 1.0 - smoothstep(w-edge,w+edge,abs(d));
}
void fragment() {
	vec2 p = (UV-vec2(.5))*area;
	float radius = length(p);
	float across = turn ? radius - .96 : p.x;
	float along = turn ? atan(p.x, -p.y) : -p.y+length_m*.5;
	float width = turn ? .12 : .48;
	float dist = abs(across)-width;
	float inside = turn ? step(along,0.0) : step(0.0,along)*step(along,length_m);
	float band = (1.0-smoothstep(-.005,.005,dist))*inside;
	float edge = stripe(dist,.008)*inside;
	float t = turn ? -along : along;
	float phase = t+abs(across)*.72+.15;
	float feather = clamp(fwidth(phase),.001,.012);
	float arrow = 1.0 - smoothstep(.016-feather,.016+feather,abs(mod(phase,.60)-.30));
	arrow *= (1.0-smoothstep(.082,.092,abs(across))) * inside * smoothstep(.18,.29,turn ? 3.14159-t : length_m-t);
	float cap = length(p-vec2(0.0,turn ? .96 : -length_m*.5));
	float end = max(stripe(cap-.132,.012),stripe(cap,.045));
	float shine = exp(-abs(dist)*16.0) * inside;
	ALBEDO = mix(vec3(.055,.38,.88),vec3(.42,.81,1.0),max(max(arrow,edge),end));
	ALPHA = min(.98, .27*band + .24*shine + .89*edge + .84*arrow + end);
}
