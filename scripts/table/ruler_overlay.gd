class_name RulerOverlay
extends Node2D
## Linha de medição com o texto da distância, desenhada por cima dos tokens.
## O tamanho da linha e do texto acompanha o zoom (view_scale = 1 / zoom da câmera).

const COLOR := Color(1.0, 0.85, 0.2)

var from_pos := Vector2.ZERO
var to_pos := Vector2.ZERO
var text: String = ""
var active: bool = false
var view_scale: float = 1.0

func _init() -> void:
	z_index = 100

func show_line(from_point: Vector2, to_point: Vector2, label: String) -> void:
	from_pos = from_point
	to_pos = to_point
	text = label
	active = true
	queue_redraw()

func clear() -> void:
	if active:
		active = false
		queue_redraw()

func set_view_scale(value: float) -> void:
	view_scale = value
	queue_redraw()

func _draw() -> void:
	if not active: return
	draw_line(from_pos, to_pos, COLOR, 3.0 * view_scale)
	draw_circle(from_pos, 5.0 * view_scale, COLOR)
	draw_circle(to_pos, 5.0 * view_scale, COLOR)
	var font := ThemeDB.fallback_font
	var font_size := maxi(int(round(18.0 * view_scale)), 1)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pad := 4.0 * view_scale
	var pos := (from_pos + to_pos) * 0.5 + Vector2(10.0, -10.0) * view_scale
	var box := Rect2(pos + Vector2(-pad, -text_size.y * 0.85 - pad), text_size + Vector2(pad * 2.0, pad * 2.0))
	draw_rect(box, Color(0, 0, 0, 0.8))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR)
