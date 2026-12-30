shader_type spatial;
render_mode cull_back;
// Shared material for every procedural model. Vertex colour = albedo, alpha = glow.
// UV2.x = limb id, UV2.y = limb pivot height. INSTANCE_CUSTOM = (flash, phase, speed, frozen).

uniform float rim_strength = 0.55;
uniform bool instanced = false;
// characters get a little self light so they separate from the terrain
uniform float lift = 0.0;

varying float v_flash;
varying float v_frozen;
varying vec3 v_world;
// scenery between the camera and the astronaut is cut out (w = 1 enables it)
uniform vec4 cutout = vec4(0.0);

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_flash = 0.0;
	v_frozen = 0.0;
	if (instanced) {
		v_flash = INSTANCE_CUSTOM.x;
		v_frozen = INSTANCE_CUSTOM.w;
		float t = TIME * INSTANCE_CUSTOM.z + INSTANCE_CUSTOM.y;
		int limb = int(UV2.x + 0.5);
		float depth = UV2.y - VERTEX.y;
		if (limb == 1 || limb == 2) {
			float s = t + (limb == 2 ? PI : 0.0);
			VERTEX.z += sin(s) * depth * 0.55;
			VERTEX.y += max(0.0, cos(s)) * 0.12 * clamp(depth * 3.0, 0.0, 1.0);
		} else if (limb == 3) {
			VERTEX.y += sin(t * 1.7) * abs(VERTEX.x) * 0.6;
		} else if (limb == 4) {
			float k = max(0.0, VERTEX.y - UV2.y);
			VERTEX.x += sin(t * 0.7 + VERTEX.y * 3.0) * k * 0.25;
			VERTEX.z += cos(t * 0.6 + VERTEX.y * 2.0) * k * 0.2;
		} else if (limb == 5) {
			VERTEX *= 1.0 + sin(t * 1.3) * 0.07;
		}
		// idle breathing / bob
		VERTEX.y += abs(sin(t)) * 0.04;
	}
}

void fragment() {
	if (cutout.w > 0.5) {
		vec3 to_cam = CAMERA_POSITION_WORLD - cutout.xyz;
		float len = length(to_cam);
		vec3 dir = to_cam / len;
		vec3 rel = v_world - cutout.xyz;
		float along = dot(rel, dir);
		if (along > 0.2 && length(rel - dir * along) < 2.0 && v_world.y > 0.35) {
			// screen door: keeps a faint outline of what was removed
			if (mod(floor(FRAGCOORD.x / 2.0) + floor(FRAGCOORD.y / 2.0) * 2.0, 5.0) > 0.5) discard;
		}
	}
	vec3 base = COLOR.rgb;
	base = mix(base, vec3(0.45, 0.8, 1.0), v_frozen * 0.75);
	ALBEDO = base;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = base * (COLOR.a * 1.1 + lift + rim * rim_strength) + vec3(v_flash);
}
