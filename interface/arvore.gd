class_name TelaArvore
extends Tela
## Árvore de habilidades. O que libera uma habilidade é o total de pontos já gastos ("exige" em
## dados/habilidades.json), por isso ela aparece em faixas separadas por portões, sem linhas ligando
## uma à outra. As supremas ficam à parte: enquanto o feito não existe, só a pista aparece.

const LADO := 116.0
const LARGURA_DETALHE := 416.0

var _textos: Dictionary = Conversa.TEXTOS.arvore
var _partida: Partida = Jogo.partida
var _nos: Dictionary = {} # id -> Casa
var _rotulos: Dictionary = {} # id -> Label com o nome
var _portoes: Array = [] # [exige, Label, ColorRect]
var _casas: Array[Casa] = []
var _selecionada: String = ""
var _pontos: Label
var _detalhe: VBoxContainer
var _icone := TextureRect.new()
var _nome: Label
var _descricao: Label
var _numeros: Label
var _acao: Label


func _ready() -> void:
	super()
	var coluna := montar_janela()
	var topo := linha_em(coluna, 16)
	rotulo(topo, _textos.titulo, "Titulo")
	vao(topo)
	rotulo(topo, _textos.pontos, "Subtitulo")
	_pontos = rotulo(topo, "", "Titulo")
	_pontos.add_theme_color_override("font_color", _pontos.get_theme_color("ouro", "Cores"))
	var corpo := linha_em(coluna, 36)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_montar_faixas(corpo)
	_montar_detalhe(corpo)
	var base := linha_em(coluna, 20)
	rotulo(base, _textos.casas, "Subtitulo").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in Partida.NUMERO_CASAS + 1:
		var casa := Casa.criar(84.0, str(i + 1) if i < Partida.NUMERO_CASAS else Conversa.TEXTOS.hud.suprema)
		casa.pressed.connect(_usar_casa.bind(i))
		casa.focus_entered.connect(_atualizar)
		seguir_mouse(casa)
		base.add_child(casa)
		_casas.append(casa)
	vao(base)
	teclas(base, _textos.teclas).size_flags_vertical = Control.SIZE_SHRINK_END
	_atualizar()
	(_nos.values()[0] as Casa).grab_focus()


func _montar_faixas(pai: Control) -> void:
	var faixas: Dictionary = {}
	var comuns: Dictionary = _partida.arvore.defs.comuns
	for id: String in comuns:
		faixas.get_or_add(int(comuns[id].exige), []).append(id)
	var ordem := faixas.keys()
	ordem.sort()
	for exige: int in ordem:
		if exige > 0:
			_montar_portao(pai, exige)
		_montar_coluna(pai, faixas[exige])
	vao(pai)
	_montar_coluna(pai, _partida.arvore.defs.supremas.keys(), _textos.supremas)
	vao(pai)


func _montar_coluna(pai: Control, ids: Array, titulo: String = "") -> void:
	var coluna := coluna_em(pai, 26)
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.custom_minimum_size.x = 210.0
	if titulo != "":
		var r := rotulo(coluna, titulo, "Subtitulo")
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_theme_color_override("font_color", r.get_theme_color("ouro", "Cores"))
	for id: String in ids:
		var no := coluna_em(coluna, 6)
		var casa := Casa.criar(LADO)
		casa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		casa.pressed.connect(_usar_no.bind(id))
		casa.focus_entered.connect(_selecionar.bind(id))
		seguir_mouse(casa)
		no.add_child(casa)
		_nos[id] = casa
		_rotulos[id] = rotulo(no, "", "Numero")
		_rotulos[id].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _montar_portao(pai: Control, exige: int) -> void:
	var portao := coluna_em(pai, 10)
	var riscos: Array = []
	for i in 2:
		var risco := ColorRect.new()
		risco.custom_minimum_size.x = 2.0
		risco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		risco.size_flags_vertical = Control.SIZE_EXPAND_FILL
		riscos.append(risco)
	portao.add_child(riscos[0])
	var texto := rotulo(portao, "", "Rotulo")
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.custom_minimum_size.x = 84.0
	portao.add_child(riscos[1])
	_portoes.append([exige, texto, riscos])


func _montar_detalhe(pai: Control) -> void:
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	pai.add_child(faixa)
	_detalhe = coluna_em(faixa, 16)
	_detalhe.custom_minimum_size.x = LARGURA_DETALHE
	_icone.custom_minimum_size = Vector2(96.0, 96.0)
	_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_detalhe.add_child(_icone)
	_nome = paragrafo(_detalhe, "", "Titulo", LARGURA_DETALHE)
	_descricao = paragrafo(_detalhe, "", "", LARGURA_DETALHE)
	_numeros = paragrafo(_detalhe, "", "Fraco", LARGURA_DETALHE)
	vao(_detalhe)
	_acao = paragrafo(_detalhe, "", "Subtitulo", LARGURA_DETALHE)


func _eh_suprema(id: String) -> bool:
	return _partida.arvore.defs.supremas.has(id)


func _tem(id: String) -> bool:
	return id in (_partida.arvore.supremas_liberadas(_partida.feitos) if _eh_suprema(id) else _partida.arvore.compradas)


## Casa onde ela está (4 é a da suprema), ou -1.
func _casa_de(id: String) -> int:
	if _eh_suprema(id):
		return Partida.NUMERO_CASAS if _partida.suprema == id else -1
	return _partida.equipadas.find(id)


func _selecionar(id: String) -> void:
	_selecionada = id
	_atualizar()


## Enter na habilidade: aprende; já aprendida, põe na primeira casa vazia ou tira de onde está.
func _usar_no(id: String) -> void:
	if not _tem(id):
		if _eh_suprema(id) or not _partida.arvore.comprar(id, _partida.progressao.nivel):
			som("menu_erro")
			return
		_equipar(id, _partida.equipadas.find(""))
	elif _casa_de(id) >= 0:
		_equipar("", _casa_de(id))
	else:
		_equipar(id, _casa_livre(id))


func _casa_livre(id: String) -> int:
	return Partida.NUMERO_CASAS if _eh_suprema(id) else maxi(_partida.equipadas.find(""), 0)


## Enter na casa: põe ali a habilidade escolhida, ou esvazia a casa se ela já está ali.
func _usar_casa(casa: int) -> void:
	if _casa_de(_selecionada) == casa:
		_equipar("", casa)
	elif _tem(_selecionada) and _eh_suprema(_selecionada) == (casa == Partida.NUMERO_CASAS):
		_equipar(_selecionada, casa)
	else:
		som("menu_erro")


func _equipar(id: String, casa: int) -> void:
	if casa == Partida.NUMERO_CASAS:
		_partida.equipar_suprema(id)
	elif casa >= 0:
		_partida.equipar(casa, id)
	var jogador: Jogador = get_tree().get_first_node_in_group("jogador")
	if jogador:
		jogador.reequipar()
	Jogo.salvar()
	_atualizar()


func _atualizar() -> void:
	var arvore := _partida.arvore
	var gastos := arvore.gastos()
	var holo := _pontos.get_theme_color("holo", "Cores")
	var fraco := _pontos.get_theme_color("fraco", "Cores")
	_pontos.text = str(arvore.pontos_livres(_partida.progressao.nivel))
	for portao: Array in _portoes:
		var aberto: bool = gastos >= portao[0]
		portao[1].text = _textos.portao_aberto if aberto else _textos.portao % portao[0]
		for risco: ColorRect in portao[2]:
			risco.color = holo if aberto else Color(fraco, 0.4)
	for id: String in _nos:
		var casa: Casa = _nos[id]
		var tem := _tem(id)
		var selada := _eh_suprema(id) and not tem
		casa.id = "selada" if selada else id
		casa.cor = holo if tem else (Color.WHITE if _motivo(id) == "" else Color(fraco, 0.6))
		casa.tecla = _nome_da_casa(_casa_de(id)) if _casa_de(id) >= 0 else ""
		casa.queue_redraw()
		_rotulos[id].text = _textos.selada if selada else _definicao(id).nome
		_rotulos[id].modulate.a = 1.0 if tem or _motivo(id) == "" or selada else 0.65
	for i in _casas.size():
		_casas[i].id = _partida.suprema if i == Partida.NUMERO_CASAS else _partida.equipadas[i]
		_casas[i].cor = holo
	if _selecionada != "":
		_mostrar_detalhe()


func _definicao(id: String) -> Dictionary:
	return _partida.arvore.defs.supremas[id] if _eh_suprema(id) else _partida.arvore.defs.comuns[id]


func _nome_da_casa(casa: int) -> String:
	return Conversa.TEXTOS.hud.suprema if casa == Partida.NUMERO_CASAS else str(casa + 1)


## Por que ainda não dá para aprender, ou "" se dá.
func _motivo(id: String) -> String:
	if _eh_suprema(id):
		return _textos.selada_texto
	var def := _definicao(id)
	var falta := int(def.exige) - _partida.arvore.gastos()
	if falta > 0:
		return _textos.falta_gastar_1 if falta == 1 else _textos.falta_gastar_n % falta
	if int(def.custo) > _partida.arvore.pontos_livres(_partida.progressao.nivel):
		return _textos.falta_ponto
	return ""


func _mostrar_detalhe() -> void:
	var def := _definicao(_selecionada)
	var tem := _tem(_selecionada)
	var selada := _eh_suprema(_selecionada) and not tem
	_icone.texture = Casa.icone_de("selada" if selada else _selecionada)
	_nome.text = _textos.selada if selada else def.nome
	_descricao.text = def.pista if selada else Conversa.TEXTOS.habilidades[_selecionada]
	var numeros: Array[String] = []
	if not _eh_suprema(_selecionada) and not tem:
		numeros.append(_textos.custo_1 if int(def.custo) == 1 else _textos.custo_n % int(def.custo))
	if not selada and def.has("custo_energia"):
		numeros.append(_textos.energia % int(def.custo_energia))
	if not selada and def.has("recarga"):
		numeros.append(_textos.recarga % String.num(def.recarga, 1).trim_suffix(".0"))
	_numeros.text = "\n".join(numeros)
	_numeros.visible = not numeros.is_empty()
	_acao.text = _texto_da_acao(tem)
	var pode := tem or _motivo(_selecionada) == ""
	_acao.add_theme_color_override("font_color", _acao.get_theme_color("holo" if pode else "fraco", "Cores"))


func _texto_da_acao(tem: bool) -> String:
	var foco := _casas.find(get_viewport().gui_get_focus_owner() as Casa)
	if not tem:
		if foco >= 0:
			return _textos.escolha_antes
		return _textos.aprender if _motivo(_selecionada) == "" else _motivo(_selecionada)
	var casa := foco if foco >= 0 else (_casa_de(_selecionada) if _casa_de(_selecionada) >= 0 else _casa_livre(_selecionada))
	if _casa_de(_selecionada) == casa:
		return _textos.tirar % _nome_da_casa(casa)
	if _eh_suprema(_selecionada) != (casa == Partida.NUMERO_CASAS):
		return _textos.suprema_na_r if _eh_suprema(_selecionada) else _textos.comum_na_r
	return _textos.equipar % _nome_da_casa(casa)


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa") or evento.is_action_pressed("arvore"):
		get_viewport().set_input_as_handled()
		fechar()
	elif evento.is_action_pressed("inventario"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/inventario.tscn")
	elif evento.is_action_pressed("ficha"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/ficha.tscn")
	elif evento.is_action_pressed("mapa"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/mapa.tscn")
	else:
		for i in Partida.NUMERO_CASAS:
			if evento.is_action_pressed("hab%d" % (i + 1)):
				_usar_casa(i)
		if evento.is_action_pressed("suprema"):
			_usar_casa(Partida.NUMERO_CASAS)
