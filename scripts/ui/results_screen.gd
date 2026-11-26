extends Screen
## The result of a delivery: what happened and why, the three stars, and the
## stamps that were really earned. A delivery that failed keeps the parcel:
## TRY AGAIN goes straight back to choosing the crew.

const HEADINGS := {"delivered": "DELIVERED!", "blocked": "STOPPED", "late": "TOO LATE"}


func _enter() -> void:
	App.set_state("RESULTS")
	var passed: Variant = screen_args.get("session")
	if not (passed is RunSession) or (passed as RunSession).sim == null:
		App.go("hub", {})
		return
	var session: RunSession = passed
	var parcel := session.parcel
	var result := session.sim.result()
	var banked := session.finish(Save.data)   # already paid by the delivery screen: this only reads it back
	var outcome := str(result["outcome"])
	var won := outcome == "delivered"
	var id := str(parcel["id"])

	add_child(PaperBackdrop.new())
	var burst := Burst.new()
	add_child(burst)
	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	# the summary scrolls if a small screen (or larger text) cannot show all of it; the buttons stay pinned below
	var page := UI.scroll_page(safe, 10.0)
	var col: VBoxContainer = page["body"]
	var actions: VBoxContainer = page["actions"]

	var heading := UI.title(str(HEADINGS.get(outcome, "DELIVERY ENDED")), 42, Pal.TEAL_DEEP if won else Pal.CORAL_DEEP)
	heading.name = "Heading"
	UI.fit(heading)
	col.add_child(heading)
	var reason := UI.label(str(result["text"]), 16, Pal.INK, true)
	reason.name = "ReasonLabel"
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(reason)

	var card := UI.card(16.0, Pal.CREAM)
	card.name = "SummaryCard"
	col.add_child(card)
	var body := UI.vbox(8)
	card.add_child(body)
	var top := UI.hbox(10)
	body.add_child(top)
	top.add_child(Glyph.new("sticker", 52.0, {"id": str(parcel["sticker"])}))
	var names := UI.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(names)
	var title := UI.label(str(parcel["title"]), 16, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(title)
	var crew_names: PackedStringArray = []
	for c in session.crew_ids:
		if not str(c).is_empty():
			crew_names.append(str(GameData.species(str(c))["name"]))
	var crew := UI.label("Carried by %s" % " and ".join(crew_names), 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	crew.name = "CrewLine"
	crew.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(crew)

	if won:
		# the three stars: what each is for, and whether this trip earned it
		var have := Progress.stars(Save.data, id)
		var fresh: Array = banked.get("new_stars", [])
		var lines := {
			"speed": "Swift: %.1f s (within %s s)" % [float(result["time"]), _short(float(parcel["par"]))] if bool(result["swift"]) else "Swift: %.1f s (needs %s s)" % [float(result["time"]), _short(float(parcel["par"]))],
			"safe": "First try" if session.failures == 0 else "First try: not this visit",
			"bonus": "Lost stamp picked up" if bool(result["bonus"]) else "Lost stamp: it is on the long way round" if bool(parcel.get("fork", false)) else "Lost stamp",
		}
		var earned_now := {"speed": bool(result["swift"]), "safe": session.failures == 0, "bonus": bool(result["bonus"])}
		for key in Progress.STAR_KEYS:
			var row := UI.hbox(8)
			row.name = "Star%s" % str(key).to_pascal_case()
			row.add_child(Glyph.new("star", 26.0, {"earned": have.has(key)}))
			var l := UI.label(str(lines[key]), 15, Pal.INK if bool(earned_now[key]) else Pal.INK_SOFT, bool(earned_now[key]), HORIZONTAL_ALIGNMENT_LEFT)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(l)
			if fresh.has(key):
				row.add_child(UI.badge("NEW", Pal.GOLD, Pal.INK, 12))
			body.add_child(row)
		var gained := int(banked.get("stamps", 0))
		var pay := UI.hbox(8)
		pay.name = "RewardRow"
		pay.alignment = BoxContainer.ALIGNMENT_CENTER
		if gained > 0:
			pay.add_child(Glyph.new("stamp", 28.0))
		var pl := UI.label("+%d stamps (%d in all)" % [gained, int(Save.data["stamps"])] if gained > 0 else "Nothing new to earn this time: the stars above are already yours.", 15, Pal.PURPLE_DEEP, true)
		pl.name = "RewardLabel"
		if gained <= 0:
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			pass   # one short line next to its stamp, centred as a pair (sized by its text)
		pay.add_child(pl)
		body.add_child(pay)
		if bool(banked.get("first", false)):
			var story := UI.label("New in the address book: %s. %s" % [str(parcel["recipient"]), str(parcel["story"])], 14, Pal.INK_SOFT)
			story.name = "StoryLabel"
			story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_child(story)
			if Progress.deliveries(Save.data) == int(GameData.tuning["branch_unlock_after"]):
				var branch := UI.label("The branch office is open: three more parcels are waiting.", 15, Pal.TEAL_DEEP, true)
				branch.name = "BranchLabel"
				branch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.add_child(branch)
	else:
		var kept := UI.label("The parcel is back at the post office. Nothing was lost: send a different crew.", 15, Pal.INK, true)
		kept.name = "KeptLabel"
		kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(kept)

	var next := Progress.next_parcel(Save.data)
	if won and not next.is_empty() and next != id:
		var go := UI.button("NEXT PARCEL", "primary", "play")
		go.name = "NextButton"
		go.custom_minimum_size.y = 64
		go.pressed.connect(func() -> void: App.go("assign", {"parcel": next}))
		actions.add_child(go)
	var retry := UI.button("TRY AGAIN" if not won else "Deliver it again", "primary" if not won else "secondary", "retry")
	retry.name = "RetryButton"
	if not won:
		retry.custom_minimum_size.y = 64
	retry.pressed.connect(func() -> void: App.go("assign", {"parcel": id, "session": session}))
	actions.add_child(retry)
	var row := UI.hbox(10)
	actions.add_child(row)
	var hub := UI.button("Map", "secondary", "map")
	hub.name = "MapButton"
	hub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hub.pressed.connect(func() -> void: App.go("hub", {}))
	row.add_child(hub)
	var can_buy := false
	for s in GameData.species_list():
		var sid := str(s["id"])
		if Progress.is_owned(Save.data, sid):
			var cost := Progress.train_cost(Save.data, sid)
			can_buy = can_buy or (cost >= 0 and cost <= int(Save.data["stamps"]))
		else:
			can_buy = can_buy or int(s["cost"]) <= int(Save.data["stamps"])
	var crew_button := UI.button("Crew", "accent" if can_buy else "secondary", "book")
	crew_button.name = "CrewButton"
	crew_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crew_button.pressed.connect(func() -> void: App.go("crew", {"from": "hub"}))
	row.add_child(crew_button)

	Fx.rise_in(card, 0.05)
	if won:
		Audio.play("win" if not (banked.get("new_stars", []) as Array).is_empty() else "dropoff")
		burst.confetti(Vector2(App.viewport_size().x * 0.5, App.viewport_size().y * 0.3), [Pal.TEAL, Pal.CORAL, Pal.GOLD, Pal.PURPLE], 44)
	else:
		Audio.play("lose")


static func _short(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.1f" % v


func on_back() -> bool:
	App.go("hub", {})
	return true
