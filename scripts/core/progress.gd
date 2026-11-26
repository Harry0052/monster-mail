class_name Progress
extends RefCounted
## CrewRoster and StampWallet: everything Monster Mail keeps between sessions.
## Pure functions on the save Dictionary. A delivery pays out exactly once
## (keyed by attempt id), stars are earned once each, and a delivery that was
## abandoned pays nothing.

const SAVE_VERSION := 1
const STAR_KEYS: PackedStringArray = ["speed", "safe", "bonus"]
const STAR_NAMES := {"speed": "Swift", "safe": "First try", "bonus": "Lost stamp"}

const DEFAULTS := {
	"settings": {},
	"stamps": 0,
	"lifetime_stamps": 0,
	"roster": {},
	"parcels": {},
	"next_attempt_id": 1,
	"last_banked_attempt": 0,
}


static func sanitize(d: Dictionary) -> void:
	GameData.ensure_loaded()
	d["stamps"] = maxi(0, int(d["stamps"]))
	d["lifetime_stamps"] = maxi(int(d["lifetime_stamps"]), int(d["stamps"]))
	d["last_banked_attempt"] = maxi(0, int(d["last_banked_attempt"]))
	d["next_attempt_id"] = maxi(int(d["last_banked_attempt"]) + 1, int(d["next_attempt_id"]))
	# the crew: known species, 0..max training stars; the starters are always on it
	var max_stars := int(GameData.tuning["training"]["max_stars"])
	var roster := {}
	var raw_roster: Dictionary = d["roster"] if typeof(d.get("roster")) == TYPE_DICTIONARY else {}
	for s in GameData.species_list():
		var id := str(s["id"])
		if raw_roster.has(id) and typeof(raw_roster[id]) in [TYPE_INT, TYPE_FLOAT]:
			roster[id] = clampi(int(raw_roster[id]), 0, max_stars)
		elif bool(s.get("starter", false)):
			roster[id] = 0
	d["roster"] = roster
	# the parcels: one record each
	var parcels := {}
	var raw_parcels: Dictionary = d["parcels"] if typeof(d.get("parcels")) == TYPE_DICTIONARY else {}
	for p in GameData.parcels():
		var id := str(p["id"])
		var raw: Dictionary = raw_parcels[id] if typeof(raw_parcels.get(id)) == TYPE_DICTIONARY else {}
		var delivered := typeof(raw.get("delivered")) == TYPE_BOOL and bool(raw["delivered"])
		var stars: Array = []
		if delivered and typeof(raw.get("stars")) == TYPE_ARRAY:
			for key in STAR_KEYS:
				if (raw["stars"] as Array).has(key):
					stars.append(key)
		var crew: Array = []
		if typeof(raw.get("crew")) == TYPE_ARRAY:
			for c in raw["crew"]:
				if crew.size() < DeliverySim.slots(p):
					crew.append(str(c) if roster.has(str(c)) and not crew.has(str(c)) else "")
		parcels[id] = {
			"delivered": delivered, "stars": stars,
			"best_time": maxf(0.0, _num(raw.get("best_time"), 0.0)) if delivered else 0.0,
			"attempts": maxi(0, int(_num(raw.get("attempts"), 0.0))),
			"crew": crew,
		}
	d["parcels"] = parcels
	# the blueprint's generic lists always contain the crew and the parcels delivered
	if typeof(d.get("unlocked_content_ids")) == TYPE_ARRAY:
		for id in roster:
			if not (d["unlocked_content_ids"] as Array).has(id):
				(d["unlocked_content_ids"] as Array).append(id)
	if typeof(d.get("completed_level_ids")) == TYPE_ARRAY:
		for id in parcels:
			if bool(parcels[id]["delivered"]) and not (d["completed_level_ids"] as Array).has(id):
				(d["completed_level_ids"] as Array).append(id)


static func _num(v: Variant, fallback: float) -> float:
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)):
		return float(v)
	return fallback


# ---- the crew ----------------------------------------------------------------------------
## The species on the crew, in catalog order.
static func owned(d: Dictionary) -> Array:
	var out: Array = []
	for s in GameData.species_list():
		if (d["roster"] as Dictionary).has(str(s["id"])):
			out.append(str(s["id"]))
	return out


static func is_owned(d: Dictionary, species_id: String) -> bool:
	return (d["roster"] as Dictionary).has(species_id)


static func stars_of(d: Dictionary, species_id: String) -> int:
	return int((d["roster"] as Dictionary).get(species_id, 0))


## A carrier for the simulation with this save's training.
static func carrier(d: Dictionary, species_id: String) -> Dictionary:
	return GameData.carrier(species_id, stars_of(d, species_id))


## Recruits a species for its price in stamps. Once.
static func recruit(d: Dictionary, species_id: String) -> Dictionary:
	var s := GameData.species(species_id)
	if s.is_empty():
		return {"ok": false, "why": "unknown", "text": "There is no such monster."}
	if is_owned(d, species_id):
		return {"ok": false, "why": "owned", "text": "%s is already on the crew." % str(s["name"])}
	var cost := int(s["cost"])
	if int(d["stamps"]) < cost:
		return {"ok": false, "why": "short", "text": "%s costs %d stamps. You have %d." % [str(s["name"]), cost, int(d["stamps"])]}
	d["stamps"] = int(d["stamps"]) - cost
	d["roster"][species_id] = 0
	return {"ok": true, "cost": cost}


## What the next training star costs (-1 when fully trained or not on the crew).
static func train_cost(d: Dictionary, species_id: String) -> int:
	if not is_owned(d, species_id):
		return -1
	var costs: Array = GameData.tuning["training"]["costs"]
	var have := stars_of(d, species_id)
	return int(costs[have]) if have < mini(costs.size(), int(GameData.tuning["training"]["max_stars"])) else -1


## Buys one training star: the monster gets faster.
static func train(d: Dictionary, species_id: String) -> Dictionary:
	var s := GameData.species(species_id)
	if s.is_empty() or not is_owned(d, species_id):
		return {"ok": false, "why": "not_owned", "text": "That monster is not on the crew."}
	var cost := train_cost(d, species_id)
	if cost < 0:
		return {"ok": false, "why": "max", "text": "%s is fully trained." % str(s["name"])}
	if int(d["stamps"]) < cost:
		return {"ok": false, "why": "short", "text": "A training star costs %d stamps. You have %d." % [cost, int(d["stamps"])]}
	d["stamps"] = int(d["stamps"]) - cost
	d["roster"][species_id] = stars_of(d, species_id) + 1
	return {"ok": true, "cost": cost, "stars": stars_of(d, species_id)}


# ---- the parcels ----------------------------------------------------------------------------
static func record(d: Dictionary, parcel_id: String) -> Dictionary:
	return (d["parcels"] as Dictionary).get(parcel_id, {})


static func delivered(d: Dictionary, parcel_id: String) -> bool:
	return bool(record(d, parcel_id).get("delivered", false))


static func stars(d: Dictionary, parcel_id: String) -> Array:
	return record(d, parcel_id).get("stars", [])


static func deliveries(d: Dictionary) -> int:
	var n := 0
	for p in GameData.parcels():
		if delivered(d, str(p["id"])):
			n += 1
	return n


static func total_stars(d: Dictionary) -> int:
	var n := 0
	for p in GameData.parcels():
		n += stars(d, str(p["id"])).size()
	return n


static func max_stars() -> int:
	return GameData.parcels().size() * STAR_KEYS.size()


## Have enough deliveries been made for the branch office (the later parcels) to open?
static func branch_open(d: Dictionary) -> bool:
	return deliveries(d) >= int(GameData.tuning["branch_unlock_after"])


## Can this parcel be taken out? The tutorial parcels open one after another; the rest open with the branch office.
static func parcel_open(d: Dictionary, parcel_id: String) -> bool:
	var p := GameData.parcel(parcel_id)
	if p.is_empty():
		return false
	if not bool(p.get("tutorial", false)):
		return branch_open(d)
	for other in GameData.parcels():
		if str(other["id"]) == parcel_id:
			return true
		if bool(other.get("tutorial", false)) and not delivered(d, str(other["id"])):
			return false
	return true


## Why a parcel cannot be taken out yet ("" if it can).
static func locked_text(d: Dictionary, parcel_id: String) -> String:
	if parcel_open(d, parcel_id):
		return ""
	var p := GameData.parcel(parcel_id)
	if bool(p.get("tutorial", false)):
		return "Deliver the parcel before this one first."
	var left := int(GameData.tuning["branch_unlock_after"]) - deliveries(d)
	return "Opens with the branch office: %d more %s." % [left, "delivery" if left == 1 else "deliveries"]


## The next parcel worth taking out: the first open one that is not delivered, else the first with stars missing.
static func next_parcel(d: Dictionary) -> String:
	for p in GameData.parcels():
		if parcel_open(d, str(p["id"])) and not delivered(d, str(p["id"])):
			return str(p["id"])
	for p in GameData.parcels():
		if parcel_open(d, str(p["id"])) and stars(d, str(p["id"])).size() < STAR_KEYS.size():
			return str(p["id"])
	return ""


static func remember_crew(d: Dictionary, parcel_id: String, crew_ids: Array) -> void:
	if (d["parcels"] as Dictionary).has(parcel_id):
		d["parcels"][parcel_id]["crew"] = crew_ids.duplicate()


# ---- attempts and rewards ---------------------------------------------------------------------
## Starts counting a delivery attempt. Returns its id (used to pay it out once).
static func begin_attempt(d: Dictionary, parcel_id: String) -> int:
	var id := int(d["next_attempt_id"])
	d["next_attempt_id"] = id + 1
	if (d["parcels"] as Dictionary).has(parcel_id):
		d["parcels"][parcel_id]["attempts"] = int(d["parcels"][parcel_id]["attempts"]) + 1
	return id


## Pays out a finished delivery, once. `result` is DeliverySim.result(); `safe` says whether this was
## the first attempt of this visit. A delivery that did not arrive, an attempt that was already paid,
## or one older than the last paid, gets nothing:
##   {"banked": bool, "stamps": gained now, "first": first delivery of this parcel, "new_stars": [...], "stars": [...]}
static func bank(d: Dictionary, attempt_id: int, parcel_id: String, result: Dictionary, safe: bool) -> Dictionary:
	var out := {"banked": false, "stamps": 0, "first": false, "new_stars": [], "stars": stars(d, parcel_id).duplicate()}
	if not (d["parcels"] as Dictionary).has(parcel_id) or str(result.get("outcome", "")) != "delivered":
		return out
	if attempt_id <= int(d["last_banked_attempt"]) or attempt_id >= int(d["next_attempt_id"]):
		return out
	d["last_banked_attempt"] = attempt_id
	var rec: Dictionary = d["parcels"][parcel_id]
	var rewards: Dictionary = GameData.tuning["rewards"]
	var gained := 0
	if not bool(rec["delivered"]):
		rec["delivered"] = true
		out["first"] = true
		gained += int(rewards["first_delivery"])
	var earned := {"speed": bool(result.get("swift", false)), "safe": safe, "bonus": bool(result.get("bonus", false))}
	var have: Array = rec["stars"]
	for key in STAR_KEYS:
		if bool(earned[key]) and not have.has(key):
			have.append(key)
			(out["new_stars"] as Array).append(key)
			gained += int(rewards["per_star"])
	var ordered: Array = []
	for key in STAR_KEYS:
		if have.has(key):
			ordered.append(key)
	rec["stars"] = ordered
	var t := float(result.get("time", 0.0))
	if float(rec["best_time"]) <= 0.0 or t < float(rec["best_time"]):
		rec["best_time"] = t
	d["stamps"] = int(d["stamps"]) + gained
	d["lifetime_stamps"] = int(d["lifetime_stamps"]) + gained
	out["banked"] = true
	out["stamps"] = gained
	out["stars"] = ordered.duplicate()
	return out
