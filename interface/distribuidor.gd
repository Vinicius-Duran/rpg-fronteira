class_name Distribuidor
extends HBoxContainer
## Distribui os pontos de atributo: uma linha por atributo e, ao lado, o que cada escolha muda. Mexe
## numa cópia e só grava em `Partida.pontos` no `confirmar()`. Serve à ficha e ao passo de atributos da
## criação, onde a partida é provisória.

signal mudou(pontos: Dictionary)

const LARGURA_VALORES := 440.0
const CORES := {"vida": "vida", "energia": "energia", "folego": "folego"} # as outras usam a do holograma
const INTEIROS := ["vida", "energia", "folego"]
const PORCENTO := ["habilidade", "velocidade", "sorte", "defesa"]
const RESERVA := 100.0 # energia e fôlego do herói antes dos atributos, como em atores/jogador.gd

## Falso esconde a coluna da direita, para quem já mostra os valores em outro lugar.
var mostra_valores: bool = true

var _textos: Dictionary = Conversa.TEXTOS.ficha
var _regra: Dictionary = Personagem.DADOS.pontos
var _partida: Partida
var _pontos: Dictionary = {}
var _livres: int = 0
var _refaz: bool = false
var _focado: String = ""
var _linhas: Dictionary = {} # id -> Linha
var _numero_livres: Label
var _texto_livres: Label
var _nome: Label
var _descricao: Label
var _efeito: Label
var _radar: Radar
var _titulos: Array[Label] = [] # "Novo" e "Muda", que só aparecem quando há o que comparar
var _valores: Dictionary = {} # chave -> [nome, agora, novo, diferença]


## `refaz` deixa tirar também o que já estava confirmado: na criação, voltar ao passo não prende a
## escolha. Com o herói pronto, só a pousada devolve.
func montar(partida: Partida, refaz: bool = false) -> void:
	_partida = partida
	_refaz = refaz
	_pontos = partida.pontos.duplicate()
	Tela.esvaziar(self)
	_linhas.clear()
	_valores.clear()
	add_theme_constant_override("separation", 32)
	_montar_linhas()
	if mostra_valores:
		_montar_valores()
	_atualizar()
	_focar(_linhas.keys()[0])


## Grava as escolhas na partida. Falso se não havia nada novo.
func confirmar() -> bool:
	if not tem_mudanca():
		return false
	_partida.pontos = {}
	for id: String in _pontos:
		if _pontos[id] > 0:
			_partida.gastar_ponto(id, _pontos[id])
	_pontos = _partida.pontos.duplicate()
	_atualizar()
	return true


func desfazer() -> void:
	_pontos = _partida.pontos.duplicate()
	_atualizar()
	mudou.emit(_pontos)


func tem_mudanca() -> bool:
	return _linhas.keys().any(func(id: String) -> bool: return _gastos(id) != int(_partida.pontos.get(id, 0)))


func livres() -> int:
	return _livres


## Leva o atributo até `quantos`, ou o mais perto que der. Falso se não saiu do lugar.
func definir(id: String, quantos: int) -> bool:
	var novo := clampi(quantos, _piso(id), _teto(id))
	if novo == _gastos(id):
		return false
	_pontos[id] = novo
	_atualizar()
	mudou.emit(_pontos)
	return true


func focar() -> void:
	(_linhas.values()[0] as Control).grab_focus()


## O que o herói tem com estes pontos, nas unidades da ficha.
static func valores(partida: Partida, pontos: Dictionary) -> Dictionary:
	var a := Personagem.atributos(partida.personagem, pontos)
	var nivel := partida.progressao.nivel
	return {
		"vida": roundf(Progressao.vida_max(nivel) * float(a.vida)),
		"energia": roundf(RESERVA * float(a.energia)),
		"folego": roundf(RESERVA * float(a.folego)),
		"dano": Combate.dano(partida.inventario.dano_da_espada(Loja.ITENS), nivel, 1.0) * float(a.dano),
		"habilidade": 100.0 * float(a.habilidade),
		"velocidade": 100.0 * float(a.velocidade) * Armadura.velocidade(partida.armaduras),
		"sorte": 100.0 * float(a.sorte),
		"defesa": 100.0 * Armadura.recebido(partida.armaduras, float(a.defesa)),
	}


static func numero(valor: float, casas: int = 1) -> String:
	return String.num(snappedf(valor, 0.1 if casas else 1.0), casas).trim_suffix(".0").replace(".", ",")


func _gastos(id: String) -> int:
	return int(_pontos.get(id, 0))


func _piso(id: String) -> int:
	return 0 if _refaz else int(_partida.pontos.get(id, 0))


func _teto(id: String) -> int:
	return maxi(mini(int(_regra.maximo), _gastos(id) + _livres), _gastos(id))


# --- Linhas ---

func _montar_linhas() -> void:
	var coluna := Tela.coluna_em(self, 6)
	coluna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var topo := Tela.linha_em(coluna, 14)
	_numero_livres = Tela.rotulo(topo, "", "Titulo")
	_texto_livres = Tela.rotulo(topo, "", "Subtitulo")
	_texto_livres.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var arma := Personagem.arma(_partida.personagem)
	for id: String in _regra.atributos:
		if _linhas.size() % 3 == 0: # em trios, para o olho não se perder entre nove linhas iguais
			coluna.add_spacer(false).custom_minimum_size.y = 4.0
			coluna.get_child(-1).size_flags_vertical = Control.SIZE_FILL
		var linha := Linha.new()
		linha.dono = self
		linha.id = id
		linha.cor = get_theme_color(CORES.get(id, "holo"), "Cores")
		if Personagem.DADOS.atributo_da_arma[arma] == id:
			linha.nota = _textos.sua_arma
		linha.size_flags_vertical = Control.SIZE_EXPAND_FILL # a altura que sobra é delas
		linha.focus_entered.connect(_focar.bind(id))
		coluna.add_child(linha)
		Tela.seguir_mouse(linha)
		_linhas[id] = linha
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	coluna.add_spacer(false).custom_minimum_size.y = 4.0
	coluna.get_child(-1).size_flags_vertical = Control.SIZE_FILL
	coluna.add_child(faixa)
	var texto := Tela.coluna_em(faixa, 2)
	var cabeca := Tela.linha_em(texto, 16)
	_nome = Tela.rotulo(cabeca, "", "Numero")
	Tela.vao(cabeca)
	_efeito = Tela.rotulo(cabeca, "", "Rotulo")
	_descricao = Tela.paragrafo(texto, "", "Fraco", 0.0)
	_descricao.custom_minimum_size.y = 54.0 # duas linhas: a faixa não pula de um atributo para outro


func _focar(id: String) -> void:
	_focado = id
	var def: Dictionary = _regra.atributos[id]
	_nome.text = def.nome
	_descricao.text = def.texto
	_efeito.text = _textos.por_ponto % _efeito_por_ponto(id)
	for chave: String in _valores:
		_valores[chave][0].add_theme_color_override("font_color", get_theme_color("holo" if def.efeito.has(chave) else "fraco", "Cores"))


## Pergunta às regras, em vez de repetir a conta: assim o terço de quem não é o atributo da arma já vem.
func _efeito_por_ponto(id: String) -> String:
	var com := Personagem.atributos(_partida.personagem, {id: 1})
	var sem := Personagem.atributos(_partida.personagem)
	var partes: Array[String] = []
	for chave: String in _regra.atributos[id].efeito:
		var ganho: float = com[chave] - sem[chave] if chave == "sorte" else com[chave] / sem[chave] - 1.0
		partes.append("%s +%s%%" % [_textos.valores[chave].to_lower(), String.num(ganho * 100.0, 2).replace(".", ",")])
	return ", ".join(partes)


# --- Valores ---

func _montar_valores() -> void:
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	faixa.custom_minimum_size.x = LARGURA_VALORES
	faixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	faixa.size_flags_stretch_ratio = 0.7
	add_child(faixa)
	var coluna := Tela.coluna_em(faixa, 10)
	_radar = Radar.new()
	_radar.nomes = _textos.valores
	_radar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_radar.custom_minimum_size.y = 270.0
	coluna.add_child(_radar)
	var grade := GridContainer.new()
	grade.columns = 4
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 6)
	coluna.add_child(grade)
	for titulo: String in ["", _textos.agora, _textos.novo, _textos.diferenca]:
		_coluna_de_valor(Tela.rotulo(grade, titulo, "Rotulo"), titulo == "")
	_titulos.assign(grade.get_children().slice(2))
	for chave: String in _textos.valores:
		var linha: Array[Label] = [Tela.rotulo(grade, _textos.dano_recebido if chave == "defesa" else _textos.valores[chave], "Fraco")]
		for tipo: String in ["Numero", "Subtitulo", "Ouro"]:
			linha.append(Tela.rotulo(grade, "", tipo))
		linha[2].add_theme_color_override("font_color", get_theme_color("ouro", "Cores"))
		for i in 4:
			_coluna_de_valor(linha[i], i == 0)
		_valores[chave] = linha


func _coluna_de_valor(r: Label, nome: bool) -> void:
	r.custom_minimum_size.x = 116.0 if nome else 86.0
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.size_flags_vertical = Control.SIZE_FILL
	if nome:
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _atualizar() -> void:
	_livres = _partida.pontos_atributo_livres() + _soma(_partida.pontos) - _soma(_pontos)
	_numero_livres.text = str(_livres)
	_numero_livres.add_theme_color_override("font_color", get_theme_color("ouro" if _livres > 0 else "fraco", "Cores"))
	_texto_livres.text = _textos.livre if _livres == 1 else _textos.livres
	_texto_livres.add_theme_color_override("font_color", get_theme_color("texto" if _livres > 0 else "fraco", "Cores"))
	for id: String in _linhas:
		_linhas[id].mostrar(int(_partida.pontos.get(id, 0)), _gastos(id), _piso(id), _teto(id), int(_regra.maximo))
	if not mostra_valores:
		return
	for titulo in _titulos:
		titulo.modulate.a = 1.0 if tem_mudanca() else 0.0
	var agora := valores(_partida, _partida.pontos)
	var novo := valores(_partida, _pontos)
	for chave: String in _valores:
		var casas := 0 if chave in INTEIROS else 1
		var fim := "%" if chave in PORCENTO else ""
		var diferenca := snappedf(novo[chave], 0.1) - snappedf(agora[chave], 0.1)
		var muda := absf(diferenca) > 0.01
		var linha: Array = _valores[chave]
		linha[1].text = numero(agora[chave], casas) + fim
		linha[1].add_theme_color_override("font_color", get_theme_color("fraco" if muda else "texto", "Cores"))
		linha[2].text = numero(novo[chave], casas) + fim if muda else ""
		linha[3].text = ("+" if diferenca > 0.0 else "") + numero(diferenca, casas) + fim if muda else ""
	_radar.mostrar(Personagem.atributos(_partida.personagem, _partida.pontos), Personagem.atributos(_partida.personagem, _pontos))


static func _soma(pontos: Dictionary) -> int:
	return pontos.values().reduce(func(a: int, b: int) -> int: return a + b, 0)


# --- Peças ---

static func _cortado(r: Rect2, corte: float) -> PackedVector2Array:
	return [r.position, Vector2(r.end.x - corte, r.position.y), Vector2(r.end.x, r.position.y + corte), r.end, Vector2(r.position.x + corte, r.end.y), Vector2(r.position.x, r.end.y - corte)]


## Um atributo: sigla, nome, barra de 30 segmentos, valor e os botões de tirar e pôr. No teclado, os
## lados mudam o valor; no mouse, os botões (segurar repete) ou a própria barra.
class Linha extends Control:
	const ALTURA := 58.0
	const BOTAO := 44.0
	const INICIO_BARRA := 226.0
	const FIM_BARRA := 212.0 # da borda direita
	const ESPERA := 0.35
	const REPETE := 0.05

	var dono: Distribuidor
	var id: String
	var cor: Color
	var nota: String = "" # no atributo que a arma do herói usa
	var _antes: int = 0
	var _valor: int = 0
	var _piso: int = 0
	var _teto: int = 0
	var _maximo: int = 30
	var _sobre: int = 0 # -1 no botão de tirar, 1 no de pôr
	var _segurando: int = 0
	var _na_barra: bool = false
	var _ate_repetir: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(640.0, ALTURA)
		focus_mode = FOCUS_ALL
		set_process(false)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		mouse_exited.connect(func() -> void:
			_sobre = 0
			queue_redraw())

	func mostrar(antes: int, valor: int, piso: int, teto: int, maximo: int) -> void:
		_antes = antes
		_valor = valor
		_piso = piso
		_teto = teto
		_maximo = maximo
		queue_redraw()

	func _mudar(para: int) -> void:
		Tela.som("menu_mover" if dono.definir(id, para) else "menu_erro")

	func _gui_input(evento: InputEvent) -> void:
		for par: Array in [["ui_left", -1], ["ui_right", 1], ["ui_accept", 1]]:
			if evento.is_action_pressed(par[0], true):
				_mudar(_valor + par[1])
				accept_event()
				return
		if evento is InputEventMouseMotion:
			var antes := _sobre
			_sobre = _botao_em(evento.position)
			if antes != _sobre:
				queue_redraw()
			if _na_barra:
				_ir_para_o_mouse(evento.position.x)
		elif evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			_segurando = _botao_em(evento.position) if evento.pressed else 0
			_na_barra = evento.pressed and _segurando == 0 and evento.position.x > INICIO_BARRA - 12.0 and evento.position.x < size.x - FIM_BARRA + 12.0
			_ate_repetir = ESPERA
			set_process(_segurando != 0)
			if _segurando != 0:
				_mudar(_valor + _segurando)
			elif _na_barra:
				_ir_para_o_mouse(evento.position.x)
			queue_redraw()
			accept_event()

	func _process(delta: float) -> void:
		_ate_repetir -= delta
		if _ate_repetir <= 0.0:
			_ate_repetir = REPETE
			if not dono.definir(id, _valor + _segurando):
				set_process(false)

	func _ir_para_o_mouse(x: float) -> void:
		var parte := (x - INICIO_BARRA) / (size.x - FIM_BARRA - INICIO_BARRA)
		if dono.definir(id, ceili(parte * _maximo)):
			Tela.som("menu_mover")

	func _caixa(qual: int) -> Rect2:
		return Rect2(size.x - (7.0 + BOTAO if qual > 0 else 13.0 + BOTAO * 2.0), (size.y - BOTAO) / 2.0, BOTAO, BOTAO)

	func _botao_em(ponto: Vector2) -> int:
		for qual: int in [-1, 1]:
			if _caixa(qual).grow(3.0).has_point(ponto):
				return qual
		return 0

	func _draw() -> void:
		var tinta := get_theme_color("tinta", "Cores")
		var holo := get_theme_color("holo", "Cores")
		var texto := get_theme_color("texto", "Cores")
		var fraco := get_theme_color("fraco", "Cores")
		var ouro := get_theme_color("ouro", "Cores")
		var fonte := get_theme_font("font", "Titulo")
		var aceso := has_focus()
		var tudo := Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0)
		var forma := Distribuidor._cortado(tudo, 12.0)
		draw_colored_polygon(forma, Color(get_theme_color("clara", "Cores"), 1.0 if aceso else 0.7))
		if aceso:
			draw_polyline(forma + PackedVector2Array([forma[0]]), holo, 2.0, true)
		# Sigla na placa: cheia só no atributo escolhido.
		var placa := Distribuidor._cortado(Rect2(7.0, 7.0, 74.0, size.y - 14.0), 9.0)
		draw_colored_polygon(placa, holo if aceso else Color(tinta, 0.85))
		_escrever(fonte, _sigla(), Rect2(7.0, 0.0, 74.0, size.y), 26, tinta if aceso else cor, HORIZONTAL_ALIGNMENT_CENTER)
		var nome: String = Personagem.DADOS.pontos.atributos[id].nome
		_escrever(fonte, nome, Rect2(94.0, 0.0 if nota == "" else -11.0, 130.0, size.y), 22, texto)
		if nota != "":
			_escrever(get_theme_font("font", "Fraco"), nota, Rect2(94.0, 12.0, 130.0, size.y), 18, fraco)
		# Barra: o que já era, o que está entrando e o que ainda cabe com os pontos que sobram.
		var passo := (size.x - FIM_BARRA - INICIO_BARRA) / _maximo
		var meio := size.y / 2.0
		for i in _maximo:
			var x := INICIO_BARRA + i * passo
			var tom := Color(fraco, 0.16)
			if i < mini(_antes, _valor):
				tom = cor
			elif i < _valor:
				tom = ouro
			elif i < _antes: # só na criação: sai do que já estava confirmado
				tom = Color(get_theme_color("vida", "Cores"), 0.5)
			elif i < _teto:
				tom = Color(fraco, 0.38)
			var alta := 10.0 if i < _valor else 7.0
			draw_colored_polygon([Vector2(x + 4.0, meio - alta), Vector2(x + 2.0 + passo, meio - alta), Vector2(x - 2.0 + passo, meio + alta), Vector2(x, meio + alta)], tom)
		_escrever(fonte, str(_valor), Rect2(size.x - FIM_BARRA + 8.0, 0.0, 44.0, size.y), 28, ouro if _valor != _antes else (texto if _valor > 0 else fraco), HORIZONTAL_ALIGNMENT_RIGHT)
		if _valor != _antes:
			_escrever(fonte, "%+d" % (_valor - _antes), Rect2(size.x - FIM_BARRA + 56.0, 0.0, 44.0, size.y), 18, ouro)
		_desenhar_botao(-1, _valor > _piso, tinta, holo, fraco)
		_desenhar_botao(1, _valor < _teto, tinta, holo, fraco)

	func _sigla() -> String:
		return Personagem.DADOS.pontos.atributos[id].sigla

	func _desenhar_botao(qual: int, pode: bool, tinta: Color, holo: Color, fraco: Color) -> void:
		var caixa := _caixa(qual)
		var apertado := _segurando == qual
		var cheio := pode and (_sobre == qual or apertado)
		if apertado:
			caixa = caixa.grow(-2.0)
		var forma := Distribuidor._cortado(caixa, 8.0)
		draw_colored_polygon(forma, holo if cheio else Color(tinta, 0.85 if pode else 0.4))
		if pode and not cheio:
			draw_polyline(forma + PackedVector2Array([forma[0]]), Color(holo, 0.5), 2.0, true)
		var tom := tinta if cheio else (holo if pode else Color(fraco, 0.35))
		var centro := caixa.get_center()
		draw_line(centro - Vector2(8.0, 0.0), centro + Vector2(8.0, 0.0), tom, 3.0)
		if qual > 0:
			draw_line(centro - Vector2(0.0, 8.0), centro + Vector2(0.0, 8.0), tom, 3.0)

	func _escrever(fonte: Font, texto: String, onde: Rect2, tamanho: int, tom: Color, alinhado := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		var base := onde.position.y + (onde.size.y + fonte.get_ascent(tamanho) - fonte.get_descent(tamanho)) / 2.0
		draw_string(fonte, Vector2(onde.position.x, base), texto, alinhado, onde.size.x, tamanho, tom)


## O feitio do herói: cada ponta é um valor comparado ao de um herói comum, que é o anel claro do meio.
class Radar extends Control:
	const COMUM := 0.45 # onde fica o anel, do centro à borda

	var nomes: Dictionary
	var _agora: Dictionary = {}
	var _novo: Dictionary = {}

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func mostrar(agora: Dictionary, novo: Dictionary) -> void:
		_agora = agora
		_novo = novo
		queue_redraw()

	## Dobrar o valor anda sempre a mesma distância, senão a energia do mago esmagaria o resto.
	static func alcance(chave: String, valor: float) -> float:
		var vezes := 1.0 + valor * 4.0 if chave == "sorte" else valor
		return clampf(COMUM + 0.37 * log(vezes) / log(2.0), 0.06, 1.0)

	func _ponta(i: int, parte: float) -> Vector2:
		# O que limita: a altura, os nomes dos lados e os das diagonais, que são os mais compridos.
		var raio := minf(size.y / 2.0 - 30.0, minf(size.x / 2.0 - 62.0, (size.x / 2.0 - 98.0) * sqrt(2.0) - 10.0))
		return size / 2.0 + Vector2.UP.rotated(TAU * i / nomes.size()) * raio * parte

	func _forma(atributos: Dictionary) -> PackedVector2Array:
		var pontos := PackedVector2Array()
		for chave: String in nomes:
			pontos.append(_ponta(pontos.size(), alcance(chave, atributos[chave])))
		return pontos

	func _anel(parte: float) -> PackedVector2Array:
		var pontos := PackedVector2Array()
		for i in nomes.size() + 1:
			pontos.append(_ponta(i, parte))
		return pontos

	func _draw() -> void:
		if _agora.is_empty():
			return
		var holo := get_theme_color("holo", "Cores")
		var fraco := get_theme_color("fraco", "Cores")
		var ouro := get_theme_color("ouro", "Cores")
		var fonte := get_theme_font("font", "Rotulo")
		draw_colored_polygon(_anel(1.0).slice(0, -1), Color(get_theme_color("tinta", "Cores"), 0.6))
		for parte: float in [0.225, 0.725, 1.0]:
			draw_polyline(_anel(parte), Color(fraco, 0.22), 1.0, true)
		draw_polyline(_anel(COMUM), Color(fraco, 0.7), 2.0, true)
		var antes := _forma(_agora)
		var depois := _forma(_novo)
		var i := 0
		for chave: String in nomes:
			draw_line(size / 2.0, _ponta(i, 1.0), Color(fraco, 0.18), 1.0)
			var muda := not antes[i].is_equal_approx(depois[i])
			var ponta := _ponta(i, 1.0) + (_ponta(i, 1.0) - size / 2.0).normalized() * 10.0
			var texto: String = nomes[chave]
			var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			var lado := (ponta.x - size.x / 2.0) / maxf(absf(ponta.x - size.x / 2.0), 1.0)
			ponta += Vector2(-largura * (1.0 - lado) / 2.0, 6.0 + 8.0 * signf(ponta.y - size.y / 2.0) * (1.0 - absf(lado)))
			draw_string(fonte, ponta, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ouro if muda else fraco)
			i += 1
		if antes != depois:
			_desenhar(depois, ouro)
		_desenhar(antes, holo)

	func _desenhar(forma: PackedVector2Array, cor: Color) -> void:
		draw_colored_polygon(forma, Color(cor, 0.25))
		draw_polyline(forma + PackedVector2Array([forma[0]]), cor, 2.0, true)
		for ponto in forma:
			draw_circle(ponto, 3.5, cor)
