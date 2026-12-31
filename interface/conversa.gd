class_name Conversa
extends CanvasLayer

## Tela de conversa: nome, texto que aparece aos poucos e opções. A loja, a forja, a pousada e as
## missões são listas de opções desta mesma tela. Quem fala é um Morador ou um QuadroMissoes: basta
## ter `dados` com nome, ofício e serviço.

const LETRAS_POR_SEGUNDO := 55.0
const LARGURA := 960.0
const FOLGA_CAMERA := 0.25

static var TEXTOS: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/textos.json"))

var _quem: Node3D
var _jogador: Jogador
var _camera_anterior: Camera3D
var _texto := Label.new()
var _ouro := Label.new()
var _opcoes := VBoxContainer.new()
var _escuro := ColorRect.new()
var _letras: float = 0.0
var _dormindo: bool = false


static func abrir(quem: Node3D) -> Conversa:
	if Jogo.tela_aberta:
		return null
	var tela := Conversa.new()
	tela._quem = quem
	(Engine.get_main_loop() as SceneTree).root.add_child(tela)
	return tela


func _ready() -> void:
	layer = 10
	Jogo.tela_aberta = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_jogador = get_tree().get_first_node_in_group("jogador")
	if _jogador:
		_jogador.caiu.connect(fechar)
		_enquadrar()
	_montar()
	if _quem is Morador:
		if _jogador:
			_quem.comecar_conversa(_jogador)
		_inicio(_quem.proxima_fala())
	else:
		_abrir_servico()
	# Quem fala pode sumir junto com a cena (troca para a arena): a tela não pode ficar presa.
	_quem.tree_exiting.connect(fechar)


## Câmera própria, de frente para quem fala: a do herói pode estar espremida numa parede da loja.
## O herói some enquanto isso, para não tapar a vista.
func _enquadrar() -> void:
	var rosto := _quem.global_position
	rosto.y = _quem.altura_do_rosto()
	var para_ca := _jogador.global_position - _quem.global_position
	para_ca.y = 0.0
	para_ca = para_ca.normalized() if para_ca.length() > 0.1 else -_quem.global_basis.z
	if not _quem is Morador:
		para_ca = _quem.global_basis.z # o quadro só tem papéis de um lado
	var camera := Camera3D.new()
	camera.fov = 45.0
	add_child(camera)
	# De um lado ou do outro, o que tiver mais espaço livre.
	var lado := para_ca.cross(Vector3.UP) * 0.75
	var de_frente := para_ca * 1.9 + Vector3.UP * 0.1
	var a := _ate_a_parede(rosto, de_frente + lado)
	var b := _ate_a_parede(rosto, de_frente - lado)
	# Mira abaixo do rosto: o painel cobre a metade de baixo da tela.
	camera.look_at_from_position(rosto + (b if b.length() > a.length() + 0.01 else a), rosto + Vector3.DOWN * 0.38)
	_camera_anterior = get_viewport().get_camera_3d()
	camera.make_current()
	_jogador.visible = false


## `ida` encurtada para parar antes do que for sólido, na camada 1 ou na dos pilares e moradores.
func _ate_a_parede(rosto: Vector3, ida: Vector3) -> Vector3:
	var raio := PhysicsRayQueryParameters3D.create(rosto, rosto + ida, 1 | Mundo.CAMADA_MURO_INVISIVEL, [_jogador.get_rid()])
	var dono: Node = _quem if _quem is Morador else _quem.get_parent()
	if dono is CollisionObject3D:
		raio.exclude = [_jogador.get_rid(), dono.get_rid()]
	var batida := _jogador.get_world_3d().direct_space_state.intersect_ray(raio)
	if batida.is_empty():
		return ida
	return ida.normalized() * maxf(rosto.distance_to(batida.position) - FOLGA_CAMERA, FOLGA_CAMERA)


func _montar() -> void:
	var painel := PanelContainer.new()
	add_child(painel)
	painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	painel.custom_minimum_size.x = LARGURA
	var margem := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 24)
	painel.add_child(margem)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 12)
	margem.add_child(coluna)
	var topo := HBoxContainer.new()
	topo.add_theme_constant_override("separation", 16)
	coluna.add_child(topo)
	topo.add_child(_rotulo(_quem.dados.nome, 28))
	var oficio := _rotulo(_quem.dados.get("oficio", ""), 18)
	oficio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oficio.modulate.a = 0.75
	topo.add_child(oficio)
	_ouro.add_theme_font_size_override("font_size", 20)
	topo.add_child(_ouro)
	_texto.add_theme_font_size_override("font_size", 22)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.custom_minimum_size = Vector2(LARGURA - 48.0, 96.0)
	coluna.add_child(_texto)
	coluna.add_child(_opcoes)
	var rodape := _rotulo(TEXTOS.conversa.rodape, 16)
	rodape.modulate.a = 0.75
	coluna.add_child(rodape)
	_escuro.color = Color.BLACK
	_escuro.modulate.a = 0.0
	_escuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_escuro)
	_escuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _rotulo(texto: String, tamanho: int) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.add_theme_font_size_override("font_size", tamanho)
	return rotulo


# --- Texto que aparece aos poucos ---

func falar(texto: String) -> void:
	_texto.text = texto
	_letras = 0.0
	_texto.visible_characters = 0
	add_to_group("conversa_falando")


func falando() -> bool:
	return is_in_group("conversa_falando")


func completar() -> void:
	_texto.visible_characters = -1
	remove_from_group("conversa_falando")


func _process(delta: float) -> void:
	_ouro.text = TEXTOS.conversa.ouro % Jogo.partida.inventario.ouro
	if not falando():
		return
	_letras += delta * LETRAS_POR_SEGUNDO
	_texto.visible_characters = int(_letras)
	if _letras >= _texto.text.length():
		completar()


## A tela é o último nó da raiz, então recebe antes do herói o que a interface não usou: nada de
## golpe, habilidade ou pulo com a conversa aberta. O andar é lido direto do teclado (ver Jogador).
func _unhandled_input(_evento: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func _input(evento: InputEvent) -> void:
	if _dormindo:
		if evento is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		fechar()
	elif evento.is_action_pressed("interagir") or evento.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if falando():
			completar()
			return
		var foco := get_viewport().gui_get_focus_owner() as Button
		if foco:
			foco.pressed.emit()


# --- Opções ---

## `lista`: [texto, ação]. O foco volta para `foco`, para comprar várias vezes sem procurar a linha.
func _mostrar(lista: Array, foco: int = 0) -> void:
	for antiga in _opcoes.get_children():
		_opcoes.remove_child(antiga)
		antiga.queue_free()
	for linha: Array in lista:
		var botao := Button.new()
		botao.text = linha[0]
		botao.alignment = HORIZONTAL_ALIGNMENT_LEFT
		botao.add_theme_font_size_override("font_size", 20)
		botao.pressed.connect(linha[1])
		_opcoes.add_child(botao)
	(_opcoes.get_child(mini(foco, lista.size() - 1)) as Button).grab_focus()


func _inicio(fala: String) -> void:
	falar(fala)
	var lista: Array = []
	var servico: String = _quem.dados.get("servico", "")
	if servico != "":
		lista.append([TEXTOS.servicos[servico].opcao, _abrir_servico])
	lista.append([TEXTOS.conversa.conversar, func() -> void: falar(_quem.proxima_fala())])
	lista.append([TEXTOS.conversa.sair, fechar])
	_mostrar(lista)


func _abrir_servico() -> void:
	var servico: String = _quem.dados.servico
	falar(_situacao_da_missao() if servico == "missoes" else TEXTOS.servicos[servico].titulo)
	_listar()


func _listar(foco: int = 0) -> void:
	var lista: Array = []
	match String(_quem.dados.servico):
		"espadas": lista = _ofertas_espadas()
		"pocoes": lista = _ofertas_pocoes()
		"forja": lista = _ofertas_forja()
		"pousada": lista = _ofertas_pousada()
		"missoes": lista = _ofertas_missoes()
	if _quem is Morador:
		lista.append([TEXTOS.conversa.voltar, func() -> void: _inicio(_quem.proxima_fala())])
	else:
		lista.append([TEXTOS.conversa.sair, fechar])
	_mostrar(lista, foco)


## Linha de preço no fim, em ouro.
func _com_preco(texto: String, preco: int) -> String:
	return "%s   %s" % [texto, TEXTOS.conversa.preco % preco]


## Tenta, responde com o texto certo e refaz a lista com o foco na mesma linha.
func _responder(recusa: String, sucesso: String) -> void:
	var foco := get_viewport().gui_get_focus_owner()
	var linha := foco.get_index() if foco and foco.get_parent() == _opcoes else 0
	falar(TEXTOS.respostas[recusa] if recusa != "" else sucesso)
	_listar(linha)


func _comprar(id: String, nome: String) -> void:
	var recusa := Loja.motivo_compra(id)
	Loja.comprar(id)
	_responder(recusa, TEXTOS.respostas.comprou % nome)


func _ofertas_espadas() -> Array:
	var lista: Array = []
	for i in range(1, Loja.ITENS.espadas.size()):
		var id := "espada_%d" % (i + 1)
		var nome: String = Loja.ITENS.nomes_espadas[i]
		var texto: String = TEXTOS.ofertas.dano % [nome, Loja.ITENS.espadas[i].dano]
		lista.append([_com_preco(texto, Loja.preco(id)), _comprar.bind(id, nome)])
	return lista


func _ofertas_pocoes() -> Array:
	var itens := Jogo.partida.inventario.itens
	var nome: String = Loja.ITENS.nomes.pocao
	var texto: String = TEXTOS.ofertas.pocao % [nome, Loja.ITENS.pocao.cura, itens.get("pocao", 0), Inventario.MAX_POCOES]
	var lista: Array = [[_com_preco(texto, Loja.preco("pocao")), _comprar.bind("pocao", nome)]]
	for id: String in Loja.ITENS.venda:
		if itens.get(id, 0) > 0:
			var valor := int(Loja.ITENS.venda[id])
			lista.append([_com_preco(TEXTOS.ofertas.vender % [Loja.ITENS.nomes[id], itens[id]], valor), func() -> void:
				_responder("" if Loja.vender(id) else "sem_item", TEXTOS.respostas.vendeu % valor)])
	return lista


func _ofertas_forja() -> Array:
	var inv := Jogo.partida.inventario
	if inv.reforco() >= Loja.ITENS.reforcos.size():
		return []
	var pede: Dictionary = Loja.ITENS.reforcos[inv.reforco()]
	var materiais: Array = []
	for id: String in pede.itens:
		materiais.append("%s %d/%d" % [Loja.ITENS.nomes[id], inv.itens.get(id, 0), pede.itens[id]])
	var dano := inv.dano_da_espada(Loja.ITENS)
	var texto: String = TEXTOS.ofertas.reforco % [Loja.ITENS.nomes_espadas[inv.espada - 1], inv.reforco() + 1, dano, dano + int(pede.dano), ", ".join(materiais)]
	return [[_com_preco(texto, int(pede.ouro)), func() -> void:
		var recusa := Loja.motivo_reforco()
		Loja.reforcar()
		_responder(recusa, TEXTOS.respostas.reforcou % inv.reforco())]]


func _ofertas_pousada() -> Array:
	var precos: Dictionary = Loja.ITENS.pousada
	return [
		[_com_preco(TEXTOS.ofertas.dormir_manha, int(precos.noite)), _dormir.bind("manha")],
		[_com_preco(TEXTOS.ofertas.dormir_noite, int(precos.noite)), _dormir.bind("noite")],
		[_com_preco(TEXTOS.ofertas.devolver_pontos, int(precos.devolver_pontos)), func() -> void:
			_responder(Pousada.devolver_pontos(), TEXTOS.respostas.devolveu)],
	]


## A tela escurece, a hora muda no escuro e a conversa termina ao clarear.
func _dormir(periodo: String) -> void:
	if Jogo.partida.inventario.ouro < int(Loja.ITENS.pousada.noite):
		_responder("sem_ouro", "")
		return
	_dormindo = true
	_escuro.mouse_filter = Control.MOUSE_FILTER_STOP
	var passo := create_tween()
	passo.tween_property(_escuro, "modulate:a", 1.0, 0.6)
	passo.tween_callback(Pousada.pagar_e_dormir.bind(periodo))
	passo.tween_interval(0.5)
	passo.tween_property(_escuro, "modulate:a", 0.0, 0.6)
	passo.tween_callback(fechar)


func _situacao_da_missao() -> String:
	var partida := Jogo.partida
	var missao := partida.missoes.atual()
	if missao.is_empty():
		return TEXTOS.respostas.sem_missoes
	if partida.missoes.pronta(partida.feitos):
		return TEXTOS.respostas.missao_pronta
	return TEXTOS.respostas.missao_andamento % [missao.pedido, missao.objetivo, partida.missoes.progresso(partida.feitos), missao.quantidade]


func _ofertas_missoes() -> Array:
	var partida := Jogo.partida
	if not partida.missoes.pronta(partida.feitos):
		return []
	return [[TEXTOS.ofertas.entregar % partida.missoes.atual().nome, func() -> void:
		var feita := QuadroMissoes.entregar()
		falar(TEXTOS.respostas.missao_entregue % [feita.nome, feita.xp, feita.ouro] + "\n" + _situacao_da_missao())
		_listar()]]


func fechar() -> void:
	if is_queued_for_deletion():
		return
	Jogo.tela_aberta = false
	if is_instance_valid(_camera_anterior) and _camera_anterior.is_inside_tree():
		_camera_anterior.make_current()
	if is_instance_valid(_jogador):
		_jogador.visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _quem is Morador and not _quem.is_queued_for_deletion():
		_quem.terminar_conversa()
	queue_free()
