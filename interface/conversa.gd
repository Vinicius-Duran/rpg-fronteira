class_name Conversa
extends Tela

## Tela de conversa: nome, texto que aparece aos poucos e opções. A loja, a forja, a pousada e as
## missões são listas de opções desta mesma tela. Quem fala é um Morador ou um QuadroMissoes: basta
## ter `dados` com nome, ofício e serviço.

const LETRAS_POR_SEGUNDO := 55.0
const LARGURA := 960.0
const FOLGA_CAMERA := 0.25
## Quem conversa sentado só vira até certo ponto: a câmera fica no máximo a estes graus da frente dele.
const LADO_DO_SENTADO := 65.0

static var TEXTOS: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/textos.json"))

var _quem: Node3D
var _jogador: Jogador
var _camera: Camera3D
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
	pausa_o_mundo = false
	super()
	_jogador = get_tree().get_first_node_in_group("jogador")
	if _jogador:
		_jogador.caiu.connect(fechar)
		_enquadrar()
	_montar()
	if _quem is Morador:
		if _jogador:
			_quem.comecar_conversa(_jogador, _camera)
		if _quem.dados.get("servico", "") == "missoes" and Jogo.partida.etapa_da_missao() == "apresentar":
			_apresentar()
		else:
			_inicio(_quem.proxima_fala())
	elif _quem.dados.has("texto"):
		falar(_quem.dados.texto)
		_mostrar([[TEXTOS.conversa.sair, fechar]])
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
	_camera = Camera3D.new()
	_camera.fov = 45.0
	add_child(_camera)
	# Do lado que tiver mais espaço livre, a partir do preferido.
	var lugares: Array[Vector3] = []
	if _quem is Morador and _quem.sentado():
		var frente: Vector3 = -_quem.global_basis.z
		var giro := clampf(rad_to_deg(frente.signed_angle_to(para_ca, Vector3.UP)), -LADO_DO_SENTADO, LADO_DO_SENTADO)
		for graus: float in [giro, LADO_DO_SENTADO, -LADO_DO_SENTADO, 30.0, -30.0]:
			lugares.append(frente.rotated(Vector3.UP, deg_to_rad(graus)) * 2.0)
	else:
		var lado := para_ca.cross(Vector3.UP) * 0.75
		lugares = [para_ca * 1.9 + lado, para_ca * 1.9 - lado]
	var melhor := Vector3.ZERO
	for lugar in lugares:
		var livre := _ate_a_parede(rosto, lugar + Vector3.UP * 0.1)
		if livre.length() > melhor.length() + 0.01:
			melhor = livre
	# Mira abaixo do rosto: o painel cobre a metade de baixo da tela.
	_camera.look_at_from_position(rosto + melhor, rosto + Vector3.DOWN * 0.38)
	_camera_anterior = get_viewport().get_camera_3d()
	_camera.make_current()
	_jogador.visible = false


## `ida` encurtada para parar antes do que for sólido, na camada 1 ou na dos pilares e moradores.
## Varre com uma bola, não com um raio: um poste rente à linha também tapa o rosto.
func _ate_a_parede(rosto: Vector3, ida: Vector3) -> Vector3:
	var bola := PhysicsShapeQueryParameters3D.new()
	bola.shape = SphereShape3D.new()
	bola.shape.radius = FOLGA_CAMERA
	bola.transform.origin = rosto
	bola.motion = ida
	bola.collision_mask = 1 | Mundo.CAMADA_MURO_INVISIVEL
	bola.exclude = [_jogador.get_rid()]
	var dono: Node = _quem if _quem is Morador else _quem.get_parent()
	if dono is CollisionObject3D:
		bola.exclude = [_jogador.get_rid(), dono.get_rid()]
	var livre := _jogador.get_world_3d().direct_space_state.cast_motion(bola)[0]
	return ida.normalized() * maxf(ida.length() * livre, FOLGA_CAMERA)


func _montar() -> void:
	var painel := PanelContainer.new()
	add_child(painel)
	painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)
	painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	painel.custom_minimum_size.x = LARGURA
	var coluna := coluna_em(painel, 16)
	var topo := linha_em(coluna, 16)
	rotulo(topo, _quem.dados.nome, "Titulo")
	rotulo(topo, _quem.dados.get("oficio", ""), "Fraco").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vao(topo)
	var moeda := TextureRect.new()
	moeda.texture = Casa.icone_de("ouro")
	moeda.custom_minimum_size = Vector2(40.0, 40.0)
	moeda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	moeda.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	topo.add_child(moeda)
	_ouro.theme_type_variation = "Ouro"
	topo.add_child(_ouro)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.custom_minimum_size = Vector2(LARGURA, 96.0)
	coluna.add_child(_texto)
	_opcoes.add_theme_constant_override("separation", 8)
	coluna.add_child(_opcoes)
	teclas(coluna, TEXTOS.conversa.teclas)
	_escuro.color = Color.BLACK
	_escuro.modulate.a = 0.0
	_escuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_escuro)
	_escuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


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

## `lista`: [texto, ação, preço ou nada]. O foco volta para `foco`, para comprar várias vezes sem
## procurar a linha.
func _mostrar(lista: Array, foco: int = 0) -> void:
	esvaziar(_opcoes)
	for linha: Array in lista:
		var b := botao(_opcoes, linha[0], linha[1])
		if linha.size() > 2:
			_por_preco(b, TEXTOS.conversa.preco % linha[2])
	dar_a_volta(_opcoes.get_child(0), _opcoes.get_child(-1))
	(_opcoes.get_child(mini(foco, lista.size() - 1)) as Button).grab_focus()


## Preço encostado à direita da linha, em ouro; escuro quando a linha está acesa.
func _por_preco(b: Button, texto: String) -> void:
	var preco := rotulo(b, texto, "Ouro")
	preco.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preco.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE, Control.PRESET_MODE_MINSIZE, 0)
	preco.offset_left -= 20.0
	preco.offset_right -= 20.0
	var tinta := preco.get_theme_color("tinta", "Cores")
	b.focus_entered.connect(preco.add_theme_color_override.bind("font_color", tinta))
	b.focus_exited.connect(preco.remove_theme_color_override.bind("font_color"))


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
		"espadas":
			lista = _ofertas_espadas()
			lista.append([TEXTOS.armaduras.opcao, _mostrar_conjuntos])
		"pocoes": lista = _ofertas_pocoes()
		"forja": lista = _ofertas_forja()
		"pousada": lista = _ofertas_pousada()
		"missoes": lista = _ofertas_missoes()
	if _quem is Morador:
		lista.append([TEXTOS.conversa.voltar, func() -> void: _inicio(_quem.proxima_fala())])
	else:
		lista.append([TEXTOS.conversa.sair, fechar])
	_mostrar(lista, foco)


## Tenta, responde com o texto certo e refaz a lista com o foco na mesma linha.
func _responder(recusa: String, sucesso: String) -> void:
	var foco := get_viewport().gui_get_focus_owner()
	var linha := foco.get_index() if foco and foco.get_parent() == _opcoes else 0
	if recusa != "":
		som("menu_erro")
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
		var nome: String = Loja.nome_da_arma(i + 1)
		var texto: String = TEXTOS.ofertas.dano % [nome, Loja.ITENS.espadas[i].dano]
		lista.append([texto, _comprar.bind(id, nome), Loja.preco(id)])
	return lista


func _mostrar_conjuntos(foco: int = 0) -> void:
	falar(TEXTOS.armaduras.titulo)
	var lista: Array = []
	for conjunto: String in Armadura.DADOS.conjuntos:
		var dados: Dictionary = Armadura.DADOS.conjuntos[conjunto]
		var defesa := 0
		for lugar in Armadura.LUGARES:
			defesa += int(Armadura.peca("%s_%s" % [conjunto, lugar]).defesa)
		lista.append([TEXTOS.armaduras.conjunto % [dados.nome, defesa, int(dados.nivel)], _mostrar_pecas.bind(conjunto)])
	lista.append([TEXTOS.conversa.voltar, _abrir_servico])
	_mostrar(lista, foco)


func _mostrar_pecas(conjunto: String, foco: int = 0) -> void:
	var lista: Array = []
	for lugar in Armadura.LUGARES:
		var id := "%s_%s" % [conjunto, lugar]
		var peca := Armadura.peca(id)
		if Armadura.tem(id):
			lista.append([TEXTOS.armaduras.tem % peca.nome, _comprar_peca.bind(id, lista.size())])
		else:
			lista.append([TEXTOS.armaduras.oferta % [peca.nome, int(peca.defesa)], _comprar_peca.bind(id, lista.size()), int(peca.preco)])
	lista.append([TEXTOS.conversa.voltar, _mostrar_conjuntos.bind(Armadura.DADOS.conjuntos.keys().find(conjunto))])
	_mostrar(lista, foco)


func _comprar_peca(id: String, linha: int) -> void:
	var recusa := Armadura.motivo_compra(id)
	var peca := Armadura.peca(id)
	if Armadura.comprar(id):
		falar(TEXTOS.armaduras["vestiu" if Jogo.partida.armaduras[peca.lugar] == id else "comprou"] % peca.nome)
	else:
		som("menu_erro")
		falar(TEXTOS.armaduras.get(recusa, TEXTOS.respostas.get(recusa, "")))
	_mostrar_pecas(peca.conjunto, linha)


func _ofertas_pocoes() -> Array:
	var itens := Jogo.partida.inventario.itens
	var nome: String = Loja.ITENS.nomes.pocao
	var texto: String = TEXTOS.ofertas.pocao % [nome, Loja.ITENS.pocao.cura, itens.get("pocao", 0), Inventario.MAX_POCOES]
	var lista: Array = [[texto, _comprar.bind("pocao", nome), Loja.preco("pocao")]]
	for id: String in Loja.ITENS.venda:
		if itens.get(id, 0) > 0:
			var valor := int(Loja.ITENS.venda[id])
			lista.append([TEXTOS.ofertas.vender % [Loja.ITENS.nomes[id], itens[id]], func() -> void:
				_responder("" if Loja.vender(id) else "sem_item", TEXTOS.respostas.vendeu % valor), valor])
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
	var texto: String = TEXTOS.ofertas.reforco % [Loja.nome_da_arma(inv.espada), inv.reforco() + 1, dano, dano + int(pede.dano), ", ".join(materiais)]
	return [[texto, func() -> void:
		var recusa := Loja.motivo_reforco()
		Loja.reforcar()
		_responder(recusa, TEXTOS.respostas.reforcou % inv.reforco()), int(pede.ouro)]]


func _ofertas_pousada() -> Array:
	var precos: Dictionary = Loja.ITENS.pousada
	return [
		[TEXTOS.ofertas.dormir_manha, _dormir.bind("manha"), int(precos.noite)],
		[TEXTOS.ofertas.dormir_noite, _dormir.bind("noite"), int(precos.noite)],
		[TEXTOS.ofertas.devolver_pontos, func() -> void:
			_responder(Pousada.devolver_pontos(), TEXTOS.respostas.devolveu), int(precos.devolver_pontos)],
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


## Primeira conversa na guilda: o herói diz quem é, entra no livro e já ouve a primeira missão.
func _apresentar() -> void:
	falar(_quem.dados.get("boas_vindas", TEXTOS.guilda.boas_vindas))
	_mostrar([[TEXTOS.guilda.apresentar % Jogo.partida.personagem.nome, func() -> void:
		QuadroMissoes.combinar("falou", "guilda")
		Som.tocar("missao_cumprida")
		falar(TEXTOS.guilda.apresentado % Jogo.partida.personagem.nome)
		_listar()], [TEXTOS.conversa.sair, fechar]])


func _situacao_da_missao() -> String:
	var partida := Jogo.partida
	var missao := partida.missoes.atual()
	match partida.etapa_da_missao():
		"fim": return TEXTOS.respostas.sem_missoes
		"apresentar": return TEXTOS.guilda.so_apresentado
		"aceitar": return TEXTOS.guilda.oferta % [missao.nome, missao.pedido, missao.xp, missao.ouro]
		"pronta": return TEXTOS.respostas.missao_pronta
	return TEXTOS.respostas.missao_andamento % [missao.pedido, missao.objetivo, partida.missoes.progresso(partida.feitos), missao.quantidade]


func _ofertas_missoes() -> Array:
	var missao := Jogo.partida.missoes.atual()
	var etapa := Jogo.partida.etapa_da_missao()
	if etapa == "aceitar":
		return [[TEXTOS.ofertas.aceitar % missao.nome, func() -> void:
			QuadroMissoes.combinar("aceitou", missao.id)
			falar(TEXTOS.guilda.aceita + "\n" + _situacao_da_missao())
			_listar()]]
	if etapa != "pronta":
		return []
	return [[TEXTOS.ofertas.entregar % missao.nome, func() -> void:
		var feita := QuadroMissoes.entregar()
		falar(TEXTOS.respostas.missao_entregue % [feita.nome, feita.xp, feita.ouro] + "\n" + _situacao_da_missao())
		_listar()]]


func fechar() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_camera_anterior) and _camera_anterior.is_inside_tree():
		_camera_anterior.make_current()
	if is_instance_valid(_jogador):
		_jogador.visible = true
	if _quem is Morador and not _quem.is_queued_for_deletion():
		_quem.terminar_conversa()
	super()
