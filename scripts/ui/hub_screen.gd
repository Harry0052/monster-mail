extends Screen
## The map hub: the post office and the six addresses on its three routes.
## Each address shows its parcel, whether it has been delivered, and the stars
## earned. Tap an address to take its parcel out.

var _cards: Dictionary = {}
var _map: Control
var _note: Label
var _note_left: float = 0.0


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	add_child(PaperBackdrop.new())
	_map = Control.new()
	_map.name = "MapLines"
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.draw.connect(_draw_map)
	add_child(_map)

	var safe := UI.safe_area(16.0, 560.0)
	add_child(safe)
	var col := UI.vbox(8)
	safe.add_child(col)
	var header := UI.hbox(10)
	col.add_child(header)
	var back := UI.icon_button("back", 52.0, "secondary")
	back.name = "BackButton"
	back.sound = "back"
	back.pressed.connect(func() -> void: App.go("home"))
	header.add_child(back)
	var title := UI.fit(UI.title("The post round", 28, Pal.PURPLE))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var wallet := UI.hbox(4)
	wallet.name = "Wallet"
	wallet.add_child(Glyph.new("stamp", 26.0))
	var stamps := UI.label(str(int(Save.data["stamps"])), 19, Pal.INK, true)
	stamps.name = "StampCount"
	wallet.add_child(stamps)
	header.add_child(wallet)

	var goal := UI.label(_goal_line(), 16, Pal.INK, true)
	goal.name = "GoalLine"
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(goal)

	# the addresses: three routes side by side, the far house above the near one
	var grid := GridContainer.new()
	grid.name = "Addresses"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 26)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	var routes: Array = GameData.routes()
	for row in [2, 1]:
		for r in routes:
			var parcel := _parcel_for(str(r["id"]), int(row))
			var card := ParcelCard.new(parcel)
			card.name = "Parcel%s" % str(parcel["id"]).to_upper()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.size_flags_vertical = Control.SIZE_EXPAND_FILL
			card.pressed.connect(_on_parcel.bind(str(parcel["id"])))
			grid.add_child(card)
			_cards[str(parcel["id"])] = card

	var office := UI.card(10.0, Pal.PURPLE, false)
	office.name = "PostOffice"
	var orow := UI.hbox(8)
	orow.alignment = BoxContainer.ALIGNMENT_CENTER
	orow.add_child(KitIcon.new("flag", Pal.CREAM, 22))
	orow.add_child(UI.label("Post office", 17, Pal.CREAM, true))
	office.add_child(orow)
	col.add_child(UI.center(office))

	_note = UI.label("", 15, Pal.CORAL_DEEP, true)
	_note.name = "NoteLabel"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = UI.fs(15) * 2.6
	col.add_child(_note)

	var crew := UI.button("Crew and address book", "secondary", "book")
	crew.name = "CrewButton"
	crew.pressed.connect(func() -> void: App.go("crew", {"from": "hub"}))
	col.add_child(crew)
	Fx.rise_in(grid, 0.03)


func _parcel_for(route_id: String, house: int) -> Dictionary:
	for p in GameData.parcels():
		if str(p["route"]) == route_id and int(p["house"]) == house:
			return p
	return {}


func _goal_line() -> String:
	var next := Progress.next_parcel(Save.data)
	if next.is_empty():
		return "Every parcel delivered with every star. The round is yours!"
	var p := GameData.parcel(next)
	if Progress.delivered(Save.data, next):
		return "Stars still to earn: %s" % str(p["title"])
	return "Next: %s. Tap its address." % str(p["title"])


func _on_parcel(parcel_id: String) -> void:
	if not Progress.parcel_open(Save.data, parcel_id):
		Audio.play("nope")
		_note.text = Progress.locked_text(Save.data, parcel_id)
		_note_left = 3.5
		return
	App.go("assign", {"parcel": parcel_id})


func _process(delta: float) -> void:
	if _note_left > 0.0:
		_note_left -= delta
		if _note_left <= 0.0:
			_note.text = ""
	_map.queue_redraw()


## The routes drawn behind the cards: a dotted lane from the post office up through both houses.
func _draw_map() -> void:
	var office := find_child("PostOffice", true, false) as Control
	if office == null:
		return
	var from := office.get_global_rect().get_center()
	for r in GameData.routes():
		var near: Control = _cards.get(str(_parcel_for(str(r["id"]), 1).get("id", "")))
		var far: Control = _cards.get(str(_parcel_for(str(r["id"]), 2).get("id", "")))
		if near == null or far == null:
			continue
		var a := near.get_global_rect()
		var b := far.get_global_rect()
		Draw.dashed_line(_map, from, Vector2(a.get_center().x, a.end.y), Draw.alpha(Pal.PURPLE, 0.55), 3.0, 8.0, 7.0)
		Draw.dashed_line(_map, Vector2(a.get_center().x, a.position.y), Vector2(b.get_center().x, b.end.y), Draw.alpha(Pal.PURPLE, 0.55), 3.0, 8.0, 7.0)
		# what stands in the way on each stretch, as the ability it asks for
		var obstacles: Array = r["obstacles"]
		var need1 := str(GameData.tuning["terrain"][str(obstacles[0])]["needs"])
		var need2 := str(GameData.tuning["terrain"][str(obstacles[1])]["needs"])
		MonsterArt.badge(_map, Vector2(a.get_center().x, a.end.y + 13.0), 11.0, need1)
		MonsterArt.badge(_map, Vector2(a.get_center().x, (a.position.y + b.end.y) * 0.5), 11.0, need2)


func on_back() -> bool:
	App.go("home")
	return true
