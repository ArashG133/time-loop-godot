extends Node2D

signal loop_finished(samples: PackedVector2Array, outcome: String)

const Layout = preload("res://scripts/room_layout.gd")
const RailNetwork = preload("res://scripts/rail_network.gd")
const Painter = preload("res://scripts/room_painter.gd")

const TICK_SECONDS := 0.02
const LOOP_TICKS := 500
const SPEED := 100.0
const STEP_DISTANCE := SPEED * TICK_SECONDS
const BODY_HALF := 10.0
const PLATE_RADIUS := 18.0
const EXIT_RADIUS := 18.0

enum Phase { READY, RUNNING, CLEARED }

@export_range(1, 4) var room_number: int = 1

var layout: Layout
var phase: Phase = Phase.READY
var loop_number: int = 1
var tick: int = 0
var live: Vector2
var previous_live: Vector2
var ghost_positions := PackedVector2Array()
var previous_ghosts := PackedVector2Array()
var recordings: Array[PackedVector2Array] = []
var recording := PackedVector2Array()
var plates_active: Dictionary = {}
var gates_open: Dictionary = {}
var gate_entry_sides: Dictionary = {}
var cursor: RailNetwork.Cursor
var event_note: String = ""
var wait_for_release: bool = false
var visual_time: float = 0.0
var painter: Painter


func _ready() -> void:
	layout = Layout.new(room_number)
	painter = Painter.new(self)
	reset_room()


func _physics_process(_delta: float) -> void:
	var horizontal: float = float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
	horizontal -= float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
	var vertical: float = float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
	vertical -= float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	advance_axis(Vector2(horizontal, vertical))


func _process(delta: float) -> void:
	visual_time += delta
	queue_redraw()


func _draw() -> void:
	if painter != null:
		painter.render()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_R:
		reset_room("Room reset. Start a fresh recording.")
		get_viewport().set_input_as_handled()
	elif phase == Phase.CLEARED and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		var next: int = room_number % Layout.SCENES.size()
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(Layout.SCENES[next])


func reset_room(note: String = "") -> void:
	recordings.clear()
	loop_number = 1
	event_note = note
	_start_attempt()


func _start_attempt() -> void:
	phase = Phase.READY
	wait_for_release = false
	tick = 0
	live = layout.spawn
	previous_live = live
	cursor = RailNetwork.Cursor.new()
	gate_entry_sides.clear()
	recording = PackedVector2Array()
	ghost_positions.resize(recordings.size())
	ghost_positions.fill(layout.spawn)
	previous_ghosts = ghost_positions.duplicate()
	_update_switches()
	queue_redraw()


func advance_axis(axis: Vector2) -> void:
	if phase == Phase.CLEARED:
		return
	axis = axis.limit_length()
	if phase == Phase.READY:
		if wait_for_release:
			if axis.is_zero_approx():
				wait_for_release = false
			return
		if axis.is_zero_approx():
			return
		if layout.rail != null and layout.rail.next_edge(cursor.node, axis, gates_open) == -1:
			return
		phase = Phase.RUNNING
		event_note = ""

	previous_live = live
	previous_ghosts = ghost_positions.duplicate()
	tick += 1
	for index in range(recordings.size()):
		ghost_positions[index] = recordings[index][tick - 1]
	if layout.rail != null:
		# A signal sampled at the end of a tick permits movement on the following tick.
		live = layout.rail.advance(cursor, axis, STEP_DISTANCE, gates_open)
	else:
		_update_switches()
		_move_free(axis * STEP_DISTANCE)
	recording.append(live)
	_update_switches()

	if _laser_contact():
		loop_finished.emit(recording.duplicate(), "laser")
		reset_room("Laser hit. The room and its ghosts reset.")
		wait_for_release = not axis.is_zero_approx()
	elif tick == LOOP_TICKS:
		_finish_timeout()
		wait_for_release = not axis.is_zero_approx()
	elif _at_exit():
		phase = Phase.CLEARED
		loop_finished.emit(recording.duplicate(), "clear")


func _finish_timeout() -> void:
	loop_finished.emit(recording.duplicate(), "timeout")
	if loop_number == layout.loop_limit:
		reset_room("Time ran out. The room and its ghosts reset.")
		return
	recordings.append(recording.duplicate())
	loop_number += 1
	event_note = "Ghost %d recorded. Move to start the next loop." % recordings.size()
	_start_attempt()


func _actor_on_plate(point: Vector2, plate: Dictionary) -> bool:
	var center: Vector2 = plate.point
	if layout.rail != null:
		return point.is_equal_approx(center)
	return point.distance_squared_to(center) <= PLATE_RADIUS * PLATE_RADIUS


func _update_switches() -> void:
	for plate in layout.plates:
		var active: bool = _actor_on_plate(live, plate)
		for ghost in ghost_positions:
			active = active or _actor_on_plate(ghost, plate)
		plates_active[plate.id] = active
	for gate in layout.gates:
		var open: bool = true
		for link in gate.links:
			open = open and plates_active[link]
		gates_open[gate.id] = open


func lasers_safe() -> bool:
	return plates_active.get("BLUE", false)


func _laser_contact() -> bool:
	if lasers_safe():
		return false
	var body := Rect2(live - Vector2.ONE * BODY_HALF, Vector2.ONE * BODY_HALF * 2.0)
	for laser in layout.lasers:
		if body.intersects(laser):
			return true
	return false


func _at_exit() -> bool:
	if layout.rail != null:
		return cursor.node == "exit" and cursor.edge == -1
	return live.distance_squared_to(layout.exit) <= EXIT_RADIUS * EXIT_RADIUS


func _move_free(motion: Vector2) -> void:
	var solids: Array[Rect2] = layout.walls.duplicate()
	for gate in layout.gates:
		var rect: Rect2 = gate.rect
		var left: float = rect.position.x - BODY_HALF
		var right: float = rect.end.x + BODY_HALF
		if live.x <= left:
			gate_entry_sides[gate.id] = -1
		elif live.x >= right:
			gate_entry_sides[gate.id] = 1
		if not gates_open[gate.id]:
			if live.x > left and live.x < right and live.y + BODY_HALF > rect.position.y and live.y - BODY_HALF < rect.end.y:
				live.x = left if gate_entry_sides.get(gate.id, -1) < 0 else right
			solids.append(rect)
	live.x = _sweep_axis(live.x, live.y, motion.x, 0, solids)
	live.y = _sweep_axis(live.y, live.x, motion.y, 1, solids)


func _sweep_axis(value: float, cross: float, delta: float, axis: int, solids: Array[Rect2]) -> float:
	var bounds: Rect2 = Layout.FLOOR.grow(-BODY_HALF)
	var destination: float = clampf(value + delta, bounds.position[axis], bounds.end[axis])
	var cross_axis: int = 1 - axis
	for solid in solids:
		if cross + BODY_HALF <= solid.position[cross_axis] or cross - BODY_HALF >= solid.end[cross_axis]:
			continue
		var near: float = solid.position[axis] - BODY_HALF
		var far: float = solid.end[axis] + BODY_HALF
		if delta > 0.0 and value <= near:
			destination = minf(destination, near)
		elif delta < 0.0 and value >= far:
			destination = maxf(destination, far)
	return destination
