class_name SheetValuePrompt
extends Popup
## Pequeno prompt para alterar um número (PV, XP...), com a mesma lógica do PV do treinador:
##   "12"  -> define o valor como 12
##   "+5"  -> soma 5 ao valor atual
##   "-5"  -> subtrai 5 do valor atual
##
## Uso:
##   var prompt := SheetValuePrompt.new()
##   add_child(prompt)
##   prompt.submitted.connect(func(text): ...)   # recebe o texto digitado
##   prompt.ask("PV")
##   # e, ao receber o texto:
##   var value = SheetValuePrompt.resolve(text, valor_atual)   # int, ou null se for inválido

signal submitted(text: String)

const PROMPT_SIZE := Vector2i(260, 150)

var _title: Label
var _edit: LineEdit

func _init() -> void:
	visible = false
	size = PROMPT_SIZE
	always_on_top = true
	wrap_controls = false  # o Popup, por padrão, estica a janela ao tamanho mínimo do conteúdo

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title)

	var hint := Label.new()
	hint.text = "Substitua (12), adicione (+5) ou diminua (-5)"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Label com autowrap e largura 0 devolve altura mínima enorme (uma palavra por linha) na
	# primeira vez que é montado: era isso que esticava a janela na vertical.
	hint.custom_minimum_size = Vector2(PROMPT_SIZE.x - 20, 0)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1, 1, 1, 0.7)
	box.add_child(hint)

	_edit = LineEdit.new()
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.text_submitted.connect(_submit)
	box.add_child(_edit)

	var ok := Button.new()
	ok.text = "OK"
	ok.pressed.connect(func() -> void: _submit(_edit.text))
	box.add_child(ok)

## Abre o prompt no centro da janela e põe o foco no campo.
func ask(title_text: String) -> void:
	_title.text = title_text
	_edit.text = ""
	popup_centered(PROMPT_SIZE)
	_edit.grab_focus()

func _submit(text: String) -> void:
	hide()
	_edit.text = ""
	submitted.emit(text)

## Interpreta o texto digitado em relação ao valor atual.
## Devolve o novo valor (int), ou null se o texto estiver vazio/for inválido.
static func resolve(text: String, current: int) -> Variant:
	text = text.strip_edges().replace("−", "-")  # aceita também o sinal de menos tipográfico
	if text.is_empty():
		return null
	var lead := text[0]
	if lead == "+" or lead == "-":
		var amount_str := text.substr(1).strip_edges()
		if not amount_str.is_valid_int():
			return null
		var amount := amount_str.to_int()
		return current + (amount if lead == "+" else -amount)
	if not text.is_valid_int():
		return null
	return text.to_int()
