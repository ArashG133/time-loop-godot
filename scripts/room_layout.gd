extends RefCounted

const RailNetwork = preload("res://scripts/rail_network.gd")

const SCENES: Array[String] = [
	"res://levels/01_first_echo.tscn",
	"res://levels/02_in_concert.tscn",
	"res://levels/03_crosscurrent.tscn",
	"res://levels/04_blue_hour.tscn",
]
const FLOOR := Rect2(68, 200, 1144, 382)
const MINT := Color("9cecc2")
const GOLD := Color("f2ca82")
const LILAC := Color("c6b4ff")
const BLUE := Color("74d9ff")

var title: String
var objective: String
var direction_tip: String
var loop_limit: int
var accent: Color
var spawn: Vector2
var exit: Vector2
var walls: Array[Rect2] = []
var plates: Array[Dictionary] = []
var gates: Array[Dictionary] = []
var lasers: Array[Rect2] = []
var rail: RailNetwork


func _init(number: int) -> void:
	match number:
		1: _first_echo()
		2: _in_concert()
		3: _crosscurrent()
		4: _blue_hour()


func _plate(id: String, point: Vector2, color: Color, caption: String, node: String = "") -> void:
	plates.append({"id": id, "point": point, "color": color, "caption": caption, "node": node})


func _gate(id: String, rect: Rect2, links: Array[String], color: Color) -> void:
	gates.append({"id": id, "rect": rect, "links": links, "color": color})


func _first_echo() -> void:
	title = "First Echo"
	objective = "Leave a ghost on the plate, then run through the open door."
	direction_tip = "Stay on the plate until the loop ends. Your ghost will repeat the run."
	loop_limit = 2
	accent = MINT
	spawn = Vector2(230, 377)
	exit = Vector2(940, 377)
	walls.assign([Rect2(596, 200, 28, 133), Rect2(596, 421, 28, 161)])
	_plate("P", Vector2(230, 518), MINT, "HOLD PLATE")
	_gate("P", Rect2(596, 333, 28, 88), ["P"], MINT)


func _in_concert() -> void:
	title = "In Concert"
	objective = "Record one ghost on each plate. The door opens when both plates are held."
	direction_tip = "Follow a lit lane. At a corner or junction, press the direction you want to take."
	loop_limit = 3
	accent = GOLD
	spawn = Vector2(200, 400)
	exit = Vector2(1100, 400)
	walls.assign([Rect2(626, 200, 28, 160), Rect2(626, 440, 28, 142)])
	_plate("1", Vector2(390, 290), MINT, "3s", "p1")
	_plate("2", Vector2(490, 510), GOLD, "4s", "p2")
	_gate("SYNC", Rect2(626, 360, 28, 80), ["1", "2"], GOLD)
	rail = RailNetwork.new()
	rail.route(["spawn", "upper", "p1"], [spawn, Vector2(200, 290), Vector2(390, 290)])
	rail.route(["spawn", "lower", "p2"], [spawn, Vector2(200, 510), Vector2(490, 510)])
	rail.route(["spawn", "sync", "exit"], [spawn, Vector2(640, 400), exit], {"sync": "SYNC"})


func _crosscurrent() -> void:
	title = "Crosscurrent"
	objective = "Record two plates, then choose one gate in each wall. The lower exit lane is shorter."
	direction_tip = "Follow the arrows. Hold at each plate, then use the middle link to switch rows on your exit run."
	loop_limit = 3
	accent = LILAC
	spawn = Vector2(370, 400)
	exit = Vector2(1020, 450)
	_plate("A", Vector2(420, 250), MINT, "2s", "pa")
	_plate("B", Vector2(238, 220), GOLD, "6s", "pb")
	_plate("C", Vector2(174, 376), LILAC, "8s", "pc")
	_plate("D", Vector2(310, 480), BLUE, "7s", "pd")
	for x in [520, 820]:
		walls.append(Rect2(x - 12, 200, 24, 120))
		walls.append(Rect2(x - 12, 380, 24, 40))
		walls.append(Rect2(x - 12, 480, 24, 102))
	_gate("A", Rect2(508, 320, 24, 60), ["A"], MINT)
	_gate("B", Rect2(508, 420, 24, 60), ["B"], GOLD)
	_gate("C", Rect2(808, 320, 24, 60), ["C"], LILAC)
	_gate("D", Rect2(808, 420, 24, 60), ["D"], BLUE)
	rail = RailNetwork.new()
	rail.route(["spawn", "a_turn", "pa"], [spawn, Vector2(370, 250), Vector2(420, 250)])
	rail.route(["spawn", "west", "b_upper", "b_west", "b_top", "pb"], [
		spawn, Vector2(300, 400), Vector2(300, 270), Vector2(94, 270), Vector2(94, 220), Vector2(238, 220),
	])
	rail.route(["west", "c_west", "c_top", "c_east", "c_inner_east", "c_inner_west", "c_bottom", "pc"], [
		Vector2(300, 400), Vector2(86, 400), Vector2(86, 304), Vector2(260, 304),
		Vector2(260, 350), Vector2(130, 350), Vector2(130, 376), Vector2(174, 376),
	])
	rail.route(["spawn", "d_south", "d_west", "d_upper", "pd"], [
		spawn, Vector2(370, 550), Vector2(100, 550), Vector2(100, 480), Vector2(310, 480),
	])
	rail.route(["spawn", "approach", "a_corner", "a", "upper", "c", "c_post", "c_bend", "c_far", "exit"], [
		spawn, Vector2(430, 400), Vector2(430, 350), Vector2(520, 350), Vector2(670, 350),
		Vector2(820, 350), Vector2(940, 350), Vector2(940, 300), Vector2(1020, 300), exit,
	], {"a": "A", "c": "C"})
	rail.route(["approach", "b_corner", "b", "lower", "d", "exit"], [
		Vector2(430, 400), Vector2(430, 450), Vector2(520, 450), Vector2(670, 450), Vector2(820, 450), exit,
	], {"b": "B", "d": "D"})
	rail.route(["upper", "lower"], [Vector2(670, 350), Vector2(670, 450)])
	rail.route(["lower", "upper"], [Vector2(670, 450), Vector2(670, 350)])


func _blue_hour() -> void:
	title = "Blue Hour"
	objective = "Leave a ghost on the blue plate. Cross both laser rows while the signal says SAFE."
	direction_tip = "Move up to the waiting line to start your run. Wait for SAFE before crossing."
	loop_limit = 2
	accent = BLUE
	spawn = Vector2(520, 525)
	exit = Vector2(740, 293)
	walls.assign([
		Rect2(68, 342, 392, 32), Rect2(580, 342, 632, 32),
		Rect2(68, 412, 392, 32), Rect2(580, 412, 632, 32),
	])
	_plate("BLUE", Vector2(202, 525), BLUE, "LASER SWITCH")
	lasers.assign([Rect2(460, 354, 120, 8), Rect2(460, 424, 120, 8)])
