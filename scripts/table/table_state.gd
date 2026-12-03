class_name TableState
extends Resource
## Estado da mesa: mapa, grade e tokens. É a ÚNICA fonte de verdade da mesa.
##
## Toda mudança passa pelos métodos daqui (add_token, move_token, ...). A tela só
## escuta os sinais e redesenha. No multiplayer, o Mestre (host) será o dono deste
## recurso: os jogadores pedem a mudança por RPC, o host chama estes métodos e
## replica o resultado. Por isso nada aqui conhece a interface.
##
## Token (Dictionary, fácil de serializar e de mandar pela rede):
##   id: String, kind: "pokemon" | "trainer" | "generic", name: String,
##   cell: Vector2i (célula do canto superior esquerdo), size: int (lado em células),
##   color: Color, species_id: String, form: String, level: int

signal map_changed
signal grid_changed
signal token_added(id: String)
signal token_moved(id: String)
signal token_removed(id: String)
signal combat_changed
signal fog_changed

const DEFAULT_COLS := 30
const DEFAULT_ROWS := 20
const MAX_LINES := 200
const DEFAULT_CELL_METERS := 1.5  # 1 quadrado = 1,5 m (5 pés), como no 5e

@export var map_path: String = ""
## A grade é definida por colunas x linhas sobre o mapa: o tamanho da célula é
## (tamanho do mapa) / (colunas, linhas), calculado pela MapView.
@export var grid_cols: int = DEFAULT_COLS
@export var grid_rows: int = DEFAULT_ROWS
@export var cell_meters: float = DEFAULT_CELL_METERS
@export var show_grid: bool = true
@export var tokens: Dictionary = {}
@export var next_id: int = 1

## Combate. `initiative` fica ordenada da maior para a menor iniciativa; cada entrada é
## {id, roll, mod, value, seq}. Quem rola o dado é a cena (no multiplayer, o host);
## aqui só se guarda e ordena o resultado.
@export var combat_active: bool = false
@export var combat_round: int = 0
@export var turn_id: String = ""
@export var initiative: Array = []
@export var initiative_seq: int = 1

## Névoa de guerra por célula: 1 = revelada, 0 = coberta (linha a linha, grid_cols por linha).
## Vazio = tudo coberto. É reorganizada quando as colunas ou linhas mudam.
@export var fog_enabled: bool = false
@export var fog_revealed: PackedByteArray = PackedByteArray()

func set_map(path: String) -> void:
	map_path = path
	map_changed.emit()
	emit_changed()

func set_grid(cols: int, rows: int) -> void:
	var old_cols := grid_cols
	var old_rows := grid_rows
	grid_cols = clampi(cols, 1, MAX_LINES)
	grid_rows = clampi(rows, 1, MAX_LINES)
	_remap_fog(old_cols, old_rows)
	grid_changed.emit()
	fog_changed.emit()
	emit_changed()

func set_show_grid(value: bool) -> void:
	show_grid = value
	grid_changed.emit()
	emit_changed()

## Cria o token e devolve o id. `token` precisa de kind, name, cell e size.
func add_token(token: Dictionary) -> String:
	var id := "t%d" % next_id
	next_id += 1
	token["id"] = id
	tokens[id] = token
	token_added.emit(id)
	emit_changed()
	return id

func move_token(id: String, cell: Vector2i) -> void:
	if not tokens.has(id): return
	tokens[id]["cell"] = cell
	token_moved.emit(id)
	emit_changed()

func remove_token(id: String) -> void:
	if not tokens.has(id): return
	var left_combat := _drop_from_initiative(id)
	tokens.erase(id)
	token_removed.emit(id)
	if left_combat:
		combat_changed.emit()
	emit_changed()

func get_token(id: String) -> Dictionary:
	return tokens.get(id, {})

# ---------- Iniciativa e turnos ----------

## entries: [{id, roll, mod}]. Quem já está na lista tem o valor refeito.
func set_initiatives(entries: Array) -> void:
	for e in entries:
		var id: String = e["id"]
		if not tokens.has(id): continue
		var entry := _find_entry(id)
		if entry.is_empty():
			entry = {"id": id, "seq": initiative_seq}
			initiative_seq += 1
			initiative.append(entry)
		entry["roll"] = int(e["roll"])
		entry["mod"] = int(e["mod"])
		entry["value"] = int(e["roll"]) + int(e["mod"])
	_sort_initiative()
	combat_changed.emit()
	emit_changed()

## Edição manual (dado físico, talento com bônus...). Mantém o d20 e o modificador.
func set_initiative_value(id: String, value: int) -> void:
	var entry := _find_entry(id)
	if entry.is_empty(): return
	entry["value"] = value
	_sort_initiative()
	combat_changed.emit()
	emit_changed()

func remove_initiative(id: String) -> void:
	if _drop_from_initiative(id):
		combat_changed.emit()
		emit_changed()

func clear_initiative() -> void:
	initiative.clear()
	combat_active = false
	combat_round = 0
	turn_id = ""
	combat_changed.emit()
	emit_changed()

func start_combat() -> void:
	if initiative.is_empty(): return
	combat_active = true
	combat_round = 1
	turn_id = initiative[0]["id"]
	combat_changed.emit()
	emit_changed()

## Encerra o combate e mantém a lista de iniciativa.
func end_combat() -> void:
	combat_active = false
	combat_round = 0
	turn_id = ""
	combat_changed.emit()
	emit_changed()

func next_turn() -> void:
	if not combat_active or initiative.is_empty(): return
	var index := (_index_of(turn_id) + 1) % initiative.size()
	if index == 0:
		combat_round += 1
	turn_id = initiative[index]["id"]
	combat_changed.emit()
	emit_changed()

func prev_turn() -> void:
	if not combat_active or initiative.is_empty(): return
	var index := _index_of(turn_id) - 1
	if index < 0:
		if combat_round <= 1: return
		combat_round -= 1
		index = initiative.size() - 1
	turn_id = initiative[index]["id"]
	combat_changed.emit()
	emit_changed()

func _index_of(id: String) -> int:
	for i in initiative.size():
		if initiative[i]["id"] == id:
			return i
	return -1

func _find_entry(id: String) -> Dictionary:
	var index := _index_of(id)
	return initiative[index] if index >= 0 else {}

## Maior valor primeiro; empate: maior modificador, depois quem entrou antes.
func _sort_initiative() -> void:
	initiative.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["value"] != b["value"]: return a["value"] > b["value"]
		if a["mod"] != b["mod"]: return a["mod"] > b["mod"]
		return a["seq"] < b["seq"])

## Tira o token da lista. Se era a vez dele, passa para o próximo antes de remover.
func _drop_from_initiative(id: String) -> bool:
	var index := _index_of(id)
	if index < 0: return false
	if combat_active and turn_id == id:
		if initiative.size() <= 1:
			combat_active = false
			combat_round = 0
			turn_id = ""
		else:
			var next := (index + 1) % initiative.size()
			if next == 0:
				combat_round += 1
			turn_id = initiative[next]["id"]
	initiative.remove_at(index)
	return true

# ---------- Névoa de guerra ----------

func set_fog_enabled(on: bool) -> void:
	fog_enabled = on
	fog_changed.emit()
	emit_changed()

func is_revealed(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= grid_cols or cell.y >= grid_rows:
		return false
	var index := cell.y * grid_cols + cell.x
	return index < fog_revealed.size() and fog_revealed[index] == 1

## Revela ou cobre células. Só avisa a tela; chame commit_fog() ao terminar o traço
## para salvar (assim arrastar o pincel não grava o arquivo a cada movimento).
func paint_fog(cells: Array, revealed: bool) -> void:
	if fog_enabled == false:
		fog_enabled = true
	_ensure_fog_size()
	for cell: Vector2i in cells:
		if cell.x < 0 or cell.y < 0 or cell.x >= grid_cols or cell.y >= grid_rows:
			continue
		fog_revealed[cell.y * grid_cols + cell.x] = 1 if revealed else 0
	fog_changed.emit()

func commit_fog() -> void:
	emit_changed()

func reveal_all() -> void:
	_ensure_fog_size()
	fog_revealed.fill(1)
	fog_changed.emit()
	emit_changed()

func cover_all() -> void:
	_ensure_fog_size()
	fog_revealed.fill(0)
	fog_changed.emit()
	emit_changed()

func _ensure_fog_size() -> void:
	if fog_revealed.size() != grid_cols * grid_rows:
		fog_revealed.resize(grid_cols * grid_rows)  # células novas começam cobertas

## Mantém revelada a mesma célula (x, y) quando a grade muda de tamanho.
func _remap_fog(old_cols: int, old_rows: int) -> void:
	if fog_revealed.is_empty(): return
	var next := PackedByteArray()
	next.resize(grid_cols * grid_rows)
	for y in mini(old_rows, grid_rows):
		for x in mini(old_cols, grid_cols):
			var source := y * old_cols + x
			if source < fog_revealed.size():
				next[y * grid_cols + x] = fog_revealed[source]
	fog_revealed = next
