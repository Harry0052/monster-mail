extends Screen
## Home: the title, one big PLAY / CONTINUE button, how far the round has
## come, and the ways to the crew and the settings.


func _enter() -> void:
	App.set_state("HOME")
	Audio.play_music("theme")
	add_child(PaperBackdrop.new())
	var safe := UI.safe_area(20.0, 520.0)
	add_child(safe)
	var col := UI.vbox(10)
	safe.add_child(col)

	var top := UI.hbox(8)
	col.add_child(top)
	var wallet := UI.card(0.0, Draw.alpha(Pal.CREAM, 0.95), false)
	wallet.name = "Wallet"
	var wsb := wallet.get_theme_stylebox("panel") as StyleBoxFlat
	wsb.set_corner_radius_all(26)
	wsb.content_margin_left = 10
	wsb.content_margin_right = 16
	wsb.content_margin_top = 6
	wsb.content_margin_bottom = 6
	var wrow := UI.hbox(6)
	wrow.add_child(Glyph.new("stamp", 28.0))
	var count := UI.label("%d stamps" % int(Save.data["stamps"]), 17, Pal.INK, true)
	count.name = "StampCount"
	wrow.add_child(count)
	wallet.add_child(wrow)
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(wallet)
	top.add_child(UI.spacer(true))
	var settings := UI.icon_button("gear", 52.0, "secondary")
	settings.name = "SettingsButton"
	settings.pressed.connect(func() -> void: Panels.open_settings())
	top.add_child(settings)

	col.add_child(UI.spacer(false, Vector2(0, 8)))
	# the logo keeps its size with "Larger text" (it is big already) and shrinks to fit a narrow screen
	var logo := UI.vbox(2)
	logo.name = "Logo"
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(logo)
	var t1 := UI.fit(UI.title("MONSTER", 62.0 / UI.text_scale, Pal.PURPLE))
	_outlined(t1, Pal.CREAM, 10)
	logo.add_child(UI.snug(t1, 0.86))
	var t2 := UI.fit(UI.title("MAIL", 74.0 / UI.text_scale, Pal.CORAL))
	_outlined(t2, Pal.CREAM, 10)
	logo.add_child(UI.snug(t2, 0.86))
	var tag := UI.label("Every parcel needs the right monster.", 17, Pal.INK, true)
	tag.name = "Tagline"
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tag)

	# the crew, waving
	var crew := UI.hbox(0)
	crew.name = "CrewRow"
	crew.alignment = BoxContainer.ALIGNMENT_CENTER
	crew.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var team := Progress.owned(Save.data)
	var each := clampf(336.0 / float(maxi(1, team.size())), 54.0, 118.0)
	for id in team:
		var g := Glyph.new("monster", each, {"species": str(id), "alive": true, "mood": "happy"})
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crew.add_child(g)
	col.add_child(crew)

	var badge := UI.card(10.0, Draw.alpha(Pal.CREAM, 0.95), false)
	badge.name = "ProgressBadge"
	var brow := UI.hbox(8)
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_child(Glyph.new("star", 24.0, {"earned": true}))
	var progress := UI.label(_progress_line(), 16, Pal.INK, true)
	progress.name = "ProgressLine"
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brow.add_child(progress)
	badge.add_child(brow)
	col.add_child(badge)

	var play := UI.button("CONTINUE" if Progress.deliveries(Save.data) > 0 else "PLAY", "primary", "play")
	play.name = "PlayButton"
	play.custom_minimum_size.y = 68
	play.pressed.connect(func() -> void: App.go("hub", {}))
	col.add_child(play)
	var crew_button := UI.button("Crew and address book", "secondary", "book")
	crew_button.name = "CrewButton"
	crew_button.pressed.connect(func() -> void: App.go("crew", {"from": "home"}))
	col.add_child(crew_button)
	Fx.rise_in(play, 0.05)
	Fx.rise_in(crew_button, 0.12)


func _progress_line() -> String:
	var d := Save.data
	if Progress.deliveries(d) == 0:
		return "Six parcels are waiting at the post office."
	var next := Progress.next_parcel(d)
	var line := "%d of %d parcels delivered, %d of %d stars." % [Progress.deliveries(d), GameData.parcels().size(), Progress.total_stars(d), Progress.max_stars()]
	if next.is_empty():
		return line + " Every star earned!"
	return line


static func _outlined(l: Label, color: Color, width: int) -> void:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", width)
