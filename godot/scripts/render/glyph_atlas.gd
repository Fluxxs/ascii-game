extends RefCounted
## Builds the ASCII glyph atlas from 5x7 bitmaps (no font file needed).
## Indices 0..15 are a density ramp, 16..19 are edge glyphs | / - \

const CELL := Vector2i(6, 8)
const COUNT := 20

const GLYPHS := [
	[0, 0, 0, 0, 0, 0, 0],                  # space
	[0, 0, 0, 0, 0, 4, 0],                  # .
	[0, 4, 0, 0, 0, 4, 0],                  # :
	[0, 0, 0, 31, 0, 0, 0],                 # -
	[0, 0, 31, 0, 31, 0, 0],                # =
	[0, 4, 4, 31, 4, 4, 0],                 # +
	[0, 4, 21, 14, 21, 4, 0],               # *
	[0, 0, 14, 17, 17, 17, 14],             # o
	[14, 1, 15, 17, 19, 13, 0],             # a
	[17, 18, 20, 24, 20, 18, 17],           # k
	[1, 1, 13, 19, 17, 19, 13],             # d
	[17, 27, 21, 21, 17, 17, 17],           # M
	[10, 10, 31, 10, 31, 10, 10],           # #
	[25, 26, 2, 4, 8, 11, 19],              # %
	[30, 17, 30, 17, 17, 17, 30],           # B
	[14, 17, 23, 21, 23, 16, 14],           # @
	[4, 4, 4, 4, 4, 4, 4],                  # |
	[1, 1, 2, 4, 8, 16, 16],                # /
	[0, 0, 0, 31, 31, 0, 0],                # -
	[16, 16, 8, 4, 2, 1, 1],                # \
]

static func build() -> ImageTexture:
	var img := Image.create(CELL.x * COUNT, CELL.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	for g in COUNT:
		var rows: Array = GLYPHS[g]
		for y in 7:
			for x in 5:
				if int(rows[y]) & (16 >> x):
					img.set_pixel(g * CELL.x + x, y, Color.WHITE)
	return ImageTexture.create_from_image(img)
