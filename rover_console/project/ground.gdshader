shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid(vec2 uv) {
	vec2 dd = fwidth(uv);
	vec2 line = abs(fract(uv + 0.5) - 0.5) / max(dd, vec2(0.0001));
	return (1.0 - min(min(line.x, line.y), 1.0)) * (1.0 - smoothstep(0.08,0.4,length(dd)));
}

void fragment() {
	float d = length(CAMERA_POSITION_WORLD.xz - pos.xz) / max(CAMERA_POSITION_WORLD.y, 1.0);
	float fade = 1.0 - smoothstep(0.4, 5.0, d);
	vec3 floor_color = mix(vec3(0.066,0.078,0.098),vec3(.157,.169,.19),fade);
	vec2 p = abs(fract(pos.xz+0.5)-0.5);
	float plus = 1.0 - smoothstep(0.0,.003, min(p.x,p.y) + max(max(p.x,p.y)-0.023,0.0));
	ALBEDO = floor_color + (.058*grid(pos.xz*4.0) + .088*grid(pos.xz) + .14*plus)*fade;
}
