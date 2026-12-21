shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float sea_level = 0.0;
uniform float detail_scale = 0.42;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform int quality_level : hint_range(0, 3) = 1;

uniform sampler2D tex_grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_grass_nrr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_soil_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_soil_nrr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_road_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_road_nrr : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rock_nrr : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_color;
varying vec2 v_splat;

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
	float v = 0.55 * value_noise(p);
	v += 0.30 * value_noise(p * 2.13 + vec2(17.1, 9.2));
	if (quality_level >= 2) {
		v += 0.15 * value_noise(p * 4.47 + vec2(5.4, 31.7));
	} else {
		v /= 0.85;
	}
	return v;
}

vec2 rotate_uv(vec2 uv, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec2(uv.x * c - uv.y * s, uv.x * s + uv.y * c);
}

vec3 unpack_tangent_nrm(vec2 rg, float strength) {
	vec2 xy = (rg * 2.0 - 1.0) * strength;
	float z = sqrt(max(0.02, 1.0 - clamp(dot(xy, xy), 0.0, 0.98)));
	return normalize(vec3(xy.x, xy.y, z));
}

// Anti-tiled dual-octave ground sample (single-octave on quality_level 0 for mobile speed)
void sample_ground_layer(
	sampler2D alb_tex,
	sampler2D nrr_tex,
	vec2 xz,
	float scale_uv,
	float blend_n,
	float nrm_str,
	bool dual_octave,
	out vec3 out_alb,
	out vec3 out_wnrm,
	out float out_h,
	out float out_rgh
) {
	vec2 uv1 = xz * scale_uv;
	vec3 a1 = texture(alb_tex, uv1).rgb;
	vec4 nr1 = texture(nrr_tex, uv1);

	if (dual_octave) {
		vec2 uv2 = rotate_uv(xz * (scale_uv * 0.57) + vec2(13.7, 29.1), 0.68);
		vec3 a2 = texture(alb_tex, uv2).rgb;
		vec4 nr2 = texture(nrr_tex, uv2);
		out_alb = mix(a1, a2, blend_n);
		vec4 nr = mix(nr1, nr2, blend_n);
		vec3 tn = unpack_tangent_nrm(nr.rg, nrm_str);
		out_wnrm = normalize(vec3(tn.x, tn.z, tn.y));
		out_h = nr.b;
		out_rgh = nr.a;
	} else {
		out_alb = a1;
		vec3 tn = unpack_tangent_nrm(nr1.rg, nrm_str);
		out_wnrm = normalize(vec3(tn.x, tn.z, tn.y));
		out_h = nr1.b;
		out_rgh = nr1.a;
	}
}

// World-space triplanar sampling for steep cliffs & rocky slopes (dominant-plane fast path on Low / distant terrain)
void sample_triplanar_rock(
	vec3 wpos,
	vec3 wnrm,
	float scale_uv,
	float nrm_str,
	bool fast_single_plane,
	out vec3 out_alb,
	out vec3 out_wnrm,
	out float out_h,
	out float out_rgh
) {
	if (fast_single_plane) {
		vec3 aw = abs(wnrm);
		vec2 uv_fast = (aw.x > aw.y && aw.x > aw.z) ? wpos.zy * scale_uv : ((aw.z > aw.y) ? wpos.xy * scale_uv : wpos.xz * scale_uv);
		out_alb = texture(tex_rock_alb, uv_fast).rgb;
		vec4 nr = texture(tex_rock_nrr, uv_fast);
		out_h = nr.b;
		out_rgh = nr.a;
		vec3 tn = unpack_tangent_nrm(nr.rg, nrm_str);
		out_wnrm = normalize(vec3(wnrm.x + tn.x * 0.55, wnrm.y, wnrm.z + tn.y * 0.55));
		return;
	}

	vec3 blend = pow(abs(wnrm), vec3(4.5));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec2 uv_x = wpos.zy * scale_uv;
	vec2 uv_y = wpos.xz * scale_uv;
	vec2 uv_z = wpos.xy * scale_uv;

	vec3 ax = texture(tex_rock_alb, uv_x).rgb;
	vec3 ay = texture(tex_rock_alb, uv_y).rgb;
	vec3 az = texture(tex_rock_alb, uv_z).rgb;
	out_alb = ax * blend.x + ay * blend.y + az * blend.z;

	vec4 nrx = texture(tex_rock_nrr, uv_x);
	vec4 nry = texture(tex_rock_nrr, uv_y);
	vec4 nrz = texture(tex_rock_nrr, uv_z);
	out_h = nrx.b * blend.x + nry.b * blend.y + nrz.b * blend.z;
	out_rgh = nrx.a * blend.x + nry.a * blend.y + nrz.a * blend.z;

	vec3 tnx = unpack_tangent_nrm(nrx.rg, nrm_str);
	vec3 tny = unpack_tangent_nrm(nry.rg, nrm_str);
	vec3 tnz = unpack_tangent_nrm(nrz.rg, nrm_str);

	vec3 nx_w = vec3(wnrm.x, tnx.y, tnx.x);
	vec3 ny_w = vec3(tny.x, wnrm.y, tny.y);
	vec3 nz_w = vec3(tnz.x, tnz.y, wnrm.z);
	out_wnrm = normalize(nx_w * blend.x + ny_w * blend.y + nz_w * blend.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
	v_splat = UV2;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	vec3 wn = normalize(v_world_normal);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	bool far_lod = cam_dist > ((quality_level == 0) ? 28.0 : 46.0);

	float macro_n = fbm2(xz * (detail_scale * 0.20));
	float patch_n = (quality_level >= 1 && !far_lod) ? fbm2(xz * (detail_scale * 0.62) + vec2(41.2, 19.8)) : macro_n;
	float anti_tile = smoothstep(0.24, 0.76, macro_n);

	float road_v = clamp(v_splat.x, 0.0, 1.0);
	float soil_v = clamp(v_splat.y, 0.0, 1.0);
	float moss_v = clamp(v_color.a, 0.0, 1.0);

	vec3 g_alb, g_nrm;
	float g_h, g_rgh;
	sample_ground_layer(tex_grass_alb, tex_grass_nrr, xz, 0.28, anti_tile, 0.85, quality_level >= 1 && !far_lod, g_alb, g_nrm, g_h, g_rgh);

	vec3 flat_alb = g_alb;
	vec3 flat_nrm = g_nrm;
	float flat_h = g_h;
	float flat_rgh = g_rgh;
	float h_gs = 0.0;

	// Conditional soil sampling (skips 2-4 texture fetches when grass dominates cleanly)
	float soil_blend = clamp(soil_v * 0.85 + (1.0 - patch_n) * 0.32 - 0.10, 0.0, 1.0);
	if (soil_blend > 0.06) {
		vec3 s_alb, s_nrm;
		float s_h, s_rgh;
		sample_ground_layer(tex_soil_alb, tex_soil_nrr, xz, 0.26, anti_tile, 0.88, quality_level >= 2 && !far_lod, s_alb, s_nrm, s_h, s_rgh);
		h_gs = clamp((s_h - g_h) * 0.55 + (soil_blend - 0.5) * 1.45 + 0.5, 0.0, 1.0);
		h_gs = smoothstep(0.18, 0.82, h_gs);
		flat_alb = mix(g_alb, s_alb, h_gs);
		flat_nrm = normalize(mix(g_nrm, s_nrm, h_gs));
		flat_h = mix(g_h, s_h, h_gs);
		flat_rgh = mix(g_rgh, s_rgh, h_gs);
	}

	// Subtle moss tinting in damp hollows / forest shade
	vec3 moss_tint = vec3(0.76, 0.86, 0.70);
	flat_alb = mix(flat_alb, flat_alb * moss_tint + vec3(0.015, 0.025, 0.010), moss_v * 0.45 * (1.0 - h_gs * 0.4));

	// Conditional road sampling (skips 2-4 texture fetches across 90%+ of open world)
	float h_rd = 0.0;
	if (road_v > 0.02) {
		vec3 d_alb, d_nrm;
		float d_h, d_rgh;
		sample_ground_layer(tex_road_alb, tex_road_nrr, xz, 0.30, anti_tile * 0.75, 0.92, quality_level >= 2 && !far_lod, d_alb, d_nrm, d_h, d_rgh);
		float road_edge = road_v + (patch_n - 0.5) * 0.24 * smoothstep(0.02, 0.45, road_v) * (1.0 - smoothstep(0.65, 0.98, road_v));
		h_rd = clamp((d_h - flat_h) * 0.42 + (road_edge - 0.44) * 2.1 + 0.5, 0.0, 1.0);
		h_rd = smoothstep(0.16, 0.84, h_rd) * smoothstep(0.02, 0.14, road_v);
		flat_alb = mix(flat_alb, d_alb, h_rd);
		flat_nrm = normalize(mix(flat_nrm, d_nrm, h_rd));
		flat_h = mix(flat_h, d_h, h_rd);
		flat_rgh = mix(flat_rgh, d_rgh, h_rd);
	}

	// Apply subtle desaturated biome tint from vertex color (dampened on roads so trails stay legible)
	vec3 biome_tint = clamp(v_color.rgb, vec3(0.50), vec3(1.35));
	flat_alb *= mix(biome_tint, vec3(1.0), h_rd * 0.68);

	// Triplanar Cliff Rock on steep slopes & upper mountain strata (suppressed slightly on graded mountain roads)
	float slope = clamp(1.0 - wn.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.18, 0.42, slope + (patch_n - 0.5) * 0.10);
	float mtn_rock = smoothstep(12.5, 20.5, v_world_pos.y) * smoothstep(0.24, 0.66, patch_n) * 0.78;
	rock_mask = clamp(max(rock_mask, mtn_rock) * (1.0 - h_rd * 0.65), 0.0, 1.0);

	vec3 col = flat_alb;
	vec3 final_wnrm = normalize(vec3(wn.x + flat_nrm.x * 0.55, wn.y, wn.z + flat_nrm.z * 0.55));
	float rough = flat_rgh;
	float ao_val = mix(0.84, 1.04, flat_h);

	if (rock_mask > 0.02) {
		vec3 r_alb, r_nrm;
		float r_h, r_rgh;
		sample_triplanar_rock(v_world_pos, wn, 0.18, 0.95, quality_level == 0 || far_lod, r_alb, r_nrm, r_h, r_rgh);
		r_alb *= mix(vec3(0.88, 0.90, 0.94), vec3(1.06, 1.02, 0.98), macro_n);

		float h_rk = clamp((r_h - flat_h) * 0.48 + (rock_mask - 0.5) * 1.8 + 0.5, 0.0, 1.0);
		h_rk = smoothstep(0.15, 0.85, h_rk) * smoothstep(0.02, 0.18, rock_mask);

		col = mix(col, r_alb, h_rk);
		final_wnrm = normalize(mix(final_wnrm, r_nrm, h_rk));
		rough = mix(rough, r_rgh, h_rk);
		ao_val = mix(ao_val, mix(0.76, 1.05, r_h), h_rk);
	}

	// Alpine snow on high mountain peaks & upper gentle ridges (independent of rock_mask so flat peaks stay snow-capped)
	float snow_m = smoothstep(22.5, 31.0, v_world_pos.y + (macro_n - 0.5) * 3.0) * smoothstep(0.42, 0.14, slope);
	if (snow_m > 0.01) {
		col = mix(col, vec3(0.84, 0.88, 0.92), snow_m * 0.85);
		rough = mix(rough, 0.72, snow_m * 0.75);
	}

	col *= mix(0.88, 1.12, macro_n) * ao_val;

	float shore_wet = 1.0 - smoothstep(sea_level - 0.15, sea_level + 0.90, v_world_pos.y);
	float wetness = clamp(max(shore_wet * 0.84, rain_wetness * 0.82), 0.0, 1.0);
	col *= mix(1.0, 0.68, wetness);

	if (v_world_pos.y < sea_level) {
		float sub_d = clamp((sea_level - v_world_pos.y) / 3.8, 0.0, 1.0);
		col = mix(col, col * vec3(0.52, 0.72, 0.78), sub_d * 0.58);
		if (quality_level >= 1) {
			float c1 = value_noise(xz * 0.62 + vec2(TIME * 0.32, TIME * 0.21));
			float c2 = value_noise(xz * 0.78 - vec2(TIME * 0.24, TIME * 0.35));
			float caustic = (1.0 - smoothstep(0.02, 0.16, abs(c1 - c2))) * (1.0 - sub_d) * (1.0 - night_factor * 0.85);
			col += vec3(0.20, 0.36, 0.38) * caustic * 0.28;
		}
	}

	rough = mix(rough, 0.26, wetness);

	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(final_wnrm, 0.0)).xyz);
	ROUGHNESS = clamp(rough, 0.18, 0.96);
	SPECULAR = mix(0.18, 0.56, wetness);
	METALLIC = 0.0;
}
