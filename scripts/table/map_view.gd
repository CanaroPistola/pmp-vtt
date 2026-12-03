class_name MapView
extends Node2D
## Desenha o fundo (imagem do mapa) e a grade de colunas x linhas.
## Sem imagem, mostra uma área em branco com células de EMPTY_CELL_PX pixels.

const EMPTY_CELL_PX := 64.0
const BG_COLOR := Color(0.16, 0.17, 0.2)
const GRID_COLOR := Color(1, 1, 1, 0.25)

var state: TableState
var texture: ImageTexture

func setup(table_state: TableState) -> void:
	state = table_state
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	state.map_changed.connect(_reload)
	state.grid_changed.connect(queue_redraw)
	_reload()

func _reload() -> void:
	texture = null
	if not state.map_path.is_empty() and FileAccess.file_exists(state.map_path):
		var img := Image.load_from_file(state.map_path)
		if img != null:
			img.generate_mipmaps()  # evita o serrilhado ao diminuir o zoom
			texture = ImageTexture.create_from_image(img)
		else:
			push_warning("Não foi possível abrir a imagem do mapa: " + state.map_path)
	queue_redraw()

## Área do mapa em pixels (a imagem, ou uma área padrão sem imagem).
func get_map_rect() -> Rect2:
	if texture:
		return Rect2(Vector2.ZERO, texture.get_size())
	return Rect2(Vector2.ZERO, Vector2(state.grid_cols, state.grid_rows) * EMPTY_CELL_PX)

## Tamanho de uma célula em pixels. Pode não ser quadrada se as colunas e linhas
## não combinarem com a proporção da imagem.
func get_cell_size() -> Vector2:
	return get_map_rect().size / Vector2(state.grid_cols, state.grid_rows)

func _draw() -> void:
	if state == null: return
	var rect := get_map_rect()
	draw_rect(rect, BG_COLOR)
	if texture:
		draw_texture(texture, Vector2.ZERO)
	if not state.show_grid: return
	var cell := get_cell_size()
	# Largura -1 = linha fina de 1 pixel de TELA, igual em qualquer zoom.
	for c in state.grid_cols + 1:
		var x := c * cell.x
		draw_line(Vector2(x, 0), Vector2(x, rect.size.y), GRID_COLOR, -1.0)
	for r in state.grid_rows + 1:
		var y := r * cell.y
		draw_line(Vector2(0, y), Vector2(rect.size.x, y), GRID_COLOR, -1.0)
