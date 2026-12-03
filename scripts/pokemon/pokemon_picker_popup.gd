extends CatalogWindow

signal pokemon_chosen(species_id: String, form_name: String, level: int,
		nature: int, ability: String, known_moves: Array[String],
		evs: Dictionary, capture_level: int, talents: Array[String],
		held_item: String, bonus_points: Dictionary, talent_choices: Dictionary,
		gender: int)

const ICON_SIZE := Vector2(64, 64)
const SPRITE_DIR := "res://assets/pc_sprites/"
const SLOT_SELECTOR_SCENE := preload("res://scenes/pokemon/move_slot_selector.tscn")
## add_item(..., -1) faz o Godot usar o índice como id (0 = Hardy: +FOR/-DES!).
## Por isso a natureza neutra usa um id próprio, convertido para -1 ao ler.
const NEUTRAL_NATURE_ID := 1000
const GENDER_NAMES := {
	PokemonInstance.Gender.NONE: "Sem sexo",
	PokemonInstance.Gender.MALE: "Macho ♂",
	PokemonInstance.Gender.FEMALE: "Fêmea ♀",
}

var _selected_species: PokemonSpecies = null
var _selected_form := ""
var _config_box: VBoxContainer
var _level_spin: SpinBox
var _nature_option: OptionButton
var _ability_option: OptionButton
var _gender_option: OptionButton

var _chosen_moves: Array[String] = []
var _temp_pkmn: PokemonInstance
var _slots_ui: Array[MoveSlotSelector] = []
var _moves_grid: GridContainer = null

var _move_select_box: VBoxContainer
var _active_slot_index: int = -1
var _search_move_edit: LineEdit
var _all_move_buttons: Array[Button] = []

var _ev_counter_label: Label = null
var _ev_val_labels: Dictionary = {}
var _ev_name_labels: Dictionary = {}

var _bonus_val_labels: Dictionary = {}
var _bonus_name_labels: Dictionary = {}

var _active_talent_slot: int = -1
var _talent_buttons: Array[Button] = []

var _held_item_btn: Button = null
var _selected_held_item_id: String = ""
var _is_selecting_held_item: bool = false

var _cancel_text_backup := ""
var _cancel_is_back := false

# Sprites ainda carregando em thread: [{"id": String, "rect": TextureRect}]
var _pending_sprites: Array = []
# Um único LabelSettings para os 1025 nomes (mais leve que um override de tema por Label)
var _name_label_settings: LabelSettings

func _search_placeholder() -> String: return "Nome do Pokémon..."
func _grid_columns() -> int: return 7
func _prebuild_on_ready() -> bool: return true

func _ready() -> void:
	super()
	set_process(false)

## Aplica os sprites que terminaram de carregar, com no máximo ~2 ms por frame.
func _process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	var i := 0
	while i < _pending_sprites.size() and Time.get_ticks_usec() - start < 2000:
		var p: Dictionary = _pending_sprites[i]
		var rect = p["rect"]
		var tex := PokemonDB.get_sprite_if_ready(p["id"])
		if tex != null and is_instance_valid(rect):
			PokemonDB.show_sprite(rect, tex)
		if tex != null or not is_instance_valid(rect) or not PokemonDB.is_sprite_pending(p["id"]):
			_pending_sprites.remove_at(i)
		else:
			i += 1
	if _pending_sprites.is_empty():
		set_process(false)

func _get_name_label_settings() -> LabelSettings:
	if _name_label_settings == null:
		_name_label_settings = LabelSettings.new()
		_name_label_settings.font_size = 11
		_name_label_settings.font_color = get_theme_color("font_color", "Label")
	return _name_label_settings

func _build_list() -> void:
	var all_species = PokemonDB.get_all_species()
	if all_species.is_empty(): return
	all_species.sort_custom(func(a, b): return a.dex_number < b.dex_number)
	var grid := _new_grid("Grid_Pokemons")
	for species in all_species:
		grid.add_child(_make_pokemon_slot(species))
		await _pace()

func _make_pokemon_slot(species: PokemonSpecies) -> Button:
	var btn := _new_slot(species.id, species.display_name, {"species": species})
	var overlay := _new_overlay(btn, 4, 4, 2)
	var texture_rect := TextureRect.new()
	var tex := PokemonDB.get_sprite_if_ready(species.id)  # nunca bloqueia
	if tex != null:
		PokemonDB.show_sprite(texture_rect, tex)
	elif PokemonDB.is_sprite_pending(species.id):
		_pending_sprites.append({"id": species.id, "rect": texture_rect})
		set_process(true)
	texture_rect.custom_minimum_size = ICON_SIZE
	texture_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	overlay.add_child(_ignore_mouse(texture_rect))

	var name_label := Label.new()
	name_label.text = species.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.label_settings = _get_name_label_settings()
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay.add_child(_ignore_mouse(name_label))
	return btn

func _clear_selection() -> void:
	super()
	_selected_species = null
	_selected_form = ""
	_chosen_moves.clear()
	_selected_held_item_id = ""
	_is_selecting_held_item = false
	add_button.text = "Adicionar"
	_restore_cancel_button()
	_ev_counter_label = null
	_ev_val_labels.clear()
	_ev_name_labels.clear()
	_bonus_val_labels.clear()
	_bonus_name_labels.clear()
	_held_item_btn = null
	_gender_option = null
	_moves_grid = null
	if _config_box: _config_box.queue_free(); _config_box = null
	if _move_select_box: _move_select_box.queue_free(); _move_select_box = null
	list.show()

func _on_slot_pressed(id: String) -> void:
	super(id)
	_selected_species = _entries.filter(func(e: Dictionary) -> bool: return e["id"] == id)[0]["species"]
	_selected_form = ""
	_chosen_moves.clear()
	_selected_held_item_id = ""
	
	if _selected_species.is_variant and not _selected_species.variant_data.is_empty():
		_ask_variant(_selected_species)
	else:
		_create_temp_pokemon()

func _ask_variant(species: PokemonSpecies) -> void:
	add_button.disabled = true
	_turn_cancel_into_back()
	_new_config_box("Escolha a forma de %s:" % species.display_name)
	for form_name in species.variant_data:
		var btn := Button.new()
		btn.text = form_name
		btn.pressed.connect(_on_variant_chosen.bind(form_name))
		_config_box.add_child(btn)

func _on_variant_chosen(form_name: String) -> void:
	_selected_form = form_name
	_create_temp_pokemon()

# ---------------------------------------------------------------------------
# 1. Lógica de Criação e Reconstrução
# ---------------------------------------------------------------------------

func _create_temp_pokemon() -> void:
	var form_data = _selected_species.get_form_data(_selected_form)
	var min_lvl := maxi(1, int(form_data.get("min_level", _selected_species.min_level)))
	
	_temp_pkmn = PokemonInstance.new()
	_temp_pkmn.setup(_selected_species.id, _selected_form, min_lvl)
	_temp_pkmn.capture_level = min_lvl
	
	# Preenche os 4 moves iniciais
	var starting = form_data.get("starting_moves", [])
	for i in range(mini(4, starting.size())):
		_chosen_moves.append(PokemonInstance.normalize_move_id(starting[i]))
		
	_rebuild_ui()

## Reconstrói a interface visual sem perder os dados do _temp_pkmn
func _rebuild_ui() -> void:
	_new_config_box("Configurar %s:" % _selected_species.get_form_data(_selected_form).get("display_name", _selected_species.display_name))
	_turn_cancel_into_back()
	
	var form_data = _selected_species.get_form_data(_selected_form)

	# --- LINHA 1: Nível e Natureza ---
	var row1 := HBoxContainer.new()
	row1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_theme_constant_override("separation", 16)
	_config_box.add_child(row1)

	_level_spin = SpinBox.new()
	_level_spin.min_value = maxi(1, int(form_data.get("min_level", _selected_species.min_level)))
	_level_spin.max_value = 20
	_level_spin.value = _temp_pkmn.level
	_level_spin.custom_minimum_size.x = 60
	_level_spin.value_changed.connect(_on_level_changed)
	_add_config_row(row1, "Nível:", _level_spin, 50)

	_nature_option = OptionButton.new()
	_nature_option.add_item("Sem Natureza (Neutro)", NEUTRAL_NATURE_ID)
	for n in Constants.Nature.values():
		var nature_name = Natures.get_display_name(n)
		var plus_attr = Natures.get_plus(n)
		var minus_attr = Natures.get_minus(n)
		var text = nature_name
		if plus_attr != -1 and minus_attr != -1:
			text += " (+%s / -%s)" % [Regions.ATTR_LABELS[plus_attr], Regions.ATTR_LABELS[minus_attr]]
		elif plus_attr == -1 and minus_attr != -1:
			text += " (+CA / -%s)" % Regions.ATTR_LABELS[minus_attr]
		_nature_option.add_item(text, n)
	
	# Seleciona a natureza atual
	for i in range(_nature_option.item_count):
		if _nature_option.get_item_id(i) == (NEUTRAL_NATURE_ID if _temp_pkmn.nature == -1 else _temp_pkmn.nature):
			_nature_option.select(i)
			break
	_nature_option.custom_minimum_size.x = 220
	_nature_option.item_selected.connect(_on_nature_changed)
	_add_config_row(row1, "Natureza:", _nature_option, 70)

	# --- LINHA 2: Habilidade ---
	var row2 := HBoxContainer.new()
	row2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_theme_constant_override("separation", 16)
	_config_box.add_child(row2)

	_ability_option = OptionButton.new()
	var abilities: Array = form_data.get("abilities", [])
	var hidden_ab: String = String(form_data.get("hidden_ability", ""))
	if abilities.is_empty() and hidden_ab.is_empty():
		_ability_option.add_item("(sem habilidade)", 0)
		_ability_option.disabled = true
	else:
		for ab in abilities: _ability_option.add_item(String(ab))
		if not hidden_ab.is_empty(): _ability_option.add_item("%s (Oculta)" % hidden_ab)
	
	# Seleciona a habilidade atual
	for i in range(_ability_option.item_count):
		if _ability_option.get_item_text(i).replace(" (Oculta)", "") == _temp_pkmn.ability:
			_ability_option.select(i)
			break
	_ability_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_config_row(row2, "Habilidade:", _ability_option, 70)

	# --- LINHA 2b: Sexo ---
	var row_gender := HBoxContainer.new()
	row_gender.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_gender.add_theme_constant_override("separation", 16)
	_config_box.add_child(row_gender)

	_gender_option = OptionButton.new()
	var gender_choices := _gender_choices(_selected_species)
	for g in gender_choices:
		_gender_option.add_item(GENDER_NAMES[g], g)  # o id do item é o próprio valor do enum
	if _temp_pkmn.gender not in gender_choices:
		_temp_pkmn.gender = gender_choices[0]  # sexo inválido para a espécie (ex.: NONE): usa o 1º
	for i in range(_gender_option.item_count):
		if _gender_option.get_item_id(i) == _temp_pkmn.gender:
			_gender_option.select(i)
			break
	_gender_option.disabled = gender_choices.size() <= 1  # espécie sem sexo, ou de um sexo só
	_gender_option.item_selected.connect(_on_gender_changed)
	_add_config_row(row_gender, "Sexo:", _gender_option, 70)

	# --- HELD ITEM ---
	var row_item := HBoxContainer.new()
	row_item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_item.add_theme_constant_override("separation", 16)
	_config_box.add_child(row_item)

	_held_item_btn = Button.new()
	_held_item_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_held_item_btn.text = "Nenhum item selecionado" if _selected_held_item_id.is_empty() else ItemData.get_display_name(_selected_held_item_id)
	_held_item_btn.pressed.connect(_on_held_item_clicked)
	_add_config_row(row_item, "Item Segurável:", _held_item_btn, 110)

	# --- EVs ---
	_build_ev_ui()

	# --- MOVES ---
	var lbl_moves := Label.new()
	lbl_moves.text = "Moves Conhecidos:"
	lbl_moves.add_theme_font_size_override("font_size", 14)
	_config_box.add_child(lbl_moves)
	
	_moves_grid = GridContainer.new()
	_moves_grid.columns = 2
	_moves_grid.add_theme_constant_override("h_separation", 8)
	_moves_grid.add_theme_constant_override("v_separation", 8)
	_moves_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_config_box.add_child(_moves_grid)
	
	_slots_ui.clear()
	var max_slots = _temp_pkmn.get_max_known_moves()
	
	for i in range(max_slots):
		var slot_ui = SLOT_SELECTOR_SCENE.instantiate()
		slot_ui.custom_minimum_size = Vector2(180, 50)
		slot_ui.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		_moves_grid.add_child(slot_ui)
		slot_ui.pressed.connect(_on_move_slot_clicked.bind(i))
		_slots_ui.append(slot_ui)
		
		if i < _chosen_moves.size() and not _chosen_moves[i].is_empty():
			var move = PokemonDB.get_move(_chosen_moves[i])
			if move:
				slot_ui.setup_with_move(move)
			else:
				slot_ui.setup_empty()
		else:
			slot_ui.setup_empty()

	# --- TALENTOS ---
	var lbl_talents := Label.new()
	lbl_talents.text = "Talentos:"
	lbl_talents.add_theme_font_size_override("font_size", 14)
	_config_box.add_child(lbl_talents)
	
	var talents_grid := GridContainer.new()
	talents_grid.name = "TalentsGrid"
	talents_grid.columns = 2
	talents_grid.add_theme_constant_override("h_separation", 8)
	talents_grid.add_theme_constant_override("v_separation", 8)
	talents_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_config_box.add_child(talents_grid)
	
	_refresh_talents_ui()

	# --- PONTOS BÔNUS ---
	_build_bonus_ui()

	add_button.disabled = false
	_update_ev_display()
	_update_bonus_display()

func _new_config_box(title: String) -> void:
	if _config_box: _config_box.queue_free()
	if _move_select_box: _move_select_box.queue_free(); _move_select_box = null
	list.hide()
	
	var scroll: ScrollContainer = $Panel/Margin/VBox/Scroll
	list.hide()
	
	_config_box = VBoxContainer.new()
	_config_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_config_box)
	
	var label := Label.new()
	label.text = title
	_config_box.add_child(label)

func _add_config_row(parent: Control, label_text: String, control: Control, label_min_width: int = 90) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = label_min_width
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	parent.add_child(row)
	return row

# ---------------------------------------------------------------------------
# 2. Restante da UI e Interações
# ---------------------------------------------------------------------------

func _build_ev_ui() -> void:
	_config_box.add_child(HSeparator.new())
	_ev_val_labels.clear()
	_ev_name_labels.clear()
	
	var ev_header := HBoxContainer.new()
	ev_header.alignment = BoxContainer.ALIGNMENT_CENTER
	
	var ev_counter := Label.new()
	ev_counter.name = "EVCounter"
	_ev_counter_label = ev_counter
	ev_counter.add_theme_font_size_override("font_size", 16)
	ev_counter.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	ev_header.add_child(ev_counter)
	
	_config_box.add_child(ev_header)

	var ev_grid := GridContainer.new()
	ev_grid.name = "EVGrid"
	ev_grid.columns = 2
	ev_grid.add_theme_constant_override("h_separation", 16)
	ev_grid.add_theme_constant_override("v_separation", 8)
	_config_box.add_child(ev_grid)

	var attr_names := {
		Constants.Attribute.STR: "FORÇA", Constants.Attribute.DEX: "DESTREZA",
		Constants.Attribute.CON: "CONSTITUIÇÃO", Constants.Attribute.INT: "INTELIGÊNCIA",
		Constants.Attribute.WIS: "SABEDORIA", Constants.Attribute.CHA: "CARISMA"
	}

	for attr in Constants.Attribute.values():
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.12, 0.12, 0.12) 
		style.border_color = Color(0.3, 0.3, 0.3)
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		panel.add_theme_stylebox_override("panel", style)
		
		var vbox := VBoxContainer.new()
		panel.add_child(vbox)
		
		var center_row := HBoxContainer.new()
		center_row.alignment = BoxContainer.ALIGNMENT_CENTER
		
		var btn_style = StyleBoxFlat.new()
		btn_style.bg_color = Color(0.2, 0.2, 0.2)
		btn_style.set_corner_radius_all(4)
		btn_style.content_margin_left = 4
		btn_style.content_margin_right = 4
		btn_style.content_margin_top = 2
		btn_style.content_margin_bottom = 2
		
		var btn_hover = btn_style.duplicate()
		btn_hover.bg_color = Color(0.3, 0.3, 0.3)

		var btn_minus := Button.new()
		btn_minus.text = "-"
		btn_minus.add_theme_color_override("font_color", Color(1, 1, 1))
		btn_minus.add_theme_stylebox_override("normal", btn_style)
		btn_minus.add_theme_stylebox_override("hover", btn_hover)
		btn_minus.pressed.connect(_on_ev_change.bind(attr, -1))
		center_row.add_child(btn_minus)
		
		var lbl_val := Label.new()
		lbl_val.name = "Val_%d" % attr
		_ev_val_labels[attr] = lbl_val
		lbl_val.text = "10"
		lbl_val.add_theme_font_size_override("font_size", 28)
		lbl_val.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
		lbl_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center_row.add_child(lbl_val)
		
		var btn_plus := Button.new()
		btn_plus.text = "+"
		btn_plus.add_theme_color_override("font_color", Color(1, 1, 1))
		btn_plus.add_theme_stylebox_override("normal", btn_style)
		btn_plus.add_theme_stylebox_override("hover", btn_hover)
		btn_plus.pressed.connect(_on_ev_change.bind(attr, 1))
		center_row.add_child(btn_plus)
		
		vbox.add_child(center_row)
		
		var lbl_bottom := Label.new()
		lbl_bottom.name = "Bottom_%d" % attr
		_ev_name_labels[attr] = lbl_bottom
		lbl_bottom.text = attr_names[attr]
		lbl_bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_bottom.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		vbox.add_child(lbl_bottom)

		ev_grid.add_child(panel)

func _update_ev_display() -> void:
	if not _temp_pkmn: return

	var pontos_sobrando := _temp_pkmn.get_unspent_evs()
	if is_instance_valid(_ev_counter_label):
		_ev_counter_label.text = "Pontos de EV Sobrando: %d" % pontos_sobrando
		var cor := Color(0.95, 0.7, 0.2) if pontos_sobrando > 0 else Color(0.5, 0.85, 0.5)
		_ev_counter_label.add_theme_color_override("font_color", cor)

	for attr in Constants.Attribute.values():
		var val_lbl = _ev_val_labels.get(attr)
		var bottom_lbl = _ev_name_labels.get(attr)
		if not is_instance_valid(val_lbl) or not is_instance_valid(bottom_lbl):
			continue

		var ev_val := int(_temp_pkmn.evs.get(attr, 0))
		val_lbl.text = str(_temp_pkmn.get_effective_attribute(attr))

		var base_text: String = bottom_lbl.text.split(" (")[0]
		if ev_val > 0:
			bottom_lbl.text = "%s (+%d)" % [base_text, ev_val]
		else:
			bottom_lbl.text = base_text

func _on_ev_change(attr: Constants.Attribute, amount: int) -> void:
	if not _temp_pkmn: return
	var current_ev = int(_temp_pkmn.evs.get(attr, 0))

	if amount > 0:
		if _temp_pkmn.get_unspent_evs() > 0 and current_ev < PokemonInstance.EV_MAX_PER_ATTR:
			_temp_pkmn.evs[attr] = current_ev + 1
	elif amount < 0:
		if current_ev > 0:
			_temp_pkmn.evs[attr] = current_ev - 1
	_update_ev_display()
	_update_bonus_display()

func _build_bonus_ui() -> void:
	_config_box.add_child(HSeparator.new())
	_bonus_val_labels.clear()
	_bonus_name_labels.clear()
	
	var title := Label.new()
	title.text = "Pontos Bônus"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.4, 0.8, 1.0))
	_config_box.add_child(title)

	var grid := GridContainer.new()
	grid.name = "BonusGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	_config_box.add_child(grid)

	var attr_names := {
		Constants.Attribute.STR: "FORÇA", Constants.Attribute.DEX: "DESTREZA",
		Constants.Attribute.CON: "CONSTITUIÇÃO", Constants.Attribute.INT: "INTELIGÊNCIA",
		Constants.Attribute.WIS: "SABEDORIA", Constants.Attribute.CHA: "CARISMA"
	}

	for attr in Constants.Attribute.values():
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.12, 0.12, 0.15)
		style.border_color = Color(0.4, 0.8, 1.0)
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		panel.add_theme_stylebox_override("panel", style)
		
		var vbox := VBoxContainer.new()
		panel.add_child(vbox)
		
		var center_row := HBoxContainer.new()
		center_row.alignment = BoxContainer.ALIGNMENT_CENTER
		
		var btn_style = StyleBoxFlat.new()
		btn_style.bg_color = Color(0.2, 0.2, 0.25)
		btn_style.set_corner_radius_all(4)
		btn_style.content_margin_left = 4
		btn_style.content_margin_right = 4
		btn_style.content_margin_top = 2
		btn_style.content_margin_bottom = 2
		
		var btn_hover = btn_style.duplicate()
		btn_hover.bg_color = Color(0.3, 0.3, 0.4)

		var btn_minus := Button.new()
		btn_minus.text = "-"
		btn_minus.add_theme_color_override("font_color", Color(1, 1, 1))
		btn_minus.add_theme_stylebox_override("normal", btn_style)
		btn_minus.add_theme_stylebox_override("hover", btn_hover)
		btn_minus.pressed.connect(_on_bonus_change.bind(attr, -1))
		center_row.add_child(btn_minus)
		
		var lbl_val := Label.new()
		lbl_val.name = "BVal_%d" % attr
		_bonus_val_labels[attr] = lbl_val
		lbl_val.text = "0"
		lbl_val.add_theme_font_size_override("font_size", 28)
		lbl_val.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
		lbl_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		center_row.add_child(lbl_val)
		
		var btn_plus := Button.new()
		btn_plus.text = "+"
		btn_plus.add_theme_color_override("font_color", Color(1, 1, 1))
		btn_plus.add_theme_stylebox_override("normal", btn_style)
		btn_plus.add_theme_stylebox_override("hover", btn_hover)
		btn_plus.pressed.connect(_on_bonus_change.bind(attr, 1))
		center_row.add_child(btn_plus)
		
		vbox.add_child(center_row)
		
		var lbl_bottom := Label.new()
		lbl_bottom.name = "BBottom_%d" % attr
		_bonus_name_labels[attr] = lbl_bottom
		lbl_bottom.text = attr_names[attr]
		lbl_bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_bottom.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		vbox.add_child(lbl_bottom)

		grid.add_child(panel)

func _update_bonus_display() -> void:
	if not _temp_pkmn: return

	for attr in Constants.Attribute.values():
		var val_lbl = _bonus_val_labels.get(attr)
		var bottom_lbl = _bonus_name_labels.get(attr)
		if not is_instance_valid(val_lbl) or not is_instance_valid(bottom_lbl):
			continue

		var bonus_val := int(_temp_pkmn.bonus_points.get(attr, 0))
		val_lbl.text = str(bonus_val)

		var base_text: String = bottom_lbl.text.split(" (")[0]
		if bonus_val != 0:
			var sinal = "+" if bonus_val > 0 else ""
			bottom_lbl.text = "%s (%s%d)" % [base_text, sinal, bonus_val]
		else:
			bottom_lbl.text = base_text

func _on_bonus_change(attr: Constants.Attribute, amount: int) -> void:
	if not _temp_pkmn: return
	var current_bonus = int(_temp_pkmn.bonus_points.get(attr, 0))
	_temp_pkmn.bonus_points[attr] = current_bonus + amount
	_update_bonus_display()
	_update_ev_display()

func _on_level_changed(value: float) -> void:
	if not _temp_pkmn: return
	_temp_pkmn.level = int(value)
	
	if _temp_pkmn.capture_level > _temp_pkmn.level:
		_temp_pkmn.capture_level = _temp_pkmn.level
			
	while _temp_pkmn.talents.size() > _temp_pkmn.get_max_talents_allowed():
		_temp_pkmn.talents.pop_back()
		
	_refresh_talents_ui()
	_trim_evs_to_max()
	_update_ev_display()
	_update_bonus_display()

func _trim_evs_to_max() -> void:
	var max_ev := _temp_pkmn.get_max_evs_allowed()
	while _temp_pkmn.get_total_evs_spent() > max_ev:
		var most_ev_attr = Constants.Attribute.STR
		var max_val := 0
		for a in _temp_pkmn.evs:
			if int(_temp_pkmn.evs[a]) > max_val:
				max_val = int(_temp_pkmn.evs[a])
				most_ev_attr = a
		if max_val == 0: break
		_temp_pkmn.evs[most_ev_attr] = max_val - 1

## Sexos possíveis conforme as porcentagens da espécie. Sem nenhum, só [NONE] (sem sexo).
func _gender_choices(sp: PokemonSpecies) -> Array[int]:
	var out: Array[int] = []
	if sp.gender_male_pct > 0:
		out.append(PokemonInstance.Gender.MALE)
	if sp.gender_female_pct > 0:
		out.append(PokemonInstance.Gender.FEMALE)
	if out.is_empty():
		out.append(PokemonInstance.Gender.NONE)
	return out

func _on_gender_changed(index: int) -> void:
	if _temp_pkmn:
		_temp_pkmn.gender = _gender_option.get_item_id(index)

func _nature_from_id(id: int) -> int:
	return -1 if id == NEUTRAL_NATURE_ID else id

func _on_nature_changed(index: int) -> void:
	if _temp_pkmn:
		_temp_pkmn.nature = _nature_from_id(_nature_option.get_item_id(index))
		_update_ev_display()
		_update_bonus_display()

func _on_move_slot_clicked(slot_index: int) -> void:
	_active_slot_index = slot_index
	_config_box.hide()
	_turn_cancel_into_back()

	_move_select_box = VBoxContainer.new()
	_move_select_box.custom_minimum_size = Vector2(600, 400)
	_move_select_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var vbox: VBoxContainer = $Panel/Margin/VBox
	vbox.add_child(_move_select_box)
	vbox.move_child(_move_select_box, 2)
	
	var title = Label.new()
	title.text = "Escolha um Move para o Slot %d" % (slot_index + 1)
	title.add_theme_font_size_override("font_size", 16)
	_move_select_box.add_child(title)
	
	var search_row := HBoxContainer.new()
	var search_lbl := Label.new()
	search_lbl.text = "Buscar:"
	search_row.add_child(search_lbl)
	
	_search_move_edit = LineEdit.new()
	_search_move_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_move_edit.placeholder_text = "Digite o nome do move..."
	_search_move_edit.text_changed.connect(_on_search_move_changed)
	search_row.add_child(_search_move_edit)
	_move_select_box.add_child(search_row)
	
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_move_select_box.add_child(tabs)
	
	var form_data = _selected_species.get_form_data(_selected_form)
	var current_level = int(_level_spin.value)
	
	var level_moves = []
	for m in form_data.get("starting_moves", []):
		var id = PokemonInstance.normalize_move_id(m)
		if id not in level_moves: level_moves.append(id)
		
	for lvl in form_data.get("level_moves", {}):
		if int(lvl) <= current_level:
			for m in form_data["level_moves"][lvl]:
				var id = PokemonInstance.normalize_move_id(m)
				if id not in level_moves: level_moves.append(id)
	
	var egg_moves = []
	for m in form_data.get("egg_moves", []):
		var id = PokemonInstance.normalize_move_id(m)
		if id not in egg_moves: egg_moves.append(id)

	var tm_moves = []
	for m in form_data.get("tms", []):
		var id = str(m).to_lower()
		if not id.begins_with("tm_"):
			id = "tm_" + id
		var real_move_id = TmData.get_move_id(int(id.replace("tm_", "")))
		if real_move_id != "" and real_move_id not in tm_moves:
			tm_moves.append(real_move_id)

	_all_move_buttons.clear()
	_build_move_tab(tabs, "Nível", level_moves)
	_build_move_tab(tabs, "Egg", egg_moves)
	_build_move_tab(tabs, "TM", tm_moves)

func _build_move_tab(tabs: TabContainer, tab_name: String, move_ids: Array) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	
	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)
	tabs.add_child(scroll)
	
	if move_ids.is_empty():
		var lbl := Label.new()
		lbl.text = "Nenhum move disponível."
		lbl.modulate = Color(0.5, 0.5, 0.5)
		list_vbox.add_child(lbl)
		return
		
	for id in move_ids:
		if id in _chosen_moves: continue 
		var move = PokemonDB.get_move(id)
		if not move: continue
		
		var btn := Button.new()
		btn.text = move.name_en
		btn.set_meta("move_name", move.name_en.to_lower())
		btn.custom_minimum_size.y = 45
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		var type_color = MoveSlot.TYPE_COLORS.get(move.type, Color.WHITE)
		btn.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
		
		var style = StyleBoxFlat.new()
		style.bg_color = type_color.lightened(0.2)
		style.border_color = type_color.darkened(0.4)
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", style)
		
		var style_hover = style.duplicate()
		style_hover.bg_color = type_color.lightened(0.3)
		btn.add_theme_stylebox_override("hover", style_hover)
		
		btn.pressed.connect(_on_move_selected.bind(id, move))
		list_vbox.add_child(btn)
		_all_move_buttons.append(btn)

func _on_search_move_changed(new_text: String) -> void:
	var query = new_text.strip_edges().to_lower()
	for btn in _all_move_buttons:
		var move_name = btn.get_meta("move_name", "")
		btn.visible = query.is_empty() or move_name.contains(query)

func _on_move_selected(move_id: String, move: MoveData) -> void:
	var existing_idx = _chosen_moves.find(move_id)
	if existing_idx != -1 and existing_idx != _active_slot_index:
		if existing_idx < _chosen_moves.size():
			_chosen_moves[existing_idx] = ""
			_slots_ui[existing_idx].setup_empty()

	if _active_slot_index >= 0 and _active_slot_index < _chosen_moves.size():
		_chosen_moves[_active_slot_index] = move_id
		_slots_ui[_active_slot_index].setup_with_move(move)
	elif _active_slot_index == _chosen_moves.size():
		_chosen_moves.append(move_id)
		_slots_ui[_active_slot_index].setup_with_move(move)
		
	_close_move_selector()

func _close_move_selector() -> void:
	if _move_select_box:
		_move_select_box.queue_free()
		_move_select_box = null
	_config_box.show()
	_active_slot_index = -1

func _on_talent_slot_clicked(slot_index: int) -> void:
	_active_talent_slot = slot_index
	
	if _move_select_box:
		_move_select_box.queue_free()
		_move_select_box = null
		
	_config_box.hide()
	_turn_cancel_into_back()

	_move_select_box = VBoxContainer.new()
	_move_select_box.custom_minimum_size = Vector2(600, 400)
	_move_select_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var vbox: VBoxContainer = $Panel/Margin/VBox
	vbox.add_child(_move_select_box)
	vbox.move_child(_move_select_box, 2)
	
	var title = Label.new()
	title.text = "Escolha um Talento"
	title.add_theme_font_size_override("font_size", 16)
	_move_select_box.add_child(title)
	
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_move_select_box.add_child(scroll)
	
	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)
	
	var current_talent_in_slot = ""
	if slot_index < _temp_pkmn.talents.size():
		current_talent_in_slot = _temp_pkmn.talents[slot_index]
		
	for t_id in PokemonTalents.DATA:
		var is_valid = _temp_pkmn.can_learn_talent(t_id)
		if t_id == current_talent_in_slot:
			is_valid = true
			
		var btn := Button.new()
		btn.text = PokemonTalents.get_display_name(t_id)
		btn.custom_minimum_size.y = 40
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = not is_valid
		
		var tooltip = PokemonTalents.get_description(t_id)
		var req = PokemonTalents.get_prerequisite(t_id)
		if req != "": tooltip += "\n\n[Pré-requisito]: " + req
		btn.tooltip_text = tooltip
		
		btn.pressed.connect(_on_talent_chosen.bind(t_id))
		list_vbox.add_child(btn)

func _on_talent_chosen(talent_id: String) -> void:
	if not _temp_pkmn: return
	var t_data = PokemonTalents.DATA.get(talent_id, {})
	var attr_bonus = t_data.get("attr_bonus", {})
	
	if _move_select_box:
		_move_select_box.queue_free()
		_move_select_box = null
	
	if attr_bonus.has("choice"):
		_ask_talent_attribute_choice(talent_id, attr_bonus["choice"])
	else:
		_finish_talent_selection(talent_id, {})

func _ask_talent_attribute_choice(talent_id: String, options: Array) -> void:
	_move_select_box = VBoxContainer.new()
	_move_select_box.custom_minimum_size = Vector2(400, 200)
	_move_select_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var vbox: VBoxContainer = $Panel/Margin/VBox
	vbox.add_child(_move_select_box)
	vbox.move_child(_move_select_box, 2)
	
	var title = Label.new()
	title.text = "Escolha o Atributo (+1)"
	title.add_theme_font_size_override("font_size", 16)
	_move_select_box.add_child(title)
	
	var group := ButtonGroup.new()
	var choices_ui = []
	for attr in options:
		var cb := CheckBox.new()
		cb.text = Regions.ATTR_LABELS[attr]
		cb.button_group = group
		cb.set_meta("value", attr)
		_move_select_box.add_child(cb)
		choices_ui.append(cb)
		
	var confirm_btn := Button.new()
	confirm_btn.text = "Confirmar"
	confirm_btn.disabled = true
	_move_select_box.add_child(confirm_btn)
	
	for cb in choices_ui:
		cb.toggled.connect(func(_on):
			confirm_btn.disabled = group.get_pressed_button() == null
		)
		
	confirm_btn.pressed.connect(func():
		var selected_attr = group.get_pressed_button().get_meta("value")
		_finish_talent_selection(talent_id, {talent_id: selected_attr})
	)

func _finish_talent_selection(talent_id: String, choice: Dictionary) -> void:
	if _temp_pkmn.replace_talent(_active_talent_slot, talent_id):
		for k in choice:
			_temp_pkmn.talent_choices[k] = choice[k]
			
		# Reconstrói a UI visualmente, sem apagar o _temp_pkmn
		_rebuild_ui()
		
	_close_talent_selector()

func _close_talent_selector() -> void:
	if _move_select_box:
		_move_select_box.queue_free()
		_move_select_box = null
	_config_box.show()
	_active_talent_slot = -1

func _refresh_talents_ui() -> void:
	var grid = _config_box.get_node_or_null("TalentsGrid")
	if not grid: return
	
	for c in grid.get_children(): c.queue_free()
	_talent_buttons.clear()
	
	var talent_levels = [4, 8, 12, 16, 20]
	for i in range(talent_levels.size()):
		var lvl_req = talent_levels[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 50)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		
		if _temp_pkmn.level < lvl_req:
			btn.text = "Nível %d (Bloqueado)" % lvl_req
			btn.disabled = true
		else:
			var current_talent = ""
			if i < _temp_pkmn.talents.size():
				current_talent = _temp_pkmn.talents[i]
				
			if current_talent.is_empty():
				btn.text = "+ Talento (Nv %d)" % lvl_req
			else:
				btn.text = PokemonTalents.get_display_name(current_talent)
			
			btn.pressed.connect(_on_talent_slot_clicked.bind(i))
				
		grid.add_child(btn)
		_talent_buttons.append(btn)

func _on_held_item_clicked() -> void:
	_is_selecting_held_item = true
	_config_box.hide()
	_turn_cancel_into_back()

	_move_select_box = VBoxContainer.new()
	_move_select_box.custom_minimum_size = Vector2(600, 400)
	_move_select_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	
	var vbox: VBoxContainer = $Panel/Margin/VBox
	vbox.add_child(_move_select_box)
	vbox.move_child(_move_select_box, 2)
	
	var title = Label.new()
	title.text = "Escolha um Item Segurável"
	title.add_theme_font_size_override("font_size", 16)
	_move_select_box.add_child(title)
	
	var search_row := HBoxContainer.new()
	var search_lbl := Label.new()
	search_lbl.text = "Buscar:"
	search_row.add_child(search_lbl)
	
	_search_move_edit = LineEdit.new()
	_search_move_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_move_edit.placeholder_text = "Digite o nome do item..."
	_search_move_edit.text_changed.connect(_on_search_item_changed)
	search_row.add_child(_search_move_edit)
	_move_select_box.add_child(search_row)
	
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_move_select_box.add_child(scroll)
	
	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)
	
	_all_move_buttons.clear()
	
	var btn_none := Button.new()
	btn_none.text = "Nenhum Item (Remover)"
	btn_none.custom_minimum_size.y = 40
	btn_none.pressed.connect(_on_held_item_selected.bind(""))
	list_vbox.add_child(btn_none)
	_all_move_buttons.append(btn_none)
	
	var held_ids = ItemData.get_ids_by_category("held")
	var berry_ids = ItemData.get_ids_by_category("berry")
	var all_valid_items = held_ids + berry_ids
	
	for item_id in all_valid_items:
		var item_name = ItemData.get_display_name(item_id)
		
		var btn := Button.new()
		btn.text = item_name
		btn.set_meta("item_name", item_name.to_lower())
		btn.custom_minimum_size.y = 40
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		btn.tooltip_text = ItemData.get_description(item_id)
		
		btn.pressed.connect(_on_held_item_selected.bind(item_id))
		list_vbox.add_child(btn)
		_all_move_buttons.append(btn)
		
	if not _selected_held_item_id.is_empty():
		for btn in _all_move_buttons:
			if btn.text == ItemData.get_display_name(_selected_held_item_id):
				btn.add_theme_color_override("font_color", Color(0.5, 0.85, 0.5))
				break

func _on_search_item_changed(new_text: String) -> void:
	var query = new_text.strip_edges().to_lower()
	for btn in _all_move_buttons:
		var item_name = btn.get_meta("item_name", "")
		btn.visible = query.is_empty() or item_name.contains(query)

func _on_held_item_selected(item_id: String) -> void:
	_selected_held_item_id = item_id
	
	if _temp_pkmn:
		_temp_pkmn.held_item = item_id
		
	if _held_item_btn:
		if item_id.is_empty():
			_held_item_btn.text = "Nenhum item selecionado"
		else:
			_held_item_btn.text = ItemData.get_display_name(item_id)
			
	_close_held_item_selector()

func _close_held_item_selector() -> void:
	_is_selecting_held_item = false
	if _move_select_box:
		_move_select_box.queue_free()
		_move_select_box = null
	_config_box.show()

func _turn_cancel_into_back() -> void:
	if _cancel_text_backup.is_empty(): _cancel_text_backup = cancel_button.text
	if not _cancel_is_back:
		if cancel_button.pressed.is_connected(hide): cancel_button.pressed.disconnect(hide)
		cancel_button.pressed.connect(_on_back_pressed)
		_cancel_is_back = true
	cancel_button.text = "Voltar"

func _restore_cancel_button() -> void:
	if _cancel_is_back:
		if cancel_button.pressed.is_connected(_on_back_pressed): cancel_button.pressed.disconnect(_on_back_pressed)
		if not cancel_button.pressed.is_connected(hide): cancel_button.pressed.connect(hide)
		_cancel_is_back = false
	cancel_button.text = _cancel_text_backup if not _cancel_text_backup.is_empty() else "Cancelar"
	_cancel_text_backup = ""

func _on_back_pressed() -> void:
	if _move_select_box:
		if _is_selecting_held_item:
			_close_held_item_selector()
		elif _active_talent_slot != -1:
			_close_talent_selector()
		else:
			_close_move_selector()
		return
	_clear_selection()

func _on_add_pressed() -> void:
	if _selected_species == null: return
	var ability := ""
	if _ability_option and not _ability_option.disabled:
		ability = _ability_option.get_item_text(_ability_option.selected).replace(" (Oculta)", "")
	
	var final_moves: Array[String] = []
	for m in _chosen_moves:
		if not m.is_empty():
			final_moves.append(m)
			
	pokemon_chosen.emit(
		_selected_species.id,
		_selected_form,
		int(_level_spin.value),
		_nature_from_id(_nature_option.get_selected_id()),
		ability,
		final_moves,
		_temp_pkmn.evs.duplicate() if _temp_pkmn else {},
		_temp_pkmn.capture_level if _temp_pkmn else 1,
		_temp_pkmn.talents.duplicate() if _temp_pkmn else [],
		_selected_held_item_id,
		_temp_pkmn.bonus_points.duplicate() if _temp_pkmn else {},
		_temp_pkmn.talent_choices.duplicate() if _temp_pkmn else {},
		_gender_option.get_selected_id() if _gender_option else PokemonInstance.Gender.NONE
	)
	hide()
