extends Button
## Anexe a um Button da MainScene (ex.: "Modo Mesa") para abrir a mesa.

const TABLE_SCENE := "res://scenes/table/TableScene.tscn"

func _ready() -> void:
	pressed.connect(func() -> void: get_tree().change_scene_to_file(TABLE_SCENE))
