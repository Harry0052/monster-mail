extends Bot
## Captures the store-listing screenshots at full device resolution.
##   tools/run_bot.sh bot_store_shots.gd store/screenshots 430x932
## (430x932 has the same aspect ratio as the 1290x2796 output.)
## The save is set to a round in progress - three parcels delivered, a fourth
## monster recruited - so the pictures show a game being played.

const SIZE := Vector2i(1290, 2796)


func _sim() -> DeliverySim:
	return App.current.get("sim") if App.current != null else null


func _card_to_slot(species: String, slot: int) -> void:
	var c := await wait_for("Card%s" % species)
	var s := await wait_for("Slot%d" % slot)
	if c == null or s == null:
		return
	await drag(c.get_global_rect().get_center(), s.get_global_rect().get_center(), 0.35)
	await wait(0.25)


func _round_in_progress() -> void:
	var d := Save.data
	d["tutorial_complete"] = true
	d["stamps"] = 46
	d["lifetime_stamps"] = 92
	d["roster"] = {"flit": 1, "paddle": 0, "burrow": 1, "skimmer": 0}
	d["parcels"] = {
		"p1": {"delivered": true, "stars": ["speed", "safe", "bonus"], "attempts": 1, "crew": ["flit"], "best": 4.1},
		"p2": {"delivered": true, "stars": ["speed", "bonus"], "attempts": 2, "crew": ["paddle"], "best": 5.9},
		"p3": {"delivered": true, "stars": ["speed", "safe", "bonus"], "attempts": 1, "crew": ["burrow"], "best": 6.6},
	}
	Save.flush()


func run() -> void:
	await wait_state("HOME")
	_round_in_progress()
	App.go("home", {})
	await wait_screen("home")
	await wait(1.5)
	await shot_hires("01_home", SIZE)

	step("the map")
	await tap_node("PlayButton")
	await wait_screen("hub")
	await wait(1.4)
	await shot_hires("02_post_round", SIZE)

	step("choosing the crew for a two-leg delivery")
	await tap_node("ParcelP6")
	await wait_screen("assign")
	await wait(0.6)
	await _card_to_slot("Burrow", 1)
	await _card_to_slot("Paddle", 2)
	await wait(1.2)
	await shot_hires("03_choose_the_crew", SIZE)

	step("at the fork")
	await tap_node("StartButton")
	await wait_screen("delivery")
	await wait_until(func() -> bool: return _sim() != null and _sim().window_open(), 20.0)
	await tap_node("ShortButton")
	await wait(0.5)
	await shot_hires("04_the_fork", SIZE)

	step("delivered")
	await wait_screen("results", 40.0)
	await wait(1.6)
	await shot_hires("05_delivered", SIZE)

	step("over the canyon")
	await tap_node("MapButton")
	await wait_screen("hub")
	await wait(0.4)
	await tap_node("ParcelP4")
	await wait_screen("assign")
	await wait(0.5)
	if (App.current.get("crew_ids") as Array) != ["flit", "burrow"]:
		await _card_to_slot("Flit", 1)
		await _card_to_slot("Burrow", 2)
	await tap_node("StartButton")
	await wait_screen("delivery")
	await wait_until(func() -> bool: return _sim() != null and _sim().edge_id == "first" and _sim().along > 1.3, 20.0)
	await shot_hires("06_over_the_canyon", SIZE)

	step("a crew that is stopped is told why")
	await wait_screen("results", 40.0)
	await tap_node("MapButton")
	await wait_screen("hub")
	await wait(0.4)
	await tap_node("ParcelP5")
	await wait_screen("assign")
	await wait(0.5)
	await _card_to_slot("Burrow", 1)
	await tap_node("StartButton")
	await wait_screen("results", 40.0)
	await wait(1.4)
	await shot_hires("07_stopped", SIZE)

	step("the crew")
	await tap_node("CrewButton")
	await wait_screen("crew")
	await wait(1.4)
	await shot_hires("08_crew", SIZE)
