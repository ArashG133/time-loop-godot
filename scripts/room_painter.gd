extends RefCounted

const Layout = preload("res://scripts/room_layout.gd")

const INK := Color("0b111d")
const PANEL := Color("101d2c")
const FLOOR := Color("132334")
const GRID := Color("1a3042")
const LINE := Color("334a60")
const WHITE := Color("edf6fc")
const MUTED := Color("a5b9ca")
const FAINT := Color("6f879d")
const ALERT := Color("ff7884")
const GHOSTS := [Color("88dfff"), Color("e1aaff")]

var canvas: Node2D
var font: Font = ThemeDB.fallback_font


func _init(room: Node2D) -> void:
	canvas = room


func render() -> void:
	var layout: Layout = canvas.layout
	box(Rect2(0, 0, 1280, 720), INK)
	for index in range(44):
		var point := Vector2(655 + (index * 197) % 550, 9 + (index * 71) % 165)
		canvas.draw_circle(point, 1.0, Color("27364a"), true, -1.0, true)
	_draw_hud(layout)
	_draw_floor(layout)
	_draw_footer(layout)
	if canvas.phase == canvas.Phase.CLEARED:
		_draw_clear(layout)


func box(rect: Rect2, fill: Color, edge: Color = Color.TRANSPARENT, radius: int = 0) -> void:
	if radius == 0:
		canvas.draw_rect(rect, fill)
		if edge.a > 0.0:
			canvas.draw_rect(rect, edge, false, 1.0)
		return
	var shape := StyleBoxFlat.new()
	shape.bg_color = fill
	shape.set_corner_radius_all(radius)
	shape.anti_aliasing = true
	if edge.a > 0.0:
		shape.border_color = edge
		shape.set_border_width_all(1)
	canvas.draw_style_box(shape, rect)


func label(value: String, point: Vector2, size: int, color: Color = WHITE) -> void:
	canvas.draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func centered(value: String, point: Vector2, size: int, color: Color = WHITE) -> void:
	var width: float = font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	label(value, point - Vector2(width * 0.5, 0), size, color)


func stroke(from: Vector2, to: Vector2, color: Color, width: float = 1.0) -> void:
	canvas.draw_line(from, to, color, width, true)


func ring(point: Vector2, radius: float, color: Color, width: float = 1.5) -> void:
	canvas.draw_arc(point, radius, 0.0, TAU, 48, color, width, true)


func arrow(point: Vector2, direction: Vector2, color: Color, size: float = 5.0) -> void:
	var tail: Vector2 = point - direction * size
	var side: Vector2 = direction.orthogonal() * size * 0.7
	stroke(tail + side, point, color, 1.6)
	stroke(point, tail - side, color, 1.6)


func _draw_hud(layout: Layout) -> void:
	var mark := Vector2(87, 48)
	canvas.draw_arc(mark, 17, -0.15, TAU - 0.78, 44, layout.accent, 2.0, true)
	arrow(mark + Vector2(12, -11), Vector2(0.66, 0.75), layout.accent, 5)
	ring(mark, 6, layout.accent)
	label("TIME LOOP", Vector2(117, 55), 23)
	stroke(Vector2(68, 78), Vector2(1212, 78), LINE)
	for index in range(Layout.SCENES.size()):
		var point := Vector2(1040 + index * 46, 48)
		var selected: bool = index == canvas.room_number - 1
		var complete: bool = index < canvas.room_number - 1 or (selected and canvas.phase == canvas.Phase.CLEARED)
		var color: Color = layout.accent if selected or complete else FAINT
		box(Rect2(point - Vector2(17, 14), Vector2(34, 28)), color.darkened(0.78) if selected else PANEL,
			color if selected else LINE, 7)
		centered("%02d" % (index + 1), point + Vector2(0, 5), 13, color)
	label(layout.title, Vector2(68, 125), 36)
	label(layout.objective, Vector2(70, 159), 18, MUTED)
	_draw_timer(layout)


func _draw_timer(layout: Layout) -> void:
	box(Rect2(895, 92, 317, 90), PANEL, LINE, 11)
	var remaining: float = (canvas.LOOP_TICKS - canvas.tick) * canvas.TICK_SECONDS
	var timer_color: Color = ALERT if remaining < 2.0 else WHITE
	label("%05.2f" % remaining, Vector2(913, 140), 37, timer_color)
	label("SEC", Vector2(1023, 138), 12, FAINT)
	label("LOOP %d / %d" % [canvas.loop_number, layout.loop_limit], Vector2(1111, 119), 15, layout.accent)
	for index in range(layout.loop_limit):
		var lit: bool = index < canvas.recordings.size()
		var current: bool = index == canvas.loop_number - 1
		var point := Vector2(1119 + index * 23, 139)
		box(Rect2(point, Vector2(16, 5)), layout.accent if current or lit else LINE)
	box(Rect2(914, 157, 279, 5), LINE)
	var filled: float = 279.0 * remaining / 10.0
	if filled > 0.0:
		box(Rect2(914, 157, filled, 5), ALERT if remaining < 2.0 else layout.accent)


func _draw_floor(layout: Layout) -> void:
	var floor_bounds: Rect2 = Layout.FLOOR
	box(floor_bounds, FLOOR)
	for x in range(84, 1206, 24):
		for y in range(214, 581, 24):
			canvas.draw_circle(Vector2(x, y), 1.0, GRID, true, -1.0, true)
	if layout.rail == null:
		_draw_free_markings(layout)
	for wall in layout.walls:
		_draw_wall(wall)
	if layout.rail != null:
		_draw_rails(layout)
	for gate in layout.gates:
		_draw_gate(gate, layout.rail != null)
	if not layout.lasers.is_empty():
		_draw_lasers(layout)
	_draw_spawn(layout)
	_draw_exit(layout)
	for plate in layout.plates:
		_draw_plate(plate)
	_draw_actors(layout)
	canvas.draw_rect(floor_bounds, LINE, false, 1.0)
	for corner in [floor_bounds.position, Vector2(floor_bounds.end.x, floor_bounds.position.y),
			floor_bounds.end, Vector2(floor_bounds.position.x, floor_bounds.end.y)]:
		var direction: Vector2 = (floor_bounds.get_center() - corner).sign()
		stroke(corner, corner + Vector2(direction.x * 16, 0), layout.accent, 2)
		stroke(corner, corner + Vector2(0, direction.y * 16), layout.accent, 2)


func _draw_free_markings(layout: Layout) -> void:
	if canvas.room_number == 1:
		for x in range(270, 913, 32):
			arrow(Vector2(x, 377), Vector2.RIGHT, LINE, 5)
		for y in range(418, 484, 24):
			arrow(Vector2(230, y), Vector2.DOWN, layout.accent.darkened(0.54))
		centered("RECORDING SIDE", Vector2(399, 248), 13, FAINT)
		centered("EXIT SIDE", Vector2(940, 248), 13, FAINT)
	else:
		for x in range(236, 490, 27):
			arrow(Vector2(x, 525), Vector2.LEFT, layout.accent.darkened(0.52))
		for y in range(315, 499, 24):
			arrow(Vector2(520, y), Vector2.UP, LINE)
		for x in range(550, 710, 29):
			arrow(Vector2(x, 293), Vector2.RIGHT, LINE)
		for x in range(462, 580, 14):
			stroke(Vector2(x, 485), Vector2(x + 7, 485), layout.accent, 2)
		label("WAIT HERE", Vector2(599, 489), 13, layout.accent)


func _draw_wall(rect: Rect2) -> void:
	box(rect, Color("1c3145"), Color("3e566a"))
	if rect.size.y > rect.size.x:
		stroke(rect.position + Vector2(4, 3), Vector2(rect.position.x + 4, rect.end.y - 3), Color("50697b"))
		for y in range(int(rect.position.y) + 12, int(rect.end.y) - 9, 21):
			stroke(Vector2(rect.position.x + 8, y + 4), Vector2(rect.end.x - 5, y - 4), LINE)
	else:
		stroke(rect.position + Vector2(3, 4), Vector2(rect.end.x - 3, rect.position.y + 4), Color("50697b"))
		for x in range(int(rect.position.x) + 14, int(rect.end.x) - 10, 24):
			stroke(Vector2(x, rect.end.y - 7), Vector2(x + 8, rect.position.y + 9), LINE)


func _draw_rails(layout: Layout) -> void:
	var rail = layout.rail
	for edge in rail.edges:
		var from: Vector2 = rail.nodes[edge.from]
		var to: Vector2 = rail.nodes[edge.to]
		stroke(from, to, Color("0e1927"), 17.0)
		stroke(from, to, Color("304b63"), 9.0)
	for edge in rail.edges:
		var from: Vector2 = rail.nodes[edge.from]
		var to: Vector2 = rail.nodes[edge.to]
		var direction: Vector2 = edge.direction
		var two_way: bool = edge.from == "upper" and edge.to == "lower" or edge.from == "lower" and edge.to == "upper"
		var offset: Vector2 = direction.orthogonal() * 6.0 if two_way else Vector2.ZERO
		var count: int = maxi(1, roundi(edge.length / 47.0))
		for index in range(count):
			var progress: float = (float(index) + 0.5) / float(count)
			arrow(from.lerp(to, progress) + offset, direction, Color("a1b8cc"), 4)
	for id in rail.nodes:
		if rail.outgoing.has(id):
			var point: Vector2 = rail.nodes[id]
			canvas.draw_circle(point, 4, Color("a1b8cc"), true, -1.0, true)
	if canvas.room_number == 2:
		centered("PLATE 1", Vector2(390, 251), 13, Layout.MINT)
		centered("PLATE 2", Vector2(490, 473), 13, Layout.GOLD)
		centered("BOTH PLATES", Vector2(832, 355), 14, MUTED)
	else:
		centered("GATE WALL 1", Vector2(613, 241), 13, FAINT)
		centered("GATE WALL 2", Vector2(906, 241), 13, FAINT)
		label("SWITCH ROWS", Vector2(687, 405), 11, MUTED)
		centered("SLOW EXIT LANE", Vector2(1013, 273), 13, Layout.LILAC)
		centered("FAST EXIT LANE", Vector2(929, 506), 13, Layout.BLUE)


func _draw_gate(gate: Dictionary, on_rail: bool) -> void:
	var rect: Rect2 = gate.rect
	var color: Color = gate.color
	var open: bool = canvas.gates_open[gate.id]
	var middle: Vector2 = rect.get_center()
	var top: float = rect.position.y
	var bottom: float = rect.end.y
	box(Rect2(middle.x - 14, top - 3, 28, 6), color.darkened(0.25))
	box(Rect2(middle.x - 14, bottom - 3, 28, 6), color.darkened(0.25))
	var beam_x: float = middle.x + 10.0 if on_rail else middle.x
	if open:
		for y in range(int(top) + 8, int(bottom) - 4, 10):
			canvas.draw_circle(Vector2(beam_x, y), 1.4, color.darkened(0.23), true, -1.0, true)
	else:
		box(Rect2(beam_x - 4, top + 3, 8, bottom - top - 6), color.darkened(0.61))
		stroke(Vector2(beam_x, top + 2), Vector2(beam_x, bottom - 2), color, 2)
	var name: String = gate.id if gate.id != "P" else "DOOR"
	var status: String = "OPEN" if open else "LOCKED"
	var tag := Rect2(middle.x + 20, top + 7, 89, 22)
	box(tag, INK, LINE, 5)
	centered("%s · %s" % [name, status], Vector2(tag.get_center().x, tag.position.y + 15), 11, color)


func _draw_lasers(layout: Layout) -> void:
	var safe: bool = canvas.lasers_safe()
	var color: Color = layout.accent if safe else ALERT
	for beam in layout.lasers:
		var center: Vector2 = beam.get_center()
		if safe:
			for x in range(int(beam.position.x) + 7, int(beam.end.x) - 4, 14):
				stroke(Vector2(x, center.y), Vector2(x + 6, center.y), color.darkened(0.32), 2)
		else:
			var pulse: float = 0.16 + 0.06 * sin(canvas.visual_time * 8.0)
			box(beam.grow(3), Color(color, pulse))
			stroke(Vector2(beam.position.x, center.y), Vector2(beam.end.x, center.y), color, 4)
			stroke(Vector2(beam.position.x, center.y), Vector2(beam.end.x, center.y), WHITE, 1)
		for x in [beam.position.x, beam.end.x]:
			box(Rect2(x - 5, center.y - 8, 10, 16), INK, color, 3)
	var status: String = "SAFE · LASERS OFF" if safe else "STOP · LASERS LIVE"
	box(Rect2(604, 377, 194, 31), INK, color, 6)
	canvas.draw_circle(Vector2(620, 392), 3.0, color, true, -1.0, true)
	label(status, Vector2(632, 397), 14, color)


func _draw_spawn(layout: Layout) -> void:
	ring(layout.spawn, 18, LINE, 2)
	ring(layout.spawn, 21, Color("294056"), 1)
	if canvas.room_number == 3:
		centered("START", layout.spawn + Vector2(0, 31), 11, MUTED)
	else:
		centered("START", layout.spawn + Vector2(40, 20), 11, MUTED)


func _draw_exit(layout: Layout) -> void:
	var point: Vector2 = layout.exit
	var color: Color = layout.accent
	var pulse: float = 0.04 * sin(canvas.visual_time * 3.0)
	canvas.draw_circle(point, 32, Color(color, 0.07 + pulse), true, -1.0, true)
	ring(point, 24, color.darkened(0.32))
	canvas.draw_arc(point, 28, canvas.visual_time, canvas.visual_time + 1.5, 20, color, 2, true)
	canvas.draw_arc(point, 28, canvas.visual_time + PI, canvas.visual_time + PI + 1.5, 20, color, 2, true)
	var diamond := PackedVector2Array([point + Vector2(0, -13), point + Vector2(13, 0),
		point + Vector2(0, 13), point + Vector2(-13, 0), point + Vector2(0, -13)])
	canvas.draw_polyline(diamond, color, 2, true)
	centered("EXIT", point + Vector2(0, 43), 13, color)


func _draw_plate(plate: Dictionary) -> void:
	var point: Vector2 = plate.point
	var color: Color = plate.color
	var active: bool = canvas.plates_active[plate.id]
	var compact: bool = canvas.room_number == 3 and plate.id == "C"
	var radius: float = 13.0 if compact else 18.0
	if active:
		canvas.draw_circle(point, radius + 7, Color(color, 0.12), true, -1.0, true)
	canvas.draw_circle(point, radius, color.darkened(0.60) if active else INK, true, -1.0, true)
	ring(point, radius, color if active else color.darkened(0.22), 2.0)
	if plate.id == "BLUE":
		var zap := PackedVector2Array([Vector2(2, -12), Vector2(-7, 1), Vector2(-1, 1),
			Vector2(-3, 11), Vector2(8, -3), Vector2(1, -3)])
		for index in range(zap.size()):
			zap[index] += point
		canvas.draw_colored_polygon(zap, color)
	else:
		centered(plate.id, point + Vector2(0, 5), 14, color)
	if canvas.room_number == 3:
		var offset := Vector2(30, -12)
		if plate.id == "B":
			offset = Vector2(26, 0)
		elif plate.id == "C":
			offset = Vector2(22, 0)
		box(Rect2(point + offset - Vector2(3, 13), Vector2(34, 20)), INK, LINE, 4)
		label(plate.caption, point + offset + Vector2(3, 2), 12, color)
	else:
		centered(plate.caption, point + Vector2(0, 38), 12, color)


func _draw_actors(layout: Layout) -> void:
	var blend: float = Engine.get_physics_interpolation_fraction() if canvas.phase == canvas.Phase.RUNNING else 1.0
	for index in range(canvas.ghost_positions.size()):
		var point: Vector2 = canvas.previous_ghosts[index].lerp(canvas.ghost_positions[index], blend)
		var color: Color = GHOSTS[index]
		canvas.draw_circle(point, 12, Color(color, 0.16), true, -1.0, true)
		for segment in range(4):
			var start: float = segment * PI / 2.0 + 0.17
			canvas.draw_arc(point, 13, start, start + 1.10, 10, Color(color, 0.85), 2, true)
		centered(str(index + 1), point + Vector2(0, 4), 11, color)
	var live_point: Vector2 = canvas.previous_live.lerp(canvas.live, blend)
	var facing: Vector2 = (canvas.live - canvas.previous_live).normalized()
	canvas.draw_circle(live_point, 16, Color(layout.accent, 0.15), true, -1.0, true)
	canvas.draw_circle(live_point, 10, WHITE, true, -1.0, true)
	canvas.draw_circle(live_point + facing * 3, 4, INK, true, -1.0, true)


func _draw_footer(layout: Layout) -> void:
	box(Rect2(68, 600, 1144, 87), PANEL, LINE, 10)
	var status: String
	if canvas.phase == canvas.Phase.READY:
		status = canvas.event_note if not canvas.event_note.is_empty() else "Move to start the 10-second clock."
	elif canvas.recordings.is_empty():
		status = "Recording your movement"
	elif canvas.recordings.size() == 1:
		status = "Recording · 1 ghost replaying"
	else:
		status = "Recording · 2 ghosts replaying"
	if canvas.wait_for_release:
		status += " Release movement to retry."
	label(status, Vector2(87, 630), 19, layout.accent)
	var tip: String = layout.direction_tip
	if canvas.room_number == 4 and canvas.loop_number == 1:
		tip = "Move left to the blue plate and hold it until the loop ends."
	label(tip, Vector2(87, 661), 15, MUTED)
	box(Rect2(906, 618, 151, 27), INK, LINE, 5)
	centered("WASD / ARROWS", Vector2(981, 637), 13, WHITE)
	centered("MOVE", Vector2(981, 666), 11, MUTED)
	box(Rect2(1074, 618, 119, 27), INK, LINE, 5)
	centered("R", Vector2(1133, 637), 15, WHITE)
	centered("RESET ROOM", Vector2(1133, 666), 11, MUTED)


func _draw_clear(layout: Layout) -> void:
	var final_room: bool = canvas.room_number == Layout.SCENES.size()
	box(Rect2(0, 0, 1280, 720), Color(INK, 0.78))
	box(Rect2(347, 211, 586, 294), PANEL, layout.accent, 20)
	var point := Vector2(640, 266)
	ring(point, 20, layout.accent, 2)
	stroke(point + Vector2(-8, 0), point + Vector2(-2, 6), layout.accent, 2)
	stroke(point + Vector2(-2, 6), point + Vector2(9, -6), layout.accent, 2)
	centered("The loop is broken" if final_room else "Room complete", Vector2(640, 333), 36)
	var elapsed: float = canvas.tick * canvas.TICK_SECONDS
	centered("%s · Loop %d · %.2f seconds" % [layout.title, canvas.loop_number, elapsed], Vector2(640, 370), 17, MUTED)
	if final_room:
		centered("All four rooms cleared", Vector2(640, 403), 16, layout.accent)
	box(Rect2(485, 433, 310, 42), INK, layout.accent, 8)
	centered("ENTER · START AGAIN" if final_room else "ENTER · NEXT ROOM", Vector2(640, 459), 15, WHITE)
