extends Control
## "ASCII 3D" drawn as block letters made of individual characters.

const LETTERS := {
	"A": [14, 17, 17, 31, 17, 17, 17], "S": [15, 16, 16, 14, 1, 1, 30], "C": [14, 17, 16, 16, 16, 17, 14],
	"I": [31, 4, 4, 4, 4, 4, 31], "3": [30, 1, 1, 14, 1, 1, 30], "D": [30, 17, 17, 17, 17, 17, 30],
}
const TEXT := "ASCII 3D"
const STEP := Vector2(9, 13)

func _init() -> void:
	custom_minimum_size = Vector2(STEP.x * (TEXT.length() * 6 - 3), STEP.y * 7)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var time := Time.get_ticks_msec() * 0.003
	var x := 0.0
	for ch in TEXT:
		if ch == " ":
			x += STEP.x * 3
			continue
		var rows: Array = LETTERS[ch]
		for r in 7:
			for c in 5:
				if int(rows[r]) & (16 >> c):
					var at := Vector2(x + c * STEP.x, (r + 1) * STEP.y - 2)
					var k := 0.5 + 0.5 * sin(time - at.x * 0.03 - r * 0.4)
					var glyph := "@" if k > 0.6 else "#"
					draw_string_outline(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.9))
					draw_string(font, at, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.25, 0.8, 0.65).lerp(Color(0.8, 1.0, 0.95), k))
		x += STEP.x * 6
