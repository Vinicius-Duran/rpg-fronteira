class_name TelaMapa
extends Tela
## Mapa em dois níveis: o Velho Continente e, em escala real, a região onde se está.
## Os lugares saem de dados/continente.json; as pinturas, de ferramentas/mapa.

const LARGURA_DETALHE := 400.0
const RASTRO_CONTINENTE := 0.75
const RASTRO_REGIAO := 0.0
## Até onde a estrada para Secondil a região de hoje vai: a clareira é o meio dela.
const TRECHO_ATE_A_CLAREIRA := 0.5
## Dentro da cidade a seta fica já na estrada, para não cobrir o número nem o nome.
const TRECHO_NA_CIDADE := 0.2

static var DADOS: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/continente.json"))
static var _ultimo_na_regiao: bool = false # abre no mapa em que foi fechado

var na_regiao: bool = false
var vista := VistaMapa.new()
var _textos: Dictionary = Conversa.TEXTOS.mapa
var _partida: Partida = Jogo.partida
var _abas: Array[Button] = []
var _detalhe: VBoxContainer


func _ready() -> void:
	super()
	var coluna := montar_janela()
	var topo := linha_em(coluna, 12)
	for i in 2:
		var aba := Button.new()
		aba.text = DADOS.regiao_atual.nome if i == 1 else _textos.continente
		aba.focus_mode = Control.FOCUS_NONE
		aba.toggle_mode = true
		aba.pressed.connect(mostrar.bind(i == 1))
		topo.add_child(aba)
		_abas.append(aba)
	vao(topo)
	teclas(topo, _textos.teclas).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var corpo := linha_em(coluna, 24)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corpo.add_child(vista)
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	corpo.add_child(faixa)
	var lado := coluna_em(faixa, 12)
	_detalhe = coluna_em(lado, 14)
	_detalhe.custom_minimum_size.x = LARGURA_DETALHE
	vao(lado)
	_montar_missao(lado)
	mostrar(_ultimo_na_regiao)


func mostrar(regiao: bool) -> void:
	na_regiao = regiao
	_ultimo_na_regiao = regiao
	for i in 2:
		_abas[i].set_pressed_no_signal((i == 1) == regiao)
	vista.limpar()
	if regiao:
		_montar_regiao()
	else:
		_montar_continente()
	vista._arrumar()
	_focar_onde_estou()


func aberta(lugar: Dictionary) -> bool:
	return lugar.id in _partida.descobertos or lugar.get("locais", []).any(func(local: String) -> bool: return local in _partida.descobertos)


func _local() -> String:
	var mundo := get_tree().get_first_node_in_group("mundo") as Mundo
	return mundo.local_atual if mundo else ""


func _heroi() -> Node3D:
	return get_tree().get_first_node_in_group("jogador") if _local() != "" else null


# --- Velho Continente ---

static func uv_de(par: Array) -> Vector2:
	return Vector2(par[0], par[1])


## Curva que passa por todos os pontos: a mesma que ferramentas/mapa usa para tirar árvores da estrada.
static func curva(caminho: Dictionary) -> PackedVector2Array:
	var p := PackedVector2Array([uv_de(_cidade(caminho.liga[0]).pos)])
	for par: Array in caminho.pontos:
		p.append(uv_de(par))
	p.append(uv_de(_cidade(caminho.liga[1]).pos))
	var saida := PackedVector2Array()
	for i in p.size() - 1:
		for k in 12:
			saida.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], k / 12.0))
	saida.append(p[-1])
	return saida


static func _lugar(id: String) -> Dictionary:
	for lista: Array in [DADOS.cidades, DADOS.regioes]:
		for lugar: Dictionary in lista:
			if lugar.id == id:
				return lugar
	return {}


static func _cidade(id: String) -> Dictionary:
	return _lugar(id)


func _montar_continente() -> void:
	var abertos := PackedVector4Array()
	for c: Dictionary in DADOS.cidades:
		if aberta(c):
			abertos.append(Vector4(c.pos[0], c.pos[1], c.raio, 0.0))
	for r: Dictionary in DADOS.regioes + DADOS.recantos:
		if aberta(r):
			for a: Array in r.area:
				abertos.append(Vector4(a[0], a[1], a[2] + 0.006, 0.0))
	vista.pintar(load("res://interface/mapas/continente.webp"), abertos, RASTRO_CONTINENTE)
	vista.metros = 0.0
	for c: Dictionary in DADOS.caminhos:
		# Sem região com nome no meio, o caminho abre quando as duas pontas são conhecidas.
		var conhecido := aberta(_lugar(c.por)) if c.por != "" else aberta(_cidade(c.liga[0])) and aberta(_cidade(c.liga[1]))
		vista.caminhos.append({"pontos": curva(c), "aberta": conhecido})
	for r: Dictionary in DADOS.regioes + DADOS.recantos:
		if aberta(r) or not r.get("secreta", false):
			_por(MarcaMapa.criar(MarcaMapa.Tipo.REGIAO, r.nome, uv_de(r.pos), r, aberta(r)))
	for c: Dictionary in DADOS.cidades:
		_por(MarcaMapa.criar(MarcaMapa.Tipo.CIDADE, c.nome, uv_de(c.pos), c, aberta(c)))
	var heroi := _heroi()
	if heroi:
		var estrada := curva(DADOS.caminhos[0])
		var quanto := lerpf(TRECHO_NA_CIDADE, TRECHO_ATE_A_CLAREIRA, clampf(heroi.global_position.z / Mundo.Z_FIM, 0.0, 1.0))
		vista.heroi_uv = estrada[int(quanto * (estrada.size() - 1))]
		vista.heroi_angulo = _angulo(heroi)


# --- Região em escala real ---

## Metros do jogo para a pintura: o oeste, à esquerda, é +z; o norte, no alto, é -x.
static func uv_do_mundo(x: float, z: float) -> Vector2:
	var r: Dictionary = DADOS.regiao_atual
	return Vector2((r.oeste_em_z - z) / r.metros[0], (x - r.norte_em_x) / r.metros[1])


func _angulo(heroi: Node3D) -> float:
	var frente: Vector3 = -(heroi.get_node("Heroi") as Node3D).global_basis.z
	return Vector2(-frente.z, frente.x).angle()


func _montar_regiao() -> void:
	var r: Dictionary = DADOS.regiao_atual
	var abertos := PackedVector4Array()
	for zona: Dictionary in r.zonas:
		if aberta(zona):
			var faixa := Vector4(uv_do_mundo(0.0, zona.ate).x, uv_do_mundo(0.0, zona.de).x, 0.0, 1.0)
			# Vizinhas abertas viram uma faixa só, senão sobra um fio de névoa na emenda.
			if not abertos.is_empty() and is_equal_approx(abertos[-1].x, faixa.y):
				faixa.y = abertos[-1].y
				abertos.resize(abertos.size() - 1)
			abertos.append(faixa)
	vista.pintar(load("res://interface/mapas/%s.webp" % r.imagem), abertos, RASTRO_REGIAO)
	vista.metros = r.metros[0]
	for m: Dictionary in r.marcos:
		if m.local in _partida.descobertos:
			var ponto := MarcaMapa.criar(MarcaMapa.Tipo.PONTO, m.nome, uv_do_mundo(m.pos[0], m.pos[1]))
			vista.marcar(ponto)
			ponto.focus_mode = Control.FOCUS_NONE
			ponto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for zona: Dictionary in r.zonas:
		var nome: String = Conversa.TEXTOS.regioes[zona.id][0] if aberta(zona) else _textos.zona_encoberta
		_por(MarcaMapa.criar(MarcaMapa.Tipo.ZONA, nome, uv_do_mundo(zona.pos[0], zona.pos[1]), zona, aberta(zona)))
	var onde := destino()
	if not onde.is_empty():
		vista.destino_uv = uv_do_mundo(onde.pos.x, onde.pos.y)
		vista.destino_raio = onde.raio / r.metros[0]
		_por(MarcaMapa.criar(MarcaMapa.Tipo.DESTINO, _textos.destino, vista.destino_uv, onde))
	var heroi := _heroi()
	if heroi:
		vista.heroi_uv = uv_do_mundo(heroi.global_position.x, heroi.global_position.z)
		vista.heroi_angulo = _angulo(heroi)


## Para onde a missão manda ir: {"nome", "texto", "pos" (x, z), "raio"}. Vazio se não há missão ou não se sabe.
## A área é larga de propósito: a missão diz em que mata procurar, não em que árvore.
func destino() -> Dictionary:
	var r: Dictionary = DADOS.regiao_atual
	var guilda := uv_de(r.guilda)
	if not _partida.personagem.is_empty() and _partida.feitos.contar("falou", "guilda") == 0:
		return {"nome": _textos.guilda, "texto": "", "pos": guilda, "raio": 8.0}
	var missao := _partida.missoes.atual()
	if missao.is_empty():
		return {}
	if _partida.missoes.pronta(_partida.feitos):
		return {"nome": _textos.entregar, "texto": missao.nome, "pos": _quem_recebe(guilda), "raio": 8.0}
	var area: Array = r.missoes.get(missao.id, [])
	return {} if area.is_empty() else {"nome": missao.nome, "texto": missao.pedido, "pos": Vector2(area[0], area[1]), "raio": area[2]}


## Quem recebe a missão mais perto do herói; sem ninguém na cena, a guilda.
func _quem_recebe(guilda: Vector2) -> Vector2:
	var heroi := _heroi()
	var melhor := guilda
	var menor := INF
	for no: Node in get_tree().get_nodes_in_group("interagiveis"):
		var quem: Variant = no.get("dados")
		if heroi and quem is Dictionary and quem.get("servico", "") == "missoes" and no.global_position.distance_to(heroi.global_position) < menor:
			menor = no.global_position.distance_to(heroi.global_position)
			melhor = Vector2(no.global_position.x, no.global_position.z)
	return melhor


# --- Marcas e detalhe ---

func _por(marca: MarcaMapa) -> void:
	vista.marcar(marca)
	marca.focus_entered.connect(_mostrar_detalhe.bind(marca))
	seguir_mouse(marca)
	marca.atual = _local() != "" and (marca.dados.get("id", "") == _local() or _local() in marca.dados.get("locais", []))


func _focar_onde_estou() -> void:
	var escolhida: MarcaMapa = null
	for marca: MarcaMapa in vista.marcas():
		if marca.focus_mode != Control.FOCUS_NONE and (escolhida == null or marca.atual or (marca.dados.get("id", "") == "firstia" and not escolhida.atual)):
			escolhida = marca
	escolhida.grab_focus()


func _mostrar_detalhe(marca: MarcaMapa) -> void:
	esvaziar(_detalhe)
	var d := marca.dados
	var cidade := marca.tipo == MarcaMapa.Tipo.CIDADE
	if marca.atual:
		rotulo(_detalhe, _textos.voce, "Ouro").add_theme_color_override("font_color", _detalhe.get_theme_color("holo", "Cores"))
	var titulo: String = marca.nome if marca.nome != "" else _textos.cidade % marca.numero
	if marca.tipo == MarcaMapa.Tipo.DESTINO:
		rotulo(_detalhe, _textos.destino, "Ouro")
		titulo = d.nome
	paragrafo(_detalhe, titulo, "Titulo", LARGURA_DETALHE)
	if d.get("nome_original", "") not in ["", marca.nome]:
		rotulo(_detalhe, d.nome_original, "Fraco")
	elif cidade and marca.nome != "":
		rotulo(_detalhe, _textos.cidade % marca.numero, "Fraco")
	var texto: String = d.get("texto", _textos.sem_nome)
	if not marca.aberta:
		texto = texto if cidade and marca.nome == "" else (_textos.encoberta_cidade if cidade else _textos.encoberto)
	if texto != "":
		paragrafo(_detalhe, texto, "", LARGURA_DETALHE)
	if d.has("nivel"):
		_campo(_textos.nivel, _textos.nivel_valor % [int(d.nivel[0]), int(d.nivel[1])])
	if d.has("liga"):
		_campo(_textos.liga if d.liga.size() == 2 else _textos.dentro, _nomes(d.liga))
	elif d.has("regiao"):
		_campo(_textos.dentro, _nomes([d.regiao]))
	elif cidade:
		_campo(_textos.caminhos, _nomes(_vizinhas(d.id)))
	if marca.aberta and d.has("monstros"):
		if not d.monstros.is_empty():
			_campo(_textos.monstros, ", ".join(d.monstros))
		var chefe: String = d.get("chefe_texto", d.chefe)
		if chefe != "":
			_campo(_textos.chefe, chefe)


func _campo(nome: String, valor: String) -> void:
	var coluna := coluna_em(_detalhe, 0)
	rotulo(coluna, nome, "Rotulo")
	paragrafo(coluna, valor, "", LARGURA_DETALHE)


func _nomes(ids: Array) -> String:
	var nomes: Array[String] = []
	for id: String in ids:
		var lugar := _lugar(id)
		nomes.append(lugar.nome if lugar.nome != "" else _textos.cidade % int(lugar.numero))
	return ", ".join(nomes)


static func _vizinhas(id: String) -> Array:
	var saida := []
	for c: Dictionary in DADOS.caminhos:
		if id in c.liga:
			saida.append(c.liga[1] if c.liga[0] == id else c.liga[0])
	return saida


func _montar_missao(pai: Control) -> void:
	var onde := destino()
	var missao := _partida.missoes.atual()
	if onde.is_empty() and missao.is_empty():
		return
	rotulo(pai, _textos.missao, "Rotulo")
	paragrafo(pai, onde.get("nome", missao.get("nome", "")), "Subtitulo", LARGURA_DETALHE).add_theme_color_override("font_color", pai.get_theme_color("ouro", "Cores"))


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa") or evento.is_action_pressed("mapa"):
		get_viewport().set_input_as_handled()
		fechar()
	elif evento.is_action_pressed("mira"):
		get_viewport().set_input_as_handled()
		som("menu_mover")
		mostrar(not na_regiao)
	elif evento.is_action_pressed("inventario"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/inventario.tscn")
	elif evento.is_action_pressed("arvore"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/arvore.tscn")
