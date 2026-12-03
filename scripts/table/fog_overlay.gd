class_name FogOverlay
extends Node2D
## Névoa de guerra: cobre as células ainda não reveladas.
## Visão do Mestre: névoa semitransparente (ele enxerga tudo). Visão dos jogadores: opaca.
## Fica acima dos tokens comuns (z 50) e abaixo dos tokens aliados (z 60) e da régua (z 100).

const DM_COLOR := Color(0, 0, 0, 0.5)
const PLAYER_COLOR := Color(0, 0, 0, 1)

var state: TableState
var map_view: MapView
var players_view: bool = false:
	set(value):
		players_view = value
		queue_redraw()

func _init() -> void:
	z_index = 50

func setup(table_state: TableState, view: MapView) -> void:
	state = table_state
	map_view = view
	state.fog_changed.connect(queue_redraw)
	state.grid_changed.connect(queue_redraw)
	state.map_changed.connect(queue_redraw)
	queue_redraw()

func _draw() -> void:
	if state == null or not state.fog_enabled: return
	var cell := map_view.get_cell_size()
	var color := PLAYER_COLOR if players_view else DM_COLOR
	# Junta células cobertas vizinhas na mesma linha para desenhar menos retângulos.
	for y in state.grid_rows:
		var x := 0
		while x < state.grid_cols:
			if state.is_revealed(Vector2i(x, y)):
				x += 1
				continue
			var start := x
			while x < state.grid_cols and not state.is_revealed(Vector2i(x, y)):
				x += 1
			draw_rect(Rect2(start * cell.x, y * cell.y, (x - start) * cell.x, cell.y), color)
