class_name Glyph
extends Control
## A small drawing for menus, cards and lists: a monster, an ability, a parcel
## sticker, a stamp or a star.
##   Glyph.new("monster", 72.0, {"species": "flit", "alive": true})   Glyph.new("badge", 28.0, {"id": "fly"})
##   Glyph.new("sticker", 56.0, {"id": "cake"})   Glyph.new("stamp", 24.0)   Glyph.new("star", 22.0, {"earned": true})

var kind: String = "monster"
var args: Dictionary = {}
var _t: float = 0.0


func _init(p_kind: String = "monster", p_size: float = 48.0, p_args: Dictionary = {}) -> void:
	kind = p_kind
	args = p_args
	custom_minimum_size = Vector2(p_size, p_size)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if bool(args.get("alive", false)) and not App.reduced_motion():
		_t += delta
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var s := minf(size.x, size.y)
	match kind:
		"monster":
			var bob := 0.0 if App.reduced_motion() else sin(_t * 2.4 + float(str(args.get("species", "")).length())) * s * 0.02
			MonsterArt.monster(self, c + Vector2(0, s * 0.06 + bob), s * 0.34, str(args.get("species", "flit")),
				{"mood": str(args.get("mood", "idle")), "t": _t, "ghost": bool(args.get("ghost", false))})
		"ability":
			MonsterArt.ability(self, c, s * 0.4, str(args.get("id", "fly")), args.get("color"))
		"badge":
			MonsterArt.badge(self, c, s * 0.46, str(args.get("id", "fly")), bool(args.get("lit", true)))
		"sticker":
			MonsterArt.sticker(self, c, s * 0.46, str(args.get("id", "letter")))
		"stamp":
			MonsterArt.stamp(self, c, s * 0.4)
		"star":
			MonsterArt.star(self, c, s * 0.46, bool(args.get("earned", false)))
		"lock":
			Draw.arc(self, c + Vector2(0, -s * 0.1), s * 0.18, PI, TAU, Pal.INK_SOFT, maxf(2.0, s * 0.09))
			Draw.rounded_rect(self, Rect2(c.x - s * 0.27, c.y - s * 0.1, s * 0.54, s * 0.42), Pal.INK_SOFT, s * 0.08)
		"check":
			var on := bool(args.get("on", false))
			draw_circle(c, s * 0.42, Pal.TEAL if on else Draw.alpha(Pal.INK, 0.08))
			if on:
				draw_polyline(PackedVector2Array([c + Vector2(-s * 0.2, 0), c + Vector2(-s * 0.05, s * 0.16), c + Vector2(s * 0.22, -s * 0.16)]), Pal.INK, maxf(2.0, s * 0.11), true)
			else:
				draw_line(c + Vector2(-s * 0.14, -s * 0.14), c + Vector2(s * 0.14, s * 0.14), Pal.INK_SOFT, maxf(2.0, s * 0.09), true)
				draw_line(c + Vector2(s * 0.14, -s * 0.14), c + Vector2(-s * 0.14, s * 0.14), Pal.INK_SOFT, maxf(2.0, s * 0.09), true)
