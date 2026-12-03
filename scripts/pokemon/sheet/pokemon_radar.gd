extends "res://addons/godot_radar_graph/radar_graph.gd"
## radar_graph com cor própria por título (usado para destacar os atributos da natureza).
## O addon original não é alterado: só o desenho dos títulos é sobrescrito.

var title_colors := {}  # índice do item -> Color (os que faltam usam font_color)

func set_title_color(index: int, color: Color) -> void:
	if title_colors.get(index) == color:
		return
	title_colors[index] = color
	queue_redraw()

func _rg_draw_titles() -> void:
	var title_font := font
	if not is_instance_valid(font):
		title_font = ThemeDB.get_fallback_font()
	for index in range(key_count):
		var title := get_item_title(index)
		var rect: Rect2 = _title_rect_cache[index]
		var first_line_size := title_font.get_string_size(
				title.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size)
		var font_position := rect.position + Vector2(0, first_line_size.y)
		draw_multiline_string(title_font, font_position, title, HORIZONTAL_ALIGNMENT_CENTER,
				rect.size.x, font_size, -1, title_colors.get(index, font_color))
