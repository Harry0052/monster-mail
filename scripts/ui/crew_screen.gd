extends Screen
## The monster collection and the address book. Every species is shown with
## what it can cross and how fast it is; stamps recruit the ones that have not
## joined yet and buy training stars for those that have. Under the crew, the
## people the parcels were for, each with their story once they have had
## their delivery.

var _from: String = "hub"
var _list: VBoxContainer
var _stamps: Label
var _note: Label
var _note_left: float = 0.0


func _enter() -> void:
	App.set_state("HOME")
	_from = str(screen_args.get("from", "hub"))
	add_child(PaperBackdrop.new())
	var burst := Burst.new()
	burst.name = "Burst"
	add_child(burst)
	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var header := UI.hbox(10)
	col.add_child(header)
	var back := UI.icon_button("back", 52.0, "secondary")
	back.name = "BackButton"
	back.sound = "back"
	back.pressed.connect(_leave)
	header.add_child(back)
	var title := UI.fit(UI.title("The crew", 28, Pal.PURPLE))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var wallet := UI.hbox(4)
	wallet.add_child(Glyph.new("stamp", 26.0))
	_stamps = UI.label("", 19, Pal.INK, true)
	_stamps.name = "StampCount"
	wallet.add_child(_stamps)
	header.add_child(wallet)
	_note = UI.label("", 14, Pal.CORAL_DEEP, true)
	_note.name = "NoteLabel"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.visible = false
	col.add_child(_note)
	_list = UI.vbox(8)
	_list.name = "CrewList"
	col.add_child(UI.scroll(_list))
	_rebuild()


func _rebuild() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_stamps.text = str(int(Save.data["stamps"]))
	var per_star := int(round(float(GameData.tuning["training"]["speed_per_star"]) * 100.0))
	for s in GameData.species_list():
		var id := str(s["id"])
		var owned := Progress.is_owned(Save.data, id)
		var stars := Progress.stars_of(Save.data, id)
		var card := UI.card(12.0, Pal.CREAM if owned else Draw.alpha(Pal.CREAM, 0.7))
		card.name = "Crew%s" % id.to_pascal_case()
		var row := UI.hbox(10)
		card.add_child(row)
		row.add_child(Glyph.new("monster", 72.0, {"species": id, "alive": owned, "ghost": not owned, "mood": "happy" if owned else "idle"}))
		var text := UI.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var name_row := UI.hbox(6)
		text.add_child(name_row)
		name_row.add_child(UI.label(str(s["name"]), 18, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT))
		for a in s["abilities"]:
			name_row.add_child(Glyph.new("badge", 24.0, {"id": str(a)}))
		var does: PackedStringArray = []
		for a in s["abilities"]:
			does.append(str(GameData.ability(str(a))["does"]))
		var sentence := " and ".join(does)
		var can := UI.label(sentence.left(1).to_upper() + sentence.substr(1) + ".", 13, Pal.PURPLE_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT)
		can.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(can)
		var blurb := UI.label(str(s["blurb"]) if owned else "Not on the crew yet.", 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(blurb)
		if owned:
			var train_row := UI.hbox(2)
			for i in int(GameData.tuning["training"]["max_stars"]):
				train_row.add_child(Glyph.new("star", 18.0, {"earned": i < stars}))
			var speed := UI.label("  speed +%d%%" % (per_star * stars) if stars > 0 else "  untrained", 12, Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT)
			train_row.add_child(speed)
			text.add_child(train_row)
		var cost := Progress.train_cost(Save.data, id) if owned else int(s["cost"])
		if cost >= 0:
			var afford := cost <= int(Save.data["stamps"])
			var b := UI.button("%s for %d stamps" % ["Train" if owned else "Recruit", cost], "accent" if afford else "secondary")
			b.name = "%s%sButton" % ["Train" if owned else "Recruit", id.to_pascal_case()]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 48
			b.sound = ""
			b.pressed.connect(_buy.bind(id, owned))
			text.add_child(b)
		elif owned:
			text.add_child(UI.label("Fully trained", 13, Pal.TEAL_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT))
		_list.add_child(card)

	var head := UI.label("ADDRESS BOOK", 14, Pal.PURPLE_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT)
	head.name = "AddressHeading"
	_list.add_child(head)
	for p in GameData.parcels():
		var delivered := Progress.delivered(Save.data, str(p["id"]))
		var card := UI.card(10.0, Pal.CREAM if delivered else Draw.alpha(Pal.CREAM, 0.7), false)
		card.name = "Address%s" % str(p["id"]).to_upper()
		var row := UI.hbox(10)
		card.add_child(row)
		row.add_child(Glyph.new("sticker" if delivered else "lock", 44.0, {"id": str(p["sticker"])}))
		var text := UI.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var who := UI.label(str(p["recipient"]) if delivered else "Somebody new", 15, Pal.INK if delivered else Pal.INK_SOFT, true, HORIZONTAL_ALIGNMENT_LEFT)
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(who)
		var story := UI.label(str(p["story"]) if delivered else "Deliver '%s' to meet them." % str(p["title"]), 13, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
		story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(story)
		_list.add_child(card)


func _buy(id: String, owned: bool) -> void:
	var res := Progress.train(Save.data, id) if owned else Progress.recruit(Save.data, id)
	if not bool(res["ok"]):
		Audio.play("nope")
		App.haptic(20)
		_note.text = str(res["text"])
		_note.visible = true
		_note_left = 3.5
		return
	Audio.play("recruit" if not owned else "train")
	App.haptic(25)
	Save.flush()
	_note.visible = false
	var burst := get_node_or_null("Burst") as Burst
	if burst != null:
		burst.confetti(Vector2(App.viewport_size().x * 0.5, App.viewport_size().y * 0.35), [Pal.TEAL, Pal.CORAL, Pal.GOLD, Pal.PURPLE], 30)
	App.toast("%s joined the crew!" % str(GameData.species(id)["name"]) if not owned else "%s trained: %d star%s" % [str(GameData.species(id)["name"]), int(res["stars"]), "" if int(res["stars"]) == 1 else "s"])
	_rebuild.call_deferred()


func _process(delta: float) -> void:
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_note.visible = false


func _leave() -> void:
	App.go("home" if _from == "home" else "hub", {})


func on_back() -> bool:
	_leave()
	return true
