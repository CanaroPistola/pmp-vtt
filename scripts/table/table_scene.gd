extends Node2D
## Modo mesa: mapa com grade, câmera e tokens arrastáveis.
##
## Controles:
##   Roda do mouse ............ zoom
##   Botão do meio / Espaço + arrastar ... mover a câmera
##   Botão esquerdo no token .. selecionar e arrastar (encaixa na grade ao soltar)
##   Duplo clique no token .... abre a ficha (Treinador ou Pokémon)
##   Régua (botão) ............ arrastar mede a distância; Esc limpa
##   Arrastar um token ........ mostra a distância percorrida
##   Pincel de névoa (botão) .. arrastar revela; Shift + arrastar cobre de novo
##   Delete ................... remove o token selecionado
##
## Ligação com as fichas:
##   - Token de Treinador: usa a ficha em user://trainer.tres (retrato, nome e PV).
##   - Token de Pokémon do time: aponta para o índice em TrainerData.pokemons, então
##     editar a ficha (PV, nível, forma) muda o token, e vice-versa.
##   - Token de Pokémon selvagem/NPC: leva o próprio PokemonInstance dentro do token.
## A cena não guarda regras: ela lê o TableState e pede mudanças a ele.
## O estado é salvo sozinho em user://table.tres.

const SAVE_PATH := "user://table.tres"
const MENU_SCENE := "res://scenes/MainScene.tscn"
const PICKER_SCENE := preload("res://scenes/pokemon/pokemon_picker_popup.tscn")
const TRAINER_SHEET_SCENE := preload("res://scenes/trainer_sheet/TrainerSheet.tscn")
const POKEMON_SHEET_SCENE := preload("res://scenes/pokemon/pokemon_sheet.tscn")
const EMPTY_TEAM_ID := 1000

const ZOOM_STEP := 1.1
const ZOOM_MIN := 0.2
const ZOOM_MAX := 3.0

## Categoria de tamanho do Pokémon -> lado do token em células.
const SIZE_CELLS := {
	"miúdo": 1, "pequeno": 1, "médio": 1,
	"grande": 2, "enorme": 3, "imenso": 4,
}

var state: TableState
var map_view: MapView
var tokens_root: Node2D
var camera: Camera2D

var _nodes: Dictionary = {}        # id -> TokenNode
var _selected_id: String = ""
var _dragging: TokenNode
var _drag_offset := Vector2.ZERO
var _panning := false
var _space_pan := false

var _file_dialog: FileDialog
var _picker: Window
var _trainer_sheet: Window
var _pokemon_sheet: PokemonSheet
var _generic_dialog: ConfirmationDialog
var _generic_name: LineEdit
var _cols_spin: SpinBox
var _rows_spin: SpinBox

var ruler: RulerOverlay
var _ruler_mode := false
var _alt_diagonal := false        # diagonais 1-2-1 (variante do 5e)
var _measuring := false
var _ruler_start_cell := Vector2i.ZERO
var _drag_origin_cell := Vector2i.ZERO

var _rng := RandomNumberGenerator.new()
var _combat_panel: PanelContainer
var _combat_title: Label
var _combat_list: VBoxContainer
var _btn_start: Button
var _btn_prev: Button
var _btn_next: Button
var _btn_end: Button
var _center_on_turn := true
var _last_turn_id := ""

var fog: FogOverlay
var _fog_tool := false
var _fog_painting := false
var _fog_reveal := true
var _fog_brush := 2
var _fog_last_cell := Vector2i.ZERO
var _players_view := false
var _fog_button: Button
var _ruler_button: Button
var _fog_check: CheckBox

func _ready() -> void:
	state = _load_or_create()
	state.changed.connect(_save)
	state.token_added.connect(_spawn_node)
	state.token_moved.connect(_on_token_moved)
	state.token_removed.connect(_on_token_removed)
	state.combat_changed.connect(_on_combat_changed)
	state.fog_changed.connect(_on_fog_changed)
	_rng.randomize()
	state.grid_changed.connect(_on_grid_changed)

	map_view = MapView.new()
	add_child(map_view)
	map_view.setup(state)

	state.map_changed.connect(_on_grid_changed)  # a imagem muda o tamanho das células

	tokens_root = Node2D.new()
	add_child(tokens_root)

	fog = FogOverlay.new()
	add_child(fog)
	fog.setup(state, map_view)

	ruler = RulerOverlay.new()
	add_child(ruler)

	camera = Camera2D.new()
	camera.position = get_viewport_rect().size * 0.5
	add_child(camera)

	_build_windows()  # antes dos tokens: eles leem a ficha do treinador
	for id in state.tokens:
		_spawn_node(id)
	_build_ui()

# ---------- Salvar / carregar ----------

func _load_or_create() -> TableState:
	if ResourceLoader.exists(SAVE_PATH):
		var loaded := ResourceLoader.load(SAVE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
		if loaded is TableState:
			return loaded
	return TableState.new()

func _save() -> void:
	var err := ResourceSaver.save(state, SAVE_PATH)
	if err != OK:
		push_error("Falha ao salvar a mesa: %s" % error_string(err))

# ---------- Fichas ----------

func _build_windows() -> void:
	# A ficha do treinador carrega e salva user://trainer.tres sozinha; usamos o
	# TrainerData dela como o ÚNICO objeto do treinador, para não haver duas cópias.
	_trainer_sheet = TRAINER_SHEET_SCENE.instantiate()
	add_child(_trainer_sheet)
	_trainer_sheet.hide()
	var trainer := _trainer()
	trainer.changed.connect(_refresh_all)
	trainer.portrait_changed.connect(_reload_trainer_textures)

	_pokemon_sheet = POKEMON_SHEET_SCENE.instantiate()
	add_child(_pokemon_sheet)
	_pokemon_sheet.changed.connect(_on_pokemon_sheet_changed)

func _trainer() -> TrainerData:
	return _trainer_sheet.trainer_data

## Salva a ficha do treinador (time) e a mesa (Pokémon selvagens/NPC) e atualiza os tokens.
func _on_pokemon_sheet_changed() -> void:
	_trainer().emit_changed()
	state.emit_changed()

## Pokémon que o token representa, ou null.
func _pokemon_for(token: Dictionary) -> PokemonInstance:
	if token.has("pokemon"):
		return token["pokemon"] as PokemonInstance
	var index := int(token.get("pokemon_index", -1))
	var team := _trainer().pokemons
	if index >= 0 and index < team.size():
		return team[index]
	return null

func _open_sheet(node: TokenNode) -> void:
	match String(node.data.get("kind", "")):
		"trainer":
			_trainer_sheet.popup_centered()
		"pokemon":
			var pkmn := _pokemon_for(node.data)
			if pkmn != null:
				_pokemon_sheet.open(pkmn)

func _on_open_sheet_pressed() -> void:
	if _nodes.has(_selected_id):
		_open_sheet(_nodes[_selected_id])

# ---------- Tokens (estado -> tela) ----------

func _spawn_node(id: String) -> void:
	var token := state.get_token(id)
	if token.is_empty(): return
	var node := TokenNode.new()
	tokens_root.add_child(node)
	node.setup(token, map_view.get_cell_size(), _texture_for(token))
	_refresh_node(node)
	_nodes[id] = node

func _on_token_moved(id: String) -> void:
	var node: TokenNode = _nodes.get(id)
	if node:
		node.setup(state.get_token(id), map_view.get_cell_size(), node.texture)
		_refresh_node(node)

func _on_token_removed(id: String) -> void:
	var node: TokenNode = _nodes.get(id)
	if node:
		node.queue_free()
		_nodes.erase(id)
	if _selected_id == id:
		_selected_id = ""

func _on_grid_changed() -> void:
	_cols_spin.set_value_no_signal(state.grid_cols)
	_rows_spin.set_value_no_signal(state.grid_rows)
	ruler.clear()
	for id in _nodes.keys():
		var token := state.get_token(id)
		var cell := _clamp_cell(token["cell"], int(token.get("size", 1)))
		if cell != token["cell"]:
			state.move_token(id, cell)  # puxa para dentro da nova grade
		else:
			_on_token_moved(id)

## Atualiza nome e barra de PV de um token a partir das fichas.
func _refresh_node(node: TokenNode) -> void:
	var token := node.data
	var label := String(token.get("name", ""))
	var hp := -1
	var hp_max := 0
	match String(token.get("kind", "")):
		"pokemon":
			var pkmn := _pokemon_for(token)
			if pkmn != null:
				label = pkmn.get_display_name()
				hp = pkmn.current_hp
				hp_max = pkmn.max_hp
				node.texture = pkmn.get_sprite()
		"trainer":
			var trainer := _trainer()
			if not String(trainer.aname).is_empty():
				label = trainer.aname
			hp = trainer.current_hp
			hp_max = trainer.max_hp
	node.label = label
	node.hp_ratio = float(hp) / hp_max if hp >= 0 and hp_max > 0 else -1.0
	node.queue_redraw()
	_apply_fog_view(node)

func _refresh_all() -> void:
	for id in _nodes:
		_refresh_node(_nodes[id])
	if _combat_list != null:
		_refresh_combat_panel()  # nomes podem ter mudado

func _reload_trainer_textures() -> void:
	for id in _nodes:
		var node: TokenNode = _nodes[id]
		if node.data.get("kind", "") == "trainer":
			node.texture = _texture_for(node.data)
			node.queue_redraw()

func _texture_for(token: Dictionary) -> Texture2D:
	match String(token.get("kind", "")):
		"pokemon":
			var pkmn := _pokemon_for(token)
			if pkmn != null:
				return pkmn.get_sprite()
			# token antigo (sem ficha): só o sprite da espécie
			return PokemonDB.get_sprite(token.get("species_id", ""), token.get("form", ""))
		"trainer":
			var img := _trainer().get_portrait()
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
	return null

## Célula (canto sup. esquerdo) no centro da tela, onde os tokens novos aparecem.
func _spawn_cell() -> Vector2i:
	return _clamp_cell(_cell_at(camera.position), 1)

# ---------- Adicionar tokens ----------

func _size_for(species_id: String, form: String) -> int:
	var species := PokemonDB.get_species(species_id)
	if species == null: return 1
	var category := String(species.get_form_data(form).get("size_category", species.size_category))
	return SIZE_CELLS.get(category, 1)

func _fill_team_menu(popup: PopupMenu) -> void:
	popup.clear()
	var team := _trainer().pokemons
	if team.is_empty():
		popup.add_item("(time vazio)", EMPTY_TEAM_ID)
		popup.set_item_disabled(0, true)
		return
	for i in team.size():
		popup.add_item("%s (nv. %d)" % [team[i].get_display_name(), team[i].level], i)
		var on_table := false
		for token in state.tokens.values():
			if token.get("kind", "") == "pokemon" and int(token.get("pokemon_index", -1)) == i:
				on_table = true
		popup.set_item_disabled(i, on_table)

func _on_team_pokemon_chosen(index: int) -> void:
	var team := _trainer().pokemons
	if index < 0 or index >= team.size(): return
	var pkmn := team[index]
	state.add_token({
		"kind": "pokemon",
		"pokemon_index": index,
		"name": pkmn.get_display_name(),
		"cell": _spawn_cell(),
		"size": _size_for(pkmn.species_id, pkmn.form_name),
	})

## Pokémon selvagem/NPC: monta o PokemonInstance como a ficha do treinador faz.
func _on_wild_chosen(species_id: String, form: String, level: int,
		nature: int, ability: String, known_moves: Array[String],
		evs: Dictionary, capture_level: int, talents: Array[String],
		held_item: String, bonus_points: Dictionary, talent_choices: Dictionary,
		gender: int) -> void:
	var pkmn := PokemonInstance.new()
	pkmn.setup(species_id, form, level, nature, ability)
	pkmn.capture_level = capture_level
	pkmn.held_item = held_item
	pkmn.gender = gender as PokemonInstance.Gender
	for attr in evs:
		pkmn.evs[attr] = int(evs[attr])
	for attr in bonus_points:
		pkmn.bonus_points[attr] = int(bonus_points[attr])
	for k in talent_choices:
		pkmn.talent_choices[k] = talent_choices[k]
	if not known_moves.is_empty():
		pkmn.known_moves = known_moves.duplicate()
	pkmn.talents.clear()
	for t in talents:
		pkmn.talents.append(t)
	pkmn.recalculate()
	pkmn.refresh_learnable_moves()
	pkmn.recalculate()
	pkmn.current_hp = pkmn.max_hp
	state.add_token({
		"kind": "pokemon",
		"pokemon": pkmn,
		"name": pkmn.get_display_name(),
		"cell": _spawn_cell(),
		"size": _size_for(species_id, form),
	})

func _on_add_trainer() -> void:
	var trainer_name := String(_trainer().aname)
	if trainer_name.is_empty():
		trainer_name = "Treinador"
	state.add_token({"kind": "trainer", "name": trainer_name, "cell": _spawn_cell(), "size": 1})

func _on_generic_confirmed() -> void:
	var token_name := _generic_name.text.strip_edges()
	if token_name.is_empty():
		token_name = "Token"
	state.add_token({"kind": "generic", "name": token_name, "cell": _spawn_cell(), "size": 1})

func _on_remove_pressed() -> void:
	if not _selected_id.is_empty():
		state.remove_token(_selected_id)

# ---------- Mapa ----------

func _on_map_file_selected(path: String) -> void:
	state.set_map(path)

func _on_menu_pressed() -> void:
	_save()
	get_tree().change_scene_to_file(MENU_SCENE)

# ---------- Entrada: câmera, seleção e arrasto ----------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed: _zoom_at_cursor(ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed: _zoom_at_cursor(1.0 / ZOOM_STEP)
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					if Input.is_key_pressed(KEY_SPACE):
						_space_pan = true
					elif _fog_tool:
						_begin_fog_paint(not Input.is_key_pressed(KEY_SHIFT))
					elif _ruler_mode:
						_begin_measure()
					elif mb.double_click:
						var hit := _token_at(get_global_mouse_position())
						if hit != null:
							_select(hit.token_id)
							_open_sheet(hit)
					else:
						_begin_drag()
				else:
					_space_pan = false
					_measuring = false  # a medida continua visível até o próximo clique
					_end_fog_paint()
					_end_drag()
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _panning or _space_pan:
			camera.position -= motion.relative / camera.zoom
		elif _measuring:
			_update_measure()
		elif _fog_painting:
			_continue_fog_paint()
		elif _dragging != null:
			_dragging.position = get_global_mouse_position() + _drag_offset
			var size := int(_dragging.data.get("size", 1))
			_show_ruler(_drag_origin_cell, _clamp_cell(_snap_cell(_dragging.position), size), size)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_DELETE:
				_on_remove_pressed()
			elif key.keycode == KEY_ESCAPE:
				ruler.clear()

func _zoom_at_cursor(factor: float) -> void:
	var before := get_global_mouse_position()
	var z := clampf(camera.zoom.x * factor, ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2(z, z)
	camera.force_update_scroll()
	camera.position += before - get_global_mouse_position()
	ruler.set_view_scale(1.0 / z)

## Token mais alto (desenhado por último) sob o ponto, ou null.
func _token_at(point: Vector2) -> TokenNode:
	for i in range(tokens_root.get_child_count() - 1, -1, -1):
		var node := tokens_root.get_child(i) as TokenNode
		if node != null and node.visible and node.get_world_rect().has_point(point):
			return node
	return null

func _select(id: String) -> void:
	if _nodes.has(_selected_id):
		(_nodes[_selected_id] as TokenNode).selected = false
	_selected_id = id
	if _nodes.has(id):
		(_nodes[id] as TokenNode).selected = true

func _begin_drag() -> void:
	var mouse := get_global_mouse_position()
	var hit := _token_at(mouse)
	_select(hit.token_id if hit != null else "")
	if hit != null:
		_dragging = hit
		_drag_offset = hit.position - mouse
		_drag_origin_cell = hit.data["cell"]
		tokens_root.move_child(hit, -1)  # fica por cima dos outros

func _end_drag() -> void:
	if _dragging == null: return
	var node := _dragging
	_dragging = null
	ruler.clear()
	var cell := _clamp_cell(_snap_cell(node.position), int(node.data.get("size", 1)))
	state.move_token(node.token_id, cell)  # a tela se ajusta em _on_token_moved

## Mantém o token inteiro dentro da área do mapa.
func _clamp_cell(cell: Vector2i, size: int) -> Vector2i:
	return Vector2i(
		clampi(cell.x, 0, maxi(state.grid_cols - size, 0)),
		clampi(cell.y, 0, maxi(state.grid_rows - size, 0)))

## Célula que contém o ponto do mundo.
func _cell_at(point: Vector2) -> Vector2i:
	var cell := map_view.get_cell_size()
	return Vector2i(floori(point.x / cell.x), floori(point.y / cell.y))

## Célula mais próxima do canto superior esquerdo de um token solto no ponto.
func _snap_cell(top_left: Vector2) -> Vector2i:
	return Vector2i((top_left / map_view.get_cell_size()).round())

# ---------- Régua ----------

func _on_ruler_toggled(on: bool) -> void:
	_ruler_mode = on
	if on and _fog_button.button_pressed:
		_fog_button.button_pressed = false  # uma ferramenta de cada vez
	_measuring = false
	if not on:
		ruler.clear()

## Distância em quadrados. Padrão: diagonal conta 1 (como o 5e básico);
## 1-2-1: a cada duas diagonais, a segunda conta 2.
func _steps_between(a: Vector2i, b: Vector2i) -> int:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	if _alt_diagonal:
		return maxi(dx, dy) + int(mini(dx, dy) / 2.0)
	return maxi(dx, dy)

func _cell_center(cell: Vector2i, size: int) -> Vector2:
	return (Vector2(cell) + Vector2(size, size) * 0.5) * map_view.get_cell_size()

func _show_ruler(from_cell: Vector2i, to_cell: Vector2i, size: int = 1) -> void:
	var steps := _steps_between(from_cell, to_cell)
	var meters := ("%.1f" % (steps * state.cell_meters)).replace(".", ",")
	var unit := "quadrado" if steps == 1 else "quadrados"
	ruler.show_line(_cell_center(from_cell, size), _cell_center(to_cell, size),
		"%s m · %d %s" % [meters, steps, unit])

func _begin_measure() -> void:
	_measuring = true
	_ruler_start_cell = _cell_at(get_global_mouse_position())
	_show_ruler(_ruler_start_cell, _ruler_start_cell)

func _update_measure() -> void:
	_show_ruler(_ruler_start_cell, _cell_at(get_global_mouse_position()))

# ---------- Interface ----------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)

	var bar := HFlowContainer.new()  # quebra de linha quando a janela é estreita
	bar.add_theme_constant_override("h_separation", 8)
	bar.add_theme_constant_override("v_separation", 4)
	panel.add_child(bar)

	_add_button(bar, "← Menu", _on_menu_pressed)
	_add_button(bar, "Carregar mapa", func() -> void: _file_dialog.popup_centered_ratio(0.7))

	_cols_spin = _add_spin(bar, "Colunas:", state.grid_cols,
		func(v: float) -> void: state.set_grid(int(v), state.grid_rows))
	_rows_spin = _add_spin(bar, "Linhas:", state.grid_rows,
		func(v: float) -> void: state.set_grid(state.grid_cols, int(v)))

	var show_grid := CheckBox.new()
	show_grid.text = "Mostrar grade"
	show_grid.button_pressed = state.show_grid
	show_grid.toggled.connect(state.set_show_grid)
	bar.add_child(show_grid)

	_ruler_button = Button.new()
	_ruler_button.text = "Régua"
	_ruler_button.toggle_mode = true
	_ruler_button.toggled.connect(_on_ruler_toggled)
	bar.add_child(_ruler_button)

	var diagonal := CheckBox.new()
	diagonal.text = "Diagonal 1-2-1"
	diagonal.tooltip_text = "Marcado: a cada duas diagonais, a segunda conta como 2 quadrados."
	diagonal.toggled.connect(func(on: bool) -> void: _alt_diagonal = on)
	bar.add_child(diagonal)

	bar.add_child(VSeparator.new())
	var team_menu := MenuButton.new()
	team_menu.text = "+ Pokémon do time"
	var team_popup := team_menu.get_popup()
	team_popup.about_to_popup.connect(_fill_team_menu.bind(team_popup))
	team_popup.id_pressed.connect(_on_team_pokemon_chosen)
	bar.add_child(team_menu)
	_add_button(bar, "+ Pokémon selvagem", func() -> void: _picker.open())
	_add_button(bar, "+ Treinador", _on_add_trainer)
	_add_button(bar, "+ Token", func() -> void:
		_generic_name.text = ""
		_generic_dialog.popup_centered(Vector2i(320, 110))
		_generic_name.grab_focus())
	_add_button(bar, "Abrir ficha", _on_open_sheet_pressed)
	_add_button(bar, "Remover selecionado", _on_remove_pressed)

	var combat_toggle := Button.new()
	combat_toggle.text = "Combate"
	combat_toggle.toggle_mode = true
	combat_toggle.toggled.connect(func(on: bool) -> void: _combat_panel.visible = on)
	bar.add_child(combat_toggle)

	_fog_check = CheckBox.new()
	_fog_check.text = "Névoa"
	_fog_check.button_pressed = state.fog_enabled
	_fog_check.toggled.connect(state.set_fog_enabled)
	bar.add_child(_fog_check)

	var players_check := CheckBox.new()
	players_check.text = "Visão dos jogadores"
	players_check.tooltip_text = "Névoa opaca e tokens inimigos escondidos nas células cobertas."
	players_check.toggled.connect(_on_players_view_toggled)
	bar.add_child(players_check)

	_fog_button = Button.new()
	_fog_button.text = "Pincel de névoa"
	_fog_button.toggle_mode = true
	_fog_button.tooltip_text = "Arraste para revelar. Shift + arrastar cobre de novo."
	_fog_button.toggled.connect(_on_fog_tool_toggled)
	bar.add_child(_fog_button)

	var brush_label := Label.new()
	brush_label.text = "Pincel:"
	bar.add_child(brush_label)
	var brush_spin := SpinBox.new()
	brush_spin.min_value = 1
	brush_spin.max_value = 9
	brush_spin.set_value_no_signal(_fog_brush)
	brush_spin.tooltip_text = "Lado do pincel, em células."
	brush_spin.value_changed.connect(func(v: float) -> void: _fog_brush = int(v))
	bar.add_child(brush_spin)

	_add_button(bar, "Revelar tudo", state.reveal_all)
	_add_button(bar, "Cobrir tudo", state.cover_all)

	var help := Label.new()
	help.text = "Roda: zoom · Botão do meio ou Espaço+arrastar: mover a câmera · Duplo clique: ficha · Delete: remover · Esc: limpar régua · 1 quadrado = %s m" \
		% str(state.cell_meters).replace(".", ",")
	layer.add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = true
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Imagens"])
	_file_dialog.file_selected.connect(_on_map_file_selected)
	add_child(_file_dialog)

	_picker = PICKER_SCENE.instantiate()
	add_child(_picker)
	_picker.hide()
	_picker.pokemon_chosen.connect(_on_wild_chosen)

	_generic_dialog = ConfirmationDialog.new()
	_generic_dialog.title = "Novo token"
	_generic_name = LineEdit.new()
	_generic_name.placeholder_text = "Nome do token"
	_generic_dialog.add_child(_generic_name)
	_generic_dialog.register_text_enter(_generic_name)
	_generic_dialog.confirmed.connect(_on_generic_confirmed)
	add_child(_generic_dialog)

	_build_combat_panel(layer, panel)
	_on_combat_changed()

# ---------- Névoa de guerra ----------

func _on_players_view_toggled(on: bool) -> void:
	_players_view = on
	fog.players_view = on
	_on_fog_changed()

func _on_fog_changed() -> void:
	if _fog_check != null:
		_fog_check.set_pressed_no_signal(state.fog_enabled)
	for id in _nodes:
		_apply_fog_view(_nodes[id])

## Aliados (Treinador e Pokémon do time) nunca somem e ficam acima da névoa.
func _is_ally(token: Dictionary) -> bool:
	return token.get("kind", "") == "trainer" or token.has("pokemon_index")

## Na visão dos jogadores, esconde o token se nenhuma célula que ele ocupa foi revelada.
func _apply_fog_view(node: TokenNode) -> void:
	var ally := _is_ally(node.data)
	node.z_index = 60 if ally else 0
	var hidden := false
	if _players_view and state.fog_enabled and not ally:
		hidden = true
		var cell: Vector2i = node.data["cell"]
		var size := int(node.data.get("size", 1))
		for dy in size:
			for dx in size:
				if state.is_revealed(cell + Vector2i(dx, dy)):
					hidden = false
	node.visible = not hidden

func _on_fog_tool_toggled(on: bool) -> void:
	_fog_tool = on
	_fog_painting = false
	if on and _ruler_button.button_pressed:
		_ruler_button.button_pressed = false  # uma ferramenta de cada vez

func _begin_fog_paint(reveal: bool) -> void:
	_fog_painting = true
	_fog_reveal = reveal
	_fog_last_cell = _cell_at(get_global_mouse_position())
	state.paint_fog(_fog_cells(_fog_last_cell, _fog_last_cell), reveal)

func _continue_fog_paint() -> void:
	var cell := _cell_at(get_global_mouse_position())
	if cell == _fog_last_cell: return
	state.paint_fog(_fog_cells(_fog_last_cell, cell), _fog_reveal)
	_fog_last_cell = cell

func _end_fog_paint() -> void:
	if not _fog_painting: return
	_fog_painting = false
	state.commit_fog()  # grava uma vez, ao soltar o botão

## Células cobertas pelo pincel ao longo da reta entre duas células (sem falhas ao arrastar rápido).
func _fog_cells(from_cell: Vector2i, to_cell: Vector2i) -> Array:
	var cells: Array = []
	var steps := maxi(absi(to_cell.x - from_cell.x), absi(to_cell.y - from_cell.y))
	var half := int((_fog_brush - 1) / 2.0)
	for i in steps + 1:
		var t := float(i) / maxf(float(steps), 1.0)
		var point := Vector2i(Vector2(from_cell).lerp(Vector2(to_cell), t).round())
		for dy in _fog_brush:
			for dx in _fog_brush:
				cells.append(point + Vector2i(dx - half, dy - half))
	return cells

# ---------- Iniciativa e turnos ----------

func _initiative_mod(token: Dictionary) -> int:
	match String(token.get("kind", "")):
		"pokemon":
			var pkmn := _pokemon_for(token)
			if pkmn != null:
				return pkmn.get_attribute_modifier(Constants.Attribute.DEX)
		"trainer":
			return int(_trainer().initiative)
	return 0  # token genérico: ajuste na lista se precisar

## d20 + modificador de DES (Treinador: a iniciativa da ficha) para cada id.
func _roll_initiative(ids: Array) -> void:
	var entries: Array = []
	for id in ids:
		var token := state.get_token(id)
		if token.is_empty(): continue
		entries.append({"id": id, "roll": _rng.randi_range(1, 20), "mod": _initiative_mod(token)})
	if not entries.is_empty():
		state.set_initiatives(entries)

func _on_roll_selected() -> void:
	if not _selected_id.is_empty():
		_roll_initiative([_selected_id])

func _build_combat_panel(layer: CanvasLayer, toolbar: Control) -> void:
	_combat_panel = PanelContainer.new()
	_combat_panel.visible = false
	layer.add_child(_combat_panel)
	_combat_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_combat_panel.offset_left = -300
	_combat_panel.offset_top = toolbar.size.y
	# a barra de ferramentas pode quebrar linha: o painel acompanha a altura dela
	toolbar.resized.connect(func() -> void: _combat_panel.offset_top = toolbar.size.y)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_combat_panel.add_child(box)

	_combat_title = Label.new()
	box.add_child(_combat_title)

	var roll_row := HBoxContainer.new()
	box.add_child(roll_row)
	_add_button(roll_row, "Rolar todos", func() -> void: _roll_initiative(state.tokens.keys()))
	_add_button(roll_row, "Rolar selecionado", _on_roll_selected)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_combat_list = VBoxContainer.new()
	_combat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_combat_list)

	var center := CheckBox.new()
	center.text = "Centralizar câmera no turno"
	center.button_pressed = _center_on_turn
	center.toggled.connect(func(on: bool) -> void: _center_on_turn = on)
	box.add_child(center)

	var turn_row := HBoxContainer.new()
	box.add_child(turn_row)
	_btn_prev = _add_button(turn_row, "◀ Anterior", state.prev_turn)
	_btn_next = _add_button(turn_row, "Próximo ▶", state.next_turn)

	var end_row := HBoxContainer.new()
	box.add_child(end_row)
	_btn_start = _add_button(end_row, "Iniciar", state.start_combat)
	_btn_end = _add_button(end_row, "Encerrar", state.end_combat)
	_add_button(end_row, "Limpar lista", state.clear_initiative)

func _on_combat_changed() -> void:
	for id in _nodes:
		(_nodes[id] as TokenNode).turn_active = state.combat_active and id == state.turn_id
	_refresh_combat_panel()
	if state.combat_active and state.turn_id != _last_turn_id and _center_on_turn \
			and _nodes.has(state.turn_id):
		var node: TokenNode = _nodes[state.turn_id]
		camera.position = node.position + node.get_pixel_size() * 0.5
	_last_turn_id = state.turn_id if state.combat_active else ""

func _refresh_combat_panel() -> void:
	for child in _combat_list.get_children():
		_combat_list.remove_child(child)
		child.queue_free()
	_combat_title.text = ("Rodada %d" % state.combat_round) if state.combat_active \
		else "Combate (não iniciado)"
	_btn_start.disabled = state.combat_active or state.initiative.is_empty()
	_btn_prev.disabled = not state.combat_active
	_btn_next.disabled = not state.combat_active
	_btn_end.disabled = not state.combat_active

	for entry in state.initiative:
		var id: String = entry["id"]
		var node: TokenNode = _nodes.get(id)
		var is_turn: bool = state.combat_active and id == state.turn_id

		var row := HBoxContainer.new()
		_combat_list.add_child(row)

		var marker := Label.new()
		marker.text = "▶" if is_turn else ""
		marker.custom_minimum_size.x = 18
		row.add_child(marker)

		var name_button := Button.new()
		name_button.text = node.label if node != null else id
		name_button.flat = true
		name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_button.clip_text = true
		name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_button.tooltip_text = "Clique para selecionar e ir até o token"
		if is_turn:
			name_button.add_theme_color_override("font_color", Color.GOLD)
		name_button.pressed.connect(func() -> void: _focus_token(id))
		row.add_child(name_button)

		var spin := SpinBox.new()
		spin.min_value = -20
		spin.max_value = 60
		spin.set_value_no_signal(int(entry["value"]))
		spin.custom_minimum_size.x = 80
		spin.tooltip_text = "d20: %d, modificador: %+d" % [int(entry["roll"]), int(entry["mod"])]
		spin.value_changed.connect(func(v: float) -> void: state.set_initiative_value(id, int(v)))
		row.add_child(spin)

		var remove := Button.new()
		remove.text = "✕"
		remove.tooltip_text = "Tirar da iniciativa"
		remove.pressed.connect(func() -> void: state.remove_initiative(id))
		row.add_child(remove)

func _focus_token(id: String) -> void:
	var node: TokenNode = _nodes.get(id)
	if node == null: return
	_select(id)
	camera.position = node.position + node.get_pixel_size() * 0.5

func _add_spin(parent: Control, text: String, value: int, on_change: Callable) -> SpinBox:
	var label := Label.new()
	label.text = text
	parent.add_child(label)
	var spin := SpinBox.new()
	spin.min_value = 1
	spin.max_value = TableState.MAX_LINES
	spin.set_value_no_signal(value)
	spin.value_changed.connect(on_change)
	parent.add_child(spin)
	return spin

func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
