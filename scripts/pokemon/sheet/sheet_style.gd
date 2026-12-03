class_name SheetStyle
extends RefCounted
## Paleta e helpers de estilo da ficha do Pokémon.
## Tema ESCURO, para combinar com o resto do projeto (ficha do treinador, picker de Pokémon).

const TYPE_ASSET_DIR := "res://assets/types/"  # <nome em inglês minúsculo>.png

const BG := Color("#1E1F22")           # fundo da janela
const PANEL := Color("#2A2C31")        # painel esquerdo e moldura das abas
const PANEL_BORDER := Color("#4A4D55")
const PANEL_INSET := Color("#212327")  # retrato e barras de título
const ACCENT := Color("#4FB3E8")       # mesmo azul do radar / pontos bônus
const ACCENT_DARK := Color("#1F6E99")
const CELL_DARK := Color("#3A3D44")    # células de rótulo
const CELL_LIGHT := Color("#17181B")   # células de valor
const TEXT := Color("#E4E6EA")
const MUTED := Color("#8E939C")
const WARN := Color("#F0B040")         # ex.: EVs sobrando
const NATURE_PLUS := Color("#FF9C8A")  # atributo que sobe com a natureza (sobre célula de rótulo)
const NATURE_MINUS := Color("#9CC4FF") # atributo que desce
const HP_GOOD := Color("#38C850")
const HP_MID := Color("#E8C830")
const HP_LOW := Color("#E04030")
const XP_FILL := Color("#4FB3E8")
const BAR_BG := Color("#0F1012")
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

static func make_label(text: String, font_size: int = 15, color: Color = TEXT,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

## Imagem do tipo (assets/types/<tipo em inglês, minúsculo>.png). Se o arquivo não existir,
## cai numa etiqueta colorida com o nome em português.
static func type_badge(type: int, size: Vector2 = Vector2(84, 28)) -> Control:
	var keys := Constants.PokemonType.keys()
	if type >= 0 and type < keys.size():
		var path := TYPE_ASSET_DIR + String(keys[type]).to_lower() + ".png"
		if ResourceLoader.exists(path):
			var rect := TextureRect.new()
			rect.texture = load(path)
			rect.custom_minimum_size = size
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.mouse_filter = Control.MOUSE_FILTER_STOP  # precisa disso para o tooltip
			rect.tooltip_text = str(MovePopup.TYPE_NAMES.get(type, ""))
			return rect
	return _type_chip(type)

static func _type_chip(type: int) -> PanelContainer:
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

## ProgressBar de duas cores (fundo escuro + preenchimento) no estilo da ficha.
static func make_bar(fill: Color, height: float = 18.0) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.add_theme_stylebox_override("background", box(BAR_BG, 4, PANEL_BORDER, 1, 0, 0))
	bar.add_theme_stylebox_override("fill", box(fill, 4, Color.TRANSPARENT, 0, 0, 0))
	return bar
