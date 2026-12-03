class_name TabAttributes
extends PokemonTabBase
## Só o radar de atributos (o mesmo node radar_graph da ficha do treinador).
## Cada título mostra "SIGLA valor (mod)". O atributo que a natureza aumenta aparece
## colorido de um jeito e o que ela diminui de outro. A distribuição de EVs fica no editor.
##
## O radar é criado por código em _make_radar(). Se preferir montá-lo no editor, troque o
## corpo desse método por `return $CaminhoDoRadar` (o refresh só usa set_item_* e set_title_color).

const PokemonRadar := preload("res://scripts/pokemon/sheet/pokemon_radar.gd")

var _radar  # PokemonRadar (sem tipo estático: o script base do addon não tem class_name)

func _build() -> void:
	var holder := CenterContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(holder)
	_radar = _make_radar()
	holder.add_child(_radar)

func _make_radar() -> Control:
	var radar = PokemonRadar.new()
	radar.key_count = Constants.Attribute.size()
	radar.radius = 95.0
	radar.min_value = 0.0
	radar.max_value = 30.0
	radar.step = 1.0
	radar.font_size = 16
	radar.font_color = SheetStyle.TEXT
	radar.background_color = Color(0.374, 0.374, 0.374, 1)
	radar.background_outline_width = 1.0
	radar.graph_color = Color(0.529, 0.82, 1, 1)
	radar.graph_outline_color = Color(0.0, 0.583, 0.825, 1)
	radar.graph_outline_width = 1.0
	radar.show_guides = true
	radar.guide_color = Color(0.0, 0.494, 0.703, 1)
	radar.guide_step = 5.0

	var items: Array[Dictionary] = []
	for attr in Constants.Attribute.values():
		items.append({"title": str(Regions.ATTR_LABELS[attr]), "tooltip": "", "value": 8.0})
	radar.key_items = items
	return radar

func refresh() -> void:
	if _radar == null:
		return
	var base_attrs: Dictionary = _form().get("attributes", {})
	for attr in Constants.Attribute.values():
		var total := pkmn.get_effective_attribute(attr)
		var mod := Constants.get_attribute_modifier(total)
		var base := int(base_attrs.get(attr, 8))
		var label: String = Regions.ATTR_LABELS[attr]
		_radar.set_item_value(attr, float(total))
		_radar.set_item_title(attr, "%s %d (%s)" % [label, total, _signed(mod)])
		_radar.set_item_tooltip(attr, "%s: %d\nBase da espécie: %d\nModificador: %s" % [
				str(AttributePointsPicker.ATTR_NAMES[attr]).capitalize(), total, base, _signed(mod)])

		var color := SheetStyle.TEXT
		if pkmn.nature != -1:
			if Natures.get_plus(pkmn.nature) == attr:
				color = SheetStyle.NATURE_PLUS
			elif Natures.get_minus(pkmn.nature) == attr:
				color = SheetStyle.NATURE_MINUS
		_radar.set_title_color(attr, color)
