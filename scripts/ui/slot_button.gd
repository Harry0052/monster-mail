class_name SlotButton
extends Button
## A route slot: the place for the monster that carries one leg of the
## delivery. It names the leg and shows the symbols of what that leg asks
## for. Tap a filled slot to empty it.

var index: int = 0
var heading: String = ""
## Abilities this leg cannot do without, and the one its short cut would take.
var needs: Array = []
var short_cut: String = ""
var species: String = ""
var hot: bool = false          ## a dragged card is over this slot
var _t: float = 0.0


func _init(p_index: int) -> void:
	index = p_index
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(120.0, 92.0 + 10.0 * (UI.text_scale - 1.0) / 0.15)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_text = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(delta: float) -> void:
	_t += delta
	if not App.reduced_motion():
		queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var filled := not species.is_empty()
	Draw.rounded_rect(self, r, Pal.TEAL_PALE if hot else (Pal.CREAM if filled else Draw.alpha(Pal.CREAM, 0.55)), 14.0)
	if filled or hot:
		Draw.rounded_outline(self, r.grow(-1.5), Pal.TEAL_DEEP, 13.0, 3.0)
	else:
		# an empty slot: a dashed frame
		var pts := Draw.rounded_points(r.grow(-2.0), 13.0)
		for i in pts.size():
			if i % 2 == 0:
				draw_line(pts[i], pts[(i + 1) % pts.size()], Pal.PURPLE, 2.5, true)
	if UI.font_bold == null:
		return
	Draw.text(self, UI.font_bold, Vector2(size.x * 0.5, 14.0), heading, UI.fs(12), Pal.PURPLE_DEEP)
	# what the leg asks for, down the right-hand side
	var x := size.x - 20.0
	var y := 40.0
	for need in needs:
		MonsterArt.badge(self, Vector2(x, y), 12.0, str(need))
		y += 28.0
	if not short_cut.is_empty():
		MonsterArt.badge(self, Vector2(x, y), 10.0, short_cut, false)
		Draw.text(self, UI.font, Vector2(x - 34.0, y), "cut", UI.fs(10), Pal.INK_SOFT)
	var art := Vector2((size.x - 34.0) * 0.5, size.y * 0.58)
	if filled:
		MonsterArt.monster(self, art, minf(size.y * 0.24, 24.0), species, {"mood": "happy", "t": _t})
	else:
		var pulse := 0.5 if App.reduced_motion() else 0.5 + 0.5 * sin(_t * 3.0)
		draw_circle(art, 17.0 + 2.0 * pulse, Draw.alpha(Pal.PURPLE, 0.12))
		draw_line(art + Vector2(-8, 0), art + Vector2(8, 0), Pal.PURPLE, 3.0, true)
		draw_line(art + Vector2(0, -8), art + Vector2(0, 8), Pal.PURPLE, 3.0, true)
