extends Screen
## Crew assignment. At the top the mail request: what, for whom, and by when.
## Under it the route, drawn as it is, with the symbol of what each obstacle
## asks for. Under that the route slots - drag a monster card into each (or
## tap a card) - and START.
##
## An illegal crew cannot start (blueprint T01): an empty first slot, or the
## same monster in both. A legal crew that cannot cross something may start;
## it will be stopped at that obstacle, and the result says where and why.

const DRAG_START := 12.0

var parcel: Dictionary
var crew_ids: Array = []
var view: IsoView
var session: RunSession

var _slots: Array[SlotButton] = []
var _cards: Dictionary = {}
var _note: Label
var _note_left: float = 0.0
var _route_area: Control
var _start: KitButton
var _coach: Coach
var _press: Dictionary = {}
var _ghost: Control
var _leaving: bool = false


func _enter() -> void:
	parcel = GameData.parcel(str(screen_args.get("parcel", "p1")))
	var passed: Variant = screen_args.get("session")
	session = passed if passed is RunSession else RunSession.new(parcel)
	var first_time := not bool(Save.data["tutorial_complete"])
	App.set_state("TUTORIAL" if first_time else "PLAYING")
	Audio.play_music("theme")
	var room := DeliverySim.slots(parcel)
	crew_ids.resize(room)
	crew_ids.fill("")
	# the crew last sent with this parcel is offered again (not on the very first visit: that is the lesson)
	var remembered: Array = Progress.record(Save.data, str(parcel["id"])).get("crew", [])
	if int(Progress.record(Save.data, str(parcel["id"])).get("attempts", 0)) > 0:
		for i in mini(room, remembered.size()):
			if Progress.is_owned(Save.data, str(remembered[i])):
				crew_ids[i] = str(remembered[i])

	add_child(PaperBackdrop.new())
	view = IsoView.new()
	view.name = "RouteView"
	view.graph = GameData.graph(str(parcel["route"]))
	view.parcel = parcel
	add_child(view)

	var safe := UI.safe_area(14.0, 560.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)

	var header := UI.hbox(10)
	col.add_child(header)
	var back := UI.icon_button("back", 52.0, "secondary")
	back.name = "BackButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: _leave("hub", {}))
	header.add_child(back)
	var title := UI.fit(UI.title(str(parcel["title"]), 24, Pal.PURPLE), 13)
	title.name = "ParcelTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	# ---- the mail request
	var card := UI.card(12.0, Pal.CREAM)
	card.name = "RequestCard"
	col.add_child(card)
	var crow := UI.hbox(10)
	card.add_child(crow)
	crow.add_child(Glyph.new("sticker", 54.0, {"id": str(parcel["sticker"])}))
	var ctext := UI.vbox(2)
	ctext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(ctext)
	var who := UI.label("For %s" % str(parcel["recipient"]), 15, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT)
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctext.add_child(who)
	var request := UI.label(str(parcel["request"]), 14, Pal.INK_SOFT, false, HORIZONTAL_ALIGNMENT_LEFT)
	request.name = "RequestText"
	request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctext.add_child(request)
	var times := UI.hbox(6)
	times.name = "TimesRow"
	ctext.add_child(times)
	times.add_child(KitIcon.new("clock", Pal.PURPLE, 18))
	var limit := UI.label("On time: %d s.  Swift: %s s." % [int(float(parcel["limit"])), _short(float(parcel["par"]))], 13, Pal.PURPLE_DEEP, true, HORIZONTAL_ALIGNMENT_LEFT)
	limit.name = "TimesLabel"
	limit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	limit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	times.add_child(limit)
	var have := Progress.stars(Save.data, str(parcel["id"]))
	for key in Progress.STAR_KEYS:
		times.add_child(Glyph.new("star", 18.0, {"earned": have.has(key)}))

	# ---- the route (drawn by the view in the space this leaves)
	_route_area = Control.new()
	_route_area.name = "RouteArea"
	_route_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_route_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_route_area.custom_minimum_size.y = 150.0
	col.add_child(_route_area)

	# ---- the slots
	var slots := UI.hbox(8)
	slots.name = "Slots"
	col.add_child(slots)
	for i in room:
		var slot := SlotButton.new(i)
		slot.name = "Slot%d" % (i + 1)
		slot.pressed.connect(_on_slot.bind(i))
		slots.add_child(slot)
		_slots.append(slot)

	# ---- the crew
	var roster := UI.hbox(5)
	roster.name = "Roster"
	roster.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(roster)
	for s in GameData.species_list():
		var id := str(s["id"])
		var c := CrewCard.new(id, Progress.is_owned(Save.data, id), Progress.stars_of(Save.data, id))
		c.name = "Card%s" % id.to_pascal_case()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.pressed.connect(_on_card.bind(id))
		roster.add_child(c)
		_cards[id] = c

	_note = UI.label("", 14, Pal.CORAL_DEEP, true)
	_note.name = "NoteLabel"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = UI.fs(14) * 2.5
	col.add_child(_note)

	_start = UI.button("START", "primary", "play")
	_start.name = "StartButton"
	_start.custom_minimum_size.y = 64
	_start.sound = ""
	_start.pressed.connect(_on_start)
	col.add_child(_start)

	_ghost = Control.new()
	_ghost.name = "DragGhost"
	_ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.draw.connect(_draw_ghost)
	add_child(_ghost)
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.font_size = 16.0
	add_child(_coach)
	_refresh()
	if session.failures > 0:
		say("That crew did not make it. Try a different one: the parcel is still here.")


static func _short(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, round(v)) else "%.1f" % v


# ---- what each slot is for ---------------------------------------------------------------------
## The abilities the leg of a slot cannot do without, as the route shows them. With one carrier
## for the whole trip (second slot empty), the first slot is the whole trip.
func leg_needs(slot_index: int) -> Array:
	var g := view.graph
	var stops: Array = parcel["stops"]
	var out: Array = []
	var relay := str(parcel.get("relay", ""))
	var two := crew_ids.size() > 1 and not str(crew_ids[1]).is_empty()
	for edge_id in g.path(str(stops[stops.size() - 1]), "long"):
		var first_leg := relay.is_empty() or g.path(relay, "long").has(edge_id)
		var mine := (slot_index == 0 and (first_leg or not two)) or (slot_index == 1 and not first_leg)
		if mine and not g.needs(edge_id).is_empty() and not out.has(g.needs(edge_id)):
			out.append(g.needs(edge_id))
	return out


## The ability the short cut asks of the carrier who reaches the fork ("" if this slot never does).
func leg_short_cut(slot_index: int) -> String:
	if not bool(parcel.get("fork", false)):
		return ""
	var two := crew_ids.size() > 1 and not str(crew_ids[1]).is_empty()
	var carrier_at_fork := 1 if two else 0
	return view.graph.needs("short") if slot_index == carrier_at_fork else ""


func _refresh() -> void:
	var room := crew_ids.size()
	for i in room:
		var slot := _slots[i]
		slot.species = str(crew_ids[i])
		slot.needs = leg_needs(i)
		slot.short_cut = leg_short_cut(i)
		if room == 1:
			slot.heading = "Carrier"
		elif i == 0:
			slot.heading = "To the first house"
		else:
			slot.heading = "Then onward (optional)"
		slot.queue_redraw()
	for id in _cards:
		var c: CrewCard = _cards[id]
		c.slot = crew_ids.find(id)
		c.queue_redraw()
	view.crew_ids = crew_ids
	var check := DeliverySim.check_crew(parcel, crew_ids, Progress.owned(Save.data))
	_start.set_kind("primary" if bool(check["ok"]) else "secondary")
	if bool(check["ok"]) and _note_left > 0.0:
		_note.text = ""
		_note_left = 0.0


# ---- taps ---------------------------------------------------------------------------------------
func _on_card(id: String) -> void:
	if not Progress.is_owned(Save.data, id):
		say("%s is not on the crew yet. Recruit it with stamps under Crew." % str(GameData.species(id)["name"]))
		return
	var at := crew_ids.find(id)
	if at >= 0:
		crew_ids[at] = ""          # tapping a monster that is in a slot takes it out
	else:
		var free := crew_ids.find("")
		if free < 0:
			free = crew_ids.size() - 1   # every slot is taken: the last one is replaced
		crew_ids[free] = id
	Audio.play("place")
	App.haptic(10)
	_refresh()


func _on_slot(index: int) -> void:
	if str(crew_ids[index]).is_empty():
		say("Drag a monster from the crew into this slot, or tap a monster.", false)
		return
	crew_ids[index] = ""
	Audio.play("back")
	_refresh()


## Puts a monster into a slot (what dropping its card there does). A monster already in the
## other slot moves over, so the same monster can never be in both.
func assign(id: String, index: int) -> void:
	if index < 0 or index >= crew_ids.size() or not Progress.is_owned(Save.data, id):
		return
	var was := crew_ids.find(id)
	if was >= 0:
		crew_ids[was] = crew_ids[index] if was != index else ""
	crew_ids[index] = id
	Audio.play("place")
	App.haptic(10)
	_refresh()


func _on_start() -> void:
	if _leaving:
		return
	var started := session.start(Save.data, crew_ids)
	if not bool(started["ok"]):
		say(str(started["text"]))
		return
	Audio.play("start")
	App.haptic(20)
	Save.flush()   # the attempt is counted: an abandoned delivery must not come back for free
	_leave("delivery", {"session": session})


func say(text: String, with_sound: bool = true) -> void:
	if with_sound:
		Audio.play("nope")
		App.haptic(20)
	_note.text = text
	_note_left = 4.5
	Fx.punch(_note, 0.05, 0.2)


func _leave(screen: String, args: Dictionary) -> void:
	if _leaving:
		return
	_leaving = true
	App.go(screen, args)


func on_back() -> bool:
	_leave("hub", {})
	return true


# ---- dragging a card into a slot ------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if _leaving or App.modal_count() > 0 or App.state == "PAUSED":
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _press.is_empty():
			for id in _cards:
				var c: CrewCard = _cards[id]
				if c.owned and c.get_global_rect().has_point(touch.position):
					_press = {"index": touch.index, "species": str(id), "from": touch.position, "at": touch.position, "dragging": false}
		elif not touch.pressed and not _press.is_empty() and touch.index == int(_press["index"]):
			var press := _press
			_press = {}
			if bool(press["dragging"]):
				var over := _slot_at(touch.position)
				if over >= 0:
					assign(str(press["species"]), over)
				for slot in _slots:
					slot.hot = false
				view.lit_leg = -1
				_ghost.queue_redraw()
	elif event is InputEventScreenDrag and not _press.is_empty():
		var drag := event as InputEventScreenDrag
		if drag.index != int(_press["index"]):
			return
		_press["at"] = drag.position
		if not bool(_press["dragging"]) and drag.position.distance_to(_press["from"]) > DRAG_START:
			_press["dragging"] = true
			Audio.play("pop")
		if bool(_press["dragging"]):
			var over := _slot_at(drag.position)
			for i in _slots.size():
				_slots[i].hot = i == over
			view.lit_leg = over
			_ghost.queue_redraw()


func _slot_at(pos: Vector2) -> int:
	for i in _slots.size():
		if _slots[i].get_global_rect().grow(14.0).has_point(pos):
			return i
	return -1


func _draw_ghost() -> void:
	if _press.is_empty() or not bool(_press["dragging"]):
		return
	var at: Vector2 = _press["at"]
	_ghost.draw_circle(at + Vector2(0, 6), 34.0, Draw.alpha(Pal.SHADOW, 0.18))
	_ghost.draw_circle(at, 34.0, Pal.CREAM)
	Draw.ring(_ghost, at, 34.0, Pal.TEAL_DEEP, 3.0)
	MonsterArt.monster(_ghost, at + Vector2(0, 4), 22.0, str(_press["species"]), {"mood": "happy", "t": 0.0})


# ---- every frame -------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _route_area != null:
		var r := _route_area.get_global_rect()
		view.area = Rect2(r.position + Vector2(0, 4), r.size - Vector2(0, 8))
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_note.text = ""
	_update_coach()


## The first delivery is guided: which monster, then START.
func _update_coach() -> void:
	if App.state != "TUTORIAL" or _leaving or not _press.is_empty():
		_coach.hide_hint()
		return
	var check := DeliverySim.check_crew(parcel, crew_ids, Progress.owned(Save.data))
	if bool(check["ok"]):
		_coach.gap = 44.0
		_coach.show_hint("Tap START", _start.get_global_rect().get_center() + Vector2(0, 6.0), "tap", "above")
		return
	var needs := leg_needs(0)
	var want := ""
	for s in GameData.species_list():
		if Progress.is_owned(Save.data, str(s["id"])) and not needs.is_empty() and (s["abilities"] as Array).has(needs[0]) and want.is_empty():
			want = str(s["id"])
	if want.is_empty() or not _cards.has(want):
		_coach.hide_hint()
		return
	var card: CrewCard = _cards[want]
	var word := str(GameData.ability(str(needs[0])).get("does", "can cross it"))
	# the finger travels between the card and the slot; the words sit in the empty slot, clear of the route and of START
	var from := card.get_global_rect()
	var slot := _slots[0].get_global_rect()
	var mid := Vector2(from.get_center().x, (from.get_center().y + slot.get_center().y) * 0.5)
	_coach.gap = slot.position.y + 8.0 - mid.y
	_coach.show_hint("%s %s. Drag it here." % [str(GameData.species(want)["name"]), word], mid, "drag_v", "below")
