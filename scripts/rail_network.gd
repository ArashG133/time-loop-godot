extends RefCounted


class Cursor:
	var node: String = "spawn"
	var edge: int = -1
	var distance: float = 0.0


var nodes: Dictionary = {}
var edges: Array[Dictionary] = []
var outgoing: Dictionary = {}


func route(ids: Array[String], points: Array[Vector2], gate_nodes: Dictionary = {}) -> void:
	for index in range(ids.size()):
		var id: String = ids[index]
		assert(not nodes.has(id) or nodes[id] == points[index])
		nodes[id] = points[index]
		if index == ids.size() - 1:
			continue
		var offset: Vector2 = points[index + 1] - points[index]
		assert((offset.x == 0.0) != (offset.y == 0.0))
		if not outgoing.has(id):
			outgoing[id] = []
		outgoing[id].append(edges.size())
		edges.append({
			"from": id, "to": ids[index + 1], "direction": offset.normalized(),
			"length": offset.length(), "gate": gate_nodes.get(id, ""),
		})


func next_edge(node: String, axis: Vector2, open_gates: Dictionary) -> int:
	var best: int = -1
	var alignment: float = 0.0
	for index in outgoing.get(node, []):
		var edge: Dictionary = edges[index]
		var score: float = axis.dot(edge.direction)
		if score > alignment and (edge.gate.is_empty() or open_gates.get(edge.gate, false)):
			alignment = score
			best = index
	return best


func advance(cursor: Cursor, axis: Vector2, distance: float, open_gates: Dictionary) -> Vector2:
	if cursor.edge == -1:
		cursor.edge = next_edge(cursor.node, axis, open_gates)
		if cursor.edge == -1:
			return nodes[cursor.node]
	var edge: Dictionary = edges[cursor.edge]
	if axis.dot(edge.direction) > 0.0:
		cursor.distance = minf(cursor.distance + distance, edge.length)
		if cursor.distance == edge.length:
			cursor.node = edge.to
			cursor.edge = -1
			cursor.distance = 0.0
			return nodes[cursor.node]
	return nodes[edge.from] + edge.direction * cursor.distance
