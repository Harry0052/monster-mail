class_name CrewCard
extends Button
## One monster of the crew as a card: its picture, its name, the symbols of
## what it can cross and its training stars. Cards are dragged into route
## slots (or tapped). A species that has not been recruited is a grey
## silhouette with a padlock.

var species: String = ""
var owned: bool = true
var stars: int = 0
## The slot this monster is in (0 or 1), or -1.
var slot: int = -1
var _t: float = 0.0


func _init(p_species: String, p_owned: bool, p_stars: int) -> void:
	species = p_species
	owned = p_owned
	stars = p_stars
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(54.0, 96.0 + 8.0 * (UI.text_scale - 1.0) / 0.15)
	clip_text = true
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _process(delta: float) -> void:
	_t += delta
	if not App.reduced_motion():
		queue_redraw()


func _draw() -> void:
	var def := GameData.species(species)
	var r := Rect2(Vector2.ZERO, size)
	var picked := slot >= 0
	Draw.shadow(self, r, 12.0, Vector2(0, 2), 5.0, 0.14)
	Draw.rounded_rect(self, r, Pal.TEAL_PALE if picked else (Pal.CREAM if owned else Draw.alpha(Pal.CREAM, 0.6)), 12.0)
	Draw.rounded_outline(self, r.grow(-1.5), Pal.TEAL_DEEP if picked else Draw.alpha(Pal.INK, 0.2), 11.0, 3.0 if picked else 2.0)
	var art := Vector2(size.x * 0.5, size.y * 0.3)
	var s := minf(size.x * 0.3, size.y * 0.17)
	MonsterArt.monster(self, art + Vector2(0, s * 0.2), s, species, {"mood": "happy" if picked else "idle", "t": _t, "ghost": not owned})
	if UI.font_bold != null:
		var px := UI.fs(11)
		var text := str(def.get("name", species))
		var need := UI.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if need > size.x - 6.0:
			px = maxi(8, int(floor(float(px) * (size.x - 6.0) / need)))
		Draw.text(self, UI.font_bold, Vector2(size.x * 0.5, size.y * 0.6), text, px, Pal.INK if owned else Pal.INK_SOFT)
	# what it can cross
	var abilities: Array = def.get("abilities", [])
	var n := abilities.size()
	for i in n:
		var x := size.x * 0.5 + (float(i) - float(n - 1) * 0.5) * 21.0
		MonsterArt.badge(self, Vector2(x, size.y * 0.76), 9.5, str(abilities[i]), owned)
	if owned:
		for i in int(GameData.tuning["training"]["max_stars"]):
			var x := size.x * 0.5 + (float(i) - 1.0) * 11.0
			Draw.star(self, Vector2(x, size.y - 8.0), 5.0, Pal.GOLD if i < stars else Draw.alpha(Pal.INK, 0.18))
	else:
		var lock := Vector2(size.x - 12.0, 13.0)
		Draw.arc(self, lock + Vector2(0, -2.0), 4.0, PI, TAU, Pal.INK_SOFT, 2.0)
		Draw.rounded_rect(self, Rect2(lock.x - 6.0, lock.y - 2.0, 12.0, 9.0), Pal.INK_SOFT, 2.0)
	if picked and UI.font_bold != null:
		draw_circle(Vector2(12.0, 12.0), 9.0, Pal.TEAL_DEEP)
		Draw.text(self, UI.font_bold, Vector2(12.0, 12.0), str(slot + 1), UI.fs(12), Pal.CREAM)
