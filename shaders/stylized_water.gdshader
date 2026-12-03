shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.16, 0.56, 0.54, 0.46);
uniform vec4 mid_color : source_color = vec4(0.08, 0.40, 0.48, 0.78);
uniform vec4 deep_color : source_color = vec4(0.04, 0.20, 0.34, 0.92);
uniform vec4 foam_color : source_color = vec4(0.86, 0.93, 0.95, 0.72);

uniform vec2 wind_dir = vec2(0.8, 0.5);
uniform float storm_factor : hint_range(0.0, 1.0) = 0.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float transparency_scale : hint_range(0.3, 1.3) = 1.0;
uniform int quality_level : hint_range(0, 3) = 1;

uniform vec3 sun_dir = vec3(-0.45, -0.75, -0.48);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.84);
uniform vec3 sky_horizon_color : source_color = vec3(0.66, 0.80, 0.88);
uniform vec3 sky_top_color : source_color = vec3(0.24, 0.50, 0.84);

uniform vec3 player_pos = vec3(0.0, -999.0, 0.0);
uniform float player_ripple : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec4 v_water_data; // r=depth_norm, g=shore_prox, b=river_mask, a=wave_damp
varying vec2 v_flow_dir;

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
	v_water_data = COLOR;
	vec2 raw_flow = UV2;
	float flen = length(raw_flow);
	v_flow_dir = (flen > 0.01) ? (raw_flow / flen) : normalize(wind_dir + vec2(0.001, 0.0));

	float river_m = COLOR.b;
	float wave_damp = COLOR.a;
	vec2 wdir = normalize(wind_dir + vec2(0.001, 0.0));

	// Gentle lake swells vs lively directional river waves (seamless in world-space XZ)
	float spd_lake = mix(1.15, 2.55, storm_factor);
	float amp_lake = mix(0.032, 0.095, storm_factor);
	float ph1 = dot(wp.xz, wdir) * 0.42 + TIME * spd_lake;
	float ph2 = dot(wp.xz, vec2(-wdir.y, wdir.x)) * 0.56 - TIME * (spd_lake * 0.82);
	float lake_h = (sin(ph1) * 0.62 + cos(ph2) * 0.38) * amp_lake;

	float ph_r = dot(wp.xz, v_flow_dir) * 0.85 - TIME * mix(2.4, 3.8, storm_factor);
	float river_h = sin(ph_r) * mix(0.020, 0.050, storm_factor);

	float h_off = mix(lake_h, river_h, river_m * 0.72) * wave_damp;
	VERTEX.y += h_off;

	// Analytical gentle slope normal from primary wave derivatives
	float dh_dx = (cos(ph1) * wdir.x * 0.42 * 0.62 - sin(ph2) * (-wdir.y) * 0.56 * 0.38) * amp_lake * wave_damp;
	float dh_dz = (cos(ph1) * wdir.y * 0.42 * 0.62 - sin(ph2) * (wdir.x) * 0.56 * 0.38) * amp_lake * wave_damp;
	NORMAL = normalize(vec3(-dh_dx * 2.2, 1.0, -dh_dz * 2.2));

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float depth_n = clamp(v_water_data.r, 0.0, 1.0);
	float shore_p = clamp(v_water_data.g, 0.0, 1.0);
	float river_m = clamp(v_water_data.b, 0.0, 1.0);

	vec2 wdir = normalize(wind_dir + vec2(0.001, 0.0));
	vec2 fdir = normalize(v_flow_dir + vec2(0.001, 0.0));
	vec2 fperp = vec2(-fdir.y, fdir.x);

	// Distinct animation for Rivers (directional current flow) vs Lakes (calm gentle ripples)
	float lake_spd = mix(0.22, 0.62, storm_factor);
	vec2 l_uv1 = v_world_pos.xz * 0.24 + wdir * (TIME * lake_spd);
	vec2 l_uv2 = v_world_pos.xz * 0.41 - vec2(-wdir.y, wdir.x) * (TIME * lake_spd * 0.75);

	float river_spd = mix(0.85, 1.45, storm_factor);
	vec2 r_uv1 = vec2(dot(v_world_pos.xz, fperp) * 0.52, dot(v_world_pos.xz, fdir) * 0.26 - TIME * river_spd);
	vec2 r_uv2 = vec2(dot(v_world_pos.xz, fperp) * 0.85 + 3.1, dot(v_world_pos.xz, fdir) * 0.44 - TIME * (river_spd * 1.28));

	float n_lake1 = noise2d(l_uv1);
	float n_river1 = noise2d(r_uv1);
	float n1 = mix(n_lake1, n_river1, river_m);

	float n2 = n1;
	float nx = 0.0;
	float nz = 0.0;
	float eps = 0.14;

	if (quality_level >= 1) {
		float n_lake2 = noise2d(l_uv2);
		float n_river2 = noise2d(r_uv2);
		n2 = mix(n_lake2, n_river2, river_m);
		float nl_x = noise2d(l_uv1 + vec2(eps, 0.0)) - n_lake1;
		float nl_z = noise2d(l_uv2 + vec2(0.0, eps)) - n_lake2;
		float nr_x = noise2d(r_uv1 + vec2(eps, 0.0)) - n_river1;
		float nr_z = noise2d(r_uv2 + vec2(0.0, eps)) - n_river2;
		nx = mix(nl_x, nr_x, river_m);
		nz = mix(nl_z, nr_z, river_m);
	} else {
		// Ultra-fast Android Low normal perturbation (2 extra taps total)
		nx = noise2d(l_uv1 + vec2(eps, 0.0)) - n_lake1;
		nz = noise2d(l_uv1 + vec2(0.0, eps)) - n_lake1;
	}

	// Extra fine micro-ripple detail on PC High / Ultra
	if (quality_level >= 2) {
		vec2 micro_uv = v_world_pos.xz * 1.05 + mix(wdir, fdir, river_m) * (TIME * mix(0.45, 1.05, river_m));
		float nm = noise2d(micro_uv);
		nx += (noise2d(micro_uv + vec2(0.18, 0.0)) - nm) * 0.42;
		nz += (noise2d(micro_uv + vec2(0.0, 0.18)) - nm) * 0.42;
	}

	// Interactive concentric player wake ripples when wading or swimming
	float wake_ring = 0.0;
	if (player_ripple > 0.02) {
		vec2 d_pl = v_world_pos.xz - player_pos.xz;
		float dist_pl = length(d_pl);
		if (dist_pl < 3.4) {
			float fade = (1.0 - dist_pl / 3.4);
			fade = fade * fade * player_ripple;
			float wave_r = sin(dist_pl * 9.5 - TIME * 6.2);
			vec2 dir_pl = d_pl / max(dist_pl, 0.05);
			nx += dir_pl.x * wave_r * fade * 0.35;
			nz += dir_pl.y * wave_r * fade * 0.35;
			wake_ring = smoothstep(0.45, 0.92, wave_r) * fade * 0.45;
		}
	}

	float bump_str = mix(0.24, 0.42, storm_factor) * mix(0.75, 1.15, float(quality_level) / 3.0);
	vec3 perturbed_n = normalize(NORMAL + TANGENT * (nx * bump_str) + BINORMAL * (nz * bump_str));
	NORMAL = perturbed_n;

	// Natural blue-green depth-based Beer-Lambert color gradient
	vec3 base_col = mix(shallow_color.rgb, mid_color.rgb, smoothstep(0.0, 0.38, depth_n));
	base_col = mix(base_col, deep_color.rgb, smoothstep(0.32, 0.95, depth_n));
	// Slightly cooler, livelier teal tone in flowing rivers
	base_col = mix(base_col, base_col * vec3(0.92, 1.04, 1.03), river_m * 0.45);
	// Darken naturally at night and under heavy storm clouds
	base_col *= mix(1.0, 0.42, night_factor);
	base_col = mix(base_col, base_col * vec3(0.78, 0.84, 0.88), storm_factor * 0.45);

	// Subtle shallow water caustics shimmer (visible in clear shallow lakes/rivers during daytime)
	if (quality_level >= 1 && depth_n < 0.65) {
		float c_val = abs(n1 - n2);
		float caustic = (1.0 - smoothstep(0.02, 0.16, c_val)) * (1.0 - smoothstep(0.08, 0.62, depth_n));
		float day_vis = (1.0 - night_factor * 0.85) * (1.0 - storm_factor * 0.60);
		base_col += sun_color * caustic * 0.11 * day_vis;
	}

	// Natural Fresnel reflection synced to live sky horizon & zenith colors
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 3.6);
	vec3 sky_refl = mix(sky_top_color, sky_horizon_color, clamp(fresnel * 1.15 + 0.15, 0.0, 1.0));
	float refl_strength = mix(0.38, 0.56, float(quality_level) / 3.0);
	vec3 water_col = mix(base_col, sky_refl, fresnel * refl_strength);

	// Controlled subtle sun/moon specular highlight (never overly bright or washed out)
	vec3 world_n = normalize(vec3(-nx * bump_str * 1.4, 1.0, -nz * bump_str * 1.4));
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 to_sun = normalize(-sun_dir);
	vec3 half_v = normalize(to_sun + to_cam);
	float spec_pow = mix(72.0, 140.0, clamp(float(quality_level) / 3.0, 0.0, 1.0));
	float sun_spec = pow(max(dot(world_n, half_v), 0.0), spec_pow);
	float glint_mult = mix(0.45, 0.18, storm_factor) * mix(1.0, 0.35, night_factor);
	water_col += sun_color * sun_spec * glint_mult;

	// Simple, natural shoreline-only foam (NO random white blotches in open water!)
	float ripple_mix = (n1 + n2) * 0.5;
	float shore_wave = sin(shore_p * 14.0 - TIME * 2.3 + ripple_mix * 4.0) * 0.5 + 0.5;
	float edge_foam = smoothstep(0.56, 0.94, shore_p) * smoothstep(0.42, 0.82, shore_wave + ripple_mix * 0.32);
	// Very subtle frothy streak along river banks / rapids
	float river_foam = river_m * smoothstep(0.48, 0.88, shore_p) * smoothstep(0.55, 0.86, ripple_mix) * 0.38;
	float total_foam = clamp(edge_foam * 0.56 + river_foam + wake_ring, 0.0, 0.72);
	vec3 lit_foam = foam_color.rgb * mix(1.0, 0.38, night_factor) * mix(1.0, 0.76, storm_factor);
	water_col = mix(water_col, lit_foam, total_foam);

	// Smooth feathered shoreline transparency -> richer opaque depth -> reflective grazing angle
	float shore_feather = smoothstep(0.01, 0.12, depth_n);
	float base_alpha = mix(shallow_color.a, deep_color.a, smoothstep(0.05, 0.72, depth_n));
	float final_alpha = clamp((base_alpha + fresnel * 0.24 + total_foam * 0.26) * shore_feather * transparency_scale, 0.0, 0.94);

	ALBEDO = water_col;
	ALPHA = final_alpha;
	ROUGHNESS = mix(0.11, 0.24, storm_factor) + total_foam * 0.35;
	SPECULAR = 0.62;
	METALLIC = 0.04;
}
