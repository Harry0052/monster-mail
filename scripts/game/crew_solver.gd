class_name CrewSolver
extends RefCounted
## Tries every crew a roster allows on a parcel, both ways at the fork, and
## says what each would do. It proves that every parcel can be delivered with
## the starters, shows what the best crew earns, and gives the play-test bot
## something to send.


## Every legal crew for a parcel from these species ids (one slot: singles; two slots: singles and ordered pairs).
static func crews(parcel: Dictionary, owned: Array) -> Array:
	var out: Array = []
	for a in owned:
		out.append([str(a)])
	if DeliverySim.slots(parcel) > 1:
		for a in owned:
			for b in owned:
				if a != b:
					out.append([str(a), str(b)])
	return out


## Runs one delivery to its end. `stars` maps species id -> training stars.
static func run(parcel: Dictionary, crew_ids: Array, branch: String, stars: Dictionary = {}) -> Dictionary:
	var crew: Array = []
	for id in crew_ids:
		if not str(id).is_empty():
			crew.append(GameData.carrier(str(id), int(stars.get(str(id), 0))))
	var sim := DeliverySim.new(GameData.graph(str(parcel["route"])), parcel, crew, GameData.tuning)
	sim.choose(branch)
	return sim.run_to_end()


## Every crew and branch with its result: [{crew, branch, result}], best first
## (delivered, then most stars of speed and bonus, then fastest).
static func survey(parcel: Dictionary, owned: Array, stars: Dictionary = {}) -> Array:
	var out: Array = []
	var branches := ["long", "short"] if bool(parcel.get("fork", false)) else ["long"]
	for crew_ids in crews(parcel, owned):
		for branch in branches:
			out.append({"crew": crew_ids, "branch": branch, "result": run(parcel, crew_ids, str(branch), stars)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) > _rank(b))
	return out


static func _rank(entry: Dictionary) -> float:
	var r: Dictionary = entry["result"]
	if str(r["outcome"]) != "delivered":
		return -1000.0 - float(r["time"]) * 0.001
	return 100.0 * (float(int(bool(r["swift"]))) + float(int(bool(r["bonus"])))) - float(r["time"])


## The best thing to send: {crew, branch, result} ({} if nothing delivers).
static func best(parcel: Dictionary, owned: Array, stars: Dictionary = {}) -> Dictionary:
	var all := survey(parcel, owned, stars)
	if all.is_empty() or str(all[0]["result"]["outcome"]) != "delivered":
		return {}
	return all[0]
