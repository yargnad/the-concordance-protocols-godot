shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float time_scale : hint_range(0.1, 2.0) = 0.65;
uniform float refraction_strength : hint_range(0.0, 0.04) = 0.014;
uniform vec3 glass_tint : source_color = vec3(0.08, 0.13, 0.18);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

vec2 rain_layer(vec2 uv, float t, vec2 grid) {
	vec2 st = uv * grid;
	float col = floor(st.x);
	float speed = 0.28 + hash21(vec2(col, 13.7)) * 0.34;
	// Godot BoxMesh UV.y = 0 at top, 1 at bottom -> subtract t*speed so drops fall DOWNWARD!
	st.y -= t * speed + hash21(vec2(col, 5.1)) * 6.0;
	vec2 id = floor(st);
	vec2 gv = fract(st) - 0.5;
	float n = hash21(id);
	if (n < 0.40) return vec2(0.0);
	float x_off = (n - 0.5) * 0.55 + sin(st.y * 1.5 + n * 6.283) * 0.08;
	// Bead at bottom (gv.y = +0.26), thin wet streak trailing ABOVE it (gv.y < +0.26)
	vec2 d = gv - vec2(x_off, 0.26);
	float drop = smoothstep(0.062, 0.012, length(vec2(d.x * 2.2, d.y * 1.1)));
	float trail = smoothstep(0.022, 0.004, abs(d.x)) * smoothstep(0.26, -0.45, gv.y) * smoothstep(-0.5, -0.15, gv.y) * 0.34;
	float mask = clamp(drop + trail, 0.0, 1.0);
	return vec2(d.x, d.y) * mask;
}

void fragment() {
	float t = TIME * time_scale;
	vec2 r1 = rain_layer(UV, t, vec2(24.0, 5.0));
	vec2 r2 = rain_layer(UV + vec2(0.37, 0.19), t * 0.85, vec2(42.0, 8.0)) * 0.6;
	vec2 offset = (r1 + r2);
	float wet_mask = clamp(length(offset) * 14.0, 0.0, 1.0);

	vec3 bg = textureLod(SCREEN_TEXTURE, SCREEN_UV + offset * refraction_strength, 0.6 - wet_mask * 0.5).rgb;
	vec3 col = mix(bg, glass_tint, 0.16);
	col += vec3(0.45, 0.62, 0.78) * wet_mask * 0.25;
	ALBEDO = col;
	ROUGHNESS = mix(0.18, 0.03, wet_mask);
	METALLIC = 0.05;
	ALPHA = 0.92;
}
