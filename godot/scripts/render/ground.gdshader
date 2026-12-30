shader_type spatial;
// Procedural terrain colouring with glowing veins for hostile planets.

uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
uniform vec3 vein_color : source_color;
uniform float vein_strength = 0.0;
uniform float arena_radius = 48.0;

varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float n = noise(wpos.xz * 0.17) * 0.65 + noise(wpos.xz * 0.9) * 0.35;
	vec3 c = mix(color_a, color_b, smoothstep(0.3, 0.7, n));
	c *= 0.82 + noise(wpos.xz * 3.1) * 0.36;
	float v = 1.0 - smoothstep(0.0, 0.035, abs(noise(wpos.xz * 0.23 + 17.0) - 0.5));
	float out_of_bounds = smoothstep(arena_radius, arena_radius + 3.0, length(wpos.xz));
	c *= 1.0 - out_of_bounds * 0.7;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = vein_color * v * vein_strength * (0.7 + 0.3 * sin(TIME * 2.0 + wpos.x));
}
