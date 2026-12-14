extends RefCounted

const HEAD = preload("res://art/Bangers-Regular.ttf")
const TYPE = preload("res://art/BarlowCondensed-SemiBold.ttf")
const NAVY := Color("0c1c30")
const INK := Color("061323")
const PLATE := Color("244664")
const CREAM := Color("fff2d4")
const GOLD := Color("ffca55")
const MINT := Color("7ce1ca")
const CORAL := Color("ff8264")
const BACK := Rect2(57, 611, 170, 56)

static func text(canvas, x, y, words, color = CREAM, size = 23, font = TYPE):
	canvas.draw_string(font, Vector2(x, y), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func rounded(canvas, rect, color, radius):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	canvas.draw_style_box(style, rect)

static func key(canvas, x, y, width, caption, color):
	var rect = Rect2(x, y, width, 39)
	rounded(canvas, Rect2(x, y + 5, width, 39), color.darkened(.36), 6)
	rounded(canvas, rect, color, 6)
	canvas.draw_string(TYPE, Vector2(x, y + 27), caption, HORIZONTAL_ALIGNMENT_CENTER, width, 20, NAVY if color != PLATE else Color("95afc4"))

static func keyboard(canvas):
	rounded(canvas, Rect2(56, 183, 486, 241), INK, 23)
	rounded(canvas, Rect2(56, 173, 486, 241), Color("567996"), 23)
	rounded(canvas, Rect2(60, 175, 478, 231), Color("162e48"), 21)
	for row in 3:
		var letters = ["QWERTYUI", "ASDFGHJK", "ZXCVBNM"][row]
		var y = 189 + row * 54
		var x = [143, 151, 178][row]
		key(canvas, 75, y, x - 82, ["TAB", "CAPS", "SHIFT"][row], [CREAM, PLATE, MINT][row])
		for letter in letters:
			var color = PLATE
			if letter in "WASD":
				color = GOLD
			elif letter in "QC":
				color = CREAM
			key(canvas, x, y, 41, letter, color)
			x += 47
	key(canvas, 75, 351, 73, "CTRL", PLATE)
	key(canvas, 155, 351, 61, "ALT", PLATE)
	key(canvas, 223, 351, 294, "SPACE", CORAL)

static func mouse(canvas):
	var cable = Curve2D.new()
	cable.add_point(Vector2(696, 210), Vector2.ZERO, Vector2(0, -102))
	cable.add_point(Vector2(835, 156), Vector2(-71, 60), Vector2.ZERO)
	canvas.draw_polyline(cable.tessellate(), Color("7192a7"), 6, true)
	rounded(canvas, Rect2(620, 198, 152, 224), INK, 75)
	rounded(canvas, Rect2(620, 190, 152, 224), Color("a8bacc"), 75)
	rounded(canvas, Rect2(622, 190, 148, 215), CREAM, 73)
	# Split the top half into two independent buttons.
	for side in [-1, 1]:
		var outline = PackedVector2Array([Vector2(696 + side * 3, 290)])
		for i in 25:
			var angle = i * PI / 48.0
			outline.append(Vector2(696 + side * (3 + sin(angle) * 67), 194 + 72 * (1 - cos(angle))))
		outline.append(Vector2(696 + side * 70, 290))
		canvas.draw_colored_polygon(outline, GOLD if side < 0 else CORAL)
	rounded(canvas, Rect2(681, 216, 30, 65), NAVY, 14)
	rounded(canvas, Rect2(687, 223, 18, 51), MINT, 8)
	for i in 5:
		canvas.draw_line(Vector2(689, 233 + i * 7), Vector2(703, 233 + i * 7), PLATE, 2)
	for pair in [[Vector2(659, 232), 202, GOLD], [Vector2(737, 270), 276, CORAL], [Vector2(697, 267), 366, MINT]]:
		var start: Vector2 = pair[0]
		var end = Vector2(804, pair[1])
		var elbow = Vector2(start.x, end.y)
		var points = PackedVector2Array([start, elbow, end])
		canvas.draw_polyline(points, NAVY, 6, true)
		canvas.draw_polyline(points, pair[2], 2, true)
		canvas.draw_circle(start, 6, NAVY, true, -1, true)
		canvas.draw_circle(start, 3, pair[2], true, -1, true)
	text(canvas, 818, 211, "Left click", GOLD, 28, HEAD)
	text(canvas, 818, 238, "Pick up or put down")
	text(canvas, 818, 285, "Right drag", CORAL, 28, HEAD)
	text(canvas, 818, 312, "Look around when empty-handed")
	text(canvas, 818, 338, "Turn a held object sideways")
	text(canvas, 818, 375, "Scroll", MINT, 28, HEAD)
	text(canvas, 818, 402, "Zoom or adjust a held object’s height", CREAM, 21)

static func draw(canvas):
	canvas.draw_rect(Rect2(0, 0, 1152, 720), NAVY)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,0), Vector2(1152,0), Vector2(1152,7), Vector2(0,15)]), GOLD)
	text(canvas, 60, 92, "CONTROLS", CORAL, 66, HEAD)
	text(canvas, 56, 88, "CONTROLS", CREAM, 66, HEAD)
	text(canvas, 59, 143, "KEYBOARD", GOLD, 32, HEAD)
	text(canvas, 618, 143, "MOUSE", GOLD, 32, HEAD)
	canvas.draw_line(Vector2(573, 122), Vector2(573, 567), PLATE, 2)
	keyboard(canvas)
	mouse(canvas)
	for i in 3:
		text(canvas, 61, 471 + 37 * i, ["W A S D", "SHIFT", "SPACE"][i], [GOLD, MINT, CORAL][i])
		text(canvas, 155, 471 + 37 * i, ["Walk", "Move slowly", "Tuck arms"][i])
		text(canvas, 321, 471 + 37 * i, ["Q", "C", "TAB"][i])
		text(canvas, 373, 471 + 37 * i, ["Swap arm", "Reset / wide view", "Fix disguise"][i])
	text(canvas, 619, 467, "MOVE TO AIM", GOLD, 27, HEAD)
	text(canvas, 619, 500, "Click the pot and aim at the mug.")
	text(canvas, 619, 532, "Right-drag down to pour and up to stop.", CORAL, 25)
	canvas.draw_line(Vector2(57, 582), Vector2(1095, 582), PLATE, 2)
	rounded(canvas, BACK, Color("d94124"), 9)
	text(canvas, 106, 650, "BACK", CREAM, 34, HEAD)
	text(canvas, 264, 646, "Esc   Back", CREAM, 21)
	text(canvas, 621, 646, "Middle-drag to look around while holding a prop.", MINT, 21)
