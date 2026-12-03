shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float sea_level = 0.0;
uniform float detail_scale = 0.42;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_color;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.55 * value_noise(p);
	v += 0.30 * value_noise(p * 2.13 + vec2(17.1, 9.2));
	v += 0.15 * value_noise(p * 4.47 + vec2(5.4, 31.7));
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float macro_n = fbm2(xz * (detail_scale * 0.28));
	float micro_n = fbm2(xz * (detail_scale * 2.4));

	// Triplanar-style horizontal cliff strata on steep slopes
	float slope = clamp(1.0 - v_world_normal.y, 0.0, 1.0);
	float strata = value_noise(vec2(v_world_pos.x * 0.25 + v_world_pos.z * 0.25, v_world_pos.y * 1.45));
	float rock_mask = smoothstep(0.18, 0.45, slope);

	vec3 col = v_color.rgb;
	// Organic stylized grass/soil variation on flatter ground
	float ground_mod = mix(0.88, 1.13, macro_n * 0.65 + micro_n * 0.35);
	col *= mix(ground_mod, mix(0.82, 1.12, strata), rock_mask);

	// Shoreline wet sand darkening near water
	float shore_wet = 1.0 - smoothstep(sea_level - 0.1, sea_level + 0.95, v_world_pos.y);
	float wetness = clamp(max(shore_wet * 0.85, rain_wetness * 0.85), 0.0, 1.0);
	col *= mix(1.0, 0.76, wetness);

	// Subtle procedural bump perturbation via dFdx/dFdy-free analytic normal tweak
	float rough = mix(0.92, 0.76, rock_mask);
	rough = mix(rough, 0.28, wetness);

	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.22, 0.62, wetness);
	METALLIC = 0.0;
}
