class_name TokenNode
extends Node2D
## Um token na mesa. Só desenha: quem decide posição e regras é o TableState.
## `position` é o canto superior esquerdo do token, em pixels do mundo.

const KIND_COLORS := {
	"pokemon": Color(0.25, 0.5, 0.9),
	"trainer": Color(0.25, 0.75, 0.4),
	"generic": Color(0.85, 0.3, 0.3),
}

var token_id: String = ""
var data: Dictionary = {}
var cell_size := Vector2(64, 64)
var texture: Texture2D
## Texto sob o token e fração de PV (0 a 1). hp_ratio < 0 esconde a barra.
var label: String = ""
var hp_ratio: float = -1.0
## True no token de quem está jogando o turno (anel dourado e seta).
var turn_active: bool = false:
	set(value):
		turn_active = value
		queue_redraw()
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

func setup(token: Dictionary, cell: Vector2, tex: Texture2D) -> void:
	token_id = token["id"]
	data = token
	cell_size = cell
	texture = tex
	label = String(token.get("name", ""))
	position = Vector2(token["cell"]) * cell_size
	queue_redraw()

## Mesma área usada para desenhar e para detectar clique.
func get_pixel_size() -> Vector2:
	return Vector2.ONE * int(data.get("size", 1)) * cell_size

func get_world_rect() -> Rect2:
	return Rect2(position, get_pixel_size())

func _draw() -> void:
	var size := get_pixel_size()
	var base: Color = KIND_COLORS.get(data.get("kind", "generic"), Color.GRAY)
	var rect := Rect2(Vector2.ZERO, size).grow(-3.0)
	draw_rect(rect, Color(base, 0.35))
	if texture:
		var inner := rect.grow(-4.0)
		var tex_size := texture.get_size()
		var factor := minf(inner.size.x / tex_size.x, inner.size.y / tex_size.y)
		var draw_size := tex_size * factor
		var origin := inner.position + (inner.size - draw_size) * 0.5
		draw_texture_rect(texture, Rect2(origin, draw_size), false)
	draw_rect(rect, Color.WHITE if selected else base, false, 3.0 if selected else 2.0)
	if turn_active:
		draw_rect(rect.grow(4.0), Color.GOLD, false, 4.0)
		var mid := size.x * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(mid - 10.0, -16.0), Vector2(mid + 10.0, -16.0), Vector2(mid, -2.0)]), Color.GOLD)
	if hp_ratio >= 0.0:
		var bar := Rect2(rect.position + Vector2(0, rect.size.y - 8.0), Vector2(rect.size.x, 8.0))
		draw_rect(bar, Color(0, 0, 0, 0.75))
		var fill := Color.LIME_GREEN
		if hp_ratio <= 0.25: fill = Color.RED
		elif hp_ratio <= 0.5: fill = Color.GOLD
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(hp_ratio, 0.0, 1.0), bar.size.y)), fill)
	var font := ThemeDB.fallback_font
	var label_pos := Vector2(0, size.y + 16)
	draw_string_outline(font, label_pos, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, 4, Color.BLACK)
	draw_string(font, label_pos, label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color.WHITE)
