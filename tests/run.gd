extends SceneTree

const Room = preload("res://scripts/room.gd")
const Layout = preload("res://scripts/room_layout.gd")
const RailNetwork = preload("res://scripts/rail_network.gd")

const STOP := Vector2.ZERO
const EAST := Vector2.RIGHT
const WEST := Vector2.LEFT
const NORTH := Vector2.UP
const SOUTH := Vector2.DOWN

var checks: int = 0
var failures: Array[String] = []
var outcomes: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	create_timer(10.0).timeout.connect(_watchdog)
	_test_first_echo()
	_test_deadline()
	_test_in_concert()
	_test_crosscurrent()
	_test_blue_hour()
	await _test_campaign()
	if failures.is_empty():
		print("PASS: Time Loop gameplay integration (%d checks, four rooms)" % checks)
		quit(0)
	else:
		printerr("FAIL: %d of %d Time Loop checks failed" % [failures.size(), checks])
		quit(1)


func _watchdog() -> void:
	printerr("FAIL: Time Loop integration suite did not reach completion")
	quit(1)


func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: " + message)


func _open(number: int) -> Room:
	outcomes.clear()
	var scene: PackedScene = load(Layout.SCENES[number - 1])
	var room: Room = scene.instantiate()
	room.process_mode = Node.PROCESS_MODE_DISABLED
	room.loop_finished.connect(_collect_outcome)
	root.add_child(room)
	_expect(room.room_number == number, "Scene loads with the right room number")
	return room


func _collect_outcome(samples: PackedVector2Array, outcome: String) -> void:
	outcomes.append({"samples": samples, "outcome": outcome})


func _last_outcome() -> String:
	return "" if outcomes.is_empty() else outcomes.back().outcome


func _last_samples() -> PackedVector2Array:
	return PackedVector2Array() if outcomes.is_empty() else outcomes.back().samples


func _walk(room: Room, direction: Vector2, ticks: int) -> void:
	for unused in range(ticks):
		room.advance_axis(direction)


func _finish_recording(room: Room) -> void:
	_walk(room, STOP, Room.LOOP_TICKS - room.tick)


func _key(room: Room, code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	room._unhandled_key_input(key)


func _test_first_echo() -> void:
	print("First Echo: keyboard input, normalized motion, collision, and synchronized replay")
	var room: Room = _open(1)
	_walk(room, STOP, 700)
	_expect(room.tick == 0 and room.phase == Room.Phase.READY, "Idle reading never starts the clock")
	_expect(Engine.physics_ticks_per_second == 50, "Project runs physics at 50 Hz")
	var right := InputEventKey.new()
	right.physical_keycode = KEY_RIGHT
	right.pressed = true
	Input.parse_input_event(right)
	Input.flush_buffered_events()
	room._physics_process(Room.TICK_SECONDS)
	right = right.duplicate()
	right.pressed = false
	Input.parse_input_event(right)
	Input.flush_buffered_events()
	_expect(room.live == room.layout.spawn + Vector2(2, 0), "Arrow input reaches the actual physics entry point")
	_key(room, KEY_R)
	var w := InputEventKey.new()
	var d := InputEventKey.new()
	w.physical_keycode = KEY_W
	d.physical_keycode = KEY_D
	w.pressed = true
	d.pressed = true
	Input.parse_input_event(w)
	Input.parse_input_event(d)
	Input.flush_buffered_events()
	room._physics_process(Room.TICK_SECONDS)
	w = w.duplicate()
	d = d.duplicate()
	w.pressed = false
	d.pressed = false
	Input.parse_input_event(w)
	Input.parse_input_event(d)
	Input.flush_buffered_events()
	var move: Vector2 = room.live - room.layout.spawn
	_expect(is_equal_approx(move.length(), 2.0) and move.x > 0 and move.y < 0,
		"Simultaneous WASD keys produce a normalized two-pixel diagonal step")
	_key(room, KEY_R)
	_walk(room, EAST, 225)
	_expect(room.live == Vector2(586, 377) and not room.gates_open.P, "Closed door stops the live body at its face")
	_walk(room, NORTH, 100)
	_walk(room, EAST, 20)
	_expect(room.live == Vector2(586, 210), "Wall reaches the floor boundary with no edge shortcut")
	_key(room, KEY_R)
	_walk(room, SOUTH, 61)
	_expect(not room.plates_active.P, "Plate is inactive one tick before the actor enters it")
	_walk(room, SOUTH, 1)
	_expect(room.plates_active.P and room.gates_open.P, "Live occupancy opens the linked door immediately")
	_walk(room, SOUTH, 8)
	_walk(room, STOP, 429)
	_expect(room.tick == 499 and room.recording.size() == 499, "Every physics tick appends its actual position")
	_walk(room, STOP, 1)
	_expect(room.loop_number == 2 and room.tick == 0 and room.recordings.size() == 1,
		"First timeout archives a ghost and resets the clock and live player")
	var trace: PackedVector2Array = _last_samples()
	_expect(trace.size() == 500, "A complete recording has exactly 500 positions")
	if trace.size() == 500:
		_expect(trace[0] == Vector2(230, 379) and trace[499] == Vector2(230, 517),
			"Replay contains the first movement and the real final hold position")
	_walk(room, SOUTH, 61)
	_expect(room.ghost_positions[0] == room.live and room.live == Vector2(230, 499),
		"Live and ghost can overlap without slowing or blocking each other")
	_walk(room, EAST, 1)
	_expect(room.ghost_positions[0] == Vector2(230, 501) and room.gates_open.P,
		"Ghost sample 62 opens the door while the live actor is outside the plate")
	_key(room, KEY_R)
	_expect(room.recordings.is_empty() and room.loop_number == 1 and not room.gates_open.P,
		"R removes ghosts and clears the plate and door")
	_walk(room, SOUTH, 70)
	_walk(room, STOP, 120)
	_walk(room, NORTH, 12)
	_finish_recording(room)
	_walk(room, EAST, 198)
	_expect(room.live == Vector2(626, 377) and room.gates_open.P, "Live body can cross into an open doorway")
	_walk(room, EAST, 1)
	_expect(room.live == Vector2(586, 377) and not room.gates_open.P,
		"A ghost leaving the plate closes the door and sends the overlapping player back to the entry side")
	room.free()


func _record_first_echo(room: Room) -> void:
	_walk(room, SOUTH, 70)
	_finish_recording(room)


func _test_deadline() -> void:
	print("Deadline: tick 499 clears, tick 500 times out, and ghosts cannot win")
	var room: Room = _open(1)
	_record_first_echo(room)
	_walk(room, EAST, 1)
	_walk(room, STOP, 153)
	_walk(room, EAST, 344)
	_expect(room.tick == 498 and room.live == Vector2(920, 377) and room.phase == Room.Phase.RUNNING,
		"Player at tick 498 is physically outside the exit")
	_walk(room, EAST, 1)
	_expect(room.tick == 499 and room.phase == Room.Phase.CLEARED and _last_outcome() == "clear",
		"Entering the real exit on tick 499 wins")
	var exit_trace: PackedVector2Array = _last_samples()
	_key(room, KEY_R)
	_record_first_echo(room)
	_walk(room, EAST, 1)
	_walk(room, STOP, 154)
	_walk(room, EAST, 345)
	var timed_out: PackedVector2Array = _last_samples()
	_expect(_last_outcome() == "timeout" and timed_out.size() == 500,
		"Arrival on tick 500 emits a full timeout recording")
	if timed_out.size() == 500:
		_expect(timed_out[499].distance_to(room.layout.exit) <= Room.EXIT_RADIUS,
			"The timeout attempt actually reaches the exit on its final sample")
	_expect(room.phase == Room.Phase.READY and room.tick == 0 and room.loop_number == 1
		and room.recordings.is_empty(), "Final failed loop resets the whole room")
	if exit_trace.size() == 499:
		exit_trace.append(exit_trace[498])
		room.recordings.append(exit_trace)
		room._start_attempt()
		_walk(room, SOUTH, 20)
		_walk(room, STOP, 479)
		_expect(room.ghost_positions[0].distance_to(room.layout.exit) <= Room.EXIT_RADIUS
			and room.phase == Room.Phase.RUNNING, "A ghost replaying a real winning route cannot clear the room")
	room.free()


func _record_concert_plate(room: Room, plate: String) -> void:
	var first: bool = plate == "1"
	_walk(room, NORTH if first else SOUTH, 55)
	_walk(room, EAST, 94 if first else 144)
	_expect(not room.plates_active[plate], "Concert plate %s stays off until the endpoint" % plate)
	_walk(room, EAST, 1)
	_expect(room.tick == (150 if first else 200) and room.plates_active[plate],
		"Concert plate %s has the designed arrival time" % plate)
	_finish_recording(room)


func _test_in_concert() -> void:
	print("In Concert: two synchronized plates and the nine-second exit")
	var room: Room = _open(2)
	_walk(room, EAST, 220)
	_walk(room, EAST + NORTH, 20)
	_expect(room.live == Vector2(640, 400), "Locked rail door blocks cardinal and diagonal attempts")
	_key(room, KEY_R)
	_record_concert_plate(room, "1")
	_record_concert_plate(room, "2")
	_expect(room.recordings.size() == 2 and room.loop_number == 3, "Two recordings use two of three loops")
	_walk(room, EAST, 149)
	_expect(not room.plates_active["1"] and not room.plates_active["2"], "Neither replay has arrived before tick 150")
	_walk(room, EAST, 1)
	_expect(room.plates_active["1"] and not room.gates_open.SYNC, "A single occupied plate cannot open the door")
	_walk(room, EAST, 49)
	_expect(not room.plates_active["2"] and not room.gates_open.SYNC, "Door stays locked through tick 199")
	_walk(room, EAST, 1)
	_expect(room.plates_active["2"] and room.gates_open.SYNC, "Door opens when both replaying ghosts hold their plates")
	_walk(room, EAST, 249)
	_expect(room.live == Vector2(1098, 400) and room.phase == Room.Phase.RUNNING, "Exit lane measures 900 pixels")
	_walk(room, EAST, 1)
	_expect(room.phase == Room.Phase.CLEARED and room.tick == 450, "Concert route clears at exactly 9.00 seconds")
	room.free()


func _record_cross_plate(room: Room, plate: String) -> void:
	var legs: Array = {
		"A": [[NORTH, 75], [EAST, 25]],
		"B": [[WEST, 35], [NORTH, 65], [WEST, 103], [NORTH, 25], [EAST, 72]],
		"C": [[WEST, 142], [NORTH, 48], [EAST, 87], [SOUTH, 23], [WEST, 65], [SOUTH, 13], [EAST, 22]],
		"D": [[SOUTH, 75], [WEST, 135], [NORTH, 35], [EAST, 105]],
	}[plate]
	for index in range(legs.size() - 1):
		_walk(room, legs[index][0], legs[index][1])
	var last: Array = legs.back()
	_walk(room, last[0], last[1] - 1)
	_expect(not room.plates_active[plate], "Crosscurrent plate %s activates only at its endpoint" % plate)
	_walk(room, last[0], 1)
	var expected_ticks: int = {"A": 100, "B": 300, "C": 400, "D": 350}[plate]
	_expect(room.tick == expected_ticks and room.plates_active[plate],
		"Crosscurrent plate %s is reached on tick %d" % [plate, expected_ticks])
	var traveled: float = _trace_length(room.layout.spawn, room.recording)
	_expect(is_equal_approx(traveled, expected_ticks * 2.0), "Crosscurrent %s route covers its full distance" % plate)
	var endpoint: Vector2 = room.live
	_walk(room, -last[0], 5)
	_expect(room.live == endpoint, "Plate %s is a one-way dead end" % plate)
	_finish_recording(room)


func _trace_length(start: Vector2, trace: PackedVector2Array) -> float:
	var traveled: float = 0.0
	var previous: Vector2 = start
	for point in trace:
		traveled += previous.distance_to(point)
		previous = point
	return traveled


func _test_crosscurrent() -> void:
	print("Crosscurrent: physical timing, all four gate pairs, and both successful recording orders")
	var room: Room = _open(3)
	var graph: RailNetwork = room.layout.rail
	var routes: Array[String] = []
	_find_exit_routes(graph, "spawn", [], "", routes)
	routes.sort()
	_expect(routes == ["AC", "AD", "BC", "BD"], "Every simple spawn-to-exit route crosses both walls in order")
	for edge in graph.edges:
		_expect(fmod(edge.length, Room.STEP_DISTANCE) == 0.0, "Each rail leg fits the fixed movement step")
	_walk(room, EAST, 30)
	_walk(room, EAST, 15)
	_expect(room.live == Vector2(430, 400), "Main fork cannot be crossed straight ahead")
	_walk(room, NORTH, 25)
	_walk(room, EAST, 45)
	_walk(room, EAST + SOUTH, 40)
	_expect(room.live == Vector2(520, 350), "A locked first gate blocks diagonal input at the wall")
	room.free()
	_test_cross_pair("A", "C", false, 600, Vector2(970, 300))
	_test_cross_pair("A", "D", false, 450, Vector2(1020, 450))
	_test_cross_pair("A", "D", true, 450, Vector2(1020, 450))
	_test_cross_pair("B", "C", false, 700, Vector2(820, 350))
	_test_cross_pair("B", "D", false, 550, Vector2(920, 450))


func _find_exit_routes(graph: RailNetwork, node: String, visited: Array, gates: String, results: Array[String]) -> void:
	if node == "exit":
		results.append(gates)
		return
	var path: Array = visited + [node]
	for index in graph.outgoing.get(node, []):
		var edge: Dictionary = graph.edges[index]
		if not path.has(edge.to):
			_find_exit_routes(graph, edge.to, path, gates + edge.gate, results)


func _test_cross_pair(first: String, second: String, reverse: bool, earliest: int, end_point: Vector2) -> void:
	var room: Room = _open(3)
	_record_cross_plate(room, second if reverse else first)
	_record_cross_plate(room, first if reverse else second)
	_expect(room.recordings.size() == 2, "Crosscurrent permits a maximum of two ghosts")
	var upper_first: bool = first == "A"
	var upper_second: bool = second == "C"
	var first_open: int = 100 if upper_first else 300
	var second_open: int = 400 if upper_second else 350
	var first_gate := Vector2(520, 350 if upper_first else 450)
	var second_gate := Vector2(820, 350 if upper_second else 450)
	_walk(room, EAST, 30)
	_walk(room, NORTH if upper_first else SOUTH, 25)
	_walk(room, EAST, 45)
	_expect(room.live == first_gate and room.tick == 100, "Either first gate is 200 pixels from spawn")
	if not upper_first:
		_walk(room, EAST, 199)
		_expect(room.live == first_gate and not room.gates_open.B, "B holds the player at the wall through tick 299")
		_walk(room, STOP, 1)
	_expect(room.gates_open[first] and room.tick == first_open, "First gate releases at the recorded arrival")
	_walk(room, EAST, 75)
	if upper_first != upper_second:
		_walk(room, NORTH if upper_second else SOUTH, 50)
	var second_arrival: int = first_open + (150 if upper_first == upper_second else 200)
	_walk(room, EAST, 75)
	if second_arrival == Room.LOOP_TICKS:
		_expect(_last_outcome() == "timeout", "B to C reaches the second wall at the deadline")
	else:
		_expect(room.live == second_gate and room.tick == second_arrival, "Wall crossing uses the full same-row or cross-row distance")
		if room.tick < second_open:
			_walk(room, EAST, second_open - room.tick - 1)
			_expect(room.live == second_gate and not room.gates_open[second], "Second gate remains solid until its plate is active")
			_walk(room, STOP, 1)
		_expect(room.gates_open[second], "Second gate opens on the ghost's arrival")
		if upper_second:
			_walk(room, EAST, 60)
			_walk(room, NORTH, 25)
			_walk(room, EAST, Room.LOOP_TICKS - room.tick)
		else:
			_walk(room, EAST, mini(100, Room.LOOP_TICKS - room.tick))

	var post_ticks: int = _measure_exit_lane(room.layout.rail, upper_second)
	_expect(post_ticks == (200 if upper_second else 100), "Exit lane measures %.1f seconds of physical motion" % (post_ticks * 0.02))
	_expect(maxi(second_arrival, second_open) + post_ticks == earliest,
		"%s–%s earliest finish is %.1f seconds" % [first, second, earliest * 0.02])
	var trace: PackedVector2Array = _last_samples()
	_expect(not trace.is_empty() and trace[-1] == end_point, "%s–%s actually ends at the expected map position" % [first, second])
	if earliest < Room.LOOP_TICKS:
		_expect(room.phase == Room.Phase.CLEARED and room.tick == earliest,
			"A–D clears at 9.00 seconds when recorded %s first" % (second if reverse else first))
	else:
		_expect(_last_outcome() == "timeout" and room.recordings.is_empty() and room.phase == Room.Phase.READY,
			"%s–%s times out and clears the recorded ghosts" % [first, second])
	room.free()


func _measure_exit_lane(graph: RailNetwork, upper: bool) -> int:
	var cursor := RailNetwork.Cursor.new()
	cursor.node = "c" if upper else "d"
	var legs: Array = [[EAST, 60], [NORTH, 25], [EAST, 40], [SOUTH, 75]] if upper else [[EAST, 100]]
	var open: Dictionary = {"C": true, "D": true}
	var tick_count: int = 0
	var position: Vector2 = graph.nodes[cursor.node]
	for leg in legs:
		for unused in range(leg[1]):
			var next: Vector2 = graph.advance(cursor, leg[0], Room.STEP_DISTANCE, open)
			if next.distance_to(position) == Room.STEP_DISTANCE:
				tick_count += 1
			position = next
	_expect(cursor.node == "exit" and position == Vector2(1020, 450), "Both exit lanes end at the actual goal")
	return tick_count


func _record_blue(room: Room, hold: bool) -> void:
	_walk(room, WEST, 149)
	_expect(not room.lasers_safe(), "Blue switch leaves lasers on through tick 149")
	_walk(room, WEST, 1)
	_expect(room.tick == 150 and room.lasers_safe(), "Blue switch goes safe on tick 150")
	if not hold:
		_walk(room, STOP, 46)
		_walk(room, EAST, 8)
	_finish_recording(room)


func _test_blue_hour() -> void:
	print("Blue Hour: safe staging, wall collision, both live laser rows, and final victory")
	var room: Room = _open(4)
	_walk(room, EAST, 50)
	_walk(room, NORTH, 100)
	_expect(room.live == Vector2(620, 454), "Laser row walls prevent going around the emitters")
	_key(room, KEY_R)
	_record_blue(room, true)
	_walk(room, NORTH, 48)
	_expect(_last_outcome() == "laser" and room.recordings.is_empty() and room.live == room.layout.spawn,
		"Crossing the first energized row before a ghost arrives resets all actors")
	_walk(room, STOP, 1)
	_record_blue(room, false)
	_walk(room, NORTH, 20)
	_walk(room, STOP, 130)
	_walk(room, NORTH, 47)
	_expect(room.live == Vector2(520, 391) and not room.lasers_safe(), "Both rows reactivate when the ghost releases blue")
	_walk(room, NORTH, 10)
	var hit_trace: PackedVector2Array = _last_samples()
	_expect(_last_outcome() == "laser" and not hit_trace.is_empty() and hit_trace[-1] == Vector2(520, 371)
		and room.recordings.is_empty(), "The second energized row independently causes a full reset")
	_walk(room, STOP, 1)
	_record_blue(room, true)
	_walk(room, NORTH, 20)
	_walk(room, STOP, 129)
	_expect(room.live == Vector2(520, 485) and not room.lasers_safe(), "Waiting line is safe while the live signal is active")
	_walk(room, STOP, 1)
	_expect(room.lasers_safe() and room.ghost_positions[0] == Vector2(220, 525),
		"The recorded ghost switches both lasers off after three seconds")
	_walk(room, NORTH, 96)
	_walk(room, EAST, 101)
	_expect(room.phase == Room.Phase.CLEARED and room.tick == 347 and room.room_number == 4,
		"Final room clears 3.94 seconds after the safe signal")
	room.free()


func _test_campaign() -> void:
	print("Campaign: actual scene transition order and restart from victory")
	var result: Error = change_scene_to_file(Layout.SCENES[0])
	_expect(result == OK, "Project campaign opens the first real scene")
	await scene_changed
	for number in range(1, 5):
		var room: Room = current_scene
		room.process_mode = Node.PROCESS_MODE_DISABLED
		_expect(room.room_number == number, "Enter advances to room %d in the campaign" % number)
		match number:
			1:
				_record_first_echo(room)
				_walk(room, EAST, 346)
			2:
				_record_concert_plate(room, "1")
				_record_concert_plate(room, "2")
				_walk(room, EAST, 450)
			3:
				_record_cross_plate(room, "D")
				_record_cross_plate(room, "A")
				_walk(room, EAST, 30)
				_walk(room, NORTH, 25)
				_walk(room, EAST, 120)
				_walk(room, SOUTH, 50)
				_walk(room, EAST, 75)
				_walk(room, STOP, 50)
				_walk(room, EAST, 100)
			4:
				_record_blue(room, true)
				_walk(room, NORTH, 20)
				_walk(room, STOP, 130)
				_walk(room, NORTH, 96)
				_walk(room, EAST, 101)
		_expect(room.phase == Room.Phase.CLEARED, "Campaign room %d clears through gameplay" % number)
		if room.phase != Room.Phase.CLEARED:
			return
		_key(room, KEY_ENTER)
		await scene_changed
	var restart: Room = current_scene
	_expect(restart.room_number == 1 and restart.phase == Room.Phase.READY and restart.recordings.is_empty(),
		"Enter after final victory starts a fresh campaign")
