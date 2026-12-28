shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 cone_color : source_color = vec3(1.0, 0.74, 0.42);
uniform float cone_opacity : hint_range(0.0, 1.0) = 0.24;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.1);
	float vert = smoothstep(0.0, 0.40, UV.y) * smoothstep(1.0, 0.86, UV.y);
	float falloff = mix(0.25, 1.0, UV.y * UV.y);
	ALBEDO = cone_color;
	ALPHA = edge * vert * falloff * cone_opacity;
}
