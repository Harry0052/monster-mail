class_name RunSession
extends RefCounted
## One visit to a parcel: the attempts made at it, and the delivery under way.
## It ties a delivery to the save: an attempt is counted when it starts, paid
## once when it arrives, and never paid if it is abandoned.

var parcel: Dictionary
var crew_ids: Array = []
var sim: DeliverySim
var attempt_id: int = 0
## Attempts of this visit that did not arrive.
var failures: int = 0
var banked: Dictionary = {}
var finished: bool = false


func _init(p_parcel: Dictionary) -> void:
	parcel = p_parcel


## Sends a crew off. An illegal crew does not start: nothing is counted and the answer says why.
func start(d: Dictionary, p_crew_ids: Array) -> Dictionary:
	var check := DeliverySim.check_crew(parcel, p_crew_ids, Progress.owned(d))
	if not bool(check["ok"]):
		return check
	if not Progress.parcel_open(d, str(parcel["id"])):
		return {"ok": false, "why": "locked", "text": Progress.locked_text(d, str(parcel["id"]))}
	crew_ids = p_crew_ids.duplicate()
	var crew: Array = []
	for id in crew_ids:
		if not str(id).is_empty():
			crew.append(Progress.carrier(d, str(id)))
	attempt_id = Progress.begin_attempt(d, str(parcel["id"]))
	Progress.remember_crew(d, str(parcel["id"]), crew_ids)
	sim = DeliverySim.new(GameData.graph(str(parcel["route"])), parcel, crew, GameData.tuning)
	banked = {}
	finished = false
	return {"ok": true, "why": "", "text": "", "attempt": attempt_id}


## Call when the delivery is over. Pays it out (once) if it arrived; counts a failure if it did not.
func finish(d: Dictionary) -> Dictionary:
	if sim == null or not sim.dead:
		return {"banked": false, "stamps": 0, "first": false, "new_stars": [], "stars": Progress.stars(d, str(parcel["id"]))}
	if finished:
		return banked
	finished = true
	var result := sim.result()
	banked = Progress.bank(d, attempt_id, str(parcel["id"]), result, failures == 0)
	if str(result["outcome"]) != "delivered":
		failures += 1
	return banked


## Would a delivery that arrives now still earn the "first try" star?
func still_safe() -> bool:
	return failures == 0
