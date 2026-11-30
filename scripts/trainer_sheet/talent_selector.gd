extends ChoiceWindow
## Janela modal de um slot de talento do treinador, em etapas:
##   0. Radio: "Aumento de atributo" ou "Talento".
##   1a. Aumento de atributo: distribuir 2 pontos (AttributePointsPicker).
##   1b. Talento: grade de talentos (+ escolhas extras, se o talento pedir).
## "Voltar" retorna à pergunta inicial.

signal talent_chosen(id: String, choices: Dictionary)
## Pontos distribuídos no aumento de atributo: {Constants.Attribute: int}
signal attribute_points_chosen(points: Dictionary)

var _allowed_types: Array[int] = []
var _base_values := {}
var _back_button: Button

func set_allowed_types(types: Array[int]) -> void:
	_allowed_types = types

## Valores base mostrados no distribuidor (ex.: data.attributes).
func set_base_values(values: Dictionary) -> void:
	_base_values = values

func _has_data(id: String) -> bool:
	return TrainersTalents.has_data(id)

func _ready() -> void:
	super()
	_back_button = Button.new()
	_back_button.text = "Voltar"
	_back_button.pressed.connect(_show_kind_choice)
	grid.get_parent().add_child(_back_button)
	_back_button.hide()

## Ponto de entrada: abre a janela na pergunta "atributo ou talento".
func open_for_slot() -> void:
	_show_kind_choice()
	popup_centered()

func _reset() -> void:
	super()
	_back_button.hide()

# ---------- Etapa 0: atributo ou talento ----------

func _show_kind_choice() -> void:
	_reset()
	_needed = 1
	var box := _begin_choice("O que você ganha neste nível?")
	var group := ButtonGroup.new()
	_add_option(box, "Aumento de atributo (+%d pontos)" % TrainerData.TALENT_ATTRIBUTE_POINTS,
			"attribute", group, _on_kind_toggled.bind("attribute"))
	_add_option(box, "Talento", "talent", group, _on_kind_toggled.bind("talent"))

func _on_kind_toggled(pressed: bool, kind: String) -> void:
	if not pressed:
		return
	if kind == "talent":
		_reset()  # mostra a grade de talentos
		_back_button.show()
	else:
		_show_attribute_points()

# ---------- Etapa 1a: aumento de atributo ----------

func _show_attribute_points() -> void:
	_reset()
	var points := TrainerData.TALENT_ATTRIBUTE_POINTS
	var box := _begin_choice(
			"Aumento de atributo: distribua %d pontos (o mesmo atributo duas vezes = +2)" % points)
	var picker := AttributePointsPicker.new()
	box.add_child(picker)
	picker.setup(points, points, _base_values)
	_add_confirm(box, func() -> void:
		attribute_points_chosen.emit(picker.get_allocation())
		_close())
	picker.points_changed.connect(func(left: int) -> void: _confirm.disabled = left > 0)
	_back_button.show()
	_grow_to(Vector2i(620, 640))

# ---------- Etapa 1b: talento ----------

func _on_cell_pressed(id: String) -> void:
	var display := TrainersTalents.get_display_name(id)
	var bonus := TrainersTalents.get_attribute_bonus(id)
	if bonus.has("choice"):
		_ask(id, "attribute", "%s: escolha um atributo para +1" % display, bonus["choice"], 1,
				func(a): return Regions.ATTR_LABELS[a])
	elif id == "perito":
		_ask(id, "skills", "%s: escolha 3 perícias" % display, Constants.Skill.values(), 3,
				func(s): return Constants.SKILL_DETAILS[s]["name"])
	elif id == "mestre_do_tipo":
		var types: Array = _allowed_types if not _allowed_types.is_empty() \
				else Constants.PokemonType.values()
		_ask(id, "pokemon_type", "%s: escolha um tipo entre suas especializações" % display,
				types, 1, func(t): return Constants.PokemonType.keys()[t].capitalize())
	else:
		talent_chosen.emit(id, {})
		hide()

func _ask(id: String, key: String, _title: String, options: Array, needed: int,
		label: Callable) -> void:
	_needed = needed
	var box := _begin_choice(_title)
	var group := ButtonGroup.new() if needed == 1 else null
	for value in options:
		_add_option(box, label.call(value), value, group)
	_add_confirm(box, func() -> void:
		var picked := _picked_values()
		talent_chosen.emit(id, {key: picked if needed > 1 else picked[0]})
		_close())
