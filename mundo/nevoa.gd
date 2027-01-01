class_name NevoaLycaon
extends EncontroChefe
## A área de Lycaon: à noite a névoa cerca 32 m do fundo da floresta. Entrar começa a caçada, sair ou
## cair encerra, e quem aguenta até o fim é reconhecido. O tempo que falta nunca aparece em número:
## a treva se fecha, os olhos do lobo ardem mais e a lua só volta no reconhecimento (EscuridaoLycaon).
## Instanciada em Floresta/PontoLycaon; tudo é medido a partir daqui.

const RAIO := 32.0
const DURACAO_SURGIR := 2.5
# A câmera recua na caçada: ele é grande demais para o enquadramento de sempre.
const RECUO_CAMERA := 2.8
const COR_LYCAON := Color(0.45, 0.65, 1.0)

var estado: String = "esperando" # esperando, chegando, cacando, despedindo, encerrado
var encontro: EncontroLycaon
var clone: Lycaon = null

var _apresentado: bool = false
var _dia_da_cacada: int = -1
var _dia_reconhecido: int = -1
var _forca: float = 0.0
var _dissipar: float = 0.0
var _escuridao: EscuridaoLycaon
var _parede: CollisionShape3D
var _recuo: float = 0.0
var _tween_braco: Tween

@onready var lycaon: Lycaon = $Lycaon

func _ready() -> void:
	super._ready()
	lycaon.centro = global_position
	_montar()

func _physics_process(delta: float) -> void:
	if _jogador == null or Jogo.partida == null:
		return
	var dentro := _distancia_do_jogador() <= RAIO
	var vivo := _jogador.estado != "caido"
	match estado:
		"esperando":
			if dentro and vivo and _ha_nevoa():
				_comecar()
		"chegando":
			if not vivo:
				_encerrar()
		"cacando":
			lycaon.ritmo = lerpf(1.0, float(lycaon._dados["ritmo_final"]), _progresso())
			match encontro.avancar(delta, dentro, vivo):
				"encerrado":
					_encerrar()
				"sobreviveu":
					_reconhecer()
		"encerrado":
			if not dentro:
				estado = "esperando"
	if estado in ["chegando", "cacando", "despedindo"]:
		_espantar_outros()
	_atualizar_nevoa(delta)

## Nenhum outro monstro se mete na caçada dele.
func _espantar_outros() -> void:
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro != lycaon and monstro.estado in ["perseguindo", "preparando", "atacando"] and monstro.global_position.distance_to(global_position) < RAIO + 15.0:
			monstro.estado = "voltando"

func _recuar_camera(metros: float) -> void:
	if _tween_braco: # entrou e saiu depressa: a volta parte de onde a ida estava
		_tween_braco.kill()
	# O braço da câmera só muda no tique da física: no mesmo passo, os dois andam juntos em qualquer máquina.
	_tween_braco = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween_braco.tween_method(_por_recuo, _recuo, metros, 1.0).set_trans(Tween.TRANS_SINE)

func _por_recuo(metros: float) -> void:
	_recuo = metros
	_jogador.recuar_camera("nevoa", metros)

## Onde o jogador está no chão, mesmo no meio de um pulo.
func _pes_do_jogador() -> Vector3:
	var ponto := _jogador.global_position
	ponto.y = lycaon._chao(ponto, ponto.y)
	return ponto

## De noite, menos na noite em que ele já reconheceu o jogador. Uma caçada em curso atravessa o amanhecer.
func _ha_nevoa() -> bool:
	return Jogo.partida.relogio.eh_noite() and Jogo.partida.relogio.dia != _dia_reconhecido

func _progresso() -> float:
	return clampf(encontro.tempo / EncontroLycaon.DURACAO, 0.0, 1.0) if encontro else 0.0

func _comecar() -> void:
	encontro = EncontroLycaon.new()
	_dia_da_cacada = Jogo.partida.relogio.dia
	_recuar_camera(RECUO_CAMERA)
	Som.musica_de_luta("chefe")
	estado = "chegando"
	# Do outro lado da área, no fundo da névoa.
	var direcao := (global_position - _jogador.global_position).slide(Vector3.UP)
	direcao = direcao.normalized() if direcao.length() > 1.0 else Vector3.BACK
	var ponto := _jogador.global_position + direcao * 17.0
	ponto = global_position + (ponto - global_position).slide(Vector3.UP).limit_length(RAIO - 4.0)
	lycaon.aparecer(ponto)
	if not _apresentado:
		_apresentado = true
		await _apresentar(direcao)
		await _fechar_cena()
	else: # sem a cena, é o uivo que avisa que a caçada começou
		Som.tocar("lycaon_uivo", ponto)
	if estado == "chegando":
		estado = "cacando"
		lycaon.cacar()

## Primeiro os olhos no escuro, depois o tamanho dele.
func _apresentar(direcao: Vector3) -> void:
	var heroi := _pes_do_jogador()
	var lado := direcao.cross(Vector3.UP)
	_virar_heroi(lycaon.global_position)
	lycaon.andar_ate(heroi + direcao * 8.5, 2.6)
	_abrir_cena(heroi - direcao * 3.2 + lado * 1.1 + Vector3.UP * 1.0, heroi + direcao * 8.0 + Vector3.UP * 2.2, 50.0)
	await _mover_camera(heroi - direcao * 2.6 + lado * 1.3 + Vector3.UP * 0.8, heroi + direcao * 6.0 + Vector3.UP * 2.3, 2.6)
	if estado != "chegando":
		return
	_abrir_cena(heroi + direcao * 1.5 + lado * 5.6 + Vector3.UP * 0.7, lycaon.global_position + Vector3.UP * 2.2 - direcao * 1.0, 56.0)
	lycaon.corpo.ir("uivar", 0.5)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	_cartaz(lycaon._dados["nome"], lycaon._dados["titulo"], 2.6, COR_LYCAON)
	Efeitos.onda(self, lycaon.global_position, 14.0, COR_LYCAON, 1.0)
	_tremer(3.0)
	await _mover_camera(heroi + direcao * 0.6 + lado * 6.0 + Vector3.UP * 0.9, lycaon.global_position + Vector3.UP * 2.4 - direcao * 1.0, 2.2, Tween.TRANS_CUBIC)

func _encerrar() -> void:
	estado = "encerrado"
	encontro = null
	_recuar_camera(0.0)
	Som.musica_de_luta("")
	lycaon.ir_embora()

## Ele para, chega perto, baixa a cabeça e uiva: a névoa se abre e a lua entra.
func _reconhecer() -> void:
	estado = "despedindo"
	Som.musica_de_luta("")
	_dia_reconhecido = _dia_da_cacada # pode ter amanhecido no meio
	var liberadas := _registrar_feitos(["sobreviveu"], lycaon.id)
	lycaon.assistir()
	var heroi := _pes_do_jogador()
	var direcao := (global_position - heroi).slide(Vector3.UP)
	direcao = direcao.normalized() if direcao.length() > 1.0 else Vector3.BACK
	var lado := direcao.cross(Vector3.UP)
	# O corte da câmera esconde a troca de lugar.
	lycaon.global_position = heroi + direcao * 12.0
	lycaon.rotation.y = atan2(-direcao.x, -direcao.z)
	lycaon.corpo.ir("altiva", 0.0)
	lycaon.corpo.olhar = heroi + Vector3.UP * 1.5
	lycaon.andar_ate(heroi + direcao * 5.6, 2.1)
	_virar_heroi(lycaon.global_position)
	_abrir_cena(heroi - direcao * 3.4 - lado * 1.2 + Vector3.UP * 0.9, heroi + direcao * 7.0 + Vector3.UP * 2.0, 46.0)
	await _mover_camera(heroi - direcao * 2.6 - lado * 1.5 + Vector3.UP * 1.0, heroi + direcao * 5.0 + Vector3.UP * 2.0, 3.2)
	# Frente a frente, de perfil: os olhos passam do vermelho ao azul enquanto a cabeça desce.
	var meio := heroi + direcao * 2.6
	_abrir_cena(meio + lado * 6.4 + Vector3.UP * 1.5, meio + Vector3.UP * 1.5, 44.0)
	lycaon.corpo.olhar = null
	lycaon.corpo.ir("reverencia", 1.3)
	create_tween().tween_method(lycaon.corpo.cor_dos_olhos, CorpoLobo.COR_CACA, CorpoLobo.COR_PAZ, 1.4)
	await _mover_camera(meio + lado * 5.2 + Vector3.UP * 1.3, meio + Vector3.UP * 1.4, 2.8)
	lycaon.corpo.ir("uivar", 0.7)
	Som.tocar("lycaon_uivo", lycaon.global_position)
	_abrir_cena(heroi - lado * 5.0 - direcao * 1.6 + Vector3.UP * 0.6, heroi + direcao * 3.2 + Vector3.UP * 2.0, 60.0)
	_cartaz(lycaon._dados["nome"], lycaon._dados["reconhece"], 3.0, COR_LYCAON)
	create_tween().tween_property(self, "_dissipar", 1.0, 2.4)
	for i in 3:
		Efeitos.onda(self, lycaon.global_position, 12.0 + 6.0 * i, COR_LYCAON, 1.0 + 0.3 * i)
	_tremer(4.0)
	await _mover_camera(heroi - lado * 5.8 - direcao * 2.4 + Vector3.UP * 0.7, heroi + direcao * 3.4 + Vector3.UP * 2.3, 2.8)
	lycaon.corpo.ir("neutra", 0.6)
	lycaon.ir_embora()
	await get_tree().create_timer(0.9, false).timeout
	_recuar_camera(0.0)
	await _fechar_cena()
	estado = "encerrado"
	encontro = null
	_dissipar = 0.0
	_forca = 0.0
	liberadas.map(_anunciar_suprema)

func _virar_heroi(alvo: Vector3) -> void:
	var direcao := (alvo - _jogador.global_position).slide(Vector3.UP)
	_jogador._visual.basis = Basis.looking_at(direcao)

# --- Névoa ---

func _montar() -> void:
	_escuridao = EscuridaoLycaon.new(RAIO)
	add_child(_escuridao)
	# Barra Shunpo e Chidori; andando, o herói atravessa.
	var barreira := StaticBody3D.new()
	barreira.collision_layer = Jogador.CAMADA_NEVOA
	barreira.collision_mask = 0
	_parede = CollisionShape3D.new()
	_parede.shape = (_escuridao.camadas[0].mesh as CylinderMesh).create_trimesh_shape()
	(_parede.shape as ConcavePolygonShape3D).backface_collision = true
	_parede.position.y = _escuridao.camadas[0].position.y
	barreira.add_child(_parede)
	add_child(barreira)

func _atualizar_nevoa(delta: float) -> void:
	var cacando := estado in ["chegando", "cacando", "despedindo"]
	_forca = move_toward(_forca, 1.0 if cacando or _ha_nevoa() else 0.0, delta / DURACAO_SURGIR)
	_parede.disabled = _forca == 0.0
	var lobos := [lycaon, clone] if is_instance_valid(clone) else [lycaon]
	_escuridao.atualizar(delta, _forca, cacando, _progresso(), _dissipar, lobos, _jogador.global_position)
	if estado in ["chegando", "cacando"]:
		for lobo: Lycaon in lobos:
			lobo.corpo.cor_dos_olhos(_escuridao.brasa())
