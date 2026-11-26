class_name PaperBackdrop
extends Control
## The parchment behind every menu: a warm sheet with a faint map grid and a
## compass rose in one corner.


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	Draw.v_gradient(self, Rect2(Vector2.ZERO, size), [Pal.PARCHMENT_PALE, Pal.PARCHMENT, Pal.PARCHMENT_DEEP.lightened(0.15)])
	var step := 48.0
	var x := fposmod(size.x * 0.5, step)
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Draw.alpha(Pal.PURPLE, 0.05), 1.0)
		x += step
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Draw.alpha(Pal.PURPLE, 0.05), 1.0)
		y += step
	var c := Vector2(size.x - 54.0, size.y - 70.0)
	Draw.ring(self, c, 30.0, Draw.alpha(Pal.PURPLE, 0.12), 2.0)
	Draw.star(self, c, 26.0, Draw.alpha(Pal.PURPLE, 0.1), 7.0, 4)
