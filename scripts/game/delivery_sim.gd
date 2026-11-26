class_name DeliverySim
extends RefCounted
## One delivery, as a fixed-step simulation (SimulationTicks). No nodes, no
## randomness: the outcome depends only on what the player can see - the
## ground each edge of the route is made of, the abilities and speed of the
## monsters sent, and which way is taken at the fork.
##
## One or two carriers. The first sets off from the post office; if a second
## was sent, the parcel changes hands at the relay. A carrier that reaches
## ground it cannot cross stops there (outcome "blocked", with the edge and
## why); a delivery still on the road when the time limit passes is "late".

const DT := 1.0 / 60.0

var graph: RouteGraph
var parcel: Dictionary
var tuning: Dictionary
## The carriers in order: [{id, name, abilities, speed}] (see GameData.carrier).
var crew: Array = []
## Which way at the fork: "long" (round by road) until the player says otherwise.
var branch: String = "long"

var tick: int = 0
var time: float = 0.0
## "moving" | "handoff" | "dropoff" | "done"
var state: String = "moving"
## "" while under way, then "delivered" | "blocked" | "late"
var outcome: String = ""
var dead: bool = false           ## true once the delivery is over, however it ended
var carrier: int = 0
var edge_id: String = ""
var along: float = 0.0
var pos: Vector2 = Vector2.ZERO  ## where the parcel is, on the grid
var heading: Vector2 = Vector2(0, -1)
var at_node: String = "office"
var walked: PackedStringArray = []   ## edges crossed so far, in order
var stops_done: int = 0
var bonus_taken: bool = false
var fork_passed: bool = false
var branch_taken: String = ""
var blocked_edge: String = ""
var wait_left: float = 0.0
var events: Array[Dictionary] = []

var _stops: Array = []
var _relay: String = ""
var _handed: bool = false
var _window_told: bool = false


func _init(p_graph: RouteGraph, p_parcel: Dictionary, p_crew: Array, p_tuning: Dictionary) -> void:
	graph = p_graph
	parcel = p_parcel
	tuning = p_tuning
	crew = p_crew
	_stops = parcel["stops"]
	_relay = str(parcel.get("relay", ""))
	pos = graph.nodes["office"]
	events.append({"type": "leg", "carrier": 0})
	_enter_next_edge()


# ---- what the player can do --------------------------------------------------------------
## Is there still a choice to make at the fork?
func can_choose() -> bool:
	return not dead and has_fork() and not fork_passed


func has_fork() -> bool:
	return bool(parcel.get("fork", false)) and not graph.fork_node().is_empty()


## Picks the way at the fork ("short" or "long"). False once the fork is behind.
func choose(way: String) -> bool:
	if not can_choose() or not (way in ["short", "long"]):
		return false
	if way != branch:
		branch = way
		events.append({"type": "chosen", "branch": way})
	return true


## True while the carrier is close enough to the fork for the choice to be offered.
func window_open() -> bool:
	return can_choose() and distance_to_fork() <= float(tuning["junction_window_tiles"])


## Tiles still to walk before the fork (0 once it is reached or if there is none).
func distance_to_fork() -> float:
	if not has_fork() or fork_passed:
		return 0.0
	var fork := graph.fork_node()
	var total := graph.length(edge_id) - along
	var node := str(graph.edge(edge_id).get("to", ""))
	var guard := 0
	while node != fork and guard < 32:
		guard += 1
		var options := graph.out_edges(node)
		if options.is_empty():
			return 0.0
		total += graph.length(str(options[0]))
		node = str(graph.edge(str(options[0]))["to"])
	return total


func current() -> Dictionary:
	return crew[carrier] if carrier < crew.size() else {}


## The speed of the carrier on the edge it is on, in tiles a second.
func speed_now() -> float:
	return float(current().get("speed", 1.0)) * graph.pace(edge_id)


# ---- the clock --------------------------------------------------------------------------
func step() -> void:
	if dead:
		return
	tick += 1
	time += DT
	if time > float(parcel["limit"]) + 0.000001:
		_finish("late")
		return
	if has_fork() and not _window_told and window_open():
		_window_told = true
		events.append({"type": "window_open"})
	match state:
		"handoff", "dropoff":
			wait_left -= DT
			if wait_left <= 0.000001:
				_after_wait()
		"moving":
			var was := along
			along += speed_now() * DT
			var bonus: Dictionary = parcel.get("bonus", {})
			if not bonus_taken and str(bonus.get("edge", "")) == edge_id and was <= float(bonus["along"]) and along >= float(bonus["along"]):
				bonus_taken = true
				events.append({"type": "bonus", "at": graph.point_on(edge_id, float(bonus["along"]))})
			if along >= graph.length(edge_id) - 0.000001:
				_arrive()
			else:
				pos = graph.point_on(edge_id, along)
				heading = graph.heading_on(edge_id, along)


## Runs the delivery to its end (tests, the solver). Returns result().
func run_to_end(max_ticks: int = 36000) -> Dictionary:
	var guard := 0
	while not dead and guard < max_ticks:
		guard += 1
		step()
	return result()


func _arrive() -> void:
	var e := graph.edge(edge_id)
	pos = graph.nodes[str(e["to"])]
	at_node = str(e["to"])
	walked.append(edge_id)
	events.append({"type": "leave", "edge": edge_id, "terrain": graph.terrain_of(edge_id), "carrier": carrier})
	if stops_done < _stops.size() and at_node == str(_stops[stops_done]):
		state = "dropoff"
		wait_left = float(tuning["dropoff_seconds"])
		events.append({"type": "dropoff", "stop": stops_done, "node": at_node, "last": stops_done == _stops.size() - 1})
		return
	_maybe_hand_over()


func _after_wait() -> void:
	if state == "dropoff":
		stops_done += 1
		if stops_done >= _stops.size():
			_finish("delivered")
			return
		state = "moving"
		_maybe_hand_over()
		return
	# the handoff is done: the second carrier sets off
	carrier = 1
	state = "moving"
	events.append({"type": "leg", "carrier": 1})
	_enter_next_edge()


func _maybe_hand_over() -> void:
	if not _handed and crew.size() > 1 and not _relay.is_empty() and at_node == _relay:
		_handed = true
		state = "handoff"
		wait_left = float(tuning["handoff_seconds"])
		events.append({"type": "handoff", "from": 0, "to": 1, "node": at_node})
		return
	_enter_next_edge()


func _enter_next_edge() -> void:
	var options := graph.out_edges(at_node)
	if options.is_empty():
		_finish("delivered" if stops_done >= _stops.size() else "blocked")
		return
	var next := str(options[0])
	if options.size() > 1:
		next = branch if options.has(branch) else str(options[0])
		fork_passed = true
		branch_taken = next
		events.append({"type": "fork", "branch": next})
	if not graph.can_cross(next, current().get("abilities", [])):
		blocked_edge = next
		pos = graph.nodes[at_node]
		events.append({"type": "blocked", "edge": next, "terrain": graph.terrain_of(next), "needs": graph.needs(next), "carrier": carrier, "node": at_node})
		_finish("blocked")
		return
	edge_id = next
	along = 0.0
	state = "moving"
	heading = graph.heading_on(next, 0.0)
	events.append({"type": "enter", "edge": next, "terrain": graph.terrain_of(next), "carrier": carrier})


func _finish(how: String) -> void:
	outcome = how
	dead = true
	state = "done"
	events.append({"type": how, "time": time})


# ---- the result ---------------------------------------------------------------------------
## What happened and why:
##   outcome, time, branch, bonus, swift (within par), stops_done,
##   blocked_edge / blocked_terrain / needs / carrier (for "blocked"), text (one sentence for the player)
func result() -> Dictionary:
	var out := {
		"outcome": outcome, "time": time, "branch": branch_taken, "bonus": bonus_taken and outcome == "delivered",
		"swift": outcome == "delivered" and time <= float(parcel["par"]) + 0.000001,
		"stops_done": stops_done, "blocked_edge": blocked_edge, "blocked_terrain": "", "needs": "", "carrier": str(current().get("id", "")),
		"text": "",
	}
	var who := str(current().get("name", "The carrier"))
	match outcome:
		"delivered":
			out["text"] = "Delivered in %.1f seconds." % time
		"blocked":
			var terrain := graph.terrain_of(blocked_edge)
			var need := graph.needs(blocked_edge)
			out["blocked_terrain"] = terrain
			out["needs"] = need
			out["text"] = explain_block(who, terrain, need, blocked_edge == "short")
		"late":
			out["text"] = "The bell rang after %d seconds and the parcel was still on the road. Try a faster carrier, a training star or a shorter way." % int(float(parcel["limit"]))
	return out


## One sentence that names the ground that stopped a carrier and what crossing it takes.
static func explain_block(who: String, terrain: String, need: String, on_short_cut: bool) -> String:
	var can := {"fly": "fly", "swim": "swim", "tunnel": "tunnel"}
	var kind := {"fly": "flier", "swim": "swimmer", "tunnel": "tunneller"}
	var text := "%s was stopped at the %s: %s cannot %s." % [who, terrain, who, str(can.get(need, need))]
	if on_short_cut:
		text += " Take the long way round, or send a %s on that leg." % str(kind.get(need, need))
	else:
		text += " That leg needs a %s." % str(kind.get(need, need))
	return text


# ---- who may be sent (T01) ------------------------------------------------------------------
## How many route slots a parcel has: one, or two when the parcel can change hands at a relay.
static func slots(p_parcel: Dictionary) -> int:
	return 2 if not str(p_parcel.get("relay", "")).is_empty() else 1


## Is this crew allowed to set off? `crew_ids` holds one species id per slot ("" = empty);
## `owned` is the list of species on the crew. An illegal crew cannot start:
##   {"ok": false, "why": code, "text": what to tell the player}
static func check_crew(p_parcel: Dictionary, crew_ids: Array, owned: Array) -> Dictionary:
	var room := slots(p_parcel)
	var picked: Array = []
	for i in crew_ids.size():
		var id := str(crew_ids[i])
		if id.is_empty():
			continue
		if i >= room:
			return {"ok": false, "why": "too_many", "text": "This delivery has room for %s." % ("one carrier" if room == 1 else "two carriers")}
		if not owned.has(id):
			return {"ok": false, "why": "not_owned", "text": "That monster has not joined the crew yet."}
		if picked.has(id):
			return {"ok": false, "why": "twice", "text": "One monster cannot carry both legs. Pick two different monsters."}
		picked.append(id)
	if crew_ids.is_empty() or str(crew_ids[0]).is_empty():
		if picked.is_empty():
			return {"ok": false, "why": "empty", "text": "Drag a monster into the first slot."}
		return {"ok": false, "why": "no_lead", "text": "The first slot sets off from the post office: it cannot be empty."}
	return {"ok": true, "why": "", "text": ""}
