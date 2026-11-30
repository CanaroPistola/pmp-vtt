class_name TabAttributes
extends PokemonTabBase
## Tabela no estilo da tela de resumo: BASE | EV | OUTROS | TOTAL | MOD.
## OUTROS = natureza + IV + pontos bônus + talentos (total - base - EV), calculado,
## então não duplica as regras do PokemonInstance. Os botões −/+ distribuem EVs.

const HEADERS := ["", "BASE", "EV", "OUTROS", "TOTAL", "MOD"]
const WIDTHS := [0, 70, 110, 80, 80, 70]  # 0 = expande

var _nature_label: Label
var _ev_label: Label
var _rows := {}  # atributo -> {"name", "base", "ev", "minus", "plus", "others", "total", "mod"}

func _build() -> void:
	_rows.clear()
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)
	_nature_label = SheetStyle.make_label("", 15)
	_nature_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_nature_label)
	_ev_label = SheetStyle.make_label("", 15, SheetStyle.TEXT_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	top.add_child(_ev_label)

	var grid := GridContainer.new()
	grid.columns = HEADERS.size()
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	root.add_child(grid)
	for i in HEADERS.size():
		var head := SheetCell.new(HEADERS[i], true, HORIZONTAL_ALIGNMENT_CENTER, 12)
		_size_column(head, i)
		grid.add_child(head)
	for attr in Constants.Attribute.values():
		_add_row(grid, attr)

func _size_column(control: Control, column: int) -> void:
	control.custom_minimum_size = Vector2(WIDTHS[column], 36)
	if WIDTHS[column] == 0:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _add_row(grid: GridContainer, attr: int) -> void:
	var r := {}
	r["name"] = SheetCell.new(str(AttributePointsPicker.ATTR_NAMES[attr]).capitalize(), true,
			HORIZONTAL_ALIGNMENT_LEFT, 16)
	r["base"] = SheetCell.new("", false)
	r["others"] = SheetCell.new("", false)
	r["total"] = SheetCell.new("", false, HORIZONTAL_ALIGNMENT_CENTER, 18)
	r["mod"] = SheetCell.new("", false)

	var ev_cell := PanelContainer.new()
	ev_cell.add_theme_stylebox_override("panel",
			SheetStyle.box(SheetStyle.CELL_LIGHT, 3, Color.TRANSPARENT, 0, 4, 2))
	var ev_row := HBoxContainer.new()
	ev_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ev_cell.add_child(ev_row)
	var minus := SheetStyle.small_button("−")
	minus.pressed.connect(_change_ev.bind(attr, -1))
	var ev_value := SheetStyle.make_label("0", 17, SheetStyle.TEXT_DARK, HORIZONTAL_ALIGNMENT_CENTER)
	ev_value.custom_minimum_size.x = 28
	var plus := SheetStyle.small_button("+")
	plus.pressed.connect(_change_ev.bind(attr, 1))
	ev_row.add_child(minus)
	ev_row.add_child(ev_value)
	ev_row.add_child(plus)
	r["ev_cell"] = ev_cell
	r["ev"] = ev_value
	r["minus"] = minus
	r["plus"] = plus

	var order := ["name", "base", "ev_cell", "others", "total", "mod"]
	for i in order.size():
		var control: Control = r[order[i]]
		_size_column(control, i)
		grid.add_child(control)
	_rows[attr] = r

func refresh() -> void:
	if _rows.is_empty():
		return
	var form := _form()
	var base_attrs: Dictionary = form.get("attributes", {})
	var unspent := pkmn.get_unspent_evs()

	_nature_label.text = _nature_text()
	_ev_label.text = "EVs sobrando: %d" % unspent
	_ev_label.add_theme_color_override("font_color",
			Color("#7A4B00") if unspent > 0 else SheetStyle.TEXT_DARK)

	for attr in _rows:
		var r: Dictionary = _rows[attr]
		var total := pkmn.get_effective_attribute(attr)
		var base := int(base_attrs.get(attr, 8))
		var ev := int(pkmn.evs.get(attr, 0))
		r["base"].set_text(str(base))
		r["ev"].text = str(ev)
		r["others"].set_text(_signed(total - base - ev) if total - base - ev != 0 else "—")
		r["total"].set_text(str(total))
		r["mod"].set_text(_signed(Constants.get_attribute_modifier(total)))
		r["minus"].disabled = ev <= 0
		r["plus"].disabled = unspent <= 0 or ev >= PokemonInstance.EV_MAX_PER_ATTR

		var color := SheetStyle.TEXT_LIGHT
		if pkmn.nature != -1:
			if Natures.get_plus(pkmn.nature) == attr:
				color = SheetStyle.NATURE_PLUS
			elif Natures.get_minus(pkmn.nature) == attr:
				color = SheetStyle.NATURE_MINUS
		r["name"].set_color(color)

func _nature_text() -> String:
	if pkmn.nature == -1:
		return "Natureza: —"
	var parts: Array[String] = []
	var plus := Natures.get_plus(pkmn.nature)
	var minus := Natures.get_minus(pkmn.nature)
	if plus != -1:
		parts.append("+" + str(Regions.ATTR_LABELS[plus]))
	if minus != -1:
		parts.append("−" + str(Regions.ATTR_LABELS[minus]))
	if Natures.get_ac_bonus(pkmn.nature) > 0:
		parts.append("+%d CA" % Natures.get_ac_bonus(pkmn.nature))
	return "Natureza: %s (%s)" % [Natures.get_display_name(pkmn.nature), ", ".join(parts)]

func _change_ev(attr: int, delta: int) -> void:
	var current := int(pkmn.evs.get(attr, 0))
	var target := current + delta
	if target < 0 or target > PokemonInstance.EV_MAX_PER_ATTR:
		return
	if delta > 0 and pkmn.get_unspent_evs() <= 0:
		return
	pkmn.evs[attr] = target
	commit(true)  # CON muda o PV máximo
