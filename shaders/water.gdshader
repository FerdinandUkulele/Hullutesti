shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

// Murky bayou water: shallow water is tea-coloured and clear-ish,
// deep water turns dark green. Two scrolling normal maps give ripples.

uniform vec3 shallow_color : source_color = vec3(0.36, 0.38, 0.22);
uniform vec3 deep_color : source_color = vec3(0.05, 0.12, 0.08);
uniform float depth_fade = 3.5;
uniform float edge_foam = 0.35;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float ripple_scale = 0.045;
uniform float ripple_speed = 0.02;
uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * ripple_scale;
	vec3 na = texture(normal_a, uv + vec2(TIME * ripple_speed, TIME * ripple_speed * 0.6)).rgb;
	vec3 nb = texture(normal_b, uv * 1.7 - vec2(TIME * ripple_speed * 0.8, -TIME * ripple_speed * 0.3)).rgb;
	NORMAL_MAP = normalize(mix(na, nb, 0.5));
	NORMAL_MAP_DEPTH = 0.6;

	// water depth behind this pixel
	float d = texture(depth_texture, SCREEN_UV).r;
	vec4 world = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	world.xyz /= world.w;
	float depth = clamp((VERTEX.z - world.z) / depth_fade, 0.0, 1.0);

	vec3 refr = texture(screen_texture, SCREEN_UV + NORMAL_MAP.xy * 0.004).rgb;
	vec3 water = mix(shallow_color, deep_color, depth);
	ALBEDO = mix(refr * shallow_color * 1.6, water, clamp(depth * 1.4, 0.35, 1.0));
	float foam = 1.0 - smoothstep(0.0, edge_foam, depth);
	ALBEDO = mix(ALBEDO, vec3(0.55, 0.55, 0.45), foam * 0.35);
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = 1.0;
}
