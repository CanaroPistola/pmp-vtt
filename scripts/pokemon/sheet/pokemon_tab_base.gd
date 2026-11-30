class_name PokemonTabBase
extends MarginContainer
## Base das abas da ficha do Pokémon.
##   bind(p)   -> associa o Pokémon e (re)constrói a aba.
##   _build()  -> cria os controles (uma vez por bind).
##   refresh() -> atualiza valores; abas simples reconstroem tudo aqui.
## Qualquer edição do usuário termina em commit(), que avisa a ficha (sinal `changed`).

signal changed

var pkmn: PokemonInstance

func _init() -> void:
	for side in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 10)

func bind(p: PokemonInstance) -> void:
	pkmn = p
	_clear()
	_build()
	refresh()

func _build() -> void:
	pass

func refresh() -> void:
	pass

## Salva a edição. recalc=true recalcula PV máximo etc. SEM curar quem está com 0 PV
## (PokemonInstance.recalculate() restaura o PV quando ele está em 0).
func commit(recalc: bool = false) -> void:
	if recalc:
		var hp := pkmn.current_hp
		pkmn.recalculate()
		pkmn.current_hp = clampi(hp, 0, pkmn.max_hp)
	pkmn.emit_changed()
	changed.emit()

func _form() -> Dictionary:
	return pkmn.get_form_data()

func _proficiency() -> int:
	return int(Constants.PROFFICIENCY_BONUS.get(pkmn.level, 2))

func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()

## Área rolável com um VBox para abas de conteúdo longo.
func _scroll_root() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	scroll.add_child(root)
	return root

func _signed(value: int) -> String:
	return "%+d" % value
