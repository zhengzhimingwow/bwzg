class_name CartoonPortrait
extends Control

var char_id: String = ""
var bg_color: Color = Color("#FEF3C7")


func setup(p_char_id: String, p_bg: Color) -> void:
	char_id = p_char_id
	bg_color = p_bg
	custom_minimum_size = Vector2(56, 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("#4A2E14"))
	draw_rect(r.grow(-2.0), Color("#F59E0B"))
	draw_rect(r.grow(-4.0), bg_color)
	if not char_id.is_empty():
		var tex := CartoonRenderer.get_portrait_tex(char_id)
		if tex != null:
			draw_texture_rect(tex, r.grow(-4.0), false)
