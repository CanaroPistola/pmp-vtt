class_name TabAbility
extends PokemonTabBase
## Habilidade (com descrição embaixo, como o campo "Ability" do jogo) e talentos.

## Níveis em que cada slot de talento do Pokémon é liberado (igual a get_max_talents_allowed()).
const TALENT_SLOT_LEVELS := [4, 8, 12, 16, 20]

func refresh() -> void:
	_clear()
	var root := _scroll_root()
	var form := _form()

	# ---------- Habilidade ----------
	root.add_child(SheetStyle.make_label("Habilidade", 16))
	var ability := pkmn.get_ability()
	var hidden := String(form.get("hidden_ability", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	root.add_child(row)
	var head := SheetCell.new("Habilidade", true, HORIZONTAL_ALIGNMENT_CENTER, 14)
	head.custom_minimum_size.x = 130
	row.add_child(head)
	var name_cell := SheetCell.new(
			(ability if not ability.is_empty() else "—") + (" (Oculta)" if ability == hidden and not hidden.is_empty() else ""),
			false, HORIZONTAL_ALIGNMENT_LEFT, 15)
	name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_cell)

	var description := _ability_description(ability)
	var desc_cell := SheetCell.new(
			description if not description.is_empty() else "Sem descrição cadastrada para esta habilidade.",
			false, HORIZONTAL_ALIGNMENT_LEFT, 14)
	desc_cell.label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if description.is_empty():
		desc_cell.set_color(SheetStyle.MUTED)
	root.add_child(desc_cell)

	var others: Array[String] = []
	for a in form.get("abilities", []):
		if String(a) != ability:
			others.append(String(a))
	if not hidden.is_empty() and hidden != ability:
		others.append(hidden + " (oculta)")
	if not others.is_empty():
		var other_label := SheetStyle.make_label("Outras da espécie: " + ", ".join(others), 13, SheetStyle.MUTED)
		other_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		root.add_child(other_label)

	# ---------- Talentos ----------
	root.add_child(HSeparator.new())
	root.add_child(SheetStyle.make_label("Talentos (%d/%d)" % [
			pkmn.talents.size(), pkmn.get_max_talents_allowed()], 16))
	for i in TALENT_SLOT_LEVELS.size():
		root.add_child(_talent_card(i))

## Ainda não há dados de habilidades no projeto (só os nomes). Quando houver, devolva o texto aqui.
func _ability_description(_ability_name: String) -> String:
	return ""

func _talent_card(slot: int) -> Control:
	if pkmn.level < TALENT_SLOT_LEVELS[slot]:
		return SheetCell.new("Slot liberado no nível %d" % TALENT_SLOT_LEVELS[slot], true,
				HORIZONTAL_ALIGNMENT_LEFT, 13)
	if slot >= pkmn.talents.size():
		var free := SheetCell.new("Slot livre", false, HORIZONTAL_ALIGNMENT_LEFT, 14)
		free.set_color(SheetStyle.MUTED)
		return free

	var talent_id: String = pkmn.talents[slot]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",
			SheetStyle.box(SheetStyle.CELL_LIGHT, 4, SheetStyle.PANEL_BORDER, 2, 10, 6))
	var box := VBoxContainer.new()
	card.add_child(box)

	var title := PokemonTalents.get_display_name(talent_id)
	var choice = pkmn.talent_choices.get(talent_id, null)
	if choice is int and choice >= 0 and choice < Regions.ATTR_LABELS.size():
		title += " (%s)" % Regions.ATTR_LABELS[choice]
	box.add_child(SheetStyle.make_label(title, 15))

	var desc := SheetStyle.make_label(PokemonTalents.get_description(talent_id), 13, SheetStyle.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	return card
