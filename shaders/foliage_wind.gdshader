shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float desaturate : hint_range(0.0, 1.0) = 0.28;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.42;
uniform vec2 wind_dir = vec2(0.8, 0.5);
uniform float wind_strength = 1.6;
uniform float sway_amount = 0.18;
uniform float height_anchor = 0.05;
uniform vec3 player_pos = vec3(0.0, -999.0, 0.0);
uniform float player_bend_strength = 0.45;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 d_pl = world_pos.xz - player_pos.xz;
	float dist2 = dot(d_pl, d_pl);
	if (dist2 < 1225.0) {
		float h_weight = clamp((VERTEX.y - height_anchor) * 0.65, 0.0, 2.2);

		// Organic wind wave rippling across terrain
		float phase = TIME * (1.6 + wind_strength * 0.45) + world_pos.x * 0.37 + world_pos.z * 0.29;
		float gust = sin(phase) * 0.65 + cos(phase * 1.9 + world_pos.z * 0.2) * 0.35;
		vec2 dir = normalize(wind_dir + vec2(0.001, 0.0));
		float disp = gust * sway_amount * (0.45 + wind_strength * 0.28) * h_weight;
		VERTEX.x += dir.x * disp;
		VERTEX.z += dir.y * disp;

		// Interactive grass/bush bending when player walks close
		if (player_bend_strength > 0.01 && dist2 < 3.42) {
			float dist = sqrt(dist2);
			float dy = abs(world_pos.y - player_pos.y);
			if (dy < 2.2) {
				float push = (1.0 - dist / 1.85);
				push = push * push * player_bend_strength * clamp(VERTEX.y * 1.1, 0.0, 1.2);
				vec2 push_dir = dist > 0.01 ? (d_pl / dist) : vec2(1.0, 0.0);
				VERTEX.x += push_dir.x * push;
				VERTEX.z += push_dir.y * push;
				VERTEX.y -= push * 0.28;
			}
		}
	}
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 graded = mix(tex.rgb, vec3(lum), desaturate) * albedo_tint.rgb;
	ALPHA = tex.a * albedo_tint.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ALBEDO = graded;
	ROUGHNESS = 0.86;
	SPECULAR = 0.14;
	BACKLIGHT = graded * 0.22;
}
