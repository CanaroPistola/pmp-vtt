class_name TabSkills
extends PokemonTabBase
## Perícias (proficiência das espécies) e salvaguardas.
## Perícia = mod. do atributo (+ bônus de proficiência se treinada).
## Salvaguarda = só o mod. do atributo: o JSON das espécies não traz proficiência em salvaguardas.

func refresh() -> void:
	_clear()
	var root := _scroll_root()
	var prof := _proficiency()
	var trained: Array = _form().get("skills", [])

	root.add_child(SheetStyle.make_label("Bônus de proficiência: %s" % _signed(prof), 16))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	root.add_child(grid)
	for skill in Constants.Skill.values():
		var details: Dictionary = Constants.SKILL_DETAILS[skill]
		var attr: int = details["attribute"]
		var is_trained = skill in trained
		var bonus := pkmn.get_attribute_modifier(attr) + (prof if is_trained else 0)
		grid.add_child(_skill_row(String(details["name"]), str(Regions.ATTR_LABELS[attr]), bonus, is_trained))

	root.add_child(HSeparator.new())
	var saves_title := SheetStyle.make_label("Salvaguardas", 16)
	saves_title.tooltip_text = "Somente o modificador do atributo (sem proficiência cadastrada)."
	root.add_child(saves_title)
	var saves := GridContainer.new()
	saves.columns = 3
	saves.add_theme_constant_override("h_separation", 8)
	saves.add_theme_constant_override("v_separation", 4)
	root.add_child(saves)
	for attr in Constants.Attribute.values():
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 4)
		var head := SheetCell.new(str(Regions.ATTR_LABELS[attr]), true, HORIZONTAL_ALIGNMENT_CENTER, 14)
		head.custom_minimum_size.x = 54
		cell.add_child(head)
		var value := SheetCell.new(_signed(pkmn.get_attribute_modifier(attr)), false)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(value)
		saves.add_child(cell)

func _skill_row(skill_name: String, attr_label: String, bonus: int, is_trained: bool) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", SheetStyle.box(
			SheetStyle.CELL_LIGHT if is_trained else SheetStyle.CELL_LIGHT.darkened(0.08), 3,
			SheetStyle.GREEN_DARK if is_trained else Color.TRANSPARENT, 2, 8, 3))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	row.add_child(SheetStyle.make_label("●" if is_trained else "○", 14,
			SheetStyle.GREEN_DARK if is_trained else SheetStyle.MUTED))
	var name_label := SheetStyle.make_label(skill_name, 14,
			SheetStyle.TEXT_DARK if is_trained else SheetStyle.MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(SheetStyle.make_label(attr_label, 11, SheetStyle.MUTED))
	var value := SheetStyle.make_label(_signed(bonus), 15, SheetStyle.TEXT_DARK, HORIZONTAL_ALIGNMENT_RIGHT)
	value.custom_minimum_size.x = 34
	row.add_child(value)
	return panel
