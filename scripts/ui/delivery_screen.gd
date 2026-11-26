extends Screen
## The delivery scene: the crew carries the parcel along the route while the
## clock runs. The player watches - and decides at the fork: the short cut or
## the long way round. The two big buttons can be pressed any time before the
## carrier gets there.
##
## The rules are in DeliverySim; this screen steps it at a fixed rate, shows
## what happens, and hands the finished delivery to the save (once).

const VERBS := {"canyon": "flies over the canyon", "river": "swims across the river", "hill": "tunnels through the hill", "road": "is on the road"}

var session: RunSession
var sim: DeliverySim
var view: IsoView
var parcel: Dictionary
## The play-test bot can let the delivery choose its own way at the fork.
var autoplay: bool = false

var _clock := SimClock.new()
var _burst: Burst
var _time_bar: Control
var _status: Label
var _short: KitButton
var _long: KitButton
var _fork_row: Control
var _fork_hint: Label
var _route_area: Control
var _coach: Coach
var _ready_left: float = 0.7
var _done_left: float = -1.0
var _leaving: bool = false
var _shake: float = 0.0
var _float_host: Control


func _enter() -> void:
	var passed: Variant = screen_args.get("session")
	if not (passed is RunSession) or (passed as RunSession).sim == null:
		App.go("hub", {})
		_leaving = true
		return
	session = passed
	sim = session.sim
	parcel = session.parcel
	App.set_state("TUTORIAL" if not bool(Save.data["tutorial_complete"]) else "PLAYING")
	Audio.play_music("theme")

	add_child(PaperBackdrop.new())
	view = IsoView.new()
	view.name = "RouteView"
	view.graph = sim.graph
	view.parcel = parcel
	view.sim = sim
	view.crew_ids = session.crew_ids
	add_child(view)
	_burst = Burst.new()
	add_child(_burst)
	_float_host = Control.new()
	_float_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_float_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_host)

	var safe := UI.safe_area(14.0, 560.0)
	add_child(safe)
	var col := UI.vbox(8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(col)
	var header := UI.hbox(10)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(header)
	header.add_child(Glyph.new("sticker", 46.0, {"id": str(parcel["sticker"])}))
	var title := UI.fit(UI.label(str(parcel["title"]), 18, Pal.INK, true, HORIZONTAL_ALIGNMENT_LEFT), 12)
	title.name = "ParcelTitle"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var pause := UI.icon_button("pause", 52.0, "secondary")
	pause.name = "PauseButton"
	pause.pressed.connect(func() -> void: App.pause())
	header.add_child(pause)

	_time_bar = Control.new()
	_time_bar.name = "TimeBar"
	_time_bar.custom_minimum_size = Vector2(120.0, 30.0 + 6.0 * UI.text_scale)
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_bar.draw.connect(_draw_time)
	col.add_child(_time_bar)
	_status = UI.label("", 16, Pal.PURPLE_DEEP, true)
	_status.name = "StatusLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = UI.fs(16) * 2.5
	col.add_child(_status)

	_route_area = Control.new()
	_route_area.name = "RouteArea"
	_route_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_route_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_route_area.custom_minimum_size.y = 160.0
	col.add_child(_route_area)

	_fork_hint = UI.label("", 15, Pal.INK, true)
	_fork_hint.name = "ForkHint"
	_fork_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_fork_hint)
	_fork_row = UI.hbox(8)
	_fork_row.name = "ForkRow"
	col.add_child(_fork_row)
	_long = UI.button("Long way", "primary")
	_long.name = "LongButton"
	_long.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_long.custom_minimum_size.y = 68
	_long.sound = ""
	_long.pressed.connect(_choose.bind("long"))
	_fork_row.add_child(_long)
	_short = UI.button("Short cut", "secondary")
	_short.name = "ShortButton"
	_short.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_short.custom_minimum_size.y = 68
	_short.sound = ""
	_short.pressed.connect(_choose.bind("short"))
	_fork_row.add_child(_short)
	var forked := sim.has_fork()
	_fork_row.visible = forked
	_fork_hint.visible = forked
	if not forked:
		# nothing to choose on this trip: the space stays, so the route sits where it always does
		col.add_child(UI.spacer(false, Vector2(0, 68)))
	_coach = Coach.new()
	_coach.max_width = 250.0
	_coach.font_size = 16.0
	add_child(_coach)
	_say("%s sets off with the parcel." % str(sim.current().get("name", "The carrier")))
	_refresh_fork()


# ---- input ---------------------------------------------------------------------------------
func _choose(way: String) -> void:
	if sim == null or not sim.can_choose():
		return
	if sim.choose(way):
		Audio.play("tap")
		App.haptic(12)
		view.planned = sim.branch
		_refresh_fork()


func _refresh_fork() -> void:
	if sim == null or not sim.has_fork():
		return
	var open := sim.can_choose()
	_short.disabled = not open
	_long.disabled = not open
	var way := sim.branch_taken if sim.fork_passed else sim.branch
	_short.set_kind("primary" if way == "short" else "secondary")
	_long.set_kind("primary" if way == "long" else "secondary")
	var need := sim.graph.needs("short")
	var kind := {"fly": "a flier", "swim": "a swimmer", "tunnel": "a tunneller"}
	if not open:
		_fork_hint.text = "The %s it is." % ("short cut" if way == "short" else "long way round")
	elif sim.window_open():
		_fork_hint.text = "The fork is close! The short cut needs %s." % str(kind.get(need, need))
	else:
		_fork_hint.text = "At the fork: the short cut (needs %s) or the long way?" % str(kind.get(need, need))


# ---- every frame -----------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _leaving or sim == null:
		return
	var r := _route_area.get_global_rect()
	view.area = Rect2(r.position, r.size)
	view.position = Fx.shake_offset(_shake, 0.35, 7.0)
	_shake = maxf(0.0, _shake - delta)
	if _ready_left > 0.0:
		_ready_left -= delta
		return
	if _done_left >= 0.0:
		_done_left -= delta
		if _done_left < 0.0:
			_leaving = true
			App.go("results", {"session": session})
		return
	for i in _clock.advance(delta):
		sim.step()
		for e in sim.events:
			_on_event(e)
		sim.events.clear()
		if sim.dead:
			break
	if autoplay and sim.window_open():
		_auto_choose()
	_refresh_fork()
	_time_bar.queue_redraw()
	if App.state == "TUTORIAL" and sim.has_fork() and sim.can_choose() and sim.window_open():
		_coach.show_hint("Choose now!", _fork_row.get_global_rect().get_center() + Vector2(0, 4.0), "tap", "above")
	else:
		_coach.hide_hint()
	if sim.dead and _done_left < 0.0:
		_finish()


## The reference choice: the short cut when the carrier at the fork can take it.
func _auto_choose() -> void:
	var can := sim.graph.can_cross("short", sim.crew[sim.crew.size() - 1].get("abilities", []))
	sim.choose("short" if can else "long")
	view.planned = sim.branch


func _finish() -> void:
	var result := sim.result()
	var banked := session.finish(Save.data)
	if str(result["outcome"]) == "delivered" and not bool(Save.data["tutorial_complete"]):
		Save.data["tutorial_complete"] = true
	Save.flush()
	_done_left = 1.3 if str(result["outcome"]) == "delivered" else 1.6
	if bool(banked.get("banked", false)) and int(banked.get("stamps", 0)) > 0:
		Fx.float_text(_float_host, view.carrier_pos() + Vector2(0, -70.0), "+%d stamps" % int(banked["stamps"]), Pal.PURPLE_DEEP, 24.0, 40.0, Pal.CREAM)


func _say(text: String) -> void:
	_status.text = text


func _on_event(e: Dictionary) -> void:
	var who := str(sim.crew[int(e.get("carrier", sim.carrier))].get("name", "The carrier")) if sim.crew.size() > int(e.get("carrier", sim.carrier)) else "The carrier"
	match str(e["type"]):
		"enter":
			var terrain := str(e["terrain"])
			if terrain != "road":
				_say("%s %s." % [who, str(VERBS.get(terrain, "goes on"))])
				Audio.play({"canyon": "swoop", "river": "splash", "hill": "dig"}.get(terrain, "tap"))
				view.set_mood(int(e["carrier"]), "effort")
		"leave":
			if str(e["terrain"]) != "road":
				view.set_mood(int(e["carrier"]), "happy")
				_burst.sparkle(view.carrier_pos() + Vector2(0, -20.0), Pal.ABILITY.get(sim.graph.needs(str(e["edge"])), Pal.GOLD), 8)
		"handoff":
			_say("%s hands the parcel to %s." % [str(sim.crew[0]["name"]), str(sim.crew[1]["name"])])
			Audio.play("handoff")
			App.haptic(15)
			view.set_mood(0, "happy")
			view.set_mood(1, "happy")
		"leg":
			if int(e["carrier"]) == 1:
				_say("%s takes it from here." % str(sim.crew[1]["name"]))
		"dropoff":
			Audio.play("dropoff")
			App.haptic(15)
			_burst.sparkle(view.carrier_pos() + Vector2(0, -24.0), Pal.GOLD, 10)
			if not bool(e["last"]):
				_say("First stop made. On to the next!")
		"bonus":
			Audio.play("bonus")
			App.haptic(15)
			_burst.sparkle(view.to_screen(e["at"]) + Vector2(0, -20.0), Pal.CORAL, 12)
			Fx.float_text(_float_host, view.to_screen(e["at"]) + Vector2(0, -44.0), "Lost stamp!", Pal.CORAL_DEEP, 20.0, 36.0, Pal.CREAM)
		"window_open":
			Audio.play("fork")
			Fx.punch(_fork_row, 0.06, 0.25)
		"fork":
			_say("%s takes the %s." % [who, "short cut" if str(e["branch"]) == "short" else "long way round"])
		"blocked":
			# the rules report a stop twice: where it happened, then that the delivery is over
			if not e.has("edge"):
				return
			var result := sim.result()
			_say(str(result["text"]))
			view.blocked_edge = str(e["edge"])
			view.set_mood(int(e["carrier"]), "worried")
			Audio.play("blocked")
			App.haptic(40)
			_shake = 0.35
		"late":
			_say("The bell rang: too late!")
			view.set_mood(sim.carrier, "worried")
			Audio.play("late")
			App.haptic(40)
		"delivered":
			_say("Delivered in %.1f seconds!" % float(e["time"]))
			view.set_mood(sim.carrier, "happy")
			Audio.play("delivered")
			App.haptic(30)
			_burst.confetti(view.carrier_pos() + Vector2(0, -30.0), [Pal.TEAL, Pal.CORAL, Pal.GOLD, Pal.PURPLE], 40)


## The clock: time against the limit, with a mark where "swift" ends.
func _draw_time() -> void:
	var c := _time_bar
	var limit := float(parcel["limit"])
	var par := float(parcel["par"])
	var h := 16.0
	var y := c.size.y - h
	Draw.rounded_rect(c, Rect2(0, y, c.size.x, h), Draw.alpha(Pal.INK, 0.14), h * 0.5)
	var k := clampf(sim.time / limit, 0.0, 1.0)
	var fill := Pal.TEAL_DEEP if sim.time <= par else (Pal.GOLD if k < 0.85 else Pal.CORAL_DEEP)
	if k > 0.0:
		Draw.rounded_rect(c, Rect2(0, y, maxf(h, c.size.x * k), h), fill, h * 0.5)
	var px := c.size.x * par / limit
	c.draw_line(Vector2(px, y - 4.0), Vector2(px, y + h + 2.0), Pal.INK, 2.5)
	Draw.star(c, Vector2(px, y - 9.0), 6.0, Pal.GOLD)
	if UI.font_bold != null:
		c.draw_string(UI.font_bold, Vector2(0, y - 4.0), "%.1f s" % sim.time, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(14), Pal.INK)
		var text := "by %d s" % int(limit)
		var w := UI.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13)).x
		c.draw_string(UI.font_bold, Vector2(c.size.x - w, y - 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(13), Pal.INK_SOFT)


# ---- pause menu ----------------------------------------------------------------------------------
## Start over: this attempt is abandoned (it pays nothing) and the crew can be changed.
func restart() -> void:
	if _leaving:
		return
	_leaving = true
	_abandon()
	App.go("assign", {"parcel": str(parcel["id"]), "session": session})


func leave_to_home() -> void:
	if _leaving:
		return
	_leaving = true
	_abandon()
	App.go("hub", {})


## Giving up on a delivery that is still on the road: nothing is paid, and it counts as a failed attempt of this visit.
func _abandon() -> void:
	if sim != null and not sim.dead:
		session.failures += 1
	Save.flush()
