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
	draw_rect(r.grow(-2.0), Color("#E5A93B"))
	var inner := r.grow(-4.0)
	draw_rect(inner, bg_color)
	# PvZ 卡牌底部的嫩绿草地色带
	draw_rect(Rect2(inner.position.x, inner.end.y - inner.size.y * 0.26, inner.size.x, inner.size.y * 0.26), Color("#86D854", 0.55))
	if not char_id.is_empty():
		var tex := CartoonRenderer.get_portrait_tex(char_id)
		if tex != null:
			draw_texture_rect(tex, inner.grow(-1.0), false)
