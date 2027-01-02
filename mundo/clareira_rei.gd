class_name ClareiraRei
extends EncontroChefe
## A luta contra o Rei Goblin: o trono, a entrada, a virada na metade da vida, os reforços, a fuga e
## a vitória. Instanciada em Floresta/PontoRei; tudo é medido a partir daqui, nunca por coordenada.

const CENA_GOBLIN := preload("res://atores/monstro.tscn")
const COR_REI := Color(1.0, 0.72, 0.25)
# Os reforços surgem dos dois lados do rei, fora do alcance imediato do jogador.
const DISTANCIA_REFORCO := 6.0
const INTERVALO_DO_AVISO := 6.0 # quem insiste de longe não enche a tela

var estado: String = "esperando"
var luta: LutaChefe = LutaChefe.new()

var _reforcos: Array[Monstro] = []
var _apresentado: bool = false
var _espera_do_aviso: float = 0.0

@onready var _rei: ReiGoblin = $ReiGoblin

func _ready() -> void:
	super._ready()
	_rei.trono = ($Trono as TronoRei).corpo
	_rei.add_collision_exception_with(_rei.trono)
	_rei.morreu.connect(_ao_vencer)
	_rei.rugiu.connect(_ao_rugir)
	_rei.provocado.connect(_ao_provocar, CONNECT_DEFERRED) # a cena corta o golpe do herói: só depois de ele acabar de acertar
	if _jogador:
		_jogador.caiu.connect(_ao_cair)
		_jogador.pocao_usada.connect(luta.pocao_usada)
	if Jogo.partida and Jogo.partida.encerrados.has(_rei.id): # vencido antes de o herói sair da região
		estado = "vencido"
		_rei.estado = "morto"
		_rei.hide()
		_rei._colisao.disabled = true
		_rei.set_physics_process(false)

func _physics_process(delta: float) -> void:
	if _jogador == null:
		return
	_espera_do_aviso = maxf(_espera_do_aviso - delta, 0.0)
	var dormiu := _dormiu()
	match estado:
		"esperando":
			if _jogador.estado != "caido" and _distancia_do_jogador() <= _medida("raio_entrada"):
				_comecar()
		"lutando":
			if _distancia_do_jogador() > _medida("raio_fuga"):
				_abandonar()
		"vencido":
			if dormiu:
				estado = "esperando"
				_rei.show()
				_rei.recomecar()

## Flecha no trono. Começa a luta só de mais perto do que a distância em que ela se perde, com folga.
func _ao_provocar() -> void:
	if estado != "esperando" or _jogador == null or _jogador.estado == "caido":
		return
	if _distancia_do_jogador() <= _medida("raio_provocacao"):
		_comecar()
	elif _espera_do_aviso == 0.0:
		_espera_do_aviso = INTERVALO_DO_AVISO
		_chamar_hud("avisar", [Conversa.TEXTOS.avisos.chefe_longe, Conversa.TEXTOS.avisos.chefe_longe_texto % _rei._dados["nome"]])

func _medida(nome: String) -> float:
	return float(_rei._dados[nome])

func _comecar() -> void:
	estado = "lutando"
	luta.iniciar()
	Som.musica_de_luta("chefe")
	# Depois da primeira vez a luta recomeça só com o rugido: repetir a cena a cada tentativa cansa.
	if _apresentado:
		_rei.rugir()
		_mostrar_barra()
		return
	await _apresentar()
	_apresentado = estado == "lutando" # interrompida, ela volta na próxima
	await _fechar_cena()
	if estado == "lutando": # o próprio rugido termina em _rei.lutar()
		_mostrar_barra()

func _mostrar_barra() -> void:
	_chamar_hud("mostrar_chefe", [_rei._dados["nome"], _rei])

## Do trono para o alto: o rei levanta, a câmera sobe pelo corpo e ele ruge com o nome na tela.
func _apresentar() -> void:
	var rei := _rei.global_position
	var frente := _rei.global_basis.z
	var lado := _rei.global_basis.x
	_abrir_cena(rei + frente * 9.0 + lado * 1.5 + Vector3.UP * 0.7, rei + Vector3.UP * 1.4, 42.0)
	await _mover_camera(rei + frente * 6.2 + lado * 2.2 + Vector3.UP * 0.6, rei + Vector3.UP * 1.7, 1.3)
	if estado != "lutando":
		return
	_rei.levantar()
	await _mover_camera(rei + frente * 5.4 + lado * 2.4 + Vector3.UP * 0.8, rei + frente * 0.6 + Vector3.UP * 2.6, 1.0)
	if estado != "lutando":
		return
	# Ele salta do trono e cai na frente da câmera.
	_abrir_cena(rei + frente * 12.4 + lado * 3.6 + Vector3.UP * 0.8, rei + frente * 2.0 + Vector3.UP * 2.6, 46.0)
	_rei.rugir()
	_cartaz(_rei._dados["nome"], _rei._dados["titulo"], 2.6, COR_REI)
	await _mover_camera(rei + frente * 13.0 + lado * 3.4 + Vector3.UP * 1.2, rei + frente * 7.2 + Vector3.UP * 2.3, 2.0, Tween.TRANS_CUBIC)

func _ao_rugir() -> void:
	if _rei.fase != 2 or estado != "lutando":
		return
	for i in int(_rei._dados["fase_2"]["reforcos"]):
		var lado := 1.0 if i % 2 == 0 else -1.0
		var goblin: Monstro = CENA_GOBLIN.instantiate()
		# "position" antes de entrar na árvore: Monstro._ready grava a origem na hora.
		goblin.position = global_transform.affine_inverse() * (_rei.global_position + _rei.global_basis.x * lado * DISTANCIA_REFORCO)
		add_child(goblin)
		_reforcos.append(goblin)
		goblin.estado = "perseguindo"
		Efeitos.poeira(self, goblin.global_position, 1.6, 14)
		Efeitos.pedras(self, goblin.global_position, 6.0, 8)

func _ao_cair() -> void:
	if estado == "lutando":
		_abandonar()

func _abandonar() -> void:
	luta.abandonar()
	Som.musica_de_luta("")
	estado = "esperando"
	_rei.recomecar()
	_dispensar_reforcos()
	_chamar_hud("esconder_chefe")

func _dispensar_reforcos() -> void:
	for goblin in _reforcos:
		if is_instance_valid(goblin):
			Efeitos.poeira(self, goblin.global_position, 1.0, 8)
			goblin.queue_free()
	_reforcos.clear()

func _ao_vencer(_monstro: Monstro) -> void:
	estado = "vencido"
	Jogo.partida.encerrados[_rei.id] = true
	Som.musica_de_luta("")
	_dispensar_reforcos()
	_chamar_hud("esconder_chefe")
	# "matou" e a recompensa ficam com Jogador.registrar_abate, como em qualquer monstro: registrar
	# aqui também contaria o rei duas vezes.
	var feitos := luta.vencer()
	feitos.erase("matou")
	var liberadas := _registrar_feitos(feitos, _rei.id)
	await _cena_da_vitoria()
	liberadas.map(_anunciar_suprema)

## Um instante em câmera lenta no golpe final.
func _cena_da_vitoria() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.25
	await get_tree().create_timer(0.9, true, false, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.4, false).timeout
