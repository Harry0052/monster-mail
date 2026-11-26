class_name IsoView
extends Control
## The delivery route as an isometric toy-box diorama: grass, the road, the
## obstacles (a canyon, a river, a hill with a tunnel), the post office, the
## two houses, the lost stamp - and the monsters carrying the parcel.
##
## It draws what the rules say and nothing else: every edge is drawn as the
## ground it is made of, with the symbol of the ability it asks for above it.
## That is what makes the route readable before anything moves.

const BUILDINGS := ["post", "house1", "house2"]
## Room kept above the farthest tile (a carrier with a parcel on its head) and below the nearest, in tiles.
const HEAD := 1.05
const FOOT := 0.45

var graph: RouteGraph
var parcel: Dictionary = {}
## Where the diorama goes, in this control's coordinates.
var area: Rect2 = Rect2(0, 0, 366, 300)
## The delivery being watched (null for a still preview).
var sim: DeliverySim
## Species ids of the crew, lead first ("" = empty slot): the waiting second carrier is drawn at the relay.
var crew_ids: Array = []
## Which way is planned at the fork ("short" / "long"); drawn brighter.
var planned: String = "long"
## An edge to flag as the one that stopped the delivery.
var blocked_edge: String = ""
## Which leg to light up (0, 1; -1 = none), used while slots are being filled.
var lit_leg: int = -1

var _t: float = 0.0
var _mood: Dictionary = {}       # carrier index -> mood
var _emerge: float = 0.0         # the second carrier's entrance at the relay (0..1)
var _laid_for: RouteGraph
var _tiles: Dictionary = {}      # Vector2i -> true
var _order: Array[Vector2i] = [] # the tiles, back to front
var _u: Vector2 = Vector2.ZERO   # the least and greatest x - y of the diorama (left to right)
var _v: Vector2 = Vector2.ZERO   # the least and greatest x + y (back to front)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	if sim != null and sim.state == "handoff":
		_emerge = minf(1.0, _emerge + delta * 2.5)
	queue_redraw()


func set_mood(carrier: int, mood: String) -> void:
	_mood[carrier] = mood


# ---- geometry -------------------------------------------------------------------------
## Which tiles the diorama has: the route, the buildings, and the grass right beside them.
## Fitting the screen to that (and not to a square board) is what lets the tiles be big.
func _lay_out() -> void:
	if _laid_for == graph or graph == null:
		return
	_laid_for = graph
	_tiles.clear()
	var core: Array[Vector2i] = []
	for id in graph.edge_ids:
		for k in int(round(graph.length(id))) + 1:
			var g := graph.point_on(id, float(k))
			core.append(Vector2i(roundi(g.x), roundi(g.y)))
	for key in BUILDINGS:
		if graph.def.has(key):
			var at: Array = graph.def[key]["at"]
			core.append(Vector2i(int(at[0]), int(at[1])))
	_u = Vector2(INF, -INF)
	_v = Vector2(INF, -INF)
	for t in core:
		_u = Vector2(minf(_u.x, t.x - t.y), maxf(_u.y, t.x - t.y))
		_v = Vector2(minf(_v.x, t.x + t.y), maxf(_v.y, t.x + t.y))
	for t in core:
		_tiles[t] = true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := t + d
			if n.x - n.y >= _u.x and n.x - n.y <= _u.y and n.x + n.y >= _v.x and n.x + n.y <= _v.y:
				_tiles[n] = true
	_order.assign(_tiles.keys())
	_order.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return p.x + p.y < q.x + q.y or (p.x + p.y == q.x + q.y and p.x < q.x))


## The width of one tile on screen (its height is half of that).
func tile() -> float:
	_lay_out()
	var wide := area.size.x / ((_u.y - _u.x) * 0.5 + 1.1)
	var tall := (area.size.y - 8.0) / ((_v.y - _v.x) * 0.25 + HEAD + FOOT)
	return clampf(minf(wide, tall), 24.0, 112.0)


## The screen position of a grid point (the middle of a tile's top face).
func to_screen(g: Vector2) -> Vector2:
	var tw := tile()
	var high := ((_v.y - _v.x) * 0.25 + HEAD + FOOT) * tw
	var top := area.position.y + (area.size.y - high) * 0.5 + HEAD * tw
	var mid_u := (_u.x + _u.y) * 0.5
	return Vector2(area.position.x + area.size.x * 0.5 + (g.x - g.y - mid_u) * tw * 0.5, top + (g.x + g.y - _v.x) * tw * 0.25)


## The screen position of the parcel's carrier right now.
func carrier_pos() -> Vector2:
	return to_screen(sim.pos) if sim != null else to_screen(graph.nodes["office"])


## The screen position of the middle of an edge.
func edge_mid(edge_id: String) -> Vector2:
	return to_screen(graph.point_on(edge_id, graph.length(edge_id) * 0.5))


func node_pos(node: String) -> Vector2:
	return to_screen(graph.nodes[node])


# ---- drawing --------------------------------------------------------------------------
func _draw() -> void:
	if graph == null:
		return
	var tw := tile()
	var calm := App.reduced_motion()
	# what each tile is: grass, or the ground of the edge that runs over it
	var ground := {}
	for id in graph.edge_ids:
		var e := graph.edge(id)
		var steps := int(round(float(e["length"])))
		for k in steps + 1:
			var g := graph.point_on(id, float(k))
			var key := Vector2i(int(round(g.x)), int(round(g.y)))
			var kind := str(e["terrain"])
			# the ends of an obstacle are its banks: plain road
			if kind != "road" and (k == 0 or k == steps):
				kind = "road"
			if not ground.has(key) or kind != "road":
				ground[key] = {"kind": kind, "edge": id}
	for key in _order:
		var cell: Dictionary = ground.get(key, {"kind": "grass", "edge": ""})
		_draw_tile(to_screen(Vector2(key)), tw, str(cell["kind"]), posmod(key.x + key.y, 2) == 0, str(cell["edge"]), calm)
	# the hill is a mound over its tiles (drawn after the ground it sits on)
	for id in graph.edge_ids:
		if graph.terrain_of(id) == "hill":
			_draw_hill(id, tw)
	_draw_route_marks(tw)
	_draw_bonus(tw, calm)
	# buildings behind the carrier, the carrier, then the buildings in front of it
	var here: Vector2 = sim.pos if sim != null else graph.nodes["office"]
	var depth: float = here.x + here.y
	_draw_buildings(tw, depth, false)
	_draw_carriers(tw, calm)
	_draw_buildings(tw, depth, true)
	_draw_requirements(tw)


func _diamond(at: Vector2, tw: float, grow: float = 0.0) -> PackedVector2Array:
	var hw := tw * 0.5 + grow
	var hh := tw * 0.25 + grow * 0.5
	return PackedVector2Array([at + Vector2(0, -hh), at + Vector2(hw, 0), at + Vector2(0, hh), at + Vector2(-hw, 0)])


func _draw_tile(at: Vector2, tw: float, kind: String, even: bool, edge_id: String, calm: bool) -> void:
	var depth := tw * 0.16
	var top := Pal.GRASS if even else Pal.GRASS.lightened(0.07)
	var side := Pal.GRASS_DEEP
	match kind:
		"road":
			top = Pal.PARCHMENT_PALE
			side = Pal.PARCHMENT_DEEP
		"river":
			top = Pal.WATER
			side = Pal.WATER_DEEP
		"canyon":
			top = Color("5E3D30")
			side = Color("4A2F25")
	var lit := lit_leg >= 0 and not edge_id.is_empty() and _leg_of(edge_id) == lit_leg
	# the two visible side faces, then the top
	draw_colored_polygon(PackedVector2Array([at + Vector2(-tw * 0.5, 0), at + Vector2(0, tw * 0.25), at + Vector2(0, tw * 0.25 + depth), at + Vector2(-tw * 0.5, depth)]), side.darkened(0.08))
	draw_colored_polygon(PackedVector2Array([at + Vector2(tw * 0.5, 0), at + Vector2(0, tw * 0.25), at + Vector2(0, tw * 0.25 + depth), at + Vector2(tw * 0.5, depth)]), side.darkened(0.2))
	if kind == "canyon":
		# a gap: the far walls of the chasm, and the dark below
		draw_colored_polygon(_diamond(at, tw), Color("3A251D"))
		draw_colored_polygon(PackedVector2Array([at + Vector2(-tw * 0.5, 0), at + Vector2(0, -tw * 0.25), at + Vector2(0, -tw * 0.25 + depth * 1.6), at + Vector2(-tw * 0.5, depth * 1.6)]), Color("8A5A44"))
		draw_colored_polygon(PackedVector2Array([at + Vector2(tw * 0.5, 0), at + Vector2(0, -tw * 0.25), at + Vector2(0, -tw * 0.25 + depth * 1.6), at + Vector2(tw * 0.5, depth * 1.6)]), Color("6E4636"))
		return
	draw_colored_polygon(_diamond(at, tw), top)
	if kind == "river":
		for k in 2:
			var phase := 0.0 if calm else _t * 0.9 + float(k) * 0.5
			var off := Vector2(sin(phase + at.x * 0.05) * tw * 0.08, (float(k) - 0.5) * tw * 0.12)
			draw_line(at + off + Vector2(-tw * 0.16, 0), at + off + Vector2(tw * 0.16, 0), Draw.alpha(Color.WHITE, 0.55), maxf(1.5, tw * 0.035), true)
	elif kind == "road":
		draw_colored_polygon(_diamond(at, tw, -tw * 0.1), Pal.PARCHMENT.lightened(0.12))
	elif kind == "grass" and even:
		draw_circle(at + Vector2(-tw * 0.14, 0.02 * tw), tw * 0.035, Pal.GRASS_DEEP)
		draw_circle(at + Vector2(tw * 0.1, -0.05 * tw), tw * 0.03, Pal.GRASS_DEEP)
	if lit and kind != "grass":
		var rim := _diamond(at, tw, -tw * 0.03)
		rim.append(rim[0])
		draw_polyline(rim, Pal.GOLD, maxf(2.0, tw * 0.06), true)


func _draw_hill(edge_id: String, tw: float) -> void:
	var e := graph.edge(edge_id)
	var steps := int(round(float(e["length"])))
	if steps < 2:
		return
	var a := to_screen(graph.point_on(edge_id, 1.0))
	var b := to_screen(graph.point_on(edge_id, float(steps - 1)))
	var mid := (a + b) * 0.5
	var along := (b - a)
	var span := maxf(along.length(), tw * 0.5) * 0.5 + tw * 0.5
	var dir := along.normalized() if along.length() > 1.0 else Vector2(1, 0)
	var height := tw * 0.62
	# a soft mound: stacked ellipses drawn along the edge
	for k in 7:
		var u := float(k) / 6.0
		var c := mid + dir * lerpf(-span * 0.62, span * 0.62, u)
		var r := tw * (0.42 + 0.2 * sin(u * PI))
		Draw.ellipse(self, c + Vector2(0, -height * 0.25 * sin(u * PI)), Vector2(r, r * 0.62 + height * 0.3 * sin(u * PI)), Pal.GRASS_DEEP, 20)
	for k in 5:
		var u := float(k) / 4.0
		var c := mid + dir * lerpf(-span * 0.5, span * 0.5, u)
		Draw.ellipse(self, c + Vector2(-tw * 0.05, -height * (0.3 + 0.25 * sin(u * PI))), Vector2(tw * 0.26, tw * 0.13), Pal.GRASS.lightened(0.05), 14)
	# the two tunnel mouths, on the banks
	for end in [graph.point_on(edge_id, 0.62), graph.point_on(edge_id, float(steps) - 0.62)]:
		var m := to_screen(end)
		Draw.ellipse(self, m + Vector2(0, -tw * 0.1), Vector2(tw * 0.2, tw * 0.22), Pal.ROCK_DEEP, 16)
		Draw.ellipse(self, m + Vector2(0, -tw * 0.07), Vector2(tw * 0.14, tw * 0.17), Color("2B2118"), 16)


## The path, as dots on the road: the planned way bright, the other way faint.
func _draw_route_marks(tw: float) -> void:
	if not bool(parcel.get("fork", false)):
		return
	for way in ["short", "long"]:
		var id := str(way)
		if not graph.edges.has(id):
			continue
		var chosen: bool = (sim.branch_taken if sim != null and sim.fork_passed else planned) == id
		var length := graph.length(id)
		var n := int(length * 2.0)
		for k in range(1, n):
			var at := to_screen(graph.point_on(id, float(k) * 0.5))
			draw_circle(at, tw * (0.06 if chosen else 0.04), Pal.PURPLE if chosen else Draw.alpha(Pal.INK, 0.25))


## The post office and the two houses. `in_front` picks the ones nearer than `depth` (x + y).
func _draw_buildings(tw: float, depth: float, in_front: bool) -> void:
	var def := graph.def
	var stops: Array = parcel.get("stops", [])
	for key in BUILDINGS:
		if not def.has(key):
			continue
		var at: Array = def[key]["at"]
		if (float(at[0]) + float(at[1]) > depth + 0.01) != in_front:
			continue
		var here := to_screen(Vector2(float(at[0]), float(at[1])))
		if key == "post":
			_draw_house(here, tw * 0.84, Pal.PURPLE, Pal.CORAL, true)
			continue
		_draw_house(here, tw * 0.74, Pal.TEAL if key == "house1" else Pal.GOLD, Pal.PURPLE_DEEP, false)
	if in_front:
		return
	for key in ["house1", "house2"]:
		if not def.has(key):
			continue
		var door := str(def[key]["door"])
		if stops.has(door):
			# a mailbox at the door that is waiting for a delivery
			var post := node_pos(door) + Vector2(tw * 0.33, -tw * 0.02)
			draw_line(post, post + Vector2(0, -tw * 0.3), Pal.INK, maxf(2.0, tw * 0.05), true)
			Draw.rounded_rect(self, Rect2(post.x - tw * 0.14, post.y - tw * 0.46, tw * 0.28, tw * 0.18), Pal.CORAL, tw * 0.06)
			var done := sim != null and sim.stops_done > stops.find(door)
			if done:
				draw_circle(post + Vector2(0, -tw * 0.66), tw * 0.13, Pal.TEAL_DEEP)
				draw_polyline(PackedVector2Array([post + Vector2(-tw * 0.06, -tw * 0.66), post + Vector2(-tw * 0.01, -tw * 0.61), post + Vector2(tw * 0.07, -tw * 0.71)]), Pal.CREAM, maxf(2.0, tw * 0.04), true)


## A toy-box house: a cube with a pitched roof (the post office has a flag).
func _draw_house(at: Vector2, s: float, wall: Color, roof: Color, office: bool) -> void:
	var w := s * 0.5
	var h := s * 0.55
	Draw.ellipse(self, at + Vector2(0, s * 0.12), Vector2(w * 1.05, w * 0.5), Draw.alpha(Pal.SHADOW, 0.2), 16)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-w, 0), at + Vector2(0, w * 0.5), at + Vector2(0, w * 0.5 - h), at + Vector2(-w, -h)]), wall)
	draw_colored_polygon(PackedVector2Array([at + Vector2(w, 0), at + Vector2(0, w * 0.5), at + Vector2(0, w * 0.5 - h), at + Vector2(w, -h)]), wall.darkened(0.18))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-w * 1.12, -h + w * 0.04), at + Vector2(0, w * 0.6 - h), at + Vector2(0, -h - w * 0.75), at + Vector2(-w * 0.55, -h - w * 0.62)]), roof)
	draw_colored_polygon(PackedVector2Array([at + Vector2(w * 1.12, -h + w * 0.04), at + Vector2(0, w * 0.6 - h), at + Vector2(0, -h - w * 0.75), at + Vector2(w * 0.55, -h - w * 0.62)]), roof.darkened(0.15))
	# a door and a window
	draw_colored_polygon(PackedVector2Array([at + Vector2(-w * 0.62, -h * 0.02 + w * 0.19), at + Vector2(-w * 0.34, -h * 0.02 + w * 0.33), at + Vector2(-w * 0.34, -h * 0.5 + w * 0.33), at + Vector2(-w * 0.62, -h * 0.5 + w * 0.19)]), Pal.INK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(w * 0.3, -h * 0.3 + w * 0.3), at + Vector2(w * 0.68, -h * 0.3 + w * 0.11), at + Vector2(w * 0.68, -h * 0.66 + w * 0.11), at + Vector2(w * 0.3, -h * 0.66 + w * 0.3)]), Pal.CREAM)
	if office:
		var pole := at + Vector2(-w * 1.25, w * 0.1)
		draw_line(pole, pole + Vector2(0, -s * 0.95), Pal.INK, maxf(2.0, s * 0.045), true)
		draw_colored_polygon(PackedVector2Array([pole + Vector2(0, -s * 0.95), pole + Vector2(-s * 0.3, -s * 0.86), pole + Vector2(0, -s * 0.76)]), Pal.CORAL)


func _draw_bonus(tw: float, calm: bool) -> void:
	var bonus: Dictionary = parcel.get("bonus", {})
	if bonus.is_empty() or not graph.edges.has(str(bonus["edge"])):
		return
	if sim != null and sim.bonus_taken:
		return
	var at := to_screen(graph.point_on(str(bonus["edge"]), float(bonus["along"])))
	var bob := 0.0 if calm else sin(_t * 3.0) * tw * 0.04
	Draw.ellipse(self, at + Vector2(0, tw * 0.04), Vector2(tw * 0.14, tw * 0.06), Draw.alpha(Pal.SHADOW, 0.25), 12)
	MonsterArt.stamp(self, at + Vector2(0, -tw * 0.3 + bob), tw * 0.15)


## Above each obstacle, the symbol of the ability it asks for (and a cross where a delivery was stopped).
func _draw_requirements(tw: float) -> void:
	for id in graph.edge_ids:
		var need := graph.needs(id)
		if need.is_empty():
			continue
		# an obstacle the parcel will not come near is shown fainter
		var relevant := _on_this_delivery(id)
		var at := edge_mid(id) + Vector2(0, -tw * (0.95 if graph.terrain_of(id) == "hill" else 0.55))
		MonsterArt.badge(self, at, tw * 0.24, need, relevant)
		if blocked_edge == id:
			Draw.ring(self, at, tw * 0.34, Pal.CORAL_DEEP, maxf(3.0, tw * 0.07))
			draw_line(at + Vector2(-tw * 0.2, -tw * 0.2), at + Vector2(tw * 0.2, tw * 0.2), Pal.CORAL_DEEP, maxf(3.0, tw * 0.07), true)


func _on_this_delivery(edge_id: String) -> bool:
	var stops: Array = parcel.get("stops", [])
	if stops.is_empty():
		return true
	var last := str(stops[stops.size() - 1])
	return graph.path(last, "short").has(edge_id) or graph.path(last, "long").has(edge_id)


## Which leg an edge belongs to: 0 up to the relay, 1 after it (-1 if the delivery never walks it).
func _leg_of(edge_id: String) -> int:
	if not _on_this_delivery(edge_id):
		return -1
	var relay := str(parcel.get("relay", ""))
	if relay.is_empty():
		return 0
	return 0 if graph.path(relay, "long").has(edge_id) else 1


func _draw_carriers(tw: float, calm: bool) -> void:
	var size := tw * 0.36
	# the second carrier waits at the relay until the parcel reaches it
	if crew_ids.size() > 1 and not str(crew_ids[1]).is_empty() and (sim == null or sim.carrier == 0) and graph.nodes.has(str(parcel.get("relay", ""))):
		var wait_at := node_pos(str(parcel["relay"])) + Vector2(-tw * 0.34, -size * 0.9)
		var pop := 1.0 if sim == null or sim.state != "handoff" else 1.0 + 0.2 * sin(_emerge * PI)
		MonsterArt.monster(self, wait_at, size * 0.9 * pop, str(crew_ids[1]), {"mood": str(_mood.get(1, "idle")), "t": _t, "flip": true})
	if sim == null:
		if not crew_ids.is_empty() and not str(crew_ids[0]).is_empty():
			MonsterArt.monster(self, node_pos("office") + Vector2(0, -size * 0.9), size, str(crew_ids[0]), {"mood": "idle", "t": _t})
		return
	var who := str(sim.current().get("id", "flit"))
	var at := to_screen(sim.pos)
	var terrain := graph.terrain_of(sim.edge_id) if sim.state == "moving" else "road"
	var lift := size * 0.9
	var mood := str(_mood.get(sim.carrier, "idle"))
	var facing_left := to_screen(sim.pos + sim.heading).x < at.x
	# the first carrier, once it has handed over, stays at the relay
	if sim.carrier == 1 and crew_ids.size() > 0:
		MonsterArt.monster(self, node_pos(str(parcel["relay"])) + Vector2(-tw * 0.34, -size * 0.9), size * 0.9, str(crew_ids[0]), {"mood": str(_mood.get(0, "happy")), "t": _t, "flip": true})
	match terrain if not sim.dead else "road":
		"canyon":
			# a swoop: down into the gap and up again
			var u := clampf(sim.along / maxf(0.001, graph.length(sim.edge_id)), 0.0, 1.0)
			lift += size * (0.9 - 1.5 * sin(u * PI))
			mood = "effort"
		"river":
			lift -= size * 0.45
			mood = "effort"
			if not calm:
				Draw.ring(self, at + Vector2(0, -tw * 0.02), tw * (0.16 + 0.1 * fposmod(_t * 1.6, 1.0)), Draw.alpha(Color.WHITE, 0.6 * (1.0 - fposmod(_t * 1.6, 1.0))), 2.0)
		"hill":
			# under the hill: only a trail of dirt shows where it is
			var u := clampf(sim.along / maxf(0.001, graph.length(sim.edge_id)), 0.0, 1.0)
			if u > 0.2 and u < 0.8:
				for k in 3:
					var jitter := Vector2(sin(_t * 9.0 + float(k) * 2.1), cos(_t * 7.0 + float(k))) * tw * 0.06 * (0.0 if calm else 1.0)
					draw_circle(at + Vector2(0, -tw * 0.5) + jitter + Vector2((float(k) - 1.0) * tw * 0.1, 0), tw * 0.05, Pal.ROCK)
				return
			mood = "effort"
	Draw.ellipse(self, at + Vector2(0, tw * 0.03), Vector2(size * 0.7, size * 0.3), Draw.alpha(Pal.SHADOW, 0.22), 14)
	MonsterArt.monster(self, at + Vector2(0, -lift), size, who, {"mood": mood, "t": _t, "flip": facing_left})
	# the parcel rides on its head
	MonsterArt.sticker(self, at + Vector2(0, -lift - size * 1.25), size * 0.42, str(parcel.get("sticker", "letter")))
