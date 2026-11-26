class_name RouteGraph
extends RefCounted
## One delivery route: named places on a grid, joined by edges of road,
## canyon, river or hill. What an edge is made of is what the player sees
## drawn on the map, and it is all that decides who can cross it.

var id: String = ""
var title: String = ""
var def: Dictionary = {}
var nodes: Dictionary = {}       ## node id -> Vector2 (grid position)
var edges: Dictionary = {}       ## edge id -> {id, from, to, terrain, points: PackedVector2Array, length: float}
var edge_ids: PackedStringArray = []
var _out: Dictionary = {}        ## node id -> [edge ids leaving it]
var _terrain: Dictionary = {}


func _init(route_def: Dictionary, tuning: Dictionary) -> void:
	def = route_def
	id = str(route_def.get("id", ""))
	title = str(route_def.get("name", ""))
	_terrain = tuning["terrain"]
	for key in route_def["nodes"]:
		var at: Array = route_def["nodes"][key]
		nodes[str(key)] = Vector2(float(at[0]), float(at[1]))
	for raw in route_def["edges"]:
		var pts := PackedVector2Array()
		for p in raw["points"]:
			pts.append(Vector2(float(p[0]), float(p[1])))
		var total := 0.0
		for i in range(1, pts.size()):
			total += pts[i - 1].distance_to(pts[i])
		var e := {"id": str(raw["id"]), "from": str(raw["from"]), "to": str(raw["to"]), "terrain": str(raw["terrain"]), "points": pts, "length": total}
		edges[str(e["id"])] = e
		edge_ids.append(str(e["id"]))
		if not _out.has(str(e["from"])):
			_out[str(e["from"])] = []
		(_out[str(e["from"])] as Array).append(str(e["id"]))


func edge(edge_id: String) -> Dictionary:
	return edges.get(edge_id, {})


func terrain_of(edge_id: String) -> String:
	return str(edge(edge_id).get("terrain", "road"))


## The ability an edge asks for ("" = anyone can walk it).
func needs(edge_id: String) -> String:
	return str(_terrain[terrain_of(edge_id)]["needs"])


## How fast a monster that can cross this ground moves on it, compared with a road.
func pace(edge_id: String) -> float:
	return float(_terrain[terrain_of(edge_id)]["pace"])


func length(edge_id: String) -> float:
	return float(edge(edge_id).get("length", 0.0))


func can_cross(edge_id: String, abilities: Array) -> bool:
	var need := needs(edge_id)
	return need.is_empty() or abilities.has(need)


## The node where the route splits ("" if it never does).
func fork_node() -> String:
	for key in _out:
		if (_out[key] as Array).size() > 1:
			return str(key)
	return ""


## The edges that leave a node.
func out_edges(node: String) -> Array:
	return _out.get(node, [])


## The edges walked from the office to `last_stop`, taking `branch` ("short" or "long") at the fork.
func path(last_stop: String, branch: String = "long") -> PackedStringArray:
	var out: PackedStringArray = []
	var at := "office"
	var guard := 0
	while at != last_stop and guard < 64:
		guard += 1
		var options := out_edges(at)
		if options.is_empty():
			return PackedStringArray()
		var pick := str(options[0])
		if options.size() > 1:
			pick = branch if options.has(branch) else str(options[0])
		out.append(pick)
		at = str(edges[pick]["to"])
	return out if at == last_stop else PackedStringArray()


## The grid position `along` tiles into an edge.
func point_on(edge_id: String, along: float) -> Vector2:
	var e := edge(edge_id)
	if e.is_empty():
		return Vector2.ZERO
	var pts: PackedVector2Array = e["points"]
	var left := clampf(along, 0.0, float(e["length"]))
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if left <= seg or i == pts.size() - 1:
			return pts[i - 1].lerp(pts[i], clampf(left / maxf(seg, 0.0001), 0.0, 1.0))
		left -= seg
	return pts[pts.size() - 1]


## The direction of travel `along` tiles into an edge (a unit vector on the grid).
func heading_on(edge_id: String, along: float) -> Vector2:
	var e := edge(edge_id)
	if e.is_empty():
		return Vector2(0, -1)
	var pts: PackedVector2Array = e["points"]
	var left := clampf(along, 0.0, float(e["length"]))
	for i in range(1, pts.size()):
		var seg := pts[i - 1].distance_to(pts[i])
		if left <= seg or i == pts.size() - 1:
			return (pts[i] - pts[i - 1]).normalized()
		left -= seg
	return Vector2(0, -1)
