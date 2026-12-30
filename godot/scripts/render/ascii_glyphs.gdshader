shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Pass 2: every screen pixel is either glyph ink or the dim cell backdrop.

uniform sampler2D cells_tex : filter_nearest, repeat_disable;
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform vec2 grid = vec2(160.0, 80.0);
uniform float glyph_count = 20.0;
uniform float backdrop = 0.34;
uniform float vignette = 0.4;
uniform vec3 damage_tint = vec3(0.8, 0.05, 0.05);
uniform float damage = 0.0;
uniform float flash = 0.0;

void fragment() {
	vec2 p = UV * grid;
	vec4 cell = texture(cells_tex, (floor(p) + 0.5) / grid);
	float glyph = floor(cell.a * 32.0);
	vec2 f = fract(p);
	float ink = texture(atlas, vec2((glyph + f.x) / glyph_count, f.y)).r;
	vec3 c = cell.rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// saturate and lift ink so colour survives the sparse coverage of a glyph
	vec3 ink_col = clamp(mix(vec3(l), c, 1.3) * 1.45 + 0.025, 0.0, 1.0);
	vec3 col = mix(c * backdrop, ink_col, ink);
	vec2 d = UV - 0.5;
	float edge = dot(d, d) * 2.0;
	col *= 1.0 - vignette * edge * edge;
	col = mix(col, damage_tint, clamp(damage * (edge + 0.1), 0.0, 0.8));
	col += flash;
	COLOR = vec4(col, 1.0);
}
