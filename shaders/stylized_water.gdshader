shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.16, 0.62, 0.68, 0.80);
uniform vec4 deep_color : source_color = vec4(0.06, 0.28, 0.42, 0.90);
uniform vec4 foam_color : source_color = vec4(0.84, 0.95, 0.98, 0.85);
uniform vec2 wind_dir = vec2(0.8, 0.5);
uniform float storm_factor : hint_range(0.0, 1.0) = 0.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float spd = mix(1.4, 3.2, storm_factor);
	float amp = mix(0.045, 0.14, storm_factor);
	float w1 = sin(wp.x * 0.45 + TIME * spd + wp.z * 0.25);
	float w2 = cos(wp.z * 0.55 - TIME * (spd * 0.85) + wp.x * 0.20);
	VERTEX.y += (w1 + w2) * amp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 dir = normalize(wind_dir + vec2(0.001, 0.0));
	float spd = mix(0.45, 1.25, storm_factor);
	vec2 uv1 = v_world_pos.xz * 0.18 + dir * (TIME * spd);
	vec2 uv2 = v_world_pos.xz * 0.31 - vec2(-dir.y, dir.x) * (TIME * spd * 0.72);

	float n1 = noise2d(uv1);
	float n2 = noise2d(uv2);
	float ripple = (n1 + n2) * 0.5;

	// Analytical ripple normal perturbation for crisp sunlight sparkles
	float eps = 0.08;
	float nx = noise2d(uv1 + vec2(eps, 0.0)) - n1;
	float nz = noise2d(uv2 + vec2(0.0, eps)) - n2;
	float bump_str = mix(0.26, 0.52, storm_factor);
	NORMAL = normalize(NORMAL + TANGENT * (nx * bump_str) + BINORMAL * (nz * bump_str));

	// Fresnel sky reflection
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	vec3 water_col = mix(shallow_color.rgb, deep_color.rgb, clamp(ripple * 0.75 + 0.15, 0.0, 1.0));
	vec3 sky_tint = mix(vec3(0.56, 0.78, 0.92), vec3(0.14, 0.22, 0.36), night_factor);
	water_col = mix(water_col, sky_tint, fresnel * 0.58);

	// Sparkling wave crests & foam
	float foam_thresh = mix(0.76, 0.62, storm_factor);
	float foam = smoothstep(foam_thresh, foam_thresh + 0.14, ripple);
	water_col = mix(water_col, foam_color.rgb * mix(1.0, 0.45, night_factor), foam * 0.62);

	ALBEDO = water_col;
	ALPHA = mix(shallow_color.a, 0.94, fresnel * 0.5 + foam * 0.3);
	ROUGHNESS = mix(0.08, 0.22, storm_factor);
	SPECULAR = 0.85;
	METALLIC = 0.10;
	EMISSION = water_col * mix(0.14, 0.24, night_factor);
}
