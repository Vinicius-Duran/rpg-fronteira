class_name Seletor
extends PanelContainer
## Uma linha que troca de valor: nome à esquerda, cores ou texto com setas à direita. Um foco por linha,
## com A e D trocando o valor. As cores aceitam clique direto.

signal mudou(valor: Variant)

const LADO_DA_COR := 38.0

var valores: Array = []
var indice: int = 0
var _nome: Label
var _texto: Label
var _nomes: Array = []
var _base: Color # o que a cor multiplica no modelo: a amostra mostra o resultado
var _cores: Array[Panel] = []


## Sem `nomes`, cada valor é uma cor "#rrggbb" e aparece como amostra.
static func criar(nome: String, p_valores: Array, atual: Variant, nomes: Array = [], base: Color = Color.WHITE) -> Seletor:
	var s := Seletor.new()
	s.valores = p_valores
	s.indice = maxi(p_valores.find(atual), 0)
	s._nomes = nomes
	s._base = base
	s._montar(nome)
	return s


func _montar(nome: String) -> void:
	focus_mode = Control.FOCUS_ALL
	theme_type_variation = "Faixa"
	custom_minimum_size.y = 66.0
	var linha := Tela.linha_em(self, 10)
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nome = Tela.rotulo(linha, nome, "Numero")
	_nome.custom_minimum_size.x = 130.0
	if _nomes.is_empty():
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


func _amostra(pai: Control, i: int) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(LADO_DA_COR, LADO_DA_COR)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pai.add_child(p)
	p.gui_input.connect(func(evento: InputEvent) -> void:
		if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			andar(i - indice))
	return p


func andar(passo: int) -> void:
	indice = posmod(indice + passo, valores.size())
	_mostrar()
	Tela.som("menu_mover")
	mudou.emit(valores[indice])


func _mostrar() -> void:
	if _texto:
		_texto.text = _nomes[indice]
	for i in _cores.size():
		var caixa := StyleBoxFlat.new()
		caixa.bg_color = Color(String(valores[i])) * _base
		caixa.corner_radius_top_right = 8
		caixa.corner_radius_bottom_left = 8
		caixa.corner_detail = 1
		caixa.set_border_width_all(1) # sem ela, o preto some no painel
		caixa.border_color = Color(get_theme_color("fraco", "Cores"), 0.6)
		if i == indice: # a amostra escolhida ganha moldura por fora, sem tapar a cor
			caixa.set_border_width_all(3)
			caixa.border_color = get_theme_color("texto", "Cores")
			caixa.set_expand_margin_all(5.0)
		_cores[i].add_theme_stylebox_override("panel", caixa)


func _gui_input(evento: InputEvent) -> void:
	for par: Array in [["ui_left", -1], ["ui_right", 1]]:
		if evento.is_action_pressed(par[0], true):
			accept_event()
			andar(par[1])
