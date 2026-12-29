shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec4 color_bark : hint_color = vec4(0.32, 0.22, 0.16, 1.0);
uniform vec4 color_foliage : hint_color = vec4(0.15, 0.35, 0.15, 1.0);
uniform float noise_scale : hint_range(0, 10) = 2.0;
uniform float noise_amount : hint_range(0, 1) = 0.15;

varying float height_v;
varying vec3 normal_v;

void vertex() {
	height_v = VERTEX.y;
	normal_v = NORMAL;
}

void fragment() {
	// Simple procedural noise using sine waves (no texture needed)
	float n = sin(VERTEX.x * noise_scale) * cos(VERTEX.z * noise_scale) +
			  sin(VERTEX.z * noise_scale * 1.7) * cos(VERTEX.x * noise_scale * 1.3);
	n = fract(n * 0.5 + 0.5);

	// Determine if this is bark or foliage based on normal direction and height
	// Bark is mostly vertical (normal points horizontally), foliage is more varied
	float is_bark = 1.0 - abs(normal_v.y);
	is_bark = smoothstep(0.3, 0.9, is_bark);

	vec3 bark_color = color_bark.rgb;
	bark_color += vec3(0.1, 0.08, 0.06) * n * noise_amount;
	// Darken bark at bottom
	bark_color *= mix(0.6, 1.0, smoothstep(0.0, 2.0, height_v));

	vec3 foliage_color = color_foliage.rgb;
	foliage_color += vec3(0.1, 0.15, 0.08) * n * noise_amount;
	// Lighter at top
	foliage_color *= mix(0.8, 1.2, smoothstep(2.0, 6.0, height_v));

	vec3 albedo = mix(bark_color, foliage_color, 1.0 - is_bark);

	ALBEDO = albedo;
	ALPHA = 1.0;
}
