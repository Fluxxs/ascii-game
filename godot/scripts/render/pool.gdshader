shader_type spatial;
render_mode unshaded;
// Animated liquid for lava, toxic and void hazards.

uniform vec3 hot : source_color;
uniform vec3 cold : source_color;

varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = wpos.xz;
	float w = sin(p.x * 2.3 + TIME * 1.4 + sin(p.y * 1.7)) + sin(p.y * 2.9 - TIME + sin(p.x * 2.0 + TIME * 0.5));
	float k = smoothstep(-0.4, 1.3, w);
	float r = length(UV - 0.5) * 2.0;
	if (r > 0.92 + 0.08 * sin(atan(UV.y - 0.5, UV.x - 0.5) * 7.0)) discard;
	ALBEDO = mix(cold, hot, k) * (r > 0.8 ? 1.35 : 1.0);
}
