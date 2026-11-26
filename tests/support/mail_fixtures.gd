class_name MailFixtures
extends RefCounted
## Shared set-ups for the Monster Mail tests.

const STARTERS: Array = ["flit", "paddle", "burrow"]
const EVERYONE: Array = ["flit", "paddle", "burrow", "skimmer", "mudskip", "drillbat"]


## A brand-new save, as the game makes it.
static func fresh() -> Dictionary:
	GameData.ensure_loaded()
	var d: Dictionary = Progress.DEFAULTS.duplicate(true)
	d["settings"] = {"music": 0.7, "sfx": 1.0, "haptics": true, "reduced_motion": false, "large_text": false}
	d["tutorial_complete"] = false
	d["unlocked_content_ids"] = []
	d["completed_level_ids"] = []
	Progress.sanitize(d)
	return d


## A save with every species on the crew and plenty of stamps.
static func rich(stamps: int = 500) -> Dictionary:
	var d := fresh()
	for id in EVERYONE:
		d["roster"][id] = 0
	d["stamps"] = stamps
	d["lifetime_stamps"] = stamps
	return d


static func sim(parcel_id: String, crew_ids: Array, stars: Dictionary = {}) -> DeliverySim:
	var p := GameData.parcel(parcel_id)
	var crew: Array = []
	for id in crew_ids:
		crew.append(GameData.carrier(str(id), int(stars.get(str(id), 0))))
	return DeliverySim.new(GameData.graph(str(p["route"])), p, crew, GameData.tuning)


## What a delivery must do, worked out from nothing but what is drawn on the route: the ground each
## edge is made of, its length, and the abilities and speed of the carriers. Independent of the sim.
##   {"outcome", "time", "blocked_edge", "bonus"}
static func foretell(parcel_id: String, crew_ids: Array, branch: String, stars: Dictionary = {}) -> Dictionary:
	var p := GameData.parcel(parcel_id)
	var g := GameData.graph(str(p["route"]))
	var t: Dictionary = GameData.tuning
	var stops: Array = p["stops"]
	var edges := g.path(str(stops[stops.size() - 1]), branch)
	var relay := str(p.get("relay", ""))
	var carrier := 0
	var time := 0.0
	var stop_no := 0
	var bonus := false
	var limit := float(p["limit"])
	for edge_id in edges:
		var who := GameData.carrier(str(crew_ids[carrier]), int(stars.get(str(crew_ids[carrier]), 0)))
		var need := str(t["terrain"][g.terrain_of(edge_id)]["needs"])
		if not need.is_empty() and not (who["abilities"] as Array).has(need):
			return {"outcome": "blocked" if time <= limit else "late", "time": time, "blocked_edge": edge_id, "bonus": false}
		time += g.length(edge_id) / (float(who["speed"]) * float(t["terrain"][g.terrain_of(edge_id)]["pace"]))
		if str((p.get("bonus", {}) as Dictionary).get("edge", "")) == edge_id:
			bonus = true
		if time > limit:
			return {"outcome": "late", "time": limit, "blocked_edge": "", "bonus": false}
		var node := str(g.edge(edge_id)["to"])
		if stop_no < stops.size() and node == str(stops[stop_no]):
			time += float(t["dropoff_seconds"])
			stop_no += 1
			if time > limit:
				return {"outcome": "late", "time": limit, "blocked_edge": "", "bonus": false}
			if stop_no >= stops.size():
				break
		if node == relay and crew_ids.size() > 1 and carrier == 0:
			carrier = 1
			time += float(t["handoff_seconds"])
			if time > limit:
				return {"outcome": "late", "time": limit, "blocked_edge": "", "bonus": false}
	return {"outcome": "delivered", "time": time, "blocked_edge": "", "bonus": bonus}


## Runs a whole delivery through a session and pays it out. Returns {"start", "result", "banked"}.
static func deliver(d: Dictionary, session: RunSession, crew_ids: Array, branch: String = "long") -> Dictionary:
	var started := session.start(d, crew_ids)
	if not bool(started["ok"]):
		return {"start": started, "result": {}, "banked": {}}
	session.sim.choose(branch)
	var result := session.sim.run_to_end()
	return {"start": started, "result": result, "banked": session.finish(d)}
