class_name Seletor
extends PanelContainer
## Uma linha que troca de valor: nome à esquerda e, à direita, cores, texto com setas ou barra contínua.
## Um foco por linha, com A e D trocando o valor. Cores e barra aceitam o mouse direto.

signal mudou(valor: Variant)
signal pediu_cor ## E numa linha de cores: quem a abriu mostra o ajuste livre

const LADO_DA_COR := 34.0
const PASSOS_DA_BARRA := 50

var valores: Array = []
var indice: int = 0
var _nome: Label
var _texto: Label
var _nomes: Array = []
var _base: Color # o que a cor multiplica no modelo: a amostra mostra o resultado
var _cores: Array[Panel] = []
var _barra: Control
var _tons: Array = [] # cor de cada pedaço da barra; vazio pinta o que já encheu


## Sem `nomes`, cada valor é uma cor "#rrggbb" e aparece como amostra; a última é a cor livre.
static func criar(nome: String, p_valores: Array, atual: Variant, nomes: Array = [], base: Color = Color.WHITE) -> Seletor:
	var s := Seletor.new()
	s.valores = p_valores.duplicate()
	if nomes.is_empty():
		s.valores.append("" if atual in p_valores else atual)
	s.indice = maxi(s.valores.find(atual), 0)
	s._nomes = nomes
	s._base = base
	s._montar(nome)
	return s


## Controle contínuo entre `de` e `ate`. `escrever` recebe o valor e devolve o texto da direita.
static func criar_barra(nome: String, de: float, ate: float, atual: float, escrever: Callable, tons: Array = []) -> Seletor:
	var s := Seletor.new()
	for i in PASSOS_DA_BARRA + 1:
		s.valores.append(snappedf(lerpf(de, ate, float(i) / PASSOS_DA_BARRA), 0.001))
	s.indice = clampi(roundi(inverse_lerp(de, ate, atual) * PASSOS_DA_BARRA), 0, PASSOS_DA_BARRA)
	s._nomes = s.valores.map(escrever)
	s._tons = tons
	s._barra = Control.new()
	s._montar(nome)
	return s


func _montar(nome: String) -> void:
	focus_mode = Control.FOCUS_ALL
	theme_type_variation = "Faixa"
	custom_minimum_size.y = 54.0
	var linha := Tela.linha_em(self, 8)
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nome = Tela.rotulo(linha, nome, "Numero")
	_nome.custom_minimum_size.x = 172.0
	if _barra:
		_barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_barra.mouse_filter = Control.MOUSE_FILTER_PASS # a linha também precisa saber que o mouse chegou
		_barra.draw.connect(_desenhar_barra)
		_barra.gui_input.connect(_arrastar)
		linha.add_child(_barra)
		_texto = Tela.rotulo(linha, "", "Numero")
		_texto.custom_minimum_size.x = 104.0
		_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	elif _nomes.is_empty():
		for i in valores.size():
			_cores.append(_amostra(linha, i))
	else:
		_seta(linha, "‹", -1)
		_texto = Tela.rotulo(linha, "", "Numero")
		_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_seta(linha, "›", 1)
	Tela.seguir_mouse(self)
	focus_entered.connect(_acender.bind(true))
	focus_exited.connect(_acender.bind(false))
	_mostrar()


func eh_cor() -> bool:
	return not _cores.is_empty()


func _acender(aceso: bool) -> void:
	if not aceso:
		_nome.remove_theme_color_override("font_color")
		remove_theme_stylebox_override("panel")
		return
	var holo := get_theme_color("holo", "Cores")
	_nome.add_theme_color_override("font_color", holo)
	var caixa: StyleBoxFlat = get_theme_stylebox("panel").duplicate()
	caixa.set_border_width_all(2)
	caixa.border_color = holo
	add_theme_stylebox_override("panel", caixa)


func _seta(pai: Control, texto: String, passo: int) -> void:
	var b := Tela.botao(pai, texto, andar.bind(passo))
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for estado in ["normal", "hover", "pressed"]: # a margem do botão comum não cabe na linha
		var caixa: StyleBox = b.get_theme_stylebox(estado).duplicate()
		caixa.content_margin_top = 0.0
		caixa.content_margin_bottom = 0.0
		b.add_theme_stylebox_override(estado, caixa)


func _amostra(pai: Control, i: int) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(LADO_DA_COR, LADO_DA_COR)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pai.add_child(p)
	if i == valores.size() - 1:
		var mais := Tela.rotulo(p, "+", "Numero")
		mais.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mais.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mais.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.gui_input.connect(func(evento: InputEvent) -> void:
		if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			andar(i - indice)
			if i == valores.size() - 1:
				pediu_cor.emit())
	return p


func _arrastar(evento: InputEvent) -> void:
	if evento is InputEventMouse and evento.button_mask & MOUSE_BUTTON_MASK_LEFT:
		grab_focus()
		var alvo := clampi(roundi(evento.position.x / _barra.size.x * PASSOS_DA_BARRA), 0, PASSOS_DA_BARRA)
		if alvo != indice:
			andar(alvo - indice)


func andar(passo: int) -> void:
	var novo := clampi(indice + passo, 0, PASSOS_DA_BARRA) if _barra else posmod(indice + passo, valores.size())
	if eh_cor() and valores[novo] is String and valores[novo] == "":
		valores[novo] = valores[indice] # a cor livre parte da que estava
	indice = novo
	_mostrar()
	Tela.som("menu_mover")
	mudou.emit(valores[indice])


## A cor ajustada à mão, que passa a ser a última amostra.
func definir_cor(cor: Color) -> void:
	indice = valores.size() - 1
	valores[indice] = "#" + cor.to_html(false)
	_mostrar()
	mudou.emit(valores[indice])


## Troca os tons da barra sem refazer a linha.
func pintar(tons: Array) -> void:
	_tons = tons
	_barra.queue_redraw()


func _mostrar() -> void:
	if _texto:
		_texto.text = _nomes[indice]
	if _barra:
		_barra.queue_redraw()
	for i in _cores.size():
		var vazia := String(valores[i]) == ""
		var caixa := StyleBoxFlat.new()
		caixa.bg_color = get_theme_color("tinta", "Cores") if vazia else Color(String(valores[i])) * _base
		caixa.corner_radius_top_right = 8
		caixa.corner_radius_bottom_left = 8
		caixa.corner_detail = 1
		caixa.set_border_width_all(1) # sem ela, o preto some no painel
		caixa.border_color = Color(get_theme_color("fraco", "Cores"), 0.6)
		if i == indice: # a amostra escolhida ganha moldura por fora, sem tapar a cor
			caixa.set_border_width_all(3)
			caixa.border_color = get_theme_color("texto", "Cores")
			caixa.set_expand_margin_all(4.0)
		_cores[i].add_theme_stylebox_override("panel", caixa)
		if i == _cores.size() - 1:
			_cores[i].get_child(0).visible = vazia


func _desenhar_barra() -> void:
	var holo := get_theme_color("holo", "Cores")
	var pedacos := _tons.size() if _tons else 25
	var largo := _barra.size.x / pedacos
	var meio := _barra.size.y / 2.0
	var parte := float(indice) / PASSOS_DA_BARRA
	for i in pedacos:
		var cor: Color = _tons[i] if _tons else (holo if (i + 0.5) / pedacos <= parte else Color(get_theme_color("fraco", "Cores"), 0.25))
		_barra.draw_rect(Rect2(i * largo + 1.0, meio - 6.0, largo - 2.0, 12.0), cor)
	var x := clampf(parte * _barra.size.x, 3.0, _barra.size.x - 3.0)
	_barra.draw_rect(Rect2(x - 5.0, meio - 15.0, 10.0, 30.0), get_theme_color("tinta", "Cores"))
	_barra.draw_rect(Rect2(x - 3.0, meio - 13.0, 6.0, 26.0), get_theme_color("texto", "Cores"))


func _gui_input(evento: InputEvent) -> void:
	for par: Array in [["ui_left", -1], ["ui_right", 1]]:
		if evento.is_action_pressed(par[0], true):
			accept_event()
			andar(par[1])
	if eh_cor() and evento.is_action_pressed("ui_accept"):
		accept_event()
		pediu_cor.emit()
