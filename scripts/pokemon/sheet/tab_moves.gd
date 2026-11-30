class_name TabMoves
extends PokemonTabBase
## Golpes conhecidos, com o MoveSlot da ficha (clicar abre o MovePopup).

const MOVE_SLOT_SCENE := preload("res://scenes/pokemon/move_slot.tscn")

func refresh() -> void:
	_clear()  # os PP mudam fora da aba; reconstruir é barato (no máximo 5 slots)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	add_child(root)

	var max_known := pkmn.get_max_known_moves()
	root.add_child(SheetStyle.make_label("Golpes conhecidos (%d/%d)" % [
			pkmn.known_moves.size(), max_known], 16))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	root.add_child(grid)

	for i in max_known:
		var move: MoveData = null
		if i < pkmn.known_moves.size():
			move = PokemonDB.get_move(pkmn.known_moves[i])
		if move == null:
			var empty := SheetCell.new("— vazio —", true, HORIZONTAL_ALIGNMENT_CENTER, 14)
			empty.custom_minimum_size = Vector2(140, 50)
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(empty)
			continue
		var slot: MoveSlot = MOVE_SLOT_SCENE.instantiate()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(slot)  # primeiro na árvore: o MoveSlot usa @onready
		slot.setup(move, pkmn, pkmn.get_move_current_pp(move.id))

	var restore := Button.new()
	restore.text = "Restaurar todos os PP"
	restore.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	restore.pressed.connect(func() -> void:
		pkmn.restore_all_pp()
		commit())
	root.add_child(restore)
