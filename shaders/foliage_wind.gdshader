shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.42;
uniform vec2 wind_dir = vec2(0.8, 0.5);
uniform float wind_strength = 1.6;
uniform float sway_amount = 0.18;
uniform float height_anchor = 0.05;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_weight = clamp((VERTEX.y - height_anchor) * 0.65, 0.0, 2.2);
	float phase = TIME * (1.6 + wind_strength * 0.45) + world_pos.x * 0.37 + world_pos.z * 0.29;
	float gust = sin(phase) * 0.65 + cos(phase * 1.9 + world_pos.z * 0.2) * 0.35;
	vec2 dir = normalize(wind_dir + vec2(0.001, 0.0));
	float disp = gust * sway_amount * (0.45 + wind_strength * 0.28) * h_weight;
	VERTEX.x += dir.x * disp;
	VERTEX.z += dir.y * disp;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV) * albedo_tint;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ALBEDO = tex.rgb;
	ROUGHNESS = 0.84;
	SPECULAR = 0.18;
	BACKLIGHT = tex.rgb * 0.28;
}
