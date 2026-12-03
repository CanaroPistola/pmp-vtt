class_name TabSkills
extends PokemonTabBase
## Perícias (as da espécie + as treinadas na edição da ficha) e salvaguardas.
## Perícia = mod. do atributo (+ bônus de proficiência se treinada).
## Salvaguarda = mod. do atributo (+/-1 da lealdade); o JSON das espécies não traz proficiência em salvaguardas.
## Lealdade +3: uma perícia especialista (proficiência dobrada, marcada com ★).

func refresh() -> void:
	_clear()
	var root := _scroll_root()
	var prof := _proficiency()
	var trained: Array = pkmn.get_trained_skills()
	var expert := pkmn.get_expert_skill()
	var save_bonus := pkmn.get_loyalty_save_bonus()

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
		var is_expert: bool = skill == expert
		var bonus := pkmn.get_attribute_modifier(attr) + ((prof * (2 if is_expert else 1)) if is_trained else 0)
		grid.add_child(_skill_row(String(details["name"]), str(Regions.ATTR_LABELS[attr]), bonus, is_trained, is_expert))

	root.add_child(HSeparator.new())
	var saves_title := SheetStyle.make_label("Salvaguardas", 16)
	saves_title.tooltip_text = "Modificador do atributo + bônus/penalidade de lealdade (%s)." % _signed(save_bonus)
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
		var value := SheetCell.new(_signed(pkmn.get_attribute_modifier(attr) + save_bonus), false)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(value)
		saves.add_child(cell)

func _skill_row(skill_name: String, attr_label: String, bonus: int, is_trained: bool, is_expert: bool = false) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", SheetStyle.box(
			SheetStyle.CELL_DARK if is_trained else SheetStyle.CELL_LIGHT, 3,
			SheetStyle.ACCENT if is_trained else Color.TRANSPARENT, 2, 8, 3))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	row.add_child(SheetStyle.make_label("★" if is_expert else ("●" if is_trained else "○"), 14,
			SheetStyle.ACCENT if is_trained else SheetStyle.MUTED))
	panel.tooltip_text = "Especialista (proficiência dobrada)" if is_expert else ""
	var name_label := SheetStyle.make_label(skill_name, 14,
			SheetStyle.TEXT if is_trained else SheetStyle.MUTED)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(SheetStyle.make_label(attr_label, 11, SheetStyle.MUTED))
	var value := SheetStyle.make_label(_signed(bonus), 15, SheetStyle.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	value.custom_minimum_size.x = 34
	row.add_child(value)
	return panel
