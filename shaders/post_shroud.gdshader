shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float shroud_amount : hint_range(0.0, 1.0) = 0.0;
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float film_grain : hint_range(0.0, 0.08) = 0.022;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center = uv - 0.5;
	float r2 = dot(center, center);

	// Subtle anamorphic chromatic aberration + brownout glitch
	float ca = 0.0012 + glitch_amount * 0.006 + shroud_amount * 0.002;
	if (glitch_amount > 0.01) {
		float band = floor(uv.y * 42.0);
		float jitter = (hash12(vec2(band, floor(TIME * 24.0))) - 0.5) * 0.025 * glitch_amount;
		uv.x = clamp(uv.x + jitter, 0.0, 1.0);
	}

	float cr = texture(SCREEN_TEXTURE, uv + center * ca).r;
	float cg = texture(SCREEN_TEXTURE, uv).g;
	float cb = texture(SCREEN_TEXTURE, uv - center * ca).b;
	vec3 col = vec3(cr, cg, cb);

	// Roger Deakins teal-slate shadows / warm-amber highlights split-tone
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec3 shadow_grade = vec3(0.92, 1.00, 1.07);
	vec3 high_grade = vec3(1.06, 0.99, 0.91);
	col *= mix(shadow_grade, high_grade, smoothstep(0.18, 0.78, luma));

	// HAU Shroud warm amber scanlines
	if (shroud_amount > 0.01) {
		float scan = sin(uv.y * 600.0 + TIME * 4.0) * 0.018 * shroud_amount;
		col += vec3(0.10, 0.06, 0.01) * shroud_amount + scan;
	}

	// Subtle 35mm cinema grain & soft vignette
	float grain = (hash12(uv * 900.0 + fract(TIME * 17.3)) - 0.5) * film_grain;
	col += grain;
	col *= 1.0 - r2 * 0.42;

	COLOR = vec4(col, 1.0);
}
