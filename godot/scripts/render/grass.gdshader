shader_type spatial;
render_mode cull_disabled;
// Vegetation that sways in the wind and bends away from the player and enemies.

uniform vec4 pushers[8]; // xyz = position, w = radius
uniform float wind = 0.09;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = UV.y; // 0 at root, 1 at tip
	vec2 offset = vec2(sin(TIME * 1.7 + world.x * 0.8 + world.z * 0.5), cos(TIME * 1.3 + world.z)) * wind * h;
	float flatten = 0.0;
	for (int i = 0; i < 8; i++) {
		if (pushers[i].w <= 0.0) continue;
		vec2 d = world.xz - pushers[i].xz;
		float dist = length(d);
		float k = 1.0 - smoothstep(0.0, pushers[i].w, dist);
		offset += d / max(dist, 0.05) * k * 0.75 * h;
		flatten = max(flatten, k);
	}
	// convert world offset back into the instance's local space
	vec3 local = (inverse(MODEL_MATRIX) * vec4(offset.x, 0.0, offset.y, 0.0)).xyz;
	VERTEX += local;
	VERTEX.y *= 1.0 - flatten * 0.65 * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 c = COLOR.rgb * (0.45 + UV.y * 0.8);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = c * 0.04;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
