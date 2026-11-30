class_name TabInfo
extends PokemonTabBase
## Informações da espécie e do indivíduo: tipos, tamanho, movimento, sentidos, evolução...

const MOVEMENT_NAMES := {
	Constants.Movement.WALKING: "Caminhada", Constants.Movement.SWIMMING: "Natação",
	Constants.Movement.CLIMBING: "Escalada", Constants.Movement.FLYING: "Voo",
	Constants.Movement.DIGGING: "Escavação",
}
const SENSE_NAMES := {
	Constants.Senses.DARK: "Visão no Escuro", Constants.Senses.SEISMIC: "Sentido Sísmico",
	Constants.Senses.TRUE: "Visão Verdadeira", Constants.Senses.SONAR: "Sonar",
}

func refresh() -> void:
	_clear()
	var root := _scroll_root()
	var sp := pkmn.get_species()
	if sp == null:
		root.add_child(SheetStyle.make_label("Espécie não encontrada: " + pkmn.species_id, 15))
		return
	var form := _form()

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	root.add_child(grid)

	_row(grid, "Espécie", "%s  (#%03d)" % [sp.display_name, sp.dex_number])

	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	for type in form.get("types", sp.types):
		chips.add_child(SheetStyle.type_chip(type))
	_row(grid, "Tipos", chips)

	_row(grid, "Natureza", Natures.get_display_name(pkmn.nature) if pkmn.nature != -1 else "—")
	_row(grid, "Tamanho", _size_text(form))
	_row(grid, "ND (SR)", str(form.get("sr", "")) if str(form.get("sr", "")) != "" else "—")
	_row(grid, "Dados de vida", "%d%s" % [pkmn.level, form.get("hit_dice", "d6")])
	_row(grid, "Bônus de STAB", _signed(pkmn.stab))
	_row(grid, "Movimento", _movement_text(form))
	_row(grid, "Sentidos", _senses_text(form))
	_row(grid, "Sexo na espécie", _gender_ratio_text(sp))
	_row(grid, "Nível de captura", "%d  (mínimo da espécie: %d)" % [pkmn.capture_level, int(form.get("min_level", 1))])
	_row(grid, "Evolução", _evolution_text(sp))
	_row(grid, "Grupo de ovo", ", ".join(sp.egg_groups) if not sp.egg_groups.is_empty() else "—")

func _row(grid: GridContainer, label_text: String, value) -> void:
	var head := SheetCell.new(label_text, true, HORIZONTAL_ALIGNMENT_LEFT, 14)
	head.custom_minimum_size = Vector2(150, 32)
	grid.add_child(head)
	if value is Control:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel",
				SheetStyle.box(SheetStyle.CELL_LIGHT, 3, Color.TRANSPARENT, 0, 8, 3))
		cell.add_child(value)
		grid.add_child(cell)
	else:
		var cell := SheetCell.new(str(value), false, HORIZONTAL_ALIGNMENT_LEFT, 14)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grid.add_child(cell)

func _meters(value: float) -> String:
	return ("%.1f" % value).replace(".", ",") + " m"

func _size_text(form: Dictionary) -> String:
	var category := String(form.get("size_category", ""))
	var meters := float(form.get("size_meters", 0.0))
	if category.is_empty() and meters <= 0.0:
		return "—"
	return "%s (%s)" % [category, _meters(meters)]

func _movement_text(form: Dictionary) -> String:
	var parts: Array[String] = []
	var movement: Dictionary = form.get("movement", {})
	for kind in movement:
		if float(movement[kind]) > 0.0:
			parts.append("%s %s" % [MOVEMENT_NAMES.get(kind, "?"), _meters(float(movement[kind]))])
	return ", ".join(parts) if not parts.is_empty() else "—"

func _senses_text(form: Dictionary) -> String:
	var parts: Array[String] = []
	for sense in form.get("senses", []):
		var text := str(SENSE_NAMES.get(sense.get("type", -1), "?"))
		if float(sense.get("range_m", 0.0)) > 0.0:
			text += " " + _meters(float(sense["range_m"]))
		parts.append(text)
	return ", ".join(parts) if not parts.is_empty() else "—"

func _gender_ratio_text(sp: PokemonSpecies) -> String:
	if sp.gender_male_pct <= 0 and sp.gender_female_pct <= 0:
		return "Sem sexo"
	return "♂ %d%%  /  ♀ %d%%" % [sp.gender_male_pct, sp.gender_female_pct]

func _evolution_text(sp: PokemonSpecies) -> String:
	if sp.evolves_to.is_empty():
		return "Estágio final" if sp.evolution_stage > 0 else "—"
	var names: Array[String] = []
	for id in sp.evolves_to:
		var target := PokemonDB.get_species(id)
		names.append(target.display_name if target else id)
	var text := ", ".join(names)
	if sp.evolution_level > 0:
		text += "  (Nv. %d)" % sp.evolution_level
	return text
