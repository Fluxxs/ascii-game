shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Pass 1: one fragment per character cell. Outputs colour (rgb) and glyph index (a).
// Running the analysis at cell resolution keeps the full resolution pass very cheap on phones.

uniform sampler2D scene_tex : filter_linear, repeat_disable;
uniform vec2 grid = vec2(160.0, 80.0);
uniform float edge_threshold = 0.2;

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec2 cell = 1.0 / grid;
	vec2 uv = (floor(UV * grid) + 0.5) * cell;
	// 2x2 supersample inside the cell
	vec3 s0 = texture(scene_tex, uv + cell * vec2(-0.25, -0.25)).rgb;
	vec3 s1 = texture(scene_tex, uv + cell * vec2( 0.25, -0.25)).rgb;
	vec3 s2 = texture(scene_tex, uv + cell * vec2(-0.25,  0.25)).rgb;
	vec3 s3 = texture(scene_tex, uv + cell * vec2( 0.25,  0.25)).rgb;
	vec3 c = (s0 + s1 + s2 + s3) * 0.25;
	float l = lum(c);

	float left = lum(texture(scene_tex, uv - vec2(cell.x, 0.0)).rgb);
	float right = lum(texture(scene_tex, uv + vec2(cell.x, 0.0)).rgb);
	float up = lum(texture(scene_tex, uv - vec2(0.0, cell.y)).rgb);
	float down = lum(texture(scene_tex, uv + vec2(0.0, cell.y)).rgb);
	vec2 g = vec2(right - left, down - up);

	float level = clamp(pow(l, 0.8) * 1.25, 0.0, 1.0);
	float glyph = floor(level * 15.0 + 0.5);
	float mag = length(g);
	// Silhouettes: strong contrast on the brighter side becomes a directional stroke.
	if (mag > edge_threshold && l > 0.12 && l >= (left + right + up + down) * 0.25) {
		float a = mod(atan(g.y, g.x) + PI, PI) / PI;
		float dir = mod(floor(a * 4.0 + 0.5), 4.0);
		// gradient direction -> stroke perpendicular to it
		glyph = dir < 0.5 ? 16.0 : (dir < 1.5 ? 17.0 : (dir < 2.5 ? 18.0 : 19.0));
		c *= 1.25;
	}
	COLOR = vec4(c, (glyph + 0.5) / 32.0);
}
