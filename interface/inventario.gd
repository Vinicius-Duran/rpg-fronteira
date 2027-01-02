class_name TelaInventario
extends Tela
## Inventário: o herói com a arma que está usando, os números dele e o que ele carrega.

const LADO := 196.0
const COLUNAS := 5
const COMPRIDAS := ["espada_longa", "machado", "lanca"] # seguradas de lado, à frente do corpo

var _textos: Dictionary = Conversa.TEXTOS.inventario
var _partida: Partida = Jogo.partida
var _grade := GridContainer.new()
var _icone := TextureRect.new()
var _nome: Label
var _descricao: Label
var _numeros: Label


func _ready() -> void:
	super()
	var coluna := montar_janela()
	var topo := linha_em(coluna, 16)
	rotulo(topo, _textos.titulo, "Titulo")
	vao(topo)
	var moeda := TextureRect.new()
	moeda.texture = Casa.icone_de("ouro")
	moeda.custom_minimum_size = Vector2(56.0, 56.0)
	moeda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	topo.add_child(moeda)
	rotulo(topo, str(_partida.inventario.ouro), "Titulo").add_theme_color_override("font_color", moeda.get_theme_color("ouro", "Cores"))
	var corpo := linha_em(coluna, 36)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_montar_heroi(corpo)
	_montar_itens(corpo)
	teclas(coluna, _textos.teclas).alignment = BoxContainer.ALIGNMENT_END


func _montar_heroi(pai: Control) -> void:
	var lado := coluna_em(pai, 12)
	lado.custom_minimum_size.x = 560.0
	var janela := SubViewportContainer.new()
	janela.stretch = true
	janela.size_flags_vertical = Control.SIZE_EXPAND_FILL
	janela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lado.add_child(janela)
	janela.add_child(montar_palco(heroi_de_vitrine(_partida.personagem, _partida.inventario.espada), Personagem.arma(_partida.personagem)))
	var p := _partida.progressao
	var falta := Progressao.xp_para_subir(p.nivel)
	var numeros := linha_em(lado, 40)
	numeros.alignment = BoxContainer.ALIGNMENT_CENTER
	for par: Array in [[_textos.nivel, p.nivel], [_textos.vida, Jogador.vida_maxima_de(_partida)], [_textos.dano, _partida.inventario.dano_da_espada(Loja.ITENS)]]:
		var c := coluna_em(numeros, 0)
		rotulo(c, par[0], "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rotulo(c, str(par[1]), "Titulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var barra := Barra.criar(barra_cor("ouro"), Vector2(0.0, 12.0))
	barra.max_value = maxf(falta, 1.0)
	barra.value = p.xp if falta > 0 else 1
	lado.add_child(barra)
	var texto := "%s  %s" % [_textos.experiencia, "%d / %d" % [p.xp, falta] if falta > 0 else _textos.maximo]
	rotulo(lado, texto, "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func barra_cor(nome: String) -> Color:
	return _grade.get_theme_color(nome, "Cores")


## Giro do herói em graus numa tela estreita: de lado, a arma comprida sairia do quadro.
static func giro_de_vitrine(arma: String, normal: float) -> float:
	return 152.0 if arma in COMPRIDAS else normal


## O herói como imagem, com a aparência e a arma dele; a criação de personagem usa o mesmo.
static func heroi_de_vitrine(personagem: Dictionary, nivel_arma: int) -> Node3D:
	var heroi: Node3D = load("res://modelos/personagens/heroi.glb").instantiate()
	AparenciaHeroi.vestir(heroi, personagem)
	var anim := AnimationPlayer.new()
	heroi.add_child(anim)
	anim.add_animation_library("", load("res://modelos/animacoes/heroi.res"))
	var arma := Personagem.arma(personagem)
	anim.play(Jogador.espera_de(arma))
	Jogador.montar_arma(heroi, arma, nivel_arma)
	heroi.rotation_degrees.y = 180.0 + (-15.0 if arma in COMPRIDAS else 50.0) # o modelo olha para -Z
	return heroi


## Um palco só dele: não depende da luz nem das paredes de onde ele está. A câmera recua para `arma` comprida.
static func montar_palco(heroi: Node3D, arma: String = "espada") -> SubViewport:
	var palco := SubViewport.new()
	palco.own_world_3d = true
	palco.transparent_bg = true
	palco.msaa_3d = Viewport.MSAA_4X
	palco.add_child(heroi)
	var camera := Camera3D.new()
	camera.fov = 33.0 if arma == "cajado" or arma in COMPRIDAS else 26.0 # as mais compridas
	camera.position = Vector3(0.1 if arma in COMPRIDAS else -0.2, 1.06 if arma == "cajado" else 0.92, 4.6)
	palco.add_child(camera)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
	sol.light_energy = 0.7
	palco.add_child(sol)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.62, 0.7, 0.75)
	palco.add_child(ambiente)
	return palco


func _montar_itens(pai: Control) -> void:
	var lado := coluna_em(pai, 28)
	lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grade.columns = COLUNAS
	_grade.add_theme_constant_override("h_separation", 18)
	_grade.add_theme_constant_override("v_separation", 18)
	lado.add_child(_grade)
	var inv := _partida.inventario
	_item(Loja.icone_da_arma(inv.espada), -1)
	for id: String in Loja.ITENS.nomes:
		if inv.itens.get(id, 0) > 0:
			_item(id, inv.itens[id])
	if _grade.get_child_count() == 1:
		paragrafo(lado, _textos.vazio, "Fraco", 700.0)
	vao(lado)
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	lado.add_child(faixa)
	var linha := linha_em(faixa, 28)
	_icone.custom_minimum_size = Vector2(230.0, 230.0)
	_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	linha.add_child(_icone)
	var texto := coluna_em(linha, 10)
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.alignment = BoxContainer.ALIGNMENT_CENTER
	_nome = rotulo(texto, "", "Titulo")
	_descricao = paragrafo(texto, "", "", 600.0)
	_numeros = rotulo(texto, "", "Fraco")
	(_grade.get_child(0) as Casa).grab_focus()


func _item(id: String, quantidade: int) -> void:
	var casa := Casa.criar(LADO, "", id)
	casa.quantidade = quantidade
	casa.focus_entered.connect(_mostrar.bind(id))
	seguir_mouse(casa)
	_grade.add_child(casa)


func _mostrar(id: String) -> void:
	var inv := _partida.inventario
	_icone.texture = Casa.icone_de(id)
	var numeros: Array[String] = []
	if id == Loja.icone_da_arma(inv.espada):
		_nome.text = Loja.nome_da_arma(inv.espada)
		_descricao.text = Conversa.TEXTOS.armas[Personagem.arma(_partida.personagem)]
		numeros.append(_textos.equipada)
		numeros.append(_textos.dano_espada % inv.dano_da_espada(Loja.ITENS))
		if inv.reforco() > 0:
			numeros.append(_textos.reforco % inv.reforco())
	elif id == "pocao":
		_nome.text = Loja.ITENS.nomes[id]
		_descricao.text = _textos.itens.pocao % int(Loja.ITENS.pocao.cura)
		numeros.append(_textos.carrega % [inv.itens[id], Inventario.MAX_POCOES])
	else:
		_nome.text = Loja.ITENS.nomes[id]
		_descricao.text = _textos.itens[id]
		numeros.append(_textos.tem % inv.itens[id])
		numeros.append(_textos.vende % int(Loja.ITENS.venda[id]))
	_numeros.text = "     ".join(numeros)


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa") or evento.is_action_pressed("inventario"):
		get_viewport().set_input_as_handled()
		fechar()
	elif evento.is_action_pressed("arvore"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/arvore.tscn")
	elif evento.is_action_pressed("ficha"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/ficha.tscn")
