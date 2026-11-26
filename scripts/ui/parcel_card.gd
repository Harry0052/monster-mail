class_name ParcelCard
extends Button
## One address on the map hub: its parcel's sticker, who it is for, and the
## stars earned. A locked address shows a padlock; one with a parcel waiting
## pulses gently.

var parcel: Dictionary
var _t: float = 0.0


func _init(p_parcel: Dictionary) -> void:
	parcel = p_parcel
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(96.0, 132.0 + 14.0 * (UI.text_scale - 1.0) / 0.15)
	clip_text = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _ready() -> void:
	var id := str(parcel["id"])
	var open := Progress.parcel_open(Save.data, id)
	var done := Progress.delivered(Save.data, id)
	var col := UI.vbox(2)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 6
	col.offset_right = -6
	col.offset_top = 8
	col.offset_bottom = -8
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var art := Glyph.new("sticker" if open else "lock", 50.0, {"id": str(parcel["sticker"])})
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(art)
	var who := UI.label(str(parcel.get("card", parcel["recipient"])) if open else "Locked", 13, Pal.INK if open else Pal.INK_SOFT, true)
	who.name = "Recipient"
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.max_lines_visible = 2
	who.custom_minimum_size.y = UI.fs(13) * 2.5
	who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(who)
	var stars := UI.hbox(1)
	stars.name = "Stars"
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var have := Progress.stars(Save.data, id)
	for key in Progress.STAR_KEYS:
		stars.add_child(Glyph.new("star", 20.0, {"earned": have.has(key)}))
	stars.modulate.a = 1.0 if open else 0.35
	col.add_child(stars)
	var status := UI.label("Delivered" if done else ("Waiting" if open else ""), 11, Pal.TEAL_DEEP if done else Pal.CORAL_DEEP, true)
	status.name = "Status"
	col.add_child(status)
	pressed.connect(func() -> void: Audio.play("tap"))


func _process(delta: float) -> void:
	_t += delta
	if not App.reduced_motion():
		queue_redraw()


func _draw() -> void:
	var id := str(parcel["id"])
	var open := Progress.parcel_open(Save.data, id)
	var done := Progress.delivered(Save.data, id)
	var r := Rect2(Vector2.ZERO, size)
	Draw.shadow(self, r, 16.0, Vector2(0, 3), 6.0, 0.16)
	Draw.rounded_rect(self, r, Pal.CREAM if open else Draw.alpha(Pal.CREAM, 0.6), 16.0)
	var waiting := open and not done
	var pulse := 0.5 if App.reduced_motion() else 0.5 + 0.5 * sin(_t * 3.2)
	var rim := Pal.TEAL_DEEP if done else (Pal.CORAL.lerp(Pal.GOLD, pulse) if waiting else Draw.alpha(Pal.INK, 0.2))
	Draw.rounded_outline(self, r.grow(-1.5), rim, 15.0, 3.0 if waiting else 2.0)
	if button_pressed:
		Draw.rounded_rect(self, r, Draw.alpha(Pal.INK, 0.08), 16.0)
