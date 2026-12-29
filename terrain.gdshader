shader_type spatial;
render_mode cull_disabled, depth_draw_alpha_prepass, shadows_enabled;

varying float height_v;

uniform vec4 color_water : hint_color = vec4(0.08, 0.30, 0.60, 1.0);
uniform vec4 color_shallow : hint_color = vec4(0.20, 0.55, 0.35, 1.0);
uniform vec4 color_grass : hint_color = vec4(0.30, 0.65, 0.25, 1.0);
uniform vec4 color_dirt : hint_color = vec4(0.45, 0.40, 0.30, 1.0);
uniform vec4 color_rock : hint_color = vec4(0.55, 0.55, 0.50, 1.0);
uniform vec4 color_snow : hint_color = vec4(0.90, 0.90, 0.88, 1.0);

void vertex() {
	height_v = VERTEX.y;
}

void fragment() {
	float h = height_v;
	vec3 albedo = vec3(0.30, 0.65, 0.25);
	float roughness = 0.9;
	float metallic = 0.0;

	if (h < 0.2) {
		// Deep water
		albedo = color_water.rgb;
		roughness = 0.1;
		metallic = 0.05;
	} else if (h < 0.8) {
		// Shallow water / sand
		albedo = mix(color_water.rgb, color_shallow.rgb, smoothstep(0.2, 0.8, h));
		roughness = 0.8;
	} else if (h < 2.2) {
		// Grass
		albedo = mix(color_shallow.rgb, color_grass.rgb, smoothstep(0.8, 2.2, h));
		roughness = 0.95;
	} else if (h < 5.0) {
		// Dirt / rock transition
		albedo = mix(color_grass.rgb, color_rock.rgb, smoothstep(2.2, 5.0, h));
		roughness = 0.9;
	} else if (h < 9.0) {
		// Rock
		albedo = color_rock.rgb;
		roughness = 0.85;
	} else {
		// Snow
		albedo = color_snow.rgb;
		roughness = 0.7;
	}

	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	AMBIENT_OCCLUSTER = 1.0;

	// Subtle height-based emission for snow glint
	if (h > 9.0) {
		EMISSION = vec3(0.02, 0.02, 0.03);
	}
}
