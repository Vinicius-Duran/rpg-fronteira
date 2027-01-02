class_name Travessia
extends CanvasLayer
## Leva o herói de uma região para outra: a tela escurece, a cena nova entra no lugar da antiga e clareia.
## No escuro aparece o mapa de para onde se vai, aproximado em onde se chega, com o nome e uma dica. Nada ali espera
## por ninguém: a troca dura o que a carga durar.
## É o próprio nó do herói que passa para a cena nova: vida, fôlego, recargas e a arma na mão vão com ele.

const ESCURECER := 0.3
const CLAREAR := 0.45
## Quadros no escuro com a região nova já na árvore: o primeiro desenho dela e o chão da física.
const QUADROS_NO_ESCURO := 4
const AO_MESMO_TEMPO := 2 # com mais, os quadros de quem ainda está jogando engasgam
const MAPA_DE_NOITE := Color(0.46, 0.58, 0.82)
const APROXIMACAO := 1.7 # do mapa na cortina
const CAMADA := 15 # por cima das telas do jogo e por baixo das faixas de cena

static var em_curso: bool = false
static var _reservas := {} # região -> o que falta pedir, o que foi pedido e o que já chegou

var _cortina := ColorRect.new()
var _vista := VistaMapa.new()
var _jogador: Jogador
var _passo := Vector3.ZERO # quem entra andando continua andando enquanto escurece
## Medida da última troca, em ms: espera pela carga, parado no quadro da troca e total no escuro.
static var ultima := {"espera": 0.0, "troca": 0.0, "escuro": 0.0}


## Carrega a região em segundo plano, um pouco por chamada: quem está perto chama a cada quadro. Devolve se acabou.
## Além da cena, vai o que os scripts dela só pedem ao montar ("carrega", em dados/continente.json). Fica tudo
## guardado até a troca: sem isso, a tela pararia alguns segundos no escuro lendo modelo do disco.
static func preparar(regiao: String) -> bool:
	if not Regiao.existe(regiao):
		return true
	if not _reservas.has(regiao):
		_reservas[regiao] = {"fila": _tudo_de(regiao), "pedidos": [], "prontos": []}
	var r: Dictionary = _reservas[regiao]
	for caminho: String in r.pedidos.duplicate():
		if ResourceLoader.load_threaded_get_status(caminho) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			r.pedidos.erase(caminho)
			r.prontos.append(ResourceLoader.load_threaded_get(caminho))
	while r.pedidos.size() < AO_MESMO_TEMPO and not r.fila.is_empty():
		var caminho: String = r.fila.pop_front()
		if ResourceLoader.load_threaded_request(caminho) == OK:
			r.pedidos.append(caminho)
	return r.pedidos.is_empty() and r.fila.is_empty()


static func _tudo_de(regiao: String) -> Array:
	var tudo := [Regiao.cena_de(regiao), TelaMapa.pintura_de(regiao)]
	for caminho: String in TelaMapa.DADOS.mapas.get(regiao, {}).get("carrega", []):
		if not caminho.ends_with("/"):
			tudo.append(caminho)
			continue
		for arquivo in ResourceLoader.list_directory(caminho):
			if arquivo.get_extension() in ["glb", "gltf", "tscn", "scn", "res", "png"]:
				tudo.append(caminho + arquivo)
	return tudo


## Solta o que `preparar` carregou: depois da troca, ou porque quem chegou perto desistiu.
static func soltar(regiao: String) -> void:
	_reservas.erase(regiao)


## `caiu`: o herói não foi andando, foi levado para a pousada.
static func ir(de: Regiao, regiao: String, chegada: String, caiu: bool = false) -> void:
	if em_curso or not Regiao.existe(regiao):
		return
	em_curso = true
	var nova := Travessia.new()
	de.get_tree().root.add_child(nova)
	nova._levar(de, regiao, chegada, caiu)


func _init() -> void:
	layer = CAMADA
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cortina.theme = load("res://interface/tema.tres")
	_cortina.color = _cortina.theme.get_color("tinta", "Cores")
	_cortina.color.a = 1.0
	_cortina.modulate.a = 0.0
	_cortina.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cortina)
	_vista.hide()
	_vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cortina.add_child(_vista)


func _exit_tree() -> void:
	em_curso = false


func _physics_process(delta: float) -> void:
	if _passo != Vector3.ZERO:
		_jogador.global_position += _passo * delta


func _levar(de: Regiao, regiao: String, chegada: String, caiu: bool) -> void:
	_jogador = de._jogador
	_montar_letreiro(regiao)
	if preparar(regiao): # quem veio andando já trouxe tudo carregado; quem caiu vê o mapa assim que ele chegar
		_mostrar_mapa(regiao, chegada)
	if not caiu:
		_passo = Vector3(_jogador.velocity.x, 0.0, _jogador.velocity.z)
	_jogador.alvo = null
	_jogador.invulneravel = true
	_jogador.estado = "assistindo" # nenhum comando, nem F4 nem as telas, é aceito até o fim
	_jogador.velocity = Vector3.ZERO
	await _clarear(1.0, ESCURECER)
	_passo = Vector3.ZERO
	var escuro := Time.get_ticks_usec()
	await get_tree().process_frame # o preto já cheio na tela antes de ela parar
	while not preparar(regiao):
		if not _vista.visible and ResourceLoader.has_cached(Regiao.cena_de(regiao)) and ResourceLoader.has_cached(TelaMapa.pintura_de(regiao)):
			_mostrar_mapa(regiao, chegada)
		await get_tree().process_frame
	ultima.espera = (Time.get_ticks_usec() - escuro) / 1000.0
	if not _vista.visible:
		_mostrar_mapa(regiao, chegada)
		await get_tree().process_frame # a montagem para a tela no que estiver desenhado
	var pacote := load(Regiao.cena_de(regiao)) as PackedScene
	var onde := de
	if pacote:
		var antes := Time.get_ticks_usec()
		onde = _trocar(de, pacote.instantiate(), chegada)
		ultima.troca = (Time.get_ticks_usec() - antes) / 1000.0
	else: # arquivo estragado: melhor ficar do lado de cá do que no escuro
		push_error("Não deu para abrir a região " + regiao)
		_jogador.teletransportar(de.ponto_da_pousada().global_position)
	soltar(regiao)
	_jogador._tocar_animacao(Jogador.espera_de(_jogador._arma), true)
	for i in QUADROS_NO_ESCURO:
		await get_tree().physics_frame
		await get_tree().process_frame
	ultima.escuro = (Time.get_ticks_usec() - escuro) / 1000.0
	_jogador.invulneravel = false
	_jogador.estado = "livre"
	onde._hud.mostrar_regiao(onde.local_atual)
	if caiu:
		onde.avisar_queda()
	await _clarear(0.0, CLAREAR)
	queue_free()


## A faixa do nome, embaixo, e a dica ao lado dele.
func _montar_letreiro(regiao: String) -> void:
	var textos: Dictionary = Conversa.TEXTOS.travessia
	var faixa := PanelContainer.new()
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cortina.add_child(faixa)
	faixa.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 48)
	faixa.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var linha := Tela.linha_em(faixa, 64)
	var nome := Tela.rotulo(linha, TelaMapa.DADOS.mapas[regiao].nome, "Marca")
	nome.add_theme_constant_override("outline_size", 0)
	Tela.vao(linha)
	var dica := Tela.coluna_em(linha, 6)
	dica.alignment = BoxContainer.ALIGNMENT_CENTER
	Tela.rotulo(dica, textos.titulo, "Rotulo").add_theme_color_override("font_color", nome.get_theme_color("holo", "Cores"))
	Tela.paragrafo(dica, textos.dicas.pick_random(), "Subtitulo", 540.0)


## O mapa com a névoa que o jogador conhece, mais a zona em que ele vai pisar, e a seta em onde se chega.
func _mostrar_mapa(regiao: String, chegada: String) -> void:
	var onde := ponto_de_chegada(regiao, chegada)
	var z := onde.origin.z
	_vista.pintar(load(TelaMapa.pintura_de(regiao)), TelaMapa.faixas(regiao, func(zona: Dictionary) -> bool:
		return zona.id in Jogo.partida.descobertos or (z >= zona.de and z < zona.ate)), TelaMapa.RASTRO_REGIAO)
	_vista.heroi_uv = TelaMapa.uv_do_mundo(onde.origin.x, z, regiao)
	_vista.heroi_angulo = Vector2(onde.basis.z.z, -onde.basis.z.x).angle()
	# Um pouco abaixo do meio da pintura: a faixa do nome cobre o pé da tela.
	_vista.enquadrar(_vista.heroi_uv + Vector2(0.0, 0.05), APROXIMACAO)
	_vista.modulate = MAPA_DE_NOITE if Jogo.partida.relogio.eh_noite() else Color.WHITE # o clarão do mapa ofuscaria quem vem do escuro
	_vista.show()


## Lê o marcador na cena ainda fechada. Se ele mora numa cena de dentro (a pousada de Firstia), vale o meio da zona.
static func ponto_de_chegada(regiao: String, chegada: String) -> Transform3D:
	var pacote := load(Regiao.cena_de(regiao)) as PackedScene
	var cena := pacote.get_state() if pacote else null
	for i in cena.get_node_count() if cena else 0:
		if cena.get_node_name(i) == chegada:
			for k in cena.get_node_property_count(i):
				if cena.get_node_property_name(i, k) == "transform":
					return cena.get_node_property_value(i, k)
	var zonas: Array = TelaMapa.DADOS.mapas[regiao].zonas
	var achadas := zonas.filter(func(zona: Dictionary) -> bool: return chegada == "pousada_" + zona.id)
	var meio: Array = (achadas if not achadas.is_empty() else zonas)[0].pos
	return Transform3D(Basis.IDENTITY, Vector3(meio[0], 0, meio[1]))


func _trocar(de: Regiao, nova: Regiao, chegada: String) -> Regiao:
	var arvore := get_tree()
	var pai := de.get_parent()
	var era_a_cena := arvore.current_scene == de
	nova._chegada = chegada
	nova._veio_da_cena = de.em_jogo()
	var sobra := nova.get_node("Jogador")
	nova.remove_child(sobra)
	sobra.free()
	_jogador.owner = null
	de.remove_child(_jogador)
	_jogador.caiu.disconnect(de.levar_para_pousada)
	nova.add_child(_jogador)
	nova.move_child(_jogador, 0)
	_jogador.owner = nova # é dele que vem o nome %Jogador
	pai.remove_child(de)
	de.free()
	pai.add_child(nova)
	if era_a_cena:
		arvore.current_scene = nova
	return nova


func _clarear(ate: float, duracao: float) -> void:
	var tween := create_tween()
	tween.tween_property(_cortina, "modulate:a", ate, duracao)
	await tween.finished
