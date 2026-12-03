class_name PokemonSummary
extends PanelContainer
## Painel esquerdo da ficha, sempre visível: nome, sexo, nível, retrato, tipos, PV, XP, CA e item.
## Edições (apelido, sexo, PV, XP, item) emitem `changed`; o clique no item emite `item_requested`
## e o botão de editar emite `edit_requested`.
##
## Clicar na barra de PV ou de XP abre um prompt: "12" define, "+5" soma, "-5" subtrai.

signal changed
signal item_requested
signal edit_requested

const BAR_HINT := "Clique para alterar:\n12 define o valor, +5 soma, -5 subtrai"

var pkmn: PokemonInstance

var _name_edit: LineEdit
var _gender_btn: Button
var _level_label: Label
var _portrait: TextureRect
var _types_row: HBoxContainer
var _hp_bar: ProgressBar
var _hp_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _ac_cell: SheetCell
var _item_btn: Button
var _item_clear: Button
var _prompt: SheetValuePrompt
var _prompt_target := ""  # "hp" ou "xp": o que o prompt aberto está alterando

func _init() -> void:
	custom_minimum_size = Vector2(290, 0)
	add_theme_stylebox_override("panel",
			SheetStyle.box(SheetStyle.PANEL, 8, SheetStyle.PANEL_BORDER, 3, 10, 10))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	_build_header(root)
	_build_portrait(root)
	var spacer := Control.new()  # empurra PV, XP, CA e item para o rodapé
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)
	_build_hp(root)
	_build_xp(root)
	_build_ac(root)
	_build_item(root)
	_build_edit_button(root)

	_prompt = SheetValuePrompt.new()
	_prompt.submitted.connect(_on_prompt_submitted)
	add_child(_prompt)

# ---------- Construção ----------

func _build_header(root: VBoxContainer) -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel",
			SheetStyle.box(SheetStyle.PANEL_INSET, 6, SheetStyle.PANEL_BORDER, 2, 8, 2))
	root.add_child(bar)
	var row := HBoxContainer.new()
	bar.add_child(row)

	_name_edit = LineEdit.new()
	_name_edit.flat = true
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.add_theme_font_size_override("font_size", 20)
	_name_edit.tooltip_text = "Clique para dar um apelido"
	_name_edit.text_submitted.connect(_on_name_submitted)
	_name_edit.focus_exited.connect(func() -> void: _apply_name(_name_edit.text))
	row.add_child(_name_edit)

	_gender_btn = Button.new()
	_gender_btn.flat = true
	_gender_btn.add_theme_font_size_override("font_size", 24)
	_gender_btn.pressed.connect(_cycle_gender)
	row.add_child(_gender_btn)

	_level_label = SheetStyle.make_label("", 17)
	root.add_child(_level_label)

func _build_portrait(root: VBoxContainer) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel",
			SheetStyle.box(SheetStyle.PANEL_INSET, 6, SheetStyle.PANEL_BORDER, 2, 6, 6))
	root.add_child(frame)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(150, 150)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_portrait)

	_types_row = HBoxContainer.new()
	_types_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_types_row.add_theme_constant_override("separation", 6)
	root.add_child(_types_row)

func _build_hp(root: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	root.add_child(row)
	var head := SheetCell.new("PV", true, HORIZONTAL_ALIGNMENT_CENTER, 14)
	head.custom_minimum_size.x = 44
	row.add_child(head)
	_hp_label = SheetStyle.make_label("", 17, SheetStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_hp_label)
	var minus := SheetStyle.small_button("−")
	minus.tooltip_text = "−1 PV (Shift: −5)"
	minus.pressed.connect(_change_hp.bind(-1))
	row.add_child(minus)
	var plus := SheetStyle.small_button("+")
	plus.tooltip_text = "+1 PV (Shift: +5)"
	plus.pressed.connect(_change_hp.bind(1))
	row.add_child(plus)

	_hp_bar = SheetStyle.make_bar(SheetStyle.HP_GOOD)
	_make_clickable(_hp_bar, "hp")
	root.add_child(_hp_bar)

func _build_xp(root: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	root.add_child(row)
	var head := SheetCell.new("XP", true, HORIZONTAL_ALIGNMENT_CENTER, 14)
	head.custom_minimum_size.x = 44
	row.add_child(head)
	_xp_label = SheetStyle.make_label("", 17, SheetStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_xp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_xp_label)

	_xp_bar = SheetStyle.make_bar(SheetStyle.XP_FILL)
	_make_clickable(_xp_bar, "xp")
	root.add_child(_xp_bar)

func _build_ac(root: VBoxContainer) -> void:
	var ac_row := HBoxContainer.new()
	ac_row.add_theme_constant_override("separation", 4)
	root.add_child(ac_row)
	var ac_head := SheetCell.new("CA", true, HORIZONTAL_ALIGNMENT_CENTER, 14)
	ac_head.custom_minimum_size.x = 44
	ac_row.add_child(ac_head)
	_ac_cell = SheetCell.new("", false, HORIZONTAL_ALIGNMENT_CENTER, 17)
	_ac_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ac_row.add_child(_ac_cell)

func _build_item(root: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	root.add_child(row)
	var head := SheetCell.new("Item", true, HORIZONTAL_ALIGNMENT_CENTER, 14)
	head.custom_minimum_size.x = 44
	row.add_child(head)

	_item_btn = Button.new()
	_item_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_item_btn.clip_text = true
	_item_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_btn.add_theme_stylebox_override("normal", SheetStyle.box(SheetStyle.CELL_LIGHT, 3, Color.TRANSPARENT, 0, 8, 4))
	_item_btn.add_theme_stylebox_override("hover", SheetStyle.box(Color("#22262C"), 3, Color.TRANSPARENT, 0, 8, 4))
	_item_btn.add_theme_stylebox_override("pressed", SheetStyle.box(Color("#2C323B"), 3, Color.TRANSPARENT, 0, 8, 4))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_item_btn.add_theme_color_override(key, SheetStyle.TEXT)
	_item_btn.pressed.connect(func() -> void: item_requested.emit())
	row.add_child(_item_btn)

	_item_clear = SheetStyle.small_button("×")
	_item_clear.tooltip_text = "Remover item"
	_item_clear.pressed.connect(func() -> void:
		pkmn.held_item = ""
		_commit())
	row.add_child(_item_clear)

func _build_edit_button(root: VBoxContainer) -> void:
	var btn := Button.new()
	btn.text = "✎  Editar Pokémon"
	btn.custom_minimum_size.y = 34
	btn.tooltip_text = "EVs, golpes, talentos, perícias, pontos bônus e habilidade"
	btn.pressed.connect(func() -> void: edit_requested.emit())
	root.add_child(btn)

## Barra clicável: o clique esquerdo abre o prompt de valor.
func _make_clickable(bar: ProgressBar, target: String) -> void:
	bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bar.tooltip_text = BAR_HINT
	bar.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed \
				and event.button_index == MOUSE_BUTTON_LEFT:
			_open_prompt(target))

# ---------- Dados ----------

func bind(p: PokemonInstance) -> void:
	pkmn = p
	refresh()

func refresh() -> void:
	if pkmn == null:
		return
	_refresh_header()
	_refresh_portrait()
	_refresh_hp()
	_refresh_xp()
	_refresh_item()

func _default_name() -> String:
	return pkmn.get_species_display_name()

func _refresh_header() -> void:
	if not _name_edit.has_focus():  # não sobrescreve o que está sendo digitado
		_name_edit.text = pkmn.nickname if not pkmn.nickname.is_empty() else _default_name()
	_level_label.text = "Nv. %d" % pkmn.level

	var symbol := "—"
	var color := SheetStyle.MUTED
	match pkmn.gender:
		PokemonInstance.Gender.MALE:
			symbol = "♂"
			color = SheetStyle.MALE
		PokemonInstance.Gender.FEMALE:
			symbol = "♀"
			color = SheetStyle.FEMALE
	_gender_btn.text = symbol
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		_gender_btn.add_theme_color_override(key, color)
	var options := _gender_options()
	_gender_btn.disabled = options.size() <= 1
	_gender_btn.tooltip_text = "Sem sexo" if options.size() <= 1 else "Clique para alternar o sexo"

func _refresh_portrait() -> void:
	var female := pkmn.gender == PokemonInstance.Gender.FEMALE
	var tex := PokemonDB.get_portrait(pkmn.species_id, pkmn.form_name, "", female)
	if tex == null:  # sem retrato em assets/front: usa o sprite de PC (animado)
		tex = PokemonDB.get_sprite(pkmn.species_id, pkmn.form_name, "", female)
	PokemonDB.show_sprite(_portrait, tex)

	for c in _types_row.get_children():
		_types_row.remove_child(c)
		c.queue_free()
	var sp := pkmn.get_species()
	for type in pkmn.get_form_data().get("types", sp.types if sp else []):
		_types_row.add_child(SheetStyle.type_badge(type))

func _refresh_hp() -> void:
	var text := "%d / %d" % [pkmn.current_hp, pkmn.max_hp]
	if pkmn.temp_hp > 0:
		text += "  (+%d)" % pkmn.temp_hp
	_hp_label.text = text
	_hp_bar.max_value = maxi(pkmn.max_hp, 1)
	_hp_bar.value = pkmn.current_hp
	var ratio := minf(float(pkmn.current_hp) / float(maxi(pkmn.max_hp, 1)), 1.0)
	var color := SheetStyle.HP_GOOD if ratio > 0.5 else (SheetStyle.HP_MID if ratio > 0.2 else SheetStyle.HP_LOW)
	_hp_bar.add_theme_stylebox_override("fill", SheetStyle.box(color, 4, Color.TRANSPARENT, 0, 0, 0))
	_ac_cell.set_text(str(pkmn.get_armor_class()))
	var ac_bonus := Natures.get_ac_bonus(pkmn.nature) if pkmn.nature != -1 else 0
	_ac_cell.set_color(SheetStyle.NATURE_PLUS if ac_bonus > 0 else SheetStyle.TEXT)
	_ac_cell.tooltip_text = "A natureza (%s) dá +%d de CA" % [
			Natures.get_display_name(pkmn.nature), ac_bonus] if ac_bonus > 0 else ""

## A barra mostra o progresso DENTRO do nível atual (do XP em que o nível começa ao do próximo).
func _refresh_xp() -> void:
	var floor_xp := pkmn.get_xp_floor()
	var ceiling_xp := pkmn.get_xp_ceiling()
	if ceiling_xp > floor_xp:
		_xp_label.text = "%d / %d" % [pkmn.xp, ceiling_xp]
		_xp_bar.min_value = floor_xp
		_xp_bar.max_value = ceiling_xp
		_xp_bar.value = clampi(pkmn.xp, floor_xp, ceiling_xp)
	else:  # nível máximo
		_xp_label.text = "%d  (nível máx.)" % pkmn.xp
		_xp_bar.min_value = 0
		_xp_bar.max_value = 1
		_xp_bar.value = 1

func _refresh_item() -> void:
	var has_item := not pkmn.held_item.is_empty() and ItemData.has_item(pkmn.held_item)
	_item_btn.text = ItemData.get_display_name(pkmn.held_item) if has_item else "Nenhum"
	_item_btn.tooltip_text = ItemData.get_description(pkmn.held_item) if has_item \
			else "Clique para escolher um item"
	_item_clear.visible = not pkmn.held_item.is_empty()

# ---------- Edição ----------

func _commit() -> void:
	pkmn.emit_changed()
	changed.emit()

func _on_name_submitted(text: String) -> void:
	_apply_name(text)
	_name_edit.release_focus()

func _apply_name(text: String) -> void:
	if pkmn == null:
		return
	var clean := text.strip_edges()
	var new_nick := "" if clean.is_empty() or clean == _default_name() else clean
	if new_nick == pkmn.nickname:
		_refresh_header()
		return
	pkmn.nickname = new_nick
	_commit()

func _change_hp(direction: int) -> void:
	var step := 5 if Input.is_key_pressed(KEY_SHIFT) else 1
	pkmn.current_hp = maxi(pkmn.current_hp + direction * step, 0)
	_commit()

func _open_prompt(target: String) -> void:
	if pkmn == null:
		return
	_prompt_target = target
	_prompt.ask("PV" if target == "hp" else "XP")

## Mesma lógica do PV do treinador: número puro define, "+" soma, "-" subtrai.
func _on_prompt_submitted(text: String) -> void:
	if pkmn == null:
		return
	match _prompt_target:
		"hp":
			var value = SheetValuePrompt.resolve(text, pkmn.current_hp)
			if value != null:
				pkmn.current_hp = maxi(int(value), 0)  # pode ultrapassar o PV máximo
				_commit()
		"xp":
			var value = SheetValuePrompt.resolve(text, pkmn.xp)
			if value != null:
				pkmn.xp = maxi(int(value), 0)
				_commit()
	_prompt_target = ""

## [NONE] se a espécie não tem sexo; senão [NONE, MALE?, FEMALE?] conforme as porcentagens.
func _gender_options() -> Array[int]:
	var options: Array[int] = [PokemonInstance.Gender.NONE]
	var sp := pkmn.get_species()
	if sp == null:
		return options
	if sp.gender_male_pct > 0:
		options.append(PokemonInstance.Gender.MALE)
	if sp.gender_female_pct > 0:
		options.append(PokemonInstance.Gender.FEMALE)
	return options

func _cycle_gender() -> void:
	var options := _gender_options()
	if options.size() <= 1:
		return
	pkmn.gender = options[(options.find(pkmn.gender) + 1) % options.size()]
	_commit()
