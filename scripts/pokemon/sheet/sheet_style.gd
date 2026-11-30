class_name SheetStyle
extends RefCounted
## Paleta e helpers de estilo da ficha do Pokémon (visual da tela de resumo dos jogos).
## O projeto usa tema escuro; aqui TODO texto sobre fundo claro recebe cor explícita.

const BG := Color("#C9D6D8")          # fundo da janela
const PANEL := Color("#E6ECEF")       # painel esquerdo
const PANEL_BORDER := Color("#586878")
const GREEN := Color("#48C868")       # moldura das abas
const GREEN_DARK := Color("#2E8B4A")
const CELL_DARK := Color("#6B7F99")   # células de rótulo
const CELL_LIGHT := Color("#EEEEEE")  # células de valor
const TEXT_DARK := Color("#2B2B2B")
const TEXT_LIGHT := Color.WHITE
const MUTED := Color("#6C7783")
const NATURE_PLUS := Color("#FF9C8A")   # atributo que sobe com a natureza (sobre célula escura)
const NATURE_MINUS := Color("#9CC4FF")  # atributo que desce
const HP_GOOD := Color("#38C850")
const HP_MID := Color("#E8C830")
const HP_LOW := Color("#E04030")
const MALE := Color("#4A90E2")
const FEMALE := Color("#E25B9A")

static func box(bg: Color, radius: int = 6, border: Color = Color.TRANSPARENT,
		border_width: int = 2, margin_h: int = 8, margin_v: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	if border.a > 0.0 and border_width > 0:
		style.border_color = border
		style.set_border_width_all(border_width)
	return style

static func make_label(text: String, font_size: int = 15, color: Color = TEXT_DARK,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

## Etiqueta colorida de tipo (mesmas cores e nomes do MoveSlot / MovePopup).
static func type_chip(type: int) -> PanelContainer:
	var chip := PanelContainer.new()
	var color: Color = MoveSlot.TYPE_COLORS.get(type, Color.GRAY)
	chip.add_theme_stylebox_override("panel", box(color.lightened(0.1), 10, color.darkened(0.4), 2, 12, 2))
	chip.add_child(make_label(str(MovePopup.TYPE_NAMES.get(type, "?")), 13, Color(0.1, 0.1, 0.1),
			HORIZONTAL_ALIGNMENT_CENTER))
	return chip

## Botão pequeno (− / +) para as linhas de tabela.
static func small_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(26, 26)
	btn.add_theme_font_size_override("font_size", 15)
	return btn
