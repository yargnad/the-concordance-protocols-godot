shader_type canvas_item;

// Ang Lee's "Hulk" (2003) Comic-Book / Graphic-Novel Live 3D Panel Shader!
// panel_mode: 0 = Pristine Clinical Past (white-cyan), 1 = Present Focus (crisp noir), 2 = Worn Amber Future
uniform int panel_mode = 1;
uniform float slice_reveal : hint_range(0.0, 1.0) = 1.0;
uniform float slash_flash : hint_range(0.0, 1.0) = 0.0;
uniform float slant : hint_range(-0.18, 0.18) = 0.06;
uniform float ink_border : hint_range(0.0, 0.05) = 0.014;
uniform vec4 border_color : source_color = vec4(0.94, 0.72, 0.43, 1.0);

void fragment() {
	vec2 uv = UV;
	// Angled comic-panel diagonal slice mask
	float skew_x = uv.x + (uv.y - 0.5) * slant;
	float edge_l = smoothstep(0.0, 0.004, skew_x) * step(0.0, skew_x);
	float edge_r = smoothstep(0.0, 0.004, 1.0 - skew_x) * step(skew_x, 1.0);
	float reveal_mask = step(uv.y, slice_reveal + 0.001);

	vec4 src = texture(TEXTURE, uv);
	vec3 col = src.rgb;

	// Subtle comic-book ink edge detection (Sobel luminance) for 3D-to-2D graphic-novel blend!
	vec2 px = TEXTURE_PIXEL_SIZE * 1.4;
	float l_c = dot(col, vec3(0.299, 0.587, 0.114));
	float l_r = dot(texture(TEXTURE, uv + vec2(px.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
	float l_d = dot(texture(TEXTURE, uv + vec2(0.0, px.y)).rgb, vec3(0.299, 0.587, 0.114));
	float ink_edge = smoothstep(0.08, 0.24, abs(l_c - l_r) + abs(l_c - l_d));

	// Subtle graphic-novel halftone dot texture in mid-shadows
	vec2 ht = fract(uv * vec2(180.0, 110.0)) - 0.5;
	float dot_pat = smoothstep(0.38, 0.18, length(ht));
	float shadow_mask = (1.0 - smoothstep(0.12, 0.42, l_c)) * 0.14;

	if (panel_mode == 0) {
		// PANEL I: Pristine clinical white-cyan past ("Gattaca" sterility)
		float gray = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(gray), col, 0.35);
		col = col * vec3(0.94, 1.04, 1.14) + vec3(0.06, 0.09, 0.12);
		col = mix(col, vec3(0.08, 0.14, 0.19), ink_edge * 0.38);
	} else if (panel_mode == 1) {
		// PANEL II: Present Focus (crisp high-contrast Roger Deakins noir + bold ink edges)
		col = pow(max(col, vec3(0.0)), vec3(0.95)) * 1.08;
		col = mix(col, vec3(0.02, 0.03, 0.04), ink_edge * 0.52);
	} else {
		// PANEL III: Worn amber future (sepia grain & graphic-novel ink strokes)
		float gray = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 warm = vec3(gray * 1.18, gray * 0.86, gray * 0.54);
		col = mix(col, warm, 0.72);
		col = mix(col, vec3(0.06, 0.03, 0.01), ink_edge * 0.48);
	}

	col -= vec3(dot_pat * shadow_mask);

	// Diagonal graphic-art slash lens-flare pop on panel entrance!
	float slash_line = abs((uv.x * 0.7 + uv.y * 0.5) - (1.1 - slash_flash * 1.2));
	float flare = smoothstep(0.09, 0.0, slash_line) * slash_flash;
	col += vec3(1.0, 0.88, 0.72) * flare * 0.95;

	// Bold graphic-novel ink frame border
	bool is_border = (skew_x < ink_border || skew_x > 1.0 - ink_border || uv.y < ink_border * 1.4 || uv.y > 1.0 - ink_border * 1.4);
	if (is_border) {
		col = mix(vec3(0.03, 0.04, 0.05), border_color.rgb, 0.65);
	}

	float alpha = edge_l * edge_r * reveal_mask;
	COLOR = vec4(col, alpha);
}
