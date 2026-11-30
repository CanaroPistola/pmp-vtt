class_name AttributePointsPicker
extends VBoxContainer
## Distribuidor de pontos de atributo, com o mesmo visual do distribuidor de EVs dos
## Pokémon: cartões com − / valor / +, nome embaixo e contador de pontos sobrando no topo.
##
## Uso:
##   var picker := AttributePointsPicker.new()
##   parent.add_child(picker)
##   picker.setup(2, 2, base_values)  # 2 pontos, no máximo +2 por atributo
##   picker.points_changed.connect(func(left: int) -> void: confirm.disabled = left > 0)
##   ...
##   var pontos := picker.get_allocation()  # {Constants.Attribute: int}, só valores > 0

signal points_changed(remaining: int)

const ATTR_NAMES := {
	Constants.Attribute.STR: "FORÇA", Constants.Attribute.DEX: "DESTREZA",
	Constants.Attribute.CON: "CONSTITUIÇÃO", Constants.Attribute.INT: "INTELIGÊNCIA",
	Constants.Attribute.WIS: "SABEDORIA", Constants.Attribute.CHA: "CARISMA",
}

var _total := 0
var _max_per_attr := 0
var _base := {}       # valor de partida exibido em cada cartão (soma-se o que foi distribuído)
var _allocated := {}  # {Attribute: int} distribuído até agora
var _counter: Label
var _value_labels := {}
var _name_labels := {}

## total: pontos a distribuir. max_per_attr: máximo em um mesmo atributo.
## base_values: {Attribute: int} mostrado nos cartões (opcional; sem ele começa em 0).
func setup(total: int, max_per_attr: int, base_values: Dictionary = {}) -> void:
	_total = total
	_max_per_attr = max_per_attr
	_base = base_values
	_allocated.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build()
	_refresh()

func remaining() -> int:
	return _total - _allocated.values().reduce(func(a: int, b: int) -> int: return a + b, 0)

func get_allocation() -> Dictionary:
	return _allocated.duplicate()

# ---------- Construção ----------

func _build() -> void:
	_counter = Label.new()
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter.add_theme_font_size_override("font_size", 16)
	add_child(_counter)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	for attr in Constants.Attribute.values():
		grid.add_child(_make_card(attr))

func _make_card(attr: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",
			_style(Color(0.12, 0.12, 0.12), 8, 10, 5, Color(0.3, 0.3, 0.3)))

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)

	row.add_child(_make_button("-", attr, -1))
	var value := Label.new()
	value.add_theme_font_size_override("font_size", 28)
	value.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value)
	_value_labels[attr] = value
	row.add_child(_make_button("+", attr, 1))

	var name_label := Label.new()
	name_label.text = ATTR_NAMES[attr]
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(name_label)
	_name_labels[attr] = name_label
	return panel

func _make_button(text: String, attr: int, amount: int) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _style(Color(0.2, 0.2, 0.2), 4, 4, 2))
	btn.add_theme_stylebox_override("hover", _style(Color(0.3, 0.3, 0.3), 4, 4, 2))
	btn.pressed.connect(_change.bind(attr, amount))
	return btn

func _style(bg: Color, radius: int, margin_h: int, margin_v: int,
		border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(1)
	return style

# ---------- Interação ----------

func _change(attr: int, amount: int) -> void:
	var current: int = _allocated.get(attr, 0)
	if amount > 0 and remaining() > 0 and current < _max_per_attr:
		_allocated[attr] = current + 1
	elif amount < 0 and current > 0:
		_allocated[attr] = current - 1
		if _allocated[attr] == 0:
			_allocated.erase(attr)
	else:
		return
	_refresh()
	points_changed.emit(remaining())

func _refresh() -> void:
	var left := remaining()
	_counter.text = "Pontos Sobrando: %d" % left
	_counter.add_theme_color_override("font_color",
			Color(0.95, 0.7, 0.2) if left > 0 else Color(0.5, 0.85, 0.5))
	for attr in Constants.Attribute.values():
		var added: int = _allocated.get(attr, 0)
		_value_labels[attr].text = str(int(_base.get(attr, 0)) + added)
		_name_labels[attr].text = ("%s (+%d)" % [ATTR_NAMES[attr], added]) if added > 0 \
				else ATTR_NAMES[attr]
