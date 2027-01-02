class_name TelaInventario
extends Tela
## Inventário: o herói com a arma que está usando, os números dele e o que ele carrega.

const LADO := 140.0
const COLUNAS := 7
const LADO_LUGAR := 108.0
## Giro em graus do herói que segura arma comprida: com outro, ela sairia do quadro ou sumiria de ponta.
const COMPRIDAS := {"espada_longa": 152.0, "machado": 168.0, "lanca": 176.0}
## Abertura, lado e altura da câmera: o herói mais alto e a arma do último nível cabem inteiros.
const QUADRO := {
	"espada": [32.0, -0.24, 0.92], "laminas": [28.0, -0.03, 0.92], "espada_longa": [38.0, -0.1, 1.38], "machado": [34.0, -0.33, 1.05],
	"lanca": [32.0, 0.05, 0.9], "arco": [28.0, 0.0, 0.92], "cajado": [34.0, -0.2, 1.1], "punhos": [26.0, 0.05, 0.92],
}

var _textos: Dictionary = Conversa.TEXTOS.inventario
var _partida: Partida = Jogo.partida
var _grade := GridContainer.new()
var _icone := TextureRect.new()
var _nome: Label
var _descricao: Label
var _numeros: Label
var _textos_armadura: Dictionary = Conversa.TEXTOS.armaduras
var _heroi: Node3D
var _lugares: Dictionary = {} # lugar -> Casa
var _defesa: Label
var _diferenca: Label
var _peso: Label
var _elmo: Button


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
	_atualizar_armaduras()
	teclas(coluna, _textos_armadura.teclas + _textos.teclas).alignment = BoxContainer.ALIGNMENT_END


func _montar_heroi(pai: Control) -> void:
	var lado := coluna_em(pai, 12)
	lado.custom_minimum_size.x = 620.0
	var janela := SubViewportContainer.new()
	janela.stretch = true
	janela.size_flags_vertical = Control.SIZE_EXPAND_FILL
	janela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vitrine := linha_em(lado, 8)
	vitrine.size_flags_vertical = Control.SIZE_EXPAND_FILL
	janela.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vitrine.add_child(janela)
	janela.add_child(montar_palco(heroi_de_vitrine(_partida.personagem, _partida.inventario.espada), Personagem.arma(_partida.personagem)))
	_heroi = janela.get_child(0).get_child(0)
	_montar_lugares(vitrine)
	var p := _partida.progressao
	var falta := Progressao.xp_para_subir(p.nivel)
	var numeros := linha_em(lado, 40)
	numeros.alignment = BoxContainer.ALIGNMENT_CENTER
	for par: Array in [[_textos.nivel, p.nivel], [_textos.vida, Jogador.vida_maxima_de(_partida)], [_textos.dano, _partida.inventario.dano_da_espada(Loja.ITENS)]]:
		var c := coluna_em(numeros, 0)
		rotulo(c, par[0], "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rotulo(c, str(par[1]), "Titulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var c_defesa := coluna_em(numeros, 0)
	rotulo(c_defesa, _textos_armadura.defesa, "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defesa = rotulo(c_defesa, "", "Titulo")
	_defesa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var barra := Barra.criar(barra_cor("ouro"), Vector2(0.0, 12.0))
	barra.max_value = maxf(falta, 1.0)
	barra.value = p.xp if falta > 0 else 1
	lado.add_child(barra)
	var texto := "%s  %s" % [_textos.experiencia, "%d / %d" % [p.xp, falta] if falta > 0 else _textos.maximo]
	rotulo(lado, texto, "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func barra_cor(nome: String) -> Color:
	return _grade.get_theme_color(nome, "Cores")


static func giro_de_vitrine(arma: String, normal: float) -> float:
	return COMPRIDAS.get(arma, normal)


## O herói como imagem, com a aparência e a arma dele; a criação de personagem usa o mesmo.
static func heroi_de_vitrine(personagem: Dictionary, nivel_arma: int) -> Node3D:
	var heroi := AparenciaHeroi.corpo(personagem)
	var anim := AnimationPlayer.new()
	heroi.add_child(anim)
	anim.add_animation_library("", load("res://modelos/animacoes/heroi.res"))
	var arma := Personagem.arma(personagem)
	anim.play(Jogador.espera_de(arma))
	Jogador.montar_arma(heroi, arma, nivel_arma)
	heroi.rotation_degrees.y = giro_de_vitrine(arma, 230.0) # o modelo olha para -Z
	return heroi


## Quantas vezes a câmera de `quadro` se afasta: a arma cresce com o herói, a roupa alarga com o peso dele e a
## galhada passa do alto.
static func recuo(heroi: Node3D, quadro: Array, distancia: float) -> float:
	var no_alto: float = 0.97 * (quadro[2] + distancia * tan(deg_to_rad(quadro[0] / 2.0)))
	return AparenciaHeroi.afastar(heroi, no_alto, maxf(1.0, AparenciaHeroi.largura(heroi)))


## Um palco só dele: não depende da luz nem das paredes de onde ele está. A câmera enquadra a `arma` inteira.
static func montar_palco(heroi: Node3D, arma: String = "espada") -> SubViewport:
	var palco := SubViewport.new()
	palco.own_world_3d = true
	palco.transparent_bg = true
	palco.msaa_3d = Viewport.MSAA_4X
	palco.add_child(heroi)
	var camera := Camera3D.new()
	var quadro: Array = QUADRO[arma]
	camera.fov = quadro[0]
	camera.position = Vector3(quadro[1], quadro[2], 4.6) * recuo(heroi, quadro, 4.6)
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
	for id: String in Armadura.DADOS.pecas:
		if Armadura.tem(id):
			_item(id, -1)
			(_grade.get_child(-1) as Casa).pressed.connect(_alternar.bind(id))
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
	var linha_numeros := linha_em(texto, 24)
	_numeros = rotulo(linha_numeros, "", "Fraco")
	_diferenca = rotulo(linha_numeros, "")
	_peso = rotulo(linha_numeros, "", "Fraco")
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
	_diferenca.text = ""
	_peso.text = ""
	if not Armadura.peca(id).is_empty():
		_mostrar_peca(id)
		return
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


# --- Armaduras ---

## Um lugar por parte do corpo, ao lado do herói. Enter tira a peça.
func _montar_lugares(pai: Control) -> void:
	var coluna := coluna_em(pai, 6)
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	for lugar in Armadura.LUGARES:
		rotulo(coluna, _textos_armadura.lugares[lugar], "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var casa := Casa.criar(LADO_LUGAR)
		casa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		casa.focus_entered.connect(_mostrar_lugar.bind(lugar))
		casa.pressed.connect(func() -> void: _alternar(casa.id))
		seguir_mouse(casa)
		coluna.add_child(casa)
		_lugares[lugar] = casa
		if lugar == "cabeca":
			_elmo = botao(coluna, "", _alternar_elmo)
			_elmo.alignment = HORIZONTAL_ALIGNMENT_CENTER
			_elmo.focus_entered.connect(_mostrar_lugar.bind(lugar))


func _atualizar_armaduras() -> void:
	var vestidas := _partida.armaduras
	Armadura.vestir(_heroi, _partida.personagem, vestidas)
	_defesa.text = str(Armadura.pontos(vestidas))
	for lugar: String in _lugares:
		(_lugares[lugar] as Casa).id = vestidas[lugar]
	for casa: Casa in _grade.get_children():
		if not Armadura.peca(casa.id).is_empty():
			casa.tecla = _textos_armadura.em_uso if casa.id in vestidas.values() else ""
			casa.queue_redraw()
	_elmo.text = _textos_armadura.mostrar_elmo if vestidas.esconder_elmo else _textos_armadura.esconder_elmo
	_elmo.disabled = vestidas.cabeca == ""
	_elmo.focus_mode = Control.FOCUS_NONE if _elmo.disabled else Control.FOCUS_ALL


func _alternar(id: String) -> void:
	if id == "":
		return
	Armadura.alternar(id)
	_atualizar_armaduras()
	var foco := get_viewport().gui_get_focus_owner()
	if foco in _lugares.values():
		_mostrar_lugar(_lugares.find_key(foco))
	else:
		_mostrar(id)


func _alternar_elmo() -> void:
	if _partida.armaduras.cabeca != "":
		Armadura.alternar_elmo()
		_atualizar_armaduras()


func _mostrar_lugar(lugar: String) -> void:
	var id: String = _partida.armaduras[lugar]
	if id != "":
		_mostrar(id)
		return
	_icone.texture = null
	_nome.text = _textos_armadura.lugares[lugar]
	_descricao.text = _textos_armadura.vazio
	_numeros.text = ""
	_diferenca.text = ""
	_peso.text = ""


## A diferença é contra o que está no mesmo lugar do corpo.
func _mostrar_peca(id: String) -> void:
	var peca := Armadura.peca(id)
	var atual: String = _partida.armaduras[peca.lugar]
	_icone.texture = Casa.icone_de(id)
	_nome.text = peca.nome
	_descricao.text = peca.texto
	_numeros.text = _textos_armadura.valor % int(peca.defesa)
	_peso.text = _textos_armadura.peso % int(peca.peso) if int(peca.peso) > 0 else ""
	var diferenca := int(peca.defesa) - int(Armadura.peca(atual).get("defesa", 0))
	var cor := "fraco"
	if atual == id:
		_diferenca.text = _textos_armadura.em_uso
	elif diferenca == 0:
		_diferenca.text = _textos_armadura.igual
	else:
		_diferenca.text = "%+d" % diferenca
		cor = "folego" if diferenca > 0 else "vida"
	_diferenca.add_theme_color_override("font_color", barra_cor(cor))


func _input(evento: InputEvent) -> void:
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.physical_keycode == KEY_H:
		get_viewport().set_input_as_handled()
		_alternar_elmo()
	elif evento.is_action_pressed("pausa") or evento.is_action_pressed("inventario"):
		get_viewport().set_input_as_handled()
		fechar()
	elif evento.is_action_pressed("arvore"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/arvore.tscn")
	elif evento.is_action_pressed("ficha"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/ficha.tscn")
	elif evento.is_action_pressed("mapa"):
		get_viewport().set_input_as_handled()
		trocar_por("res://interface/mapa.tscn")
