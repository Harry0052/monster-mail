extends TestCase
## Boots the real main scene headless and walks the whole flow:
## BOOT -> HOME -> hub -> assign -> TUTORIAL delivery -> RESULTS -> PLAYING
## delivery -> PAUSED -> abandoned -> app closed and reopened -> HOME -> reset.
## On the way it checks, through the real screens and the real save file, that
## an illegal crew cannot start (T01), a delivery pays once (T04), an abandoned
## one pays nothing (T05), and the crew survives an app restart (T06).

var _main: Node


func _wait(cond: Callable, max_frames: int = 6000) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await tree.process_frame
	return bool(cond.call())


func _button(node_name: String) -> BaseButton:
	for n in tree.root.find_children(node_name, "BaseButton", true, false):
		if (n as BaseButton).is_visible_in_tree():
			return n
	return null


## Presses a visible button by name (what a tap on it does). False if there is no such button.
func _press(node_name: String) -> bool:
	var b := _button(node_name)
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	await tree.process_frame
	return true


func _disk() -> Dictionary:
	var store := SaveStore.new(Save.path_override, Save.store.defaults, Progress.SAVE_VERSION)
	store.sanitize_fn = Progress.sanitize
	store.load_data()
	return store.data


func _boot() -> void:
	App.reset_for_tests()
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add(_main)


## Closes the app the way the system does: save, then everything is gone.
func _close_app() -> void:
	Save.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_main.queue_free()
	await tree.process_frame
	await tree.process_frame
	App.reset_for_tests()


func _on(screen: String) -> bool:
	return await _wait(func() -> bool: return App.screen_name == screen and not App.transitioning)


func test_full_screen_flow_and_state_machine() -> void:
	Save.path_override = temp_path("flow")
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "boots to HOME")
	eq(App.screen_name, "home", "home screen is showing")
	ok(App.state_log.has("BOOT>HOME"), "BOOT>HOME transition recorded")
	eq((_button("PlayButton") as Button).text, "PLAY", "a new player is offered PLAY")

	# settings persist
	Save.set_setting("reduced_motion", true)
	Save.set_setting("sfx", 0.25)
	ok(Save.flush(), "settings flushed to disk")
	var reread := _disk()
	eq(bool(reread["settings"]["reduced_motion"]), true, "reduced-motion setting survives a reload")
	near(float(reread["settings"]["sfx"]), 0.25, 0.001, "volume setting survives a reload")
	Save.set_setting("reduced_motion", false)

	# ---- the map, then the first parcel
	ok(await _press("PlayButton"), "PLAY")
	ok(await _on("hub"), "the map")
	ok(await _press("ParcelP4"), "a locked address can be tapped")
	eq(App.screen_name, "hub", "but it does not open")
	ok(await _press("ParcelP1"), "the first address")
	ok(await _on("assign"), "choosing the crew")
	eq(App.state, "TUTORIAL", "the first delivery is guided")

	# T01: nobody in the slot -> no start, nothing counted
	ok(await _press("StartButton"), "START pressed with an empty slot")
	await tree.process_frame
	eq(App.screen_name, "assign", "an empty crew does not start (T01)")
	eq(int(Progress.record(Save.data, "p1").get("attempts", 0)), 0, "and no attempt is counted")

	# a crew that cannot cross: stopped, nothing paid
	App.current.call("assign", "burrow", 0)
	ok(await _press("StartButton"), "START with Burrow")
	ok(await _on("delivery"), "the delivery runs")
	ok(await _on("results"), "and ends")
	eq((tree.root.find_child("Heading", true, false) as Label).text, "STOPPED", "Burrow cannot cross the canyon")
	eq(int(Save.data["stamps"]), 0, "a failed delivery pays nothing")

	# the right crew
	ok(await _press("RetryButton"), "TRY AGAIN")
	ok(await _on("assign"), "back to the crew")
	App.current.call("assign", "flit", 0)
	ok(await _press("StartButton"), "START with Flit")
	ok(await _on("results"), "delivered")
	eq((tree.root.find_child("Heading", true, false) as Label).text, "DELIVERED!", "Flit delivers")
	var paid := int(Save.data["stamps"])
	ok(paid > 0, "stamps paid: %d" % paid)
	eq(int(_disk()["stamps"]), paid, "and saved at once")
	ok(bool(_disk()["tutorial_complete"]), "the guided delivery is done for good")
	ok(App.state_log.has("TUTORIAL>RESULTS"), "TUTORIAL>RESULTS transition recorded")

	# T04: the results screen being shown again (or the delivery finishing twice) pays nothing more
	var session: RunSession = App.current.get("screen_args")["session"]
	session.finish(Save.data)
	session.finish(Save.data)
	eq(int(Save.data["stamps"]), paid, "a finished delivery pays once (T04)")

	# ---- T05: a delivery abandoned from the pause menu
	ok(await _press("NextButton"), "NEXT PARCEL")
	ok(await _on("assign"), "the second parcel")
	eq(App.state, "PLAYING", "no guide any more")
	App.current.call("assign", "paddle", 0)
	ok(await _press("StartButton"), "START with Paddle")
	ok(await _on("delivery"), "on the road")
	for i in 20:
		await tree.process_frame
	App.handle_back()
	eq(App.state, "PAUSED", "the back button pauses a delivery")
	ok(tree.paused, "the scene tree is paused")
	ok(await _press("PauseHomeButton"), "Back to the map")
	ok(await _on("hub"), "the map again")
	no(tree.paused, "leaving un-pauses the scene tree")
	eq(int(Save.data["stamps"]), paid, "an abandoned delivery pays nothing (T05)")
	no(Progress.delivered(Save.data, "p2"), "and delivers nothing")
	eq(int(_disk()["parcels"]["p2"]["attempts"]), 1, "the attempt is on disk")

	# recruit is impossible yet; train is fine
	var trained: Dictionary = Progress.train(Save.data, "flit")
	ok(bool(trained["ok"]), "Flit trained with the stamps earned")
	Save.flush()
	var wallet := int(Save.data["stamps"])

	# ---- T06: closed and reopened
	await _close_app()
	_boot()
	ok(await _wait(func() -> bool: return App.state == "HOME" and not App.transitioning), "reopened to HOME")
	eq((_button("PlayButton") as Button).text, "CONTINUE", "CONTINUE is offered")
	eq(int(Save.data["stamps"]), wallet, "the wallet is as it was (T06)")
	eq(Progress.stars_of(Save.data, "flit"), 1, "Flit kept its training star (T06)")
	eq(Progress.owned(Save.data).size(), 3, "the crew is as it was (T06)")
	ok(Progress.delivered(Save.data, "p1"), "the delivered parcel is still delivered")

	# ---- reset: a fresh round
	Save.reset_progress()
	App.go("home", {})
	ok(await _on("home"), "home after a reset")
	eq((_button("PlayButton") as Button).text, "PLAY", "PLAY again")
	eq(int(Save.data["stamps"]), 0, "no stamps")
	eq(Progress.stars_of(Save.data, "flit"), 0, "no training")
	no(bool(Save.data["tutorial_complete"]), "the guided delivery is offered again")

	App.reset_for_tests()
	Save.path_override = ""
