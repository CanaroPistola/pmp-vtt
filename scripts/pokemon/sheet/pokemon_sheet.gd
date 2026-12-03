class_name PokemonSheet
extends Window
## Ficha do Pokémon no estilo da tela de resumo dos jogos.
## Esquerda (sempre visível): nome, sexo, nível, retrato, tipos, PV, XP, CA e item.
## Direita (abas): Atributos, Golpes, Habilidade e Talentos, Perícias, Info.
##
## Uso (a janela precisa estar na árvore antes do open):
##   var sheet := PokemonSheet.new()
##   add_child(sheet)
##   sheet.changed.connect(data.emit_changed)   # salva e atualiza a ficha do treinador
##   sheet.open(pokemon_instance)

signal changed

const ITEM_PICKER := preload("res://scenes/trainer_sheet/item_picker_popup.tscn")
const EDIT_POPUP := preload("res://scripts/pokemon/sheet/pokemon_edit_popup.gd")
const TAB_TITLES := ["Atributos", "Golpes", "Hab. e Talentos", "Perícias", "Info"]

var pkmn: PokemonInstance

var _summary: PokemonSummary
var _tabs: TabContainer
var _tab_nodes: Array[PokemonTabBase] = []
var _item_picker: Window
var _editor: PokemonEditPopup

func _init() -> void:
	title = "Ficha do Pokémon"
	size = Vector2i(800, 590)
	unresizable = true
	visible = false  # uma Window filha aparece sozinha se não for escondida
	close_requested.connect(hide)

func _ready() -> void:
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_theme_stylebox_override("panel", SheetStyle.box(SheetStyle.BG, 0, Color.TRANSPARENT, 0, 0, 0))
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	background.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	margin.add_child(row)

	_summary = PokemonSummary.new()
	_summary.changed.connect(_on_changed)
	_summary.item_requested.connect(func() -> void: _item_picker.open())
	_summary.edit_requested.connect(func() -> void: _editor.open_for(pkmn))
	row.add_child(_summary)

	_tabs = _build_tabs()
	row.add_child(_tabs)

	_item_picker = ITEM_PICKER.instantiate()
	add_child(_item_picker)
	_item_picker.hide()
	_item_picker.item_chosen.connect(_on_item_chosen)

	_editor = EDIT_POPUP.new()
	add_child(_editor)
	_editor.hide()
	_editor.saved.connect(_on_edit_saved)

func _build_tabs() -> TabContainer:
	var tabs := TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_tabs(tabs)
	var tab_classes := [TabAttributes, TabMoves, TabAbility, TabSkills, TabInfo]
	for i in tab_classes.size():
		var tab: PokemonTabBase = tab_classes[i].new()
		tab.changed.connect(_on_changed)
		tabs.add_child(tab)
		tabs.set_tab_title(i, TAB_TITLES[i])  # o nome do nó não aceita ponto
		_tab_nodes.append(tab)
	tabs.tab_changed.connect(func(index: int) -> void: _tab_nodes[index].refresh())
	return tabs

## Moldura escura com abas arredondadas e destaque azul na aba ativa.
func _style_tabs(tabs: TabContainer) -> void:
	tabs.add_theme_stylebox_override("panel",
			SheetStyle.box(SheetStyle.PANEL, 8, SheetStyle.PANEL_BORDER, 3, 6, 6))
	var selected := SheetStyle.box(SheetStyle.PANEL, 8, SheetStyle.ACCENT, 3, 14, 6)
	var normal := SheetStyle.box(SheetStyle.PANEL_INSET, 8, SheetStyle.PANEL_BORDER, 2, 14, 6)
	var hovered := SheetStyle.box(Color("#2F3238"), 8, SheetStyle.ACCENT_DARK, 2, 14, 6)
	for style in [selected, normal, hovered]:
		style.corner_radius_bottom_left = 0
		style.corner_radius_bottom_right = 0
	tabs.add_theme_stylebox_override("tab_selected", selected)
	tabs.add_theme_stylebox_override("tab_unselected", normal)
	tabs.add_theme_stylebox_override("tab_hovered", hovered)
	tabs.add_theme_color_override("font_selected_color", SheetStyle.ACCENT)
	tabs.add_theme_color_override("font_unselected_color", SheetStyle.MUTED)
	tabs.add_theme_color_override("font_hovered_color", SheetStyle.TEXT)
	tabs.add_theme_font_size_override("font_size", 15)

func open(p: PokemonInstance) -> void:
	pkmn = p
	title = "Ficha do Pokémon — %s" % p.get_display_name()
	_summary.bind(p)
	for tab in _tab_nodes:
		tab.bind(p)
	_tabs.current_tab = 0
	popup_centered()

func _on_changed() -> void:
	title = "Ficha do Pokémon — %s" % pkmn.get_display_name()
	_summary.refresh()
	for tab in _tab_nodes:
		tab.refresh()
	changed.emit()

func _on_item_chosen(id: String, _quantity: int) -> void:
	pkmn.held_item = id
	pkmn.emit_changed()
	_on_changed()

## Resultado do editor: aplica no Pokémon e atualiza tudo.
func _on_edit_saved(edited: PokemonInstance) -> void:
	pkmn.apply_build(edited)
	pkmn.emit_changed()
	_on_changed()
