class_name MonsterArt
extends RefCounted
## Draws the six postal monsters, the ability symbols and the parcel stickers.
## Each species has its own silhouette as well as its own colours, and every
## ability has its own symbol (a wing, a fin, a claw) - nothing depends on
## colour alone.

const BODY := {
	"flit": [Color("7ED6C8"), Color("3E9A8C")],
	"paddle": [Color("7FC4EE"), Color("3E8FC0")],
	"burrow": [Color("F6A28F"), Color("C9604C")],
	"skimmer": [Color("A8E3D0"), Color("3E8FC0")],
	"mudskip": [Color("9FB8D8"), Color("8A5A44")],
	"drillbat": [Color("B6A4EE"), Color("5846A7")],
}


# ---- ability symbols ---------------------------------------------------------------------
## "fly" (a wing), "swim" (a fin over waves), "tunnel" (a claw).
static func ability(ci: CanvasItem, c: Vector2, r: float, id: String, color: Variant = null) -> void:
	var col: Color = color if color != null else Pal.ABILITY.get(id, Pal.INK)
	match id:
		"fly":
			var pts := PackedVector2Array([c + Vector2(-r, r * 0.25), c + Vector2(-r * 0.2, -r * 0.75), c + Vector2(r, -r * 0.45),
				c + Vector2(r * 0.55, -r * 0.05), c + Vector2(r * 0.8, r * 0.2), c + Vector2(r * 0.25, r * 0.25), c + Vector2(r * 0.4, r * 0.6), c + Vector2(-r * 0.2, r * 0.45)])
			ci.draw_colored_polygon(pts, col)
		"swim":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, r * 0.15), c + Vector2(r * 0.15, -r * 0.9), c + Vector2(r * 0.55, r * 0.15)]), col)
			for k in 2:
				var y := c.y + r * (0.45 + 0.35 * float(k))
				var wave := PackedVector2Array()
				for i in 9:
					wave.append(Vector2(c.x - r + 2.0 * r * float(i) / 8.0, y + sin(float(i) * PI * 0.5) * r * 0.12))
				ci.draw_polyline(wave, col, maxf(1.6, r * 0.18), true)
		"tunnel":
			for k in 3:
				var x := c.x + (float(k) - 1.0) * r * 0.62
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x - r * 0.24, c.y - r * 0.5), Vector2(x + r * 0.24, c.y - r * 0.5), Vector2(x + r * 0.05, c.y + r * 0.95)]), col)
			Draw.rounded_rect(ci, Rect2(c.x - r * 0.95, c.y - r * 0.95, r * 1.9, r * 0.6), col, r * 0.25)
		_:
			ci.draw_circle(c, r * 0.6, col)


## An ability symbol on a round badge (used on obstacles, slots and cards).
static func badge(ci: CanvasItem, c: Vector2, r: float, id: String, lit: bool = true) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.1), r, Draw.alpha(Pal.SHADOW, 0.25))
	ci.draw_circle(c, r, Pal.CREAM if lit else Draw.alpha(Pal.CREAM, 0.6))
	Draw.ring(ci, c, r, Pal.ABILITY.get(id, Pal.INK) if lit else Pal.INK_SOFT, maxf(2.0, r * 0.16))
	ability(ci, c, r * 0.58, id, null if lit else Pal.INK_SOFT)


# ---- monsters ----------------------------------------------------------------------------
## A monster facing the viewer. `look`: mood ("idle" | "happy" | "worried" | "effort"),
## t (seconds, for blinking and flapping), ghost (not on the crew yet: a grey silhouette), flip (faces left).
static func monster(ci: CanvasItem, c: Vector2, s: float, species: String, look: Dictionary = {}) -> void:
	var cols: Array = BODY.get(species, BODY["flit"])
	var body: Color = cols[0]
	var trim: Color = cols[1]
	var ghost := bool(look.get("ghost", false))
	if ghost:
		body = Color("B9B3C9")
		trim = Color("8F88A6")
	var t := float(look.get("t", 0.0))
	var mood := str(look.get("mood", "idle"))
	var flap := sin(t * 14.0) * 0.5 + 0.5 if mood == "effort" else sin(t * 3.0) * 0.5 + 0.5
	var ink := Pal.INK if not ghost else Color("6F6887")
	ci.draw_set_transform(c, 0.0, Vector2(-1.0 if bool(look.get("flip", false)) else 1.0, 1.0))
	# what is behind the body
	match species:
		"flit", "skimmer":
			for side in [-1.0, 1.0]:
				var lift := (-0.5 - 0.5 * flap) * s
				ci.draw_colored_polygon(PackedVector2Array([Vector2(0.3 * s * float(side), -0.1 * s), Vector2(1.15 * s * float(side), lift), Vector2(0.95 * s * float(side), 0.25 * s)]), trim)
		"drillbat":
			for side in [-1.0, 1.0]:
				var lift := (-0.35 - 0.45 * flap) * s
				ci.draw_colored_polygon(PackedVector2Array([Vector2(0.3 * s * float(side), -0.2 * s), Vector2(1.2 * s * float(side), lift), Vector2(1.0 * s * float(side), 0.05 * s), Vector2(0.8 * s * float(side), -0.1 * s), Vector2(0.65 * s * float(side), 0.3 * s)]), trim)
	if species in ["paddle", "skimmer", "mudskip"]:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.25 * s, -0.75 * s), Vector2(0.05 * s, -1.2 * s), Vector2(0.3 * s, -0.7 * s)]), trim)
	# the body
	match species:
		"paddle":
			Draw.ellipse(ci, Vector2(0, 0.05 * s), Vector2(0.72 * s, 0.82 * s), body, 28)
			Draw.ellipse(ci, Vector2(0, 0.3 * s), Vector2(0.45 * s, 0.42 * s), Draw.lighten(body, 0.25), 20)
			for side in [-1.0, 1.0]:
				Draw.ellipse(ci, Vector2(0.5 * s * float(side), 0.85 * s), Vector2(0.3 * s, 0.13 * s), trim, 12)
		"burrow", "mudskip":
			Draw.rounded_rect(ci, Rect2(-0.78 * s, -0.6 * s, 1.56 * s, 1.4 * s), body, 0.55 * s)
			Draw.ellipse(ci, Vector2(0, 0.35 * s), Vector2(0.5 * s, 0.36 * s), Draw.lighten(body, 0.22), 20)
			for side in [-1.0, 1.0]:
				for k in 3:
					var x := (0.62 + 0.14 * float(k)) * s * float(side)
					ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 0.07 * s, 0.35 * s), Vector2(x + 0.07 * s, 0.35 * s), Vector2(x, 0.72 * s)]), trim)
		"drillbat":
			Draw.ellipse(ci, Vector2(0, 0.05 * s), Vector2(0.62 * s, 0.78 * s), body, 26)
			for side in [-1.0, 1.0]:
				ci.draw_colored_polygon(PackedVector2Array([Vector2(0.2 * s * float(side), -0.6 * s), Vector2(0.55 * s * float(side), -1.15 * s), Vector2(0.6 * s * float(side), -0.45 * s)]), body)
		_:
			ci.draw_circle(Vector2(0, 0.05 * s), 0.76 * s, body)
			Draw.ellipse(ci, Vector2(0, 0.32 * s), Vector2(0.45 * s, 0.36 * s), Draw.lighten(body, 0.25), 20)
			for side in [-1.0, 1.0]:
				ci.draw_line(Vector2(0.22 * s * float(side), 0.75 * s), Vector2(0.26 * s * float(side), 0.98 * s), trim, 0.1 * s, true)
	if species == "burrow":
		# a little hard hat
		Draw.rounded_rect(ci, Rect2(-0.5 * s, -0.86 * s, 1.0 * s, 0.36 * s), Pal.GOLD if not ghost else trim, 0.18 * s)
		ci.draw_rect(Rect2(-0.62 * s, -0.58 * s, 1.24 * s, 0.1 * s), Pal.GOLD.darkened(0.15) if not ghost else trim)
	# the face
	var eye_y := -0.12 * s
	var blink := fposmod(t * 0.4 + float(species.length()) * 0.37, 1.0) > 0.95
	for side in [-1.0, 1.0]:
		var ex := 0.27 * s * float(side)
		if mood == "happy":
			Draw.arc(ci, Vector2(ex, eye_y + 0.05 * s), 0.1 * s, PI * 1.1, PI * 1.9, ink, 0.07 * s)
		elif blink and mood == "idle":
			ci.draw_line(Vector2(ex - 0.09 * s, eye_y), Vector2(ex + 0.09 * s, eye_y), ink, 0.07 * s, true)
		else:
			ci.draw_circle(Vector2(ex, eye_y), (0.13 if mood == "worried" else 0.1) * s, Color.WHITE if not ghost else Color("D8D4E2"))
			ci.draw_circle(Vector2(ex, eye_y + (0.03 * s if mood == "worried" else 0.0)), 0.06 * s, ink)
		if mood == "effort":
			ci.draw_line(Vector2(ex - 0.12 * s * float(side), eye_y - 0.2 * s), Vector2(ex + 0.1 * s * float(side), eye_y - 0.13 * s), ink, 0.06 * s, true)
		elif mood == "worried":
			ci.draw_line(Vector2(ex - 0.1 * s * float(side), eye_y - 0.16 * s), Vector2(ex + 0.12 * s * float(side), eye_y - 0.24 * s), ink, 0.06 * s, true)
	var mouth := Vector2(0, 0.2 * s)
	match mood:
		"happy":
			Draw.arc(ci, mouth - Vector2(0, 0.06 * s), 0.16 * s, PI * 0.1, PI * 0.9, ink, 0.07 * s)
		"worried":
			Draw.arc(ci, mouth + Vector2(0, 0.12 * s), 0.12 * s, PI * 1.15, PI * 1.85, ink, 0.06 * s)
		"effort":
			ci.draw_line(mouth + Vector2(-0.12 * s, 0), mouth + Vector2(0.12 * s, 0), ink, 0.07 * s, true)
		_:
			Draw.arc(ci, mouth - Vector2(0, 0.04 * s), 0.1 * s, PI * 0.15, PI * 0.85, ink, 0.06 * s)
	if species in ["flit", "skimmer"]:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.08 * s, 0.02 * s), Vector2(0.08 * s, 0.02 * s), Vector2(0, 0.14 * s)]), Pal.GOLD if not ghost else trim)
	if species == "drillbat":
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-0.1 * s, 0.0), Vector2(0.1 * s, 0.0), Vector2(0, 0.26 * s)]), Color("C9C4D8"))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---- parcels ------------------------------------------------------------------------------
## An illustrated parcel sticker: "letter" | "seeds" | "lantern" | "cake" | "kite" | "bundle".
static func sticker(ci: CanvasItem, c: Vector2, s: float, id: String) -> void:
	# the sticker's white edge
	Draw.rounded_rect(ci, Rect2(c.x - s, c.y - s, s * 2.0, s * 2.0), Color.WHITE, s * 0.36)
	Draw.rounded_rect(ci, Rect2(c.x - s * 0.86, c.y - s * 0.86, s * 1.72, s * 1.72), Pal.PARCHMENT_PALE, s * 0.28)
	match id:
		"letter":
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.6, c.y - s * 0.4, s * 1.2, s * 0.8), Color.WHITE, s * 0.08)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.6, -s * 0.4), c + Vector2(0, s * 0.1), c + Vector2(s * 0.6, -s * 0.4)]), Pal.PURPLE, maxf(1.6, s * 0.09), true)
			Draw.heart(ci, c + Vector2(0, s * 0.16), s * 0.2, Pal.CORAL)
		"seeds":
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.42, c.y - s * 0.55, s * 0.84, s * 1.1), Pal.TEAL, s * 0.1)
			ci.draw_circle(c + Vector2(0, s * 0.1), s * 0.22, Pal.CREAM)
			ci.draw_line(c + Vector2(0, s * 0.1), c + Vector2(0, -s * 0.2), Pal.GRASS_DEEP, maxf(1.6, s * 0.09), true)
			Draw.ellipse(ci, c + Vector2(s * 0.12, -s * 0.24), Vector2(s * 0.14, s * 0.07), Pal.GRASS_DEEP, 10)
		"lantern":
			ci.draw_line(c + Vector2(0, -s * 0.62), c + Vector2(0, -s * 0.4), Pal.INK, maxf(1.6, s * 0.08), true)
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.32, c.y - s * 0.4, s * 0.64, s * 0.86), Pal.GOLD, s * 0.14)
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.18, c.y - s * 0.24, s * 0.36, s * 0.54), Color("FFF3C4"), s * 0.08)
			ci.draw_rect(Rect2(c.x - s * 0.38, c.y + s * 0.4, s * 0.76, s * 0.12), Pal.INK)
		"cake":
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.55, c.y - s * 0.05, s * 1.1, s * 0.55), Color("F6C9A8"), s * 0.08)
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.55, c.y - s * 0.2, s * 1.1, s * 0.26), Pal.CORAL, s * 0.1)
			ci.draw_line(c + Vector2(0, -s * 0.2), c + Vector2(0, -s * 0.5), Pal.PURPLE, maxf(1.6, s * 0.08), true)
			ci.draw_circle(c + Vector2(0, -s * 0.58), s * 0.09, Pal.GOLD)
		"kite":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.62), c + Vector2(s * 0.42, -s * 0.1), c + Vector2(0, s * 0.42), c + Vector2(-s * 0.42, -s * 0.1)]), Pal.CORAL)
			ci.draw_line(c + Vector2(0, -s * 0.62), c + Vector2(0, s * 0.42), Pal.CREAM, maxf(1.4, s * 0.06), true)
			ci.draw_line(c + Vector2(-s * 0.42, -s * 0.1), c + Vector2(s * 0.42, -s * 0.1), Pal.CREAM, maxf(1.4, s * 0.06), true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, s * 0.42), c + Vector2(s * 0.14, s * 0.56), c + Vector2(-s * 0.06, s * 0.68)]), Pal.PURPLE, maxf(1.4, s * 0.06), true)
		_:
			# a bundle: two boxes tied with string
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.58, c.y - s * 0.1, s * 0.7, s * 0.6), Pal.PARCHMENT_DEEP, s * 0.06)
			Draw.rounded_rect(ci, Rect2(c.x - s * 0.05, c.y - s * 0.5, s * 0.62, s * 1.0), Color("C9A56B"), s * 0.06)
			ci.draw_line(c + Vector2(-s * 0.58, s * 0.2), c + Vector2(s * 0.57, s * 0.2), Pal.CORAL, maxf(1.6, s * 0.08), true)
			ci.draw_line(c + Vector2(s * 0.26, -s * 0.5), c + Vector2(s * 0.26, s * 0.5), Pal.CORAL, maxf(1.6, s * 0.08), true)


## A postage stamp (the currency, and the "lost stamp" on a route).
static func stamp(ci: CanvasItem, c: Vector2, s: float, color: Variant = null) -> void:
	var col: Color = color if color != null else Pal.CORAL
	Draw.rounded_rect(ci, Rect2(c.x - s * 0.8, c.y - s, s * 1.6, s * 2.0), Pal.CREAM, s * 0.16)
	Draw.rounded_rect(ci, Rect2(c.x - s * 0.58, c.y - s * 0.76, s * 1.16, s * 1.52), col, s * 0.1)
	Draw.star(ci, c, s * 0.38, Pal.CREAM)


## One of the three stars of a parcel: filled when earned, an outline when not.
static func star(ci: CanvasItem, c: Vector2, r: float, earned: bool) -> void:
	Draw.star(ci, c, r, Pal.INK)
	Draw.star(ci, c, r * 0.78, Pal.GOLD if earned else Pal.PARCHMENT_PALE)
	if earned:
		ci.draw_circle(c + Vector2(-r * 0.18, -r * 0.2), r * 0.12, Draw.alpha(Color.WHITE, 0.8))
