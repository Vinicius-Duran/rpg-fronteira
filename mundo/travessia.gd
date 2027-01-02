class_name Travessia
extends CanvasLayer
## Leva o herói de uma região para outra: a tela escurece, a cena nova entra no lugar da antiga e clareia.
## É o próprio nó do herói que passa para a cena nova: vida, fôlego, recargas e a arma na mão vão com ele.

const ESCURECER := 0.3
const CLAREAR := 0.45
## Quadros no escuro com a região nova já na árvore: o primeiro desenho dela e o chão da física.
const QUADROS_NO_ESCURO := 4
const CAMADA := 15 # por cima das telas do jogo e por baixo das faixas de cena

static var em_curso: bool = false

var _preto := ColorRect.new()
var _jogador: Jogador
var _passo := Vector3.ZERO # quem entra andando continua andando enquanto escurece
## Medida da última troca, em ms: parado no quadro da troca e total no escuro.
static var ultima := {"troca": 0.0, "escuro": 0.0}


## Começa a carregar a região em segundo plano. Chamar de novo não custa nada.
static func preparar(regiao: String) -> void:
	var cena := Regiao.cena_de(regiao)
	if Regiao.existe(regiao) and ResourceLoader.load_threaded_get_status(cena) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(cena)


## Solta o que `preparar` carregou, de quem chegou perto e desistiu.
static func desistir(regiao: String) -> void:
	var cena := Regiao.cena_de(regiao)
	if ResourceLoader.load_threaded_get_status(cena) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(cena)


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
	_preto.color = Color.BLACK
	_preto.modulate.a = 0.0
	_preto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_preto)


func _exit_tree() -> void:
	em_curso = false


func _physics_process(delta: float) -> void:
	if _passo != Vector3.ZERO:
		_jogador.global_position += _passo * delta


func _levar(de: Regiao, regiao: String, chegada: String, caiu: bool) -> void:
	_jogador = de._jogador
	if not caiu:
		_passo = Vector3(_jogador.velocity.x, 0.0, _jogador.velocity.z)
	_jogador.alvo = null
	_jogador.invulneravel = true
	_jogador.estado = "assistindo" # nenhum comando, nem F4 nem as telas, é aceito até o fim
	_jogador.velocity = Vector3.ZERO
	preparar(regiao)
	await _clarear(1.0, ESCURECER)
	_passo = Vector3.ZERO
	var escuro := Time.get_ticks_usec()
	var cena := Regiao.cena_de(regiao)
	while ResourceLoader.load_threaded_get_status(cena) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var pacote := ResourceLoader.load_threaded_get(cena) as PackedScene
	var onde := de
	if pacote:
		var antes := Time.get_ticks_usec()
		onde = _trocar(de, pacote.instantiate(), chegada)
		ultima.troca = (Time.get_ticks_usec() - antes) / 1000.0
	else: # arquivo estragado: melhor ficar do lado de cá do que no escuro
		push_error("Não deu para abrir a região " + regiao)
		_jogador.teletransportar(de.ponto_da_pousada().global_position)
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
	tween.tween_property(_preto, "modulate:a", ate, duracao)
	await tween.finished
