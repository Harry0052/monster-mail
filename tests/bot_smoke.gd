extends Bot
## Play-test bot: starts the real game and plays it with real touch events -
## the guided first delivery, a crew that is stopped, a retry, stars earned
## once, a delivery abandoned from the pause menu, recruiting and training,
## a two-leg delivery with a choice at the fork - checking the rules against
## what is on screen and in the save file, and auditing every still screen.
##   tools/run_bot.sh bot_smoke.gd <shots dir> 390x844


func _text(node_name: String) -> String:
	var n := find(node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.store.path, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _stamps() -> int:
	return int(Save.data["stamps"])


func _attempts(parcel_id: String) -> int:
	return int(Progress.record(Save.data, parcel_id).get("attempts", 0))


func _crew() -> Array:
	return App.current.get("crew_ids") if App.current != null else []


## Drags a crew card into a route slot with a real finger.
func _card_to_slot(species: String, slot: int) -> void:
	var c := await wait_for("Card%s" % species)
	var s := await wait_for("Slot%d" % slot)
	if c == null or s == null:
		return
	await drag(c.get_global_rect().get_center(), s.get_global_rect().get_center(), 0.35)
	await wait(0.25)


## Scrolls a list until a control is in view, as a player would before tapping it.
func _scroll_to(node_name: String) -> void:
	var target := await wait_for(node_name)
	if target == null:
		return
	var p := target.get_parent()
	while p != null and not (p is ScrollContainer):
		p = p.get_parent()
	if p != null:
		(p as ScrollContainer).ensure_control_visible(target)
		await wait(0.3)


## Waits for the delivery to end and the results screen to settle.
func _await_results(timeout: float = 40.0) -> bool:
	var ok := await wait_screen("results", timeout)
	await wait(0.9)
	return ok


func run() -> void:
	# ---- cold start --------------------------------------------------------------------
	step("cold start: home screen")
	await wait_state("HOME")
	await wait(0.6)
	audit_layout()
	await shot("home")
	expect(_text("PlayButton") == "PLAY", "a new player is offered PLAY")
	expect(_text("ProgressLine").begins_with("Six parcels"), "the badge says what is waiting: %s" % _text("ProgressLine"))
	expect(_stamps() == 0 and Progress.owned(Save.data).size() == 3, "a new crew of three and no stamps")

	step("settings from home")
	await tap_node("SettingsButton")
	await wait_for("SettingsModal")
	await wait(0.4)
	audit_layout()
	await shot("settings")
	await tap_node("ReducedMotionToggle")
	expect(bool(Save.setting("reduced_motion")), "reduce-motion toggle switches on")
	await tap_node("ReducedMotionToggle")
	expect(not bool(Save.setting("reduced_motion")), "and off again")
	var slider := await wait_for("SfxSlider")
	if slider != null:
		var r := slider.get_global_rect()
		await drag(Vector2(r.position.x + r.size.x * 0.9, r.get_center().y), Vector2(r.position.x + r.size.x * 0.3, r.get_center().y), 0.2)
		expect(float(Save.setting("sfx")) < 0.6, "dragging the SFX slider lowers the volume (now %.2f)" % float(Save.setting("sfx")))
	await tap_node("DoneButton")
	await wait(0.3)
	expect(App.modal_count() == 0, "settings closed")

	# ---- the map ---------------------------------------------------------------------------
	step("the map: one parcel waiting, the rest locked")
	await tap_node("PlayButton")
	await wait_screen("hub")
	await wait(0.6)
	audit_layout()
	await shot("hub_start")
	expect(_text("GoalLine").contains("Granny Moss"), "the goal line names the first parcel: %s" % _text("GoalLine"))
	await tap_node("ParcelP4")
	await wait(0.3)
	expect(App.screen_name == "hub" and _text("NoteLabel").contains("3 more deliveries"), "a branch-office address says when it opens: %s" % _text("NoteLabel"))
	await tap_node("ParcelP2")
	await wait(0.3)
	expect(App.screen_name == "hub" and _text("NoteLabel").contains("before this one"), "a tutorial address waits for the one before: %s" % _text("NoteLabel"))

	# ---- T01 -------------------------------------------------------------------------------
	step("an empty crew cannot start, and nothing is counted (T01)")
	await tap_node("ParcelP1")
	await wait_screen("assign")
	await wait(0.8)
	audit_layout()
	await shot("assign_first")
	expect(App.state == "TUTORIAL", "the first delivery is guided")
	var coach := App.current.find_children("*", "Coach", true, false)
	expect(not coach.is_empty() and (coach[0] as Coach).is_showing(), "the guide points at the monster to drag")
	await tap_node("StartButton")
	await wait(0.3)
	expect(App.screen_name == "assign", "START with an empty slot does not start")
	expect(_text("NoteLabel").contains("first slot"), "and says why: %s" % _text("NoteLabel"))
	expect(_attempts("p1") == 0, "no attempt was counted")

	# ---- T03 -------------------------------------------------------------------------------
	step("a crew that cannot cross the canyon is stopped there, and told why (T02, T03)")
	await _card_to_slot("Paddle", 1)
	expect(_crew() == ["paddle"], "dragging Paddle's card into the slot puts Paddle on the route: %s" % str(_crew()))
	await shot("assign_paddle")
	await tap_node("StartButton")
	await wait_screen("delivery")
	expect(_attempts("p1") == 1, "starting counts the attempt")
	await wait(0.9)
	audit_layout()
	await shot("delivery_paddle")
	await _await_results()
	audit_layout()
	await shot("results_stopped")
	expect(_text("Heading") == "STOPPED", "the result is STOPPED: %s" % _text("Heading"))
	var why := _text("ReasonLabel")
	expect(why.contains("Paddle") and why.contains("canyon") and why.contains("flier"), "it names who, where, and what was needed: %s" % why)
	expect(find("KeptLabel") != null, "the parcel is kept")
	expect(_stamps() == 0, "a failed delivery pays nothing")
	expect(_text("RetryButton") == "TRY AGAIN", "TRY AGAIN is offered")

	step("try again: the crew is remembered and can be changed with taps")
	await tap_node("RetryButton")
	await wait_screen("assign")
	await wait(0.6)
	expect(_crew() == ["paddle"], "the crew that was sent is offered again: %s" % str(_crew()))
	expect(_text("NoteLabel").contains("different one"), "with a hint to change it: %s" % _text("NoteLabel"))
	await tap_node("CardPaddle")
	await wait(0.2)
	expect(_crew() == [""], "tapping a monster on the route takes it off")
	await tap_node("CardFlit")
	await wait(0.2)
	expect(_crew() == ["flit"], "tapping another puts it on")
	await tap_node("StartButton")
	await wait_screen("delivery")

	step("pause and resume in the middle of a delivery")
	await wait(1.2)
	var sim: DeliverySim = App.current.get("sim")
	await tap_node("PauseButton")
	await wait_state("PAUSED")
	await wait(0.3)
	var paused_at := sim.time
	audit_layout()
	await shot("paused")
	await wait(0.8)
	expect(is_equal_approx(sim.time, paused_at), "the delivery clock stops while paused")
	await tap_node("ResumeButton")
	await wait(0.6)
	expect(App.state == "TUTORIAL" and sim.time > paused_at, "and runs again after Resume")
	await shot("delivery_flit")

	step("app sent to the background in the middle of a delivery")
	var wallet_before := _stamps()
	App.notification(NOTIFICATION_APPLICATION_PAUSED)
	Save.notification(NOTIFICATION_APPLICATION_PAUSED)
	await wait_frames(4)
	expect(App.state == "PAUSED", "backgrounding the app pauses the delivery")
	expect(int(_disk()["stamps"]) == wallet_before and int(_disk()["parcels"]["p1"]["attempts"]) == _attempts("p1"), "save is flushed on background")
	var held := sim.time
	await wait(0.6)
	expect(is_equal_approx(sim.time, held), "the clock does not run in the background")
	await tap_node("ResumeButton")
	await wait(0.4)

	step("delivered: the stars and the stamps it really earned")
	await _await_results()
	audit_layout()
	await shot("results_first")
	expect(_text("Heading") == "DELIVERED!", "Flit delivers the letter")
	expect(_text("StarSafe").is_empty() or not Progress.stars(Save.data, "p1").has("safe"), "no first-try star after a failed try")
	var first_pay := 6 + 4 * Progress.stars(Save.data, "p1").size()
	expect(_stamps() == first_pay, "stamps: %d (expected %d: 6 for the delivery and 4 a star)" % [_stamps(), first_pay])
	expect(_text("RewardLabel") == "+%d stamps (%d in all)" % [first_pay, first_pay], "and the screen says so: %s" % _text("RewardLabel"))
	expect(find("StoryLabel") != null, "Granny Moss joins the address book")
	var saved := _disk()
	expect(bool(saved["tutorial_complete"]) and int(saved["stamps"]) == first_pay and bool(saved["parcels"]["p1"]["delivered"]), "all of it is in the save file")

	# ---- T04 -------------------------------------------------------------------------------
	step("a reward is granted once (T04)")
	await tap_node("MapButton")
	await wait_screen("hub")
	await wait(0.4)
	expect(int(_text("StampCount")) == _stamps(), "the map shows the stamps: %s" % _text("StampCount"))
	await tap_node("ParcelP1")
	await wait_screen("assign")
	await wait(0.5)
	expect(App.state == "PLAYING", "the guide is not repeated")
	expect(_crew() == ["flit"], "Flit is offered again")
	await tap_node("StartButton")
	await _await_results()
	var before := _stamps()
	expect(Progress.stars(Save.data, "p1").has("safe"), "a fresh visit that arrives first time earns the first-try star")
	expect(before == first_pay + 4, "and pays only that star: %d stamps" % before)
	await tap_node("RetryButton")
	await wait_screen("assign")
	await wait(0.4)
	await tap_node("StartButton")
	await _await_results()
	await shot("results_nothing_new")
	expect(_stamps() == before, "delivering it again pays nothing more (%d)" % _stamps())
	expect(_text("RewardLabel").begins_with("Nothing new"), "and says so: %s" % _text("RewardLabel"))

	# ---- T05 -------------------------------------------------------------------------------
	step("an aborted delivery pays nothing and duplicates nothing (T05)")
	await tap_node("NextButton")
	await wait_screen("assign")
	await wait(0.5)
	expect(str(App.current.get("parcel")["id"]) == "p2", "NEXT PARCEL opens the next address")
	await _card_to_slot("Paddle", 1)
	await tap_node("StartButton")
	await wait_screen("delivery")
	await wait(1.5)
	var wallet := _stamps()
	App.handle_back()
	await wait_state("PAUSED")
	await tap_node("PauseRestartButton")
	await wait_for("ConfirmModal")
	await wait(0.3)
	audit_layout()
	await shot("call_back")
	await tap_node("YesButton")
	await wait_screen("assign")
	await wait(0.5)
	expect(_stamps() == wallet and not Progress.delivered(Save.data, "p2"), "calling the carrier back pays nothing")
	expect(_crew() == ["paddle"], "and the crew can be changed")
	await tap_node("StartButton")
	await wait_screen("delivery")
	await wait(1.0)
	App.handle_back()
	await wait_state("PAUSED")
	await tap_node("PauseHomeButton")
	await wait_screen("hub")
	await wait(0.4)
	saved = _disk()
	expect(int(saved["stamps"]) == wallet and not bool(saved["parcels"]["p2"].get("delivered", false)), "back on the map: nothing paid, nothing delivered (save file)")
	expect(int(saved["parcels"]["p2"]["attempts"]) == 2, "both attempts were counted: %d" % int(saved["parcels"]["p2"]["attempts"]))

	step("the second and third parcels, with the right swimmer and tunneller")
	await tap_node("ParcelP2")
	await wait_screen("assign")
	await wait(0.4)
	await tap_node("StartButton")
	await _await_results()
	expect(_text("Heading") == "DELIVERED!" and Progress.delivered(Save.data, "p2"), "Paddle delivers the seeds")
	await tap_node("NextButton")
	await wait_screen("assign")
	await wait(0.4)
	await tap_node("CardBurrow")
	await tap_node("StartButton")
	await _await_results()
	audit_layout()
	await shot("results_branch")
	expect(_text("Heading") == "DELIVERED!" and Progress.deliveries(Save.data) == 3, "Burrow delivers the lantern: three delivered")
	expect(find("BranchLabel") != null, "the branch office opens")

	# ---- T06 -------------------------------------------------------------------------------
	step("recruiting and training cost stamps once; the crew persists (T06)")
	await tap_node("CrewButton")
	await wait_screen("crew")
	await wait(0.6)
	audit_layout()
	await shot("crew")
	var have := _stamps()
	expect(have >= 20, "enough stamps to recruit Skimmer: %d" % have)
	await _scroll_to("RecruitSkimmerButton")
	await tap_node("RecruitSkimmerButton")
	await wait(0.6)
	expect(Progress.is_owned(Save.data, "skimmer") and _stamps() == have - 20, "Skimmer joins for 20 stamps (now %d)" % _stamps())
	expect(int(_text("StampCount")) == _stamps(), "the wallet on screen agrees: %s" % _text("StampCount"))
	var after_recruit := _stamps()
	await _scroll_to("TrainFlitButton")
	var train := await wait_for("TrainFlitButton")
	if train != null:
		await tap_node("TrainFlitButton")
		await wait(0.6)
		expect(Progress.stars_of(Save.data, "flit") == 1 and _stamps() == after_recruit - 6, "Flit gets a training star for 6 (now %d)" % _stamps())
	await shot("crew_after")
	saved = _disk()
	expect(saved["roster"].has("skimmer") and int(saved["roster"]["flit"]) == 1 and int(saved["stamps"]) == _stamps(), "the crew and the wallet are in the save file")
	await tap_node("BackButton")
	await wait_screen("hub")
	await wait(0.6)
	audit_layout()
	await shot("hub_branch")
	expect(Progress.parcel_open(Save.data, "p6"), "the branch-office parcels are open")

	# ---- two legs and a fork ------------------------------------------------------------------
	step("two carriers: an empty first slot cannot start (T01)")
	await tap_node("ParcelP6")
	await wait_screen("assign")
	await wait(0.7)
	audit_layout()
	await shot("assign_two_legs")
	await _card_to_slot("Paddle", 2)
	await tap_node("StartButton")
	await wait(0.3)
	expect(App.screen_name == "assign" and _text("NoteLabel").contains("first slot"), "a second carrier alone cannot start: %s" % _text("NoteLabel"))
	await _card_to_slot("Burrow", 1)
	expect(_crew() == ["burrow", "paddle"], "Burrow to the first house, Paddle onward: %s" % str(_crew()))
	await _card_to_slot("Paddle", 1)
	expect(_crew() == ["paddle", "burrow"], "dropping Paddle on the first slot swaps them, never one monster twice: %s" % str(_crew()))
	await _card_to_slot("Burrow", 1)
	expect(_crew() == ["burrow", "paddle"], "and back: %s" % str(_crew()))
	await shot("assign_two_ready")

	step("the short cut, chosen before the fork")
	await tap_node("StartButton")
	await wait_screen("delivery")
	await wait(0.9)
	audit_layout()
	await tap_node("ShortButton")
	sim = App.current.get("sim")
	expect(sim.branch == "short", "the short cut is planned")
	await shot("delivery_two_legs")
	var handed := await wait_until(func() -> bool: return sim.carrier == 1, 25.0)
	expect(handed, "the parcel changes hands at the first house")
	await shot("delivery_handoff")
	await _await_results()
	audit_layout()
	await shot("results_two_legs")
	expect(_text("Heading") == "DELIVERED!" and sim.branch_taken == "short", "Paddle swims the short cut and delivers both parcels")
	expect(not Progress.stars(Save.data, "p6").has("bonus"), "the lost stamp on the long way was not picked up")

	step("home shows what was really done")
	await tap_node("MapButton")
	await wait_screen("hub")
	await wait(0.3)
	await tap_node("BackButton")
	await wait_screen("home")
	await wait(0.6)
	audit_layout()
	await shot("home_end")
	expect(_text("PlayButton") == "CONTINUE", "home offers CONTINUE")
	expect(_text("ProgressLine").begins_with("4 of 6 parcels delivered"), "and counts four deliveries: %s" % _text("ProgressLine"))
	expect(int(_text("StampCount")) == _stamps() or _text("StampCount").contains(str(_stamps())), "and the stamps: %s" % _text("StampCount"))
	audit_touch_targets()
