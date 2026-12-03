class_name PokemonEditPopup
extends Window
## Edição de um Pokémon que já existe. Funciona como o PokemonPickerPopup (mesma ideia de
## tela de configuração + telas de escolha de golpe/talento), mas trabalha numa CÓPIA
## (PokemonInstance.duplicate_build()): nada muda no Pokémon até apertar "Salvar".
##
## Edita: nível, habilidade, EVs, golpes, talentos, perícias treinadas e pontos bônus.
##
## Uso (a janela precisa estar na árvore antes do open_for):
##   var editor := PokemonEditPopup.new()
##   add_child(editor)
##   editor.saved.connect(func(edited): pokemon.apply_build(edited))
##   editor.open_for(pokemon)

signal saved(edited: PokemonInstance)

const SLOT_SELECTOR_SCENE := preload("res://scenes/pokemon/move_slot_selector.tscn")
const TALENT_SLOT_LEVELS := [4, 8, 12, 16, 20]  # igual a PokemonInstance.get_max_talents_allowed()
const NEUTRAL_NATURE_ID := 1000  # id do "Sem Natureza" (id -1 viraria o índice 0 = Hardy)
const BONUS_COLOR := Color(0.4, 0.8, 1.0)

var _src: PokemonInstance
var _work: PokemonInstance          # cópia que está sendo editada
var _moves: Array[String] = []      # um item por slot de golpe; "" = vazio

# esqueleto da janela
var _title_label: Label
var _main_scroll: ScrollContainer
var _main_box: VBoxContainer
var _sub_holder: VBoxContainer      # onde entram as telas de escolha (golpe, talento...)
var _sub_box: VBoxContainer = null
var _cancel_btn: Button
var _save_btn: Button

# controles da tela principal
var _level_spin: SpinBox
var _ability_option: OptionButton
var _nature_option: OptionButton
var _loyalty_option: OptionButton
var _loyalty_skill_option: OptionButton
var _loyalty_expert_option: OptionButton
var _loyalty_skill_row: HBoxContainer
var _loyalty_expert_row: HBoxContainer
var _ev_counter: Label
var _ev_vals := {}
var _ev_names := {}
var _bonus_vals := {}
var _bonus_names := {}
var _moves_grid: GridContainer
var _talents_grid: GridContainer
var _evo_box: VBoxContainer

# escolha de golpe / talento
var _active_slot := -1
var _move_buttons: Array[Button] = []

func _init() -> void:
	title = "Editar Pokémon"
	size = Vector2i(620, 540)
	exclusive = true
	unresizable = true
	visible = false  # uma Window filha aparece sozinha se não for escondida
	close_requested.connect(_on_close_requested)

func _ready() -> void:
	var panel := Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 18)
	vbox.add_child(_title_label)

	_main_scroll = ScrollContainer.new()
	_main_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_main_scroll)

	_main_box = VBoxContainer.new()
	_main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_box.add_theme_constant_override("separation", 8)
	_main_scroll.add_child(_main_box)

	_sub_holder = VBoxContainer.new()
	_sub_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_holder.hide()
	vbox.add_child(_sub_holder)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 8)
	vbox.add_child(footer)
	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancelar"
	_cancel_btn.pressed.connect(_on_cancel_pressed)
	footer.add_child(_cancel_btn)
	_save_btn = Button.new()
	_save_btn.text = "Salvar"
	_save_btn.pressed.connect(_on_save_pressed)
	footer.add_child(_save_btn)

func open_for(p: PokemonInstance) -> void:
	_src = p
	_work = p.duplicate_build()
	_moves.clear()
	for m in _work.known_moves:
		_moves.append(m)
	_sync_move_slots()
	_close_sub()
	_rebuild_main()
	popup_centered()

# ---------------------------------------------------------------------------
# Janela: salvar / cancelar / voltar
# ---------------------------------------------------------------------------

func _on_close_requested() -> void:  # o X da janela
	hide()

func _on_cancel_pressed() -> void:
	if _sub_box != null:
		_close_sub()  # dentro de uma tela de escolha, o botão vira "Voltar"
	else:
		hide()

func _on_save_pressed() -> void:
	_work.known_moves.clear()
	for m in _moves:
		if not m.is_empty():
			_work.known_moves.append(m)
	hide()
	saved.emit(_work)

## Abre uma tela de escolha no lugar da tela principal e devolve o VBox dela.
func _open_sub(title_text: String) -> VBoxContainer:
	_discard_sub()
	_main_scroll.hide()
	_sub_box = VBoxContainer.new()
	_sub_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_box.add_theme_constant_override("separation", 8)
	_sub_holder.add_child(_sub_box)
	_sub_holder.show()
	_cancel_btn.text = "Voltar"
	_save_btn.hide()
	var label := Label.new()
	label.text = title_text
	label.add_theme_font_size_override("font_size", 16)
	_sub_box.add_child(label)
	return _sub_box

func _discard_sub() -> void:
	if _sub_box != null:
		_sub_holder.remove_child(_sub_box)
		_sub_box.queue_free()
		_sub_box = null

func _close_sub() -> void:
	_discard_sub()
	_sub_holder.hide()
	_main_scroll.show()
	_cancel_btn.text = "Cancelar"
	_save_btn.show()
	_active_slot = -1

# ---------------------------------------------------------------------------
# Tela principal
# ---------------------------------------------------------------------------

func _rebuild_main() -> void:
	for c in _main_box.get_children():
		_main_box.remove_child(c)
		c.queue_free()
	var shown_name := _src.nickname if not _src.nickname.is_empty() else _work.get_display_name()
	_title_label.text = "Editar — %s" % shown_name

	_build_basics()
	_build_evolution_section()
	_build_ev_section()
	_build_moves_section()
	_build_talents_section()
	_build_skills_section()
	_build_bonus_section()
	_update_numbers()

func _section_title(text: String, color: Color = Color.WHITE) -> void:
	_main_box.add_child(HSeparator.new())
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", color)
	_main_box.add_child(label)

func _add_config_row(parent: Control, label_text: String, control: Control, label_min_width: int = 90) -> void:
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

## Nível e habilidade.
func _build_basics() -> void:
	var form := _work.get_form_data()
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	_main_box.add_child(row)

	_level_spin = SpinBox.new()
	_level_spin.min_value = maxi(1, _work.capture_level)
	_level_spin.max_value = PokemonInstance.EV_MAX_LEVEL
	_level_spin.value = _work.level
	_level_spin.custom_minimum_size.x = 60
	_level_spin.value_changed.connect(_on_level_changed)
	_add_config_row(row, "Nível:", _level_spin, 50)

	_ability_option = OptionButton.new()
	var abilities: Array = form.get("abilities", [])
	var hidden_ab := String(form.get("hidden_ability", ""))
	if abilities.is_empty() and hidden_ab.is_empty():
		_ability_option.add_item("(sem habilidade)", 0)
		_ability_option.disabled = true
	else:
		for ab in abilities:
			_ability_option.add_item(String(ab))
		if not hidden_ab.is_empty():
			_ability_option.add_item("%s (Oculta)" % hidden_ab)
	var current_ability := _work.get_ability()
	for i in _ability_option.item_count:
		if _ability_option.get_item_text(i).replace(" (Oculta)", "") == current_ability:
			_ability_option.select(i)
			break
	_ability_option.item_selected.connect(_on_ability_selected)
	_add_config_row(row, "Habilidade:", _ability_option, 70)

	_nature_option = OptionButton.new()
	_nature_option.add_item("Sem Natureza (Neutro)", NEUTRAL_NATURE_ID)
	for n in Constants.Nature.values():
		var text: String = Natures.get_display_name(n)
		var plus_attr := Natures.get_plus(n)
		var minus_attr := Natures.get_minus(n)
		if plus_attr != -1 and minus_attr != -1:
			text += " (+%s / -%s)" % [Regions.ATTR_LABELS[plus_attr], Regions.ATTR_LABELS[minus_attr]]
		elif plus_attr == -1 and minus_attr != -1:
			text += " (+CA / -%s)" % Regions.ATTR_LABELS[minus_attr]
		_nature_option.add_item(text, n)
	for i in _nature_option.item_count:
		if _nature_option.get_item_id(i) == (NEUTRAL_NATURE_ID if _work.nature == -1 else _work.nature):
			_nature_option.select(i)
			break
	_nature_option.item_selected.connect(_on_nature_selected)
	_add_config_row(_main_box, "Natureza:", _nature_option, 70)

	_loyalty_option = OptionButton.new()
	for v in range(PokemonInstance.LOYALTY_MIN, PokemonInstance.LOYALTY_MAX + 1):
		# id = valor + 3 (0..6): ids negativos são trocados pelo índice pelo Godot
		_loyalty_option.add_item("%s  %s" % [("+%d" % v) if v > 0 else str(v), PokemonInstance.LOYALTY_NAMES[v]], v + 3)
	_loyalty_option.select(_work.loyalty + 3)
	_loyalty_option.tooltip_text = String(PokemonInstance.LOYALTY_EFFECTS[_work.loyalty])
	_loyalty_option.item_selected.connect(_on_loyalty_selected)
	_add_config_row(_main_box, "Lealdade:", _loyalty_option, 70)

	# +2: perícia proficiente à escolha; +3: também uma perícia de especialista
	_loyalty_skill_option = OptionButton.new()
	_loyalty_skill_option.item_selected.connect(_on_loyalty_skill_selected)
	_loyalty_skill_row = HBoxContainer.new()
	_add_config_row(_loyalty_skill_row, "Perícia (lealdade):", _loyalty_skill_option, 130)
	_main_box.add_child(_loyalty_skill_row)
	_loyalty_expert_option = OptionButton.new()
	_loyalty_expert_option.item_selected.connect(_on_loyalty_expert_selected)
	_loyalty_expert_row = HBoxContainer.new()
	_add_config_row(_loyalty_expert_row, "Especialista em:", _loyalty_expert_option, 130)
	_main_box.add_child(_loyalty_expert_row)
	_refresh_loyalty_ui()

# ---------- Evolução ----------

func _build_evolution_section() -> void:
	_section_title("Evolução")
	_evo_box = VBoxContainer.new()
	_evo_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_evo_box.add_theme_constant_override("separation", 8)
	_main_box.add_child(_evo_box)
	_refresh_evolution_ui()

## Refeita quando o nível muda: os botões liberam assim que o nível mínimo é atingido.
func _refresh_evolution_ui() -> void:
	if not is_instance_valid(_evo_box):
		return
	for c in _evo_box.get_children():
		_evo_box.remove_child(c)
		c.queue_free()
	var sp := _work.get_species()
	var targets: Array = sp.evolves_to if sp else []
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if targets.is_empty():
		info.text = "%s não evolui." % (sp.display_name if sp else _work.species_id)
		info.modulate = Color(1, 1, 1, 0.6)
		_evo_box.add_child(info)
		return
	var need := ""
	if sp.evolution_level > 0:
		need = "nível mínimo %d" % sp.evolution_level
	if sp.evolution_points > 0:
		need += (", " if need != "" else "") + "%d pontos de evolução" % sp.evolution_points
	info.text = "Evolui para (%s). Evoluir mantém nível, golpes, EVs e talentos; ganha +2 x nível de PV." % need if need != "" \
			else "Evolui para:"
	_evo_box.add_child(info)

	var row := HFlowContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	_evo_box.add_child(row)
	for target_id in targets:
		var target := PokemonDB.get_species(target_id)
		var btn := Button.new()
		btn.text = "➜ %s" % (target.display_name if target else String(target_id))
		btn.custom_minimum_size = Vector2(150, 40)
		btn.disabled = target == null or (sp.evolution_level > 0 and _work.level < sp.evolution_level) \
				or not _work.can_evolve_now()
		if sp.evolution_level > 0 and _work.level < sp.evolution_level:
			btn.tooltip_text = "Precisa do nível %d" % sp.evolution_level
		elif not _work.can_evolve_now():
			btn.tooltip_text = "Já evoluiu neste nível: só pode evoluir de novo no próximo"
		btn.pressed.connect(_on_evolve_pressed.bind(String(target_id)))
		row.add_child(btn)

func _on_evolve_pressed(target_id: String) -> void:
	var target := PokemonDB.get_species(target_id)
	if target == null:
		return
	# Espécie com mais de uma forma (Greninja / Greninja do Ash, Rapidash / Rapidash de Galar...):
	# o jogador escolhe. Formas temporárias ou "default" usam a forma padrão.
	if target.is_variant and target.variant_data.size() > 1 and target.variant_create_mode == "choose":
		_ask_evolution_form(target)
	elif _work.evolve_to(target_id):
		_rebuild_main.call_deferred()  # o botão clicado faz parte do que vai ser reconstruído

func _ask_evolution_form(target: PokemonSpecies) -> void:
	var box := _open_sub("Escolha a forma de %s:" % target.display_name)
	# Formas regionais acompanham a atual: "Ponyta de Galar" -> sugere "Rapidash de Galar".
	var current_species := _work.get_species()
	var suffix := ""
	if current_species and not _work.form_name.is_empty() \
			and _work.form_name.begins_with(current_species.display_name):
		suffix = _work.form_name.substr(current_species.display_name.length())
	var forms: Array = target.variant_data.keys()
	var suggested := target.display_name + suffix if suffix != "" else ""
	if suggested in forms:
		forms.erase(suggested)
		forms.push_front(suggested)
	for form_key in forms:
		var btn := Button.new()
		btn.text = String(form_key)
		btn.custom_minimum_size.y = 40
		btn.pressed.connect(_on_evolution_form_chosen.bind(target.id, String(form_key)))
		box.add_child(btn)

func _on_evolution_form_chosen(target_id: String, form_key: String) -> void:
	if _work.evolve_to(target_id, form_key):
		_close_sub()
		_rebuild_main()

func _on_loyalty_selected(index: int) -> void:
	_work.loyalty = _loyalty_option.get_item_id(index) - 3
	_loyalty_option.tooltip_text = String(PokemonInstance.LOYALTY_EFFECTS[_work.loyalty])
	_refresh_loyalty_ui()

func _on_loyalty_skill_selected(index: int) -> void:
	_work.loyalty_skill = _loyalty_skill_option.get_item_id(index) - 1  # id 0 = nenhuma
	_refresh_loyalty_ui()

func _on_loyalty_expert_selected(index: int) -> void:
	_work.loyalty_expertise = _loyalty_expert_option.get_item_id(index) - 1

## Mostra/esconde e refaz as listas das perícias de lealdade conforme o nível de lealdade.
## ids dos itens = perícia + 1 (id 0 = "escolher"), pelo mesmo motivo do id negativo.
func _refresh_loyalty_ui() -> void:
	if not is_instance_valid(_loyalty_skill_option):
		return
	_loyalty_skill_row.visible = _work.loyalty >= 2
	_loyalty_expert_row.visible = _work.loyalty >= 3

	var blocked: Array = _work.get_species_skills() + _work.extra_skills  # já proficientes por outro meio
	if _work.loyalty_skill in blocked:
		_work.loyalty_skill = -1
	_loyalty_skill_option.clear()
	_loyalty_skill_option.add_item("(escolher)", 0)
	for skill in Constants.Skill.values():
		if skill not in blocked:
			_loyalty_skill_option.add_item(str(Constants.SKILL_DETAILS[skill]["name"]), skill + 1)
	_select_by_id(_loyalty_skill_option, _work.loyalty_skill + 1)

	var trained: Array = _work.get_trained_skills()
	if _work.loyalty_expertise not in trained:
		_work.loyalty_expertise = -1
	_loyalty_expert_option.clear()
	_loyalty_expert_option.add_item("(escolher)", 0)
	for skill in Constants.Skill.values():
		if skill in trained:
			_loyalty_expert_option.add_item(str(Constants.SKILL_DETAILS[skill]["name"]), skill + 1)
	_select_by_id(_loyalty_expert_option, _work.loyalty_expertise + 1)

func _select_by_id(option: OptionButton, id: int) -> void:
	var index := option.get_item_index(id)
	option.select(index if index != -1 else 0)

func _on_nature_selected(index: int) -> void:
	var id := _nature_option.get_item_id(index)
	_work.nature = -1 if id == NEUTRAL_NATURE_ID else id
	_update_numbers()

func _on_ability_selected(index: int) -> void:
	_work.ability = _ability_option.get_item_text(index).replace(" (Oculta)", "")

func _on_level_changed(value: float) -> void:
	_work.level = int(value)
	while _work.talents.size() > _work.get_max_talents_allowed():
		_work.talent_choices.erase(_work.talents[_work.talents.size() - 1])
		_work.talents.pop_back()
	_trim_evs_to_max()
	_sync_move_slots()
	_refresh_moves_ui()
	_refresh_talents_ui()
	_refresh_evolution_ui()
	_update_numbers()

func _trim_evs_to_max() -> void:
	var max_ev := _work.get_max_evs_allowed()
	while _work.get_total_evs_spent() > max_ev:
		var most_attr = Constants.Attribute.STR
		var most_val := 0
		for a in _work.evs:
			if int(_work.evs[a]) > most_val:
				most_val = int(_work.evs[a])
				most_attr = a
		if most_val == 0:
			break
		_work.evs[most_attr] = most_val - 1

## O talento "move_extra" libera um 5º slot: mantém _moves com o tamanho certo.
func _sync_move_slots() -> void:
	_moves.resize(_work.get_max_known_moves())

# ---------- EVs e pontos bônus (mesmo cartão −/valor/+ do picker) ----------

func _build_ev_section() -> void:
	_section_title("EVs")
	_ev_counter = Label.new()
	_ev_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ev_counter.add_theme_font_size_override("font_size", 16)
	_main_box.add_child(_ev_counter)
	_main_box.add_child(_build_counter_grid(_ev_vals, _ev_names, Color(0.3, 0.3, 0.3), _on_ev_change))

func _build_bonus_section() -> void:
	_section_title("Pontos Bônus", BONUS_COLOR)
	_main_box.add_child(_build_counter_grid(_bonus_vals, _bonus_names, BONUS_COLOR, _on_bonus_change))

## Grade 2 colunas com um cartão por atributo: [−] valor [+] e o nome embaixo.
## on_change recebe (atributo, ±1).
func _build_counter_grid(vals: Dictionary, names: Dictionary, border: Color, on_change: Callable) -> GridContainer:
	vals.clear()
	names.clear()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)

	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.2, 0.2, 0.22)
	btn_style.set_corner_radius_all(4)
	btn_style.content_margin_left = 6
	btn_style.content_margin_right = 6
	btn_style.content_margin_top = 2
	btn_style.content_margin_bottom = 2
	var btn_hover := btn_style.duplicate()
	btn_hover.bg_color = Color(0.3, 0.3, 0.34)

	for attr in Constants.Attribute.values():
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.12, 0.12, 0.14)
		style.border_color = border
		style.set_border_width_all(1)
		style.set_corner_radius_all(8)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		card.add_theme_stylebox_override("panel", style)

		var box := VBoxContainer.new()
		card.add_child(box)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(row)

		var minus := Button.new()
		minus.text = "-"
		minus.add_theme_stylebox_override("normal", btn_style)
		minus.add_theme_stylebox_override("hover", btn_hover)
		minus.pressed.connect(on_change.bind(attr, -1))
		row.add_child(minus)

		var value := Label.new()
		value.add_theme_font_size_override("font_size", 28)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(value)
		vals[attr] = value

		var plus := Button.new()
		plus.text = "+"
		plus.add_theme_stylebox_override("normal", btn_style)
		plus.add_theme_stylebox_override("hover", btn_hover)
		plus.pressed.connect(on_change.bind(attr, 1))
		row.add_child(plus)

		var name_label := Label.new()
		name_label.text = AttributePointsPicker.ATTR_NAMES[attr]
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
		box.add_child(name_label)
		names[attr] = name_label

		grid.add_child(card)
	return grid

func _on_ev_change(attr: int, amount: int) -> void:
	var current := int(_work.evs.get(attr, 0))
	if amount > 0:
		if _work.get_unspent_evs() > 0 and current < PokemonInstance.EV_MAX_PER_ATTR:
			_work.evs[attr] = current + 1
	elif current > 0:
		_work.evs[attr] = current - 1
	_update_numbers()

func _on_bonus_change(attr: int, amount: int) -> void:
	_work.bonus_points[attr] = int(_work.bonus_points.get(attr, 0)) + amount
	_update_numbers()

## Atualiza todos os números da tela (EVs, bônus e atributo total de cada cartão).
func _update_numbers() -> void:
	if _work == null:
		return
	if is_instance_valid(_ev_counter):
		var left := _work.get_unspent_evs()
		_ev_counter.text = "Pontos de EV sobrando: %d" % left
		_ev_counter.add_theme_color_override("font_color",
				Color(0.95, 0.7, 0.2) if left > 0 else Color(0.5, 0.85, 0.5))

	for attr in Constants.Attribute.values():
		var base_name: String = AttributePointsPicker.ATTR_NAMES[attr]
		var ev := int(_work.evs.get(attr, 0))
		var bonus := int(_work.bonus_points.get(attr, 0))

		var ev_val = _ev_vals.get(attr)
		var ev_name = _ev_names.get(attr)
		if is_instance_valid(ev_val) and is_instance_valid(ev_name):
			ev_val.text = str(_work.get_effective_attribute(attr))  # total, já com tudo
			ev_name.text = "%s (+%d)" % [base_name, ev] if ev > 0 else base_name

		var b_val = _bonus_vals.get(attr)
		var b_name = _bonus_names.get(attr)
		if is_instance_valid(b_val) and is_instance_valid(b_name):
			b_val.text = str(bonus)
			b_name.text = "%s (%+d)" % [base_name, bonus] if bonus != 0 else base_name

# ---------- Golpes ----------

func _build_moves_section() -> void:
	_section_title("Golpes conhecidos")
	_moves_grid = GridContainer.new()
	_moves_grid.columns = 2
	_moves_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_moves_grid.add_theme_constant_override("h_separation", 8)
	_moves_grid.add_theme_constant_override("v_separation", 8)
	_main_box.add_child(_moves_grid)
	_refresh_moves_ui()

func _refresh_moves_ui() -> void:
	if not is_instance_valid(_moves_grid):
		return
	for c in _moves_grid.get_children():
		_moves_grid.remove_child(c)
		c.queue_free()
	for i in _moves.size():
		var slot: MoveSlotSelector = SLOT_SELECTOR_SCENE.instantiate()
		slot.custom_minimum_size = Vector2(180, 50)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_moves_grid.add_child(slot)  # primeiro na árvore: o MoveSlotSelector usa @onready
		slot.pressed.connect(_on_move_slot_clicked.bind(i))
		var move: MoveData = null
		if not _moves[i].is_empty():
			move = PokemonDB.get_move(_moves[i])
		if move != null:
			slot.setup_with_move(move)

func _on_move_slot_clicked(slot_index: int) -> void:
	_active_slot = slot_index
	var box := _open_sub("Escolha um golpe para o slot %d" % (slot_index + 1))

	var search_row := HBoxContainer.new()
	var search_lbl := Label.new()
	search_lbl.text = "Buscar:"
	search_row.add_child(search_lbl)
	var search := LineEdit.new()
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.placeholder_text = "Digite o nome do golpe..."
	search.text_changed.connect(_on_search_move_changed)
	search_row.add_child(search)
	if not _moves[slot_index].is_empty():
		var clear_btn := Button.new()
		clear_btn.text = "Esvaziar slot"
		clear_btn.pressed.connect(_on_move_selected.bind(""))
		search_row.add_child(clear_btn)
	box.add_child(search_row)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)

	var form := _work.get_form_data()
	var level_moves: Array = []
	for m in form.get("starting_moves", []):
		var id := PokemonInstance.normalize_move_id(m)
		if id not in level_moves:
			level_moves.append(id)
	for lvl in form.get("level_moves", {}):
		if int(lvl) <= _work.level:
			for m in form["level_moves"][lvl]:
				var id := PokemonInstance.normalize_move_id(m)
				if id not in level_moves:
					level_moves.append(id)

	var egg_moves: Array = []
	for m in form.get("egg_moves", []):
		var id := PokemonInstance.normalize_move_id(m)
		if id not in egg_moves:
			egg_moves.append(id)

	var tm_moves: Array = []
	for m in form.get("tms", []):
		var id := str(m).to_lower()
		if not id.begins_with("tm_"):
			id = "tm_" + id
		var real_id: String = TmData.get_move_id(int(id.replace("tm_", "")))
		if real_id != "" and real_id not in tm_moves:
			tm_moves.append(real_id)

	_move_buttons.clear()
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

	var any := false
	for id in move_ids:
		if id in _moves:
			continue  # já está num slot
		var move := PokemonDB.get_move(id)
		if move == null:
			continue
		any = true
		var btn := Button.new()
		btn.text = move.name_en
		btn.set_meta("move_name", move.name_en.to_lower())
		btn.custom_minimum_size.y = 45
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var type_color: Color = MoveSlot.TYPE_COLORS.get(move.type, Color.WHITE)
		btn.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
		btn.add_theme_color_override("font_hover_color", Color(0.1, 0.1, 0.1))
		var style := StyleBoxFlat.new()
		style.bg_color = type_color.lightened(0.2)
		style.border_color = type_color.darkened(0.4)
		style.set_border_width_all(2)
		style.set_corner_radius_all(4)
		btn.add_theme_stylebox_override("normal", style)
		var style_hover: StyleBoxFlat = style.duplicate()
		style_hover.bg_color = type_color.lightened(0.3)
		btn.add_theme_stylebox_override("hover", style_hover)

		btn.pressed.connect(_on_move_selected.bind(id))
		list_vbox.add_child(btn)
		_move_buttons.append(btn)
	if not any:
		var lbl := Label.new()
		lbl.text = "Nenhum golpe disponível."
		lbl.modulate = Color(0.5, 0.5, 0.5)
		list_vbox.add_child(lbl)

func _on_search_move_changed(new_text: String) -> void:
	var query := new_text.strip_edges().to_lower()
	for btn in _move_buttons:
		btn.visible = query.is_empty() or String(btn.get_meta("move_name", "")).contains(query)

func _on_move_selected(move_id: String) -> void:
	if _active_slot < 0 or _active_slot >= _moves.size():
		return
	var existing := _moves.find(move_id) if not move_id.is_empty() else -1
	if existing != -1 and existing != _active_slot:
		_moves[existing] = ""
	_moves[_active_slot] = move_id
	_close_sub()
	_refresh_moves_ui()

# ---------- Talentos ----------

func _build_talents_section() -> void:
	_section_title("Talentos")
	_talents_grid = GridContainer.new()
	_talents_grid.columns = 2
	_talents_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_talents_grid.add_theme_constant_override("h_separation", 8)
	_talents_grid.add_theme_constant_override("v_separation", 8)
	_main_box.add_child(_talents_grid)
	_refresh_talents_ui()

func _refresh_talents_ui() -> void:
	if not is_instance_valid(_talents_grid):
		return
	for c in _talents_grid.get_children():
		_talents_grid.remove_child(c)
		c.queue_free()
	for i in TALENT_SLOT_LEVELS.size():
		var lvl_req: int = TALENT_SLOT_LEVELS[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 50)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if _work.level < lvl_req:
			btn.text = "Nível %d (Bloqueado)" % lvl_req
			btn.disabled = true
		else:
			if i < _work.talents.size():
				btn.text = PokemonTalents.get_display_name(_work.talents[i])
				btn.tooltip_text = PokemonTalents.get_description(_work.talents[i])
			else:
				btn.text = "+ Talento (Nv %d)" % lvl_req
			btn.pressed.connect(_on_talent_slot_clicked.bind(i))
		_talents_grid.add_child(btn)

func _on_talent_slot_clicked(slot_index: int) -> void:
	_active_slot = slot_index
	var box := _open_sub("Escolha um talento")

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(list_vbox)

	var current := ""
	if slot_index < _work.talents.size():
		current = _work.talents[slot_index]
		var remove_btn := Button.new()
		remove_btn.text = "Remover talento"
		remove_btn.custom_minimum_size.y = 40
		remove_btn.pressed.connect(_on_talent_removed)
		list_vbox.add_child(remove_btn)

	for t_id in PokemonTalents.DATA:
		var btn := Button.new()
		btn.text = PokemonTalents.get_display_name(t_id)
		btn.custom_minimum_size.y = 40
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = not (t_id == current or _work.can_learn_talent(t_id))
		var tooltip := PokemonTalents.get_description(t_id)
		var req := PokemonTalents.get_prerequisite(t_id)
		if req != "":
			tooltip += "\n\n[Pré-requisito]: " + req
		btn.tooltip_text = tooltip
		btn.pressed.connect(_on_talent_chosen.bind(t_id))
		list_vbox.add_child(btn)

func _on_talent_removed() -> void:
	if _active_slot >= 0 and _active_slot < _work.talents.size():
		_work.talent_choices.erase(_work.talents[_active_slot])
		_work.talents.remove_at(_active_slot)
	_after_talents_changed()

func _on_talent_chosen(talent_id: String) -> void:
	var attr_bonus: Dictionary = PokemonTalents.DATA.get(talent_id, {}).get("attr_bonus", {})
	if attr_bonus.has("choice"):
		_ask_talent_attribute(talent_id, attr_bonus["choice"])
	else:
		_finish_talent(talent_id, {})

func _ask_talent_attribute(talent_id: String, options: Array) -> void:
	var box := _open_sub("Escolha o Atributo (+1)")  # mantém _active_slot (só _close_sub zera)
	var group := ButtonGroup.new()
	var checks: Array[CheckBox] = []
	for attr in options:
		var cb := CheckBox.new()
		cb.text = Regions.ATTR_LABELS[attr]
		cb.button_group = group
		cb.set_meta("value", attr)
		box.add_child(cb)
		checks.append(cb)

	var confirm := Button.new()
	confirm.text = "Confirmar"
	confirm.disabled = true
	box.add_child(confirm)
	for cb in checks:
		cb.toggled.connect(func(_on: bool) -> void:
			confirm.disabled = group.get_pressed_button() == null)
	confirm.pressed.connect(func() -> void:
		var picked = group.get_pressed_button().get_meta("value")
		_finish_talent(talent_id, {talent_id: picked}))

func _finish_talent(talent_id: String, choice: Dictionary) -> void:
	if _active_slot >= 0 and _active_slot < _work.talents.size():
		var old: String = _work.talents[_active_slot]
		if old != talent_id:
			_work.talent_choices.erase(old)
	if _work.replace_talent(_active_slot, talent_id):
		for k in choice:
			_work.talent_choices[k] = choice[k]
	_after_talents_changed()

func _after_talents_changed() -> void:
	_close_sub()
	_sync_move_slots()  # "move_extra" muda a quantidade de slots de golpe
	_refresh_moves_ui()
	_refresh_talents_ui()
	_update_numbers()   # talentos podem dar bônus de atributo

# ---------- Perícias ----------

func _build_skills_section() -> void:
	_section_title("Perícias treinadas")
	var hint := Label.new()
	hint.text = "As da espécie vêm marcadas e não podem ser removidas."
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1, 1, 1, 0.6)
	_main_box.add_child(hint)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 2)
	_main_box.add_child(grid)

	var innate: Array = _work.get_species_skills()
	for skill in Constants.Skill.values():
		var details: Dictionary = Constants.SKILL_DETAILS[skill]
		var cb := CheckBox.new()
		cb.text = "%s (%s)" % [details["name"], Regions.ATTR_LABELS[details["attribute"]]]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_innate: bool = skill in innate
		cb.button_pressed = is_innate or skill in _work.extra_skills  # antes do connect: não dispara
		cb.disabled = is_innate
		if is_innate:
			cb.tooltip_text = "Perícia da espécie"
		cb.toggled.connect(_on_skill_toggled.bind(skill))
		grid.add_child(cb)

func _on_skill_toggled(pressed: bool, skill: int) -> void:
	if pressed:
		if skill not in _work.extra_skills:
			_work.extra_skills.append(skill)
	else:
		_work.extra_skills.erase(skill)
	_refresh_loyalty_ui()
