class_name SheetCell
extends PanelContainer
## Célula de tabela da ficha: escura (rótulo) ou clara (valor), com um Label dentro.

var label: Label

func _init(text: String = "", dark: bool = false,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, font_size: int = 15) -> void:
	add_theme_stylebox_override("panel", SheetStyle.box(
			SheetStyle.CELL_DARK if dark else SheetStyle.CELL_LIGHT, 3, Color.TRANSPARENT, 0, 8, 3))
	label = SheetStyle.make_label(text, font_size,
			SheetStyle.TEXT_LIGHT if dark else SheetStyle.TEXT_DARK, align)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(label)

func set_text(value: String) -> void:
	label.text = value

func set_color(color: Color) -> void:
	label.add_theme_color_override("font_color", color)
