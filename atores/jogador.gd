class_name Jogador
extends CharacterBody3D

signal vida_mudou(vida: int, maxima: int)
## Vida paga por vontade própria (Segunda Marcha), antes do `vida_mudou`: não é dano.
signal vida_gasta
signal caiu
signal pocao_usada
signal aparou(atacante: Node3D)

const ARMAS_SEM_FIO := ["arco", "punhos", "cajado", "lanca"]
const VELOCIDADE_ANDAR := 3.5
const VELOCIDADE_CORRER := 6.0
const CUSTO_FOLEGO_CORRER := 10.0
# Em m/s²: chega a correr em 0,1 s e para em 0,14 s. No ar só um terço disso obedece às teclas.
const ACELERACAO := 60.0
const FREIO := 44.0
const CONTROLE_NO_AR := 0.35
## Velocidade em que o pé de cada passada fica parado no chão, medida no próprio herói.
const PASSADAS := {"Trote": 3.35, "Sprint": 6.2}
const MISTURA_PASSADA := 0.2
# O corpo alcança para onde o herói já olha: 83% do giro em 0,1 s.
const RITMO_GIRO := 18.0
const INCLINACAO_NA_CURVA := 0.16
const RITMO_CAMERA := 14.0
const ATRASO_MAXIMO_CAMERA := 9.0 # além disso foi teletransporte, e a câmera vai junto
const ABERTURA_CORRENDO := 7.0
const TOLERANCIA_BORDA := 0.1
const TOLERANCIA_POUSO := 0.12
# Passada a janela de acerto, andar encurta a recuperação depois deste tanto do movimento.
const SAIDA_ANDANDO := 0.05
# Gravidade própria, mais forte que a do projeto: com 9,8 um pulo de 2 m dura 1,3 s e parece flutuar.
# Com estes dois números o pulo sobe 2 m e dura 0,9 s.
const GRAVIDADE := 20.0
const VELOCIDADE_PULO := 9.0
const VELOCIDADE_ESQUIVA := 8.0
const DURACAO_ESQUIVA := 0.45
const DURACAO_INVULNERAVEL := 0.25
const CUSTO_ESQUIVA := 25.0
# Reserva e quanto volta por segundo, antes dos atributos de classe.
const FOLEGO_BASE := Vector2(100.0, 25.0)
const ENERGIA_BASE := Vector2(100.0, 5.0)
const SENSIBILIDADE_MOUSE := 0.01
const INCLINACAO_MAXIMA := deg_to_rad(75)

const JANELA_ESQUIVA_PERFEITA := 0.15
const BONUS_ENERGIA_ESQUIVA_PERFEITA := 20.0
const FATOR_DESACELERACAO_ESQUIVA_PERFEITA := 0.3
const DURACAO_DESACELERACAO_ESQUIVA_PERFEITA := 1.0

const ALCANCE_LEVE := 2.0
const ARCO_JOGADOR := deg_to_rad(120.0)
const ALCANCE_MIRA := 15.0
const DURACAO_CONGELAMENTO := 0.06
const DURACAO_CONGELAMENTO_PESADO := 0.1
const BONUS_ENERGIA_LEVE_ACERTADO := 4.0

# Com o botão ainda apertado o golpe leve desacelera a partir daqui, para a lâmina não acertar antes
# de se saber se é clique ou carga. Um clique comum dura menos que isto e não sente nada.
const TEMPO_CLIQUE_CURTO := 0.15
const RITMO_SEGURANDO := 0.3
# Sem mira travada, o golpe vira sozinho para o inimigo mais próximo quase à frente.
const ALCANCE_AJUDA := 3.5
const ARCO_AJUDA := deg_to_rad(110.0)
const DISTANCIA_DE_PARAR := 1.0
const ESCALA_CAMERA_LENTA := 0.35
const DURACAO_CAMERA_LENTA := 0.35
const CAMPO_DE_VISAO := 75.0
# Distância da câmera ao eixo do corpo: daqui para dentro o herói começa a sumir, até sumir de vez.
const CAMERA_PERTO := 0.8
const CAMERA_DENTRO := 0.45
const DURACAO_SUMIR := 0.15
const DURACAO_MAXIMA_FERIDO := 0.6
# Deslocamento das habilidades (`mover_ate`): passo curto, subindo e descendo com o relevo.
const PASSO_DESLOCAMENTO := 0.25
const ALTURA_DEGRAU := 0.3
## Fora destes (cena, suprema, ferido, caído) a poção não é bebida.
const COM_CONTROLE := ["livre", "atacando", "carregando", "aparando", "esquivando", "mergulhando"]
const FOLGA_DE_MONSTRO := 0.05
## Camada só para o que barra Shunpo e Chidori e deixa o herói andar através (a névoa de Lycaon).
const CAMADA_NEVOA := 4
const ALTURA_QUADRIL := 0.9
const DURACAO_CAMBALHOTA := 0.45
const POSE_MERGULHO := 0.34
const DURACAO_MAXIMA_MERGULHO := 3.0
const ESGOTADO := 99 # golpes no ar: quem atirou a chuva do alto só ataca de novo no chão

const CAMINHO_MONSTROS := "res://dados/monstros.json"
const CAMINHO_ITENS := "res://dados/itens.json"
# Além disso a neblina do mundo já esconde (ver mundo/ceu.gd::DISTANCIA_NEBLINA): sem este limite,
# camera_ve() considerava "visto" qualquer ponto dentro do cone da câmera, mesmo a centenas de
# metros numa trilha reta — o que travava o reaparecimento de um Grupo para sempre (Grupo._pode_
# reaparecer usa camera_ve para não reaparecer monstro debaixo do nariz do jogador).
const DISTANCIA_MAXIMA_VISAO := 80.0 # igual a Grupo.ALCANCE_VISIVEL

## Números de combate. Em cada golpe, "inicio", "pose" (onde a carga segura), "janela_de",
## "janela_ate" e "livre" são instantes da animação original, medidos pela velocidade da lâmina;
## "ritmo" é a velocidade em que ela toca. "avanco" e "salto" em metros, "giro" em graus.
static var COMBATE: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/combate.json"))
static var GOLPES: Dictionary = COMBATE.golpes # os da espada; ver `golpes_de`

var vida: int = 100
var vida_maxima: int = 100
var nivel: int = 1
var dano_base: int = 12
var folego: Recurso = Recurso.new(FOLEGO_BASE.x, FOLEGO_BASE.y)
var energia: Recurso = Recurso.new(ENERGIA_BASE.x, ENERGIA_BASE.y)
var invulneravel: bool = false
var estado: String = "livre"
var alvo: Monstro = null

## Casas 1 a 4 e a suprema (R): Habilidade ou null. Ver `reequipar`.
var habilidades: Array = [null, null, null, null]
var suprema_equipada: Habilidade = null
var _habilidades_criadas: Dictionary = {} # por id
## Mudados por habilidades enquanto duram (Segunda Marcha).
var fator_velocidade: float = 1.0
var _armaduras_no_corpo: Dictionary = {}
var fator_dano: float = 1.0

var _anexo_mao: BoneAttachment3D
var _espada: Espada # com o que as habilidades cortam
var _pecas: Array[Espada] = [] # a arma; `partes` de um golpe diz quais delas riscam o ar
var _arma: String = ""
var _golpes: Dictionary = GOLPES
var _regras: Dictionary = {} # a linha da arma em COMBATE.armas; vazia para a espada
var _atributos: Dictionary = Personagem.atributos({})
## Chance de crítico; os testes trocam.
var sorteio: Callable = randf
var _atravessados: Array = [] # monstros que a investida da lança atravessa
var _acertos: int = 0 # quantas vezes o golpe em andamento já feriu ou atirou
var _contador: ContadorGolpes
var _tempo_estado: float = 0.0
var _direcao_esquiva: Vector3 = Vector3.ZERO
var _combo: int = 0 # golpes leves já dados na sequência
var _tempo_sem_atacar: float = 0.0
var _decidindo: bool = false # o botão que começou este golpe ainda não disse se é clique ou carga
var _segurando: float = -1.0 # há quanto tempo o botão de ataque está apertado; negativo: solto
var _carga: float = 0.0
var _pos_golpe: float = 0.0 # instante da animação original em que o golpe está
var _frente_golpe: Basis
var _tempo_protegido: float = 0.0
var _direcao_passo: Vector3 = Vector3.ZERO
var _golpe_atual: Dictionary = {}
var _alvos_acertados: Array[Monstro] = []
var _clique_guardado: String = ""
var _tempo_clique_guardado: float = 0.0
var _tween_camera: Tween
## Graus somados ao campo de visão por golpes e habilidades.
var abertura_camera: float = 0.0
var _abertura_corrida: float = 0.0
var _ponto_camera: Vector3 # por onde a câmera passa, um pouco atrás do corpo
var _camera_salta_ate: int = 0 # quadro desenhado até o qual ela acompanha um teletransporte
var _embalo: Vector3 = Vector3.ZERO # velocidade trazida da corrida para dentro do golpe
var _rumo_anterior: float = 0.0
var _giro_resto: float = 0.0 # quanto o corpo ainda tem de girar até onde o herói olha
var _inclinacao: float = 0.0
var _escala_corpo: Vector3 = Vector3.ONE
var _fora_do_chao: float = 0.0
var _altura_do_chao: float = 0.0
var _pulo_guardado: float = 0.0
var _resta_golpe: float = 0.0 # recuperação que o herói cortou andando: o golpe seguinte ainda a espera
var _tempo_congelado: float = 0.0
var _velocidade_anim_salva: float = 1.0
var _tremor: float = 0.0
var _no_ar: bool = false
var _pulou_duas: bool = false
var _golpes_no_ar: int = 0
var _golpe_aereo: bool = false # o golpe em andamento segura o herói no alto
var _resta_pairar: float = 0.0
var _pairando: bool = false
var _ate_vento: float = 0.0
var _altura_mergulho: float = 0.0
var _tween_corpo: Tween
var _presenca: float = 1.0 # 0 = sumido, com a câmera dentro do corpo
var _recuos_camera: Dictionary[String, float] = {}

@onready var _visual: Node3D = $Heroi
@onready var _anim: AnimationPlayer = $Heroi/AnimationPlayer
@onready var _esqueleto: Skeleton3D = $Heroi.find_child("Skeleton3D", true, false)
@onready var _pivot: Node3D = %CameraPivot
@onready var _braco: SpringArm3D = %SpringArm3D
@onready var _camera: Camera3D = _braco.get_node("Camera3D")
@onready var _comprimento_braco: float = _braco.spring_length

func _ready() -> void:
	add_to_group("jogador")
	# Os muros invisíveis (mundo.gd::_muro_invisivel) ficam na camada 2 para a câmera ignorá-los
	# (ver _braco mais abaixo); o corpo do jogador continua precisando travar neles.
	collision_mask |= Mundo.CAMADA_MURO_INVISIVEL
	# O telhado de HomeA (mundo.gd::_construir_telhado_homeA) é a malha real, não uma caixa: medido
	# contra a própria malha, o topo fica entre 44,4° e 47,7° — acima do padrão (45°) em parte dele,
	# o que faria o herói escorregar/tremer pisando na mesma água só porque caiu num triângulo um
	# pouco mais íngreme que o vizinho. 50° cobre a faixa inteira com folga e ainda está bem longe de
	# qualquer parede de verdade do jogo (as próximas, de prédio e muralha, são verticais).
	floor_max_angle = deg_to_rad(50.0)
	# A arena ainda é a única cena jogável (o menu só chega na Tarefa 12): sem ele para escolher
	# espaço, garante uma Partida em memória para a arena continuar jogável sozinha. Espaço 0 é
	# treino — Jogo.salvar() recusa gravar nele, então nem subir de nível aqui toca num espaço de
	# save real (code review da Tarefa 7, achado 3).
	if Jogo.partida == null:
		Jogo.nova(0)
	_sincronizar_com_partida()
	vida = vida_maxima
	_anim.add_animation_library("", load("res://modelos/animacoes/heroi.res"))
	_anim.animation_finished.connect(_ao_terminar_animacao)
	_braco.add_excluded_object(get_rid())
	_contador = ContadorGolpes.new()
	add_child(_contador)
	AparenciaHeroi.vestir(_visual, Jogo.partida.personagem)
	_pivot.position.y *= AparenciaHeroi.altura(Jogo.partida.personagem)
	vestir_armaduras()
	reequipar()
	_escala_corpo = _esqueleto.scale
	interpolar(self)
	_ponto_camera = global_position
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Pública, também para monstros e moradores. Interpola só o lugar do corpo entre dois tiques da física;
## visual, câmera e efeitos pendurados nele já se movem a cada quadro desenhado.
static func interpolar(corpo: Node3D) -> void:
	corpo.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var desligar := func(filho: Node) -> void: filho.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	corpo.get_children().map(desligar)
	corpo.child_entered_tree.connect(desligar)

## Afasta a câmera. Cada um que pede tem o seu recuo, e eles se somam: ninguém guarda o comprimento do braço.
func recuar_camera(quem: String, metros: float) -> void:
	_recuos_camera[quem] = metros
	_braco.spring_length = _comprimento_braco + _recuos_camera.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)

## Montada num modelo do herói, com `nivel` de 1 a 3 escolhendo o modelo da arma. Serve também para um
## herói que é só imagem (inventário, criação de personagem). Chamada de novo, troca a arma.
static func montar_arma(modelo: Node3D, arma: String, nivel_arma: int = 1) -> Node3D:
	return Arsenal.montar(modelo, arma, nivel_arma)[0]

## Como o herói com esta arma espera parado.
static func espera_de(arma: String) -> String:
	return COMBATE.armas.get(arma, {}).get("espera", "Sword_Idle")

## Os golpes desta arma; o que ela não define é o da espada.
static func golpes_de(arma: String) -> Dictionary:
	return COMBATE.armas[arma].golpes.merged(GOLPES) if COMBATE.armas.has(arma) else GOLPES

static func vida_maxima_de(partida: Partida) -> int:
	return roundi(Progressao.vida_max(partida.progressao.nivel) * float(partida.atributos().vida))

func _armar(arma: String, nivel_arma: int) -> void:
	if arma == _arma:
		Arsenal.vestir(_pecas, arma, nivel_arma)
		return
	_arma = arma
	_golpes = golpes_de(arma)
	_regras = COMBATE.armas.get(arma, {})
	_pecas = Arsenal.montar(_visual, arma, nivel_arma)
	_espada = _pecas[0] if not arma in ["arco", "punhos"] else Arsenal.lamina_de_luz(_visual)
	_anexo_mao = _espada.get_parent()

## Pública: habilidades que juntam as mãos tiram a arma delas. A manopla fica: é a própria mão.
func mostrar_arma(visivel: bool) -> void:
	_anexo_mao.visible = visivel
	if _arma != "punhos":
		for peca in _pecas:
			(peca.get_parent() as Node3D).visible = visivel
		if _espada.par:
			(_espada.par.get_parent() as Node3D).visible = visivel

func _partes_do_golpe() -> Array[Espada]:
	var quais: Array = _golpe_atual.get("partes", [])
	if quais.is_empty():
		return _pecas
	var partes: Array[Espada] = []
	for i: int in quais:
		partes.append(_pecas[i])
	return partes

func _acender(carga: float) -> void:
	for peca in _pecas:
		peca.definir_carga(carga)

func _arco() -> Arco:
	return _pecas[0] as Arco

## Andando por vontade própria, no chão.
func andando() -> bool:
	return _no_plano(velocity).length() > 0.6

func _exit_tree() -> void:
	Engine.time_scale = 1.0 # sair da cena no meio da câmera lenta do aparo não pode deixar o jogo lento

func _unhandled_input(event: InputEvent) -> void:
	if Jogo.tela_aberta:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and estado != "assistindo":
		_pivot.rotation.x = clampf(_pivot.rotation.x - event.screen_relative.y * SENSIBILIDADE_MOUSE * Config.sensibilidade, -INCLINACAO_MAXIMA, INCLINACAO_MAXIMA)
		_pivot.rotation.y -= event.screen_relative.x * SENSIBILIDADE_MOUSE * Config.sensibilidade
	if event.is_action_pressed("leve"):
		_segurando = 0.0
		_decidindo = false # outro aperto: não é mais o que começou o golpe em curso
		atacar("leve")
	elif event.is_action_pressed("aparar"):
		aparar(_direcao_entrada())
	elif event.is_action_pressed("esquiva"):
		esquivar(_direcao_movimento_atual())
	elif event.is_action_pressed("pular"):
		pular()
	elif event.is_action_pressed("mira"):
		_travar_mira()
	elif event.is_action_pressed("pocao"):
		usar_pocao()
	elif event.is_action_pressed("suprema"):
		usar_habilidade(habilidades.size())
	else:
		for i in habilidades.size():
			if event.is_action_pressed("hab%d" % (i + 1)):
				usar_habilidade(i)

func _physics_process(delta: float) -> void:
	# Consultado aqui, e não pelo evento de soltar: ele se perde se a janela perder o foco.
	if _segurando >= 0.0:
		_segurando = _segurando + delta if Input.is_action_pressed("leve") and not Jogo.tela_aberta else -1.0
	if _tempo_congelado > 0.0:
		_tempo_congelado = maxf(_tempo_congelado - delta, 0.0)
		if _tempo_congelado == 0.0:
			_anim.speed_scale = _velocidade_anim_salva
		return
	# Ataque guardado com o botão ainda apertado não vence: é uma carga à espera do fim do golpe.
	if _tempo_clique_guardado > 0.0 and not (_clique_guardado == "leve" and _segurando >= 0.0):
		_tempo_clique_guardado = maxf(_tempo_clique_guardado - delta, 0.0)
		if _tempo_clique_guardado == 0.0:
			_clique_guardado = ""
	_tempo_protegido = maxf(_tempo_protegido - delta, 0.0)
	_pulo_guardado = maxf(_pulo_guardado - delta, 0.0)
	folego.avancar(delta)
	energia.avancar(delta)
	# "velocity.y <= 0": no quadro do pulo o corpo ainda está no chão, e zerar aqui o cancelaria.
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= GRAVIDADE * delta
	# Conta em qualquer estado: esquivar ou apanhar no meio não pode adiar o golpe seguinte.
	var devia_golpe := _resta_golpe > 0.0
	_resta_golpe = maxf(_resta_golpe - delta, 0.0)
	match estado:
		"livre":
			_tempo_sem_atacar += delta
			if _tempo_sem_atacar > float(COMBATE.sequencia_zera):
				_combo = 0
			_pairar(delta)
			_mover(delta)
			if devia_golpe and _resta_golpe == 0.0 and _clique_guardado != "":
				_liberar()
		"mergulhando":
			_processar_mergulho(delta)
		"esquivando":
			_processar_esquiva(delta)
		"atacando":
			_processar_ataque(delta)
		"carregando":
			if _regras.has("anda"):
				_andar_mirando(delta)
			else:
				_parar_no_chao(delta)
			_processar_carga(delta)
		"aparando":
			_processar_aparo(delta)
		"ferido":
			_parar_no_chao(delta)
			_tempo_estado += delta
			if _tempo_estado > DURACAO_MAXIMA_FERIDO:
				estado = "livre"
		_:
			_parar_no_chao(delta)
	move_and_slide()
	_fora_do_chao += delta
	if is_on_floor():
		_fora_do_chao = 0.0
		_altura_do_chao = global_position.y
		_pulou_duas = false
		_golpes_no_ar = 0
		_resta_pairar = float(COMBATE.ar.pairar.duracao)
	if _no_ar and is_on_floor():
		_no_ar = false
		if estado == "livre":
			_tocar_animacao("Jump_Land")
			if _pulo_guardado > 0.0:
				pular()
	elif _fora_do_chao > 0.06: # um degrau ou lombada não é queda
		_no_ar = true

func _process(delta: float) -> void:
	_puxar_o_arco()
	_girar_corpo(delta)
	_mover_camera(delta)
	_sumir_perto_da_camera(delta)
	if _tremor <= 0.0:
		return
	_tremor = maxf(_tremor - delta * 6.0, 0.0)
	_camera.h_offset = randf_range(-1.0, 1.0) * _tremor * 0.04
	_camera.v_offset = randf_range(-1.0, 1.0) * _tremor * 0.04
	if _tremor == 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

## O herói olha na hora para onde vai, e é isso que conta para os golpes; o corpo chega lá girando.
func _girar_corpo(delta: float) -> void:
	# Durante o golpe conta a frente dele: o rodopio da lâmina não pode atrasar.
	var base := _frente_golpe if estado in ["atacando", "carregando", "mergulhando"] else _visual.basis
	var rumo := base.get_euler().y
	_giro_resto = wrapf(_giro_resto - angle_difference(_rumo_anterior, rumo), -PI, PI) * exp(-RITMO_GIRO * delta)
	_rumo_anterior = rumo
	_ajustar_corpo()

func _mover_camera(delta: float) -> void:
	var corpo := get_global_transform_interpolated().origin
	if _ponto_camera.distance_to(corpo) > ATRASO_MAXIMO_CAMERA or Engine.get_process_frames() <= _camera_salta_ate:
		_ponto_camera = corpo
	_ponto_camera = _ponto_camera.lerp(corpo, 1.0 - exp(-RITMO_CAMERA * delta))
	_braco.position = _pivot.basis.inverse() * (_ponto_camera - corpo)
	var correndo := smoothstep(VELOCIDADE_ANDAR, VELOCIDADE_CORRER, _no_plano(velocity).length())
	_abertura_corrida = lerpf(_abertura_corrida, ABERTURA_CORRENDO * correndo, 1.0 - exp(-5.0 * delta))
	_camera.fov = CAMPO_DE_VISAO + abertura_camera + _abertura_corrida

static func _no_plano(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

## Posto em outro lugar de uma vez: nem o corpo nem a câmera atravessam o caminho até lá.
func teletransportar(ponto: Vector3) -> void:
	global_position = ponto
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_camera_salta_ate = Engine.get_process_frames() + 2 # a posição interpolada só vale depois do próximo quadro

## De frente para a direção, com a câmera atrás.
func virar_para(direcao: Vector3) -> void:
	_visual.basis = Basis.looking_at(direcao.slide(Vector3.UP))
	_pivot.rotation.y = _visual.rotation.y

## Encurralado, o braço da câmera encolhe e ela entra no corpo: o herói sai da frente para se ver a luta.
## Conversa e cena de chefe têm câmera própria, e nelas ele aparece sempre.
func _sumir_perto_da_camera(delta: float) -> void:
	var antes := _presenca
	if _camera.is_current():
		var olho := _camera.global_position
		var eixo := Geometry3D.get_closest_point_to_segment(olho, global_position, global_position + Vector3.UP * 1.6)
		_presenca = move_toward(_presenca, smoothstep(CAMERA_DENTRO, CAMERA_PERTO, olho.distance_to(eixo)), delta / DURACAO_SUMIR)
	else:
		_presenca = 1.0
	if antes == 1.0 and _presenca == 1.0:
		return
	for malha: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if malha.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue # rastro e raios: efeitos, não o corpo
		malha.set_instance_shader_parameter("presenca", _presenca)
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if _presenca == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Pública: chefes e supremas sacodem a câmera.
func tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)

## No ar o embalo do pulo continua durante golpe, habilidade e dano; no chão o herói para.
func _parar_no_chao(delta: float) -> void:
	if is_on_floor():
		_aproximar_velocidade(Vector3.ZERO, FREIO * delta)

func _aproximar_velocidade(alvo_plano: Vector3, passo: float) -> void:
	var plano := _no_plano(velocity).move_toward(alvo_plano, passo)
	velocity.x = plano.x
	velocity.z = plano.z

func _direcao_movimento_atual() -> Vector3:
	var direcao := _direcao_entrada()
	return direcao if direcao != Vector3.ZERO else -_visual.basis.z

## Para onde as teclas de andar apontam, em relação à câmera. Zero se nenhuma estiver apertada.
func _direcao_entrada() -> Vector3:
	if Jogo.tela_aberta:
		return Vector3.ZERO
	var entrada := Input.get_vector("esquerda", "direita", "frente", "tras")
	return (Basis(Vector3.UP, _pivot.rotation.y) * Vector3(entrada.x, 0.0, entrada.y)).normalized()

## O que a classe, o peso da armadura e as habilidades fazem com a velocidade. Todo jeito de andar passa por aqui.
func _fator_do_passo() -> float:
	return fator_velocidade * float(_atributos.velocidade) * Armadura.velocidade(Jogo.partida.armaduras)

func _mover(delta: float) -> void:
	var direcao := _direcao_entrada()
	var controle := fator_velocidade * (1.0 if is_on_floor() else CONTROLE_NO_AR)
	if direcao == Vector3.ZERO:
		_aproximar_velocidade(Vector3.ZERO, FREIO * controle * delta)
		if _no_ar:
			_animar_no_ar()
		elif not _tocando("Jump_Land") and not _terminando_golpe():
			_tocar_animacao(espera_de(_arma), true)
		return
	var correndo := Input.is_action_pressed("correr") and folego.gastar(CUSTO_FOLEGO_CORRER * delta)
	var velocidade := VELOCIDADE_CORRER if correndo else VELOCIDADE_ANDAR
	velocidade *= _fator_do_passo()
	# Mudar de sentido freia com tudo antes de ganhar velocidade de novo.
	var taxa := FREIO if velocity.dot(direcao) < 0.0 else ACELERACAO
	_aproximar_velocidade(direcao * velocidade, taxa * controle * delta)
	# Sem use_model_front: heroi.glb (VRM/glTF) olha para -Z local, não +Z (medido pelos ossos —
	# ver code review ciclo 2, achado 1). Com use_model_front=true, o código antigo alinhava o +Z
	# do modelo à direção de movimento e o personagem corria de costas.
	_visual.basis = Basis.looking_at(direcao, Vector3.UP)
	if _no_ar:
		_animar_no_ar()
	else:
		_tocar_passada("Sprint" if correndo else "Trote")

## No ritmo da velocidade real, para o pé não patinar; ao trocar de passada, a perna da frente continua.
func _tocar_passada(nome: StringName) -> void:
	if not _tocando(nome):
		var fase := _anim.current_animation_position / _anim.current_animation_length if _anim.is_playing() and PASSADAS.has(_anim.current_animation) else 0.0
		_anim.play(nome, MISTURA_PASSADA)
		_anim.seek(fase * _anim.current_animation_length)
	_anim.speed_scale = clampf(_no_plano(velocity).length() / float(PASSADAS[nome]), 0.5, 1.6)

## Parado depois do golpe, o corpo termina o movimento em vez de cortar para a postura de espera.
func _terminando_golpe() -> bool:
	return not _golpe_atual.is_empty() and _tocando(_golpe_atual["anim"])

func _animar_no_ar() -> void:
	if _pairando:
		_tocar_animacao("NinjaJump_Idle_Loop", true)
	elif not _tocando("Jump_Start") and not _tocando("NinjaJump_Start"):
		_tocar_animacao("Jump_Loop", true)

func _tocando(nome: StringName) -> bool:
	return _anim.is_playing() and _anim.current_animation == nome

func pular() -> bool:
	if estado in ["atacando", "aparando", "esquivando", "usando"]:
		_guardar_clique("pular")
		return false
	if estado != "livre":
		return false
	# Quem acabou de sair da borda ainda pula; no ar, o botão apertado quase no chão vale ao pousar.
	var na_borda := _fora_do_chao < TOLERANCIA_BORDA and velocity.y <= 0.0 and absf(global_position.y - _altura_do_chao) < 0.3
	if not is_on_floor() and not na_borda:
		if _pulo_duplo():
			return true
		_pulo_guardado = TOLERANCIA_POUSO
		return false
	_pulo_guardado = 0.0
	velocity.y = VELOCIDADE_PULO
	_no_ar = true
	Som.tocar("pulo", global_position)
	_tocar_animacao("Jump_Start")
	return true

func _pulo_duplo() -> bool:
	var regra: Dictionary = COMBATE.ar.pulo_duplo
	if _pulou_duas or nivel < int(regra.nivel) or not folego.gastar(float(regra.custo_folego)):
		return false
	_pulou_duas = true
	_resta_pairar = float(COMBATE.ar.pairar.duracao)
	velocity.y = float(regra.velocidade)
	Som.tocar("pulo", global_position)
	_anim.play("NinjaJump_Start", 0.05)
	_anim.seek(0.12, true)
	_tween_corpo = create_tween()
	_tween_corpo.tween_method(_inclinar_corpo, 0.0, -TAU, DURACAO_CAMBALHOTA).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	EfeitosCombate.onda(get_tree().root, global_position, 1.1, Color(0.8, 0.95, 1.0), 0.35)
	EfeitosCombate.onda(get_tree().root, global_position + Vector3.UP * 0.25, 0.6, Color(0.8, 0.95, 1.0), 0.25)
	return true

## Gira o corpo em torno do quadril, para a frente se negativo, sem mudar para onde o herói olha.
func _inclinar_corpo(angulo: float) -> void:
	_inclinacao = angulo
	_ajustar_corpo()

func _ajustar_corpo() -> void:
	var quadril := Vector3.UP * ALTURA_QUADRIL
	var tombo := Basis(Vector3.BACK, _giro_resto * INCLINACAO_NA_CURVA if estado == "livre" else 0.0) # para dentro da curva
	_esqueleto.transform = Transform3D(Basis(Vector3.UP, _giro_resto) * tombo, Vector3.ZERO) * Transform3D(Basis.IDENTITY, quadril) \
		* Transform3D(Basis(Vector3.RIGHT, _inclinacao), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -quadril) * Transform3D(Basis.from_scale(_escala_corpo), Vector3.ZERO)

## Segurar o pulo durante a queda.
func _pairar(delta: float) -> void:
	var regra: Dictionary = COMBATE.ar.pairar
	_pairando = _resta_pairar > 0.0 and not is_on_floor() and velocity.y < 0.0 and nivel >= int(regra.nivel) \
		and Input.is_action_pressed("pular") and not Jogo.tela_aberta
	if not _pairando:
		return
	if not folego.gastar(float(regra.custo_folego) * delta):
		_resta_pairar = 0.0 # sem fôlego só volta a pairar depois de pisar no chão
		return
	_resta_pairar -= delta
	velocity.y = maxf(velocity.y, -float(regra.queda))
	_ate_vento -= delta
	if _ate_vento <= 0.0:
		_ate_vento = 0.18
		EfeitosCombate.onda(get_tree().root, global_position - Vector3.UP * 0.1, 0.8, Color(0.75, 0.92, 1.0), 0.4)

func _pode_atacar_no_ar() -> bool:
	return not is_on_floor() and nivel >= int(COMBATE.ar.ataque.nivel)

## Cai de lâmina à frente sobre o inimigo mais próximo e abre uma onda ao tocar o chão.
func _iniciar_mergulho() -> bool:
	if _golpes_no_ar >= ESGOTADO:
		return false
	if not folego.gastar(float(COMBATE.ar.mergulho.custo_folego)):
		return false
	if _golpes.mergulho.has("projetil"): # quem luta de longe fica no alto e atira para baixo
		_iniciar_golpe("mergulho")
		_combo = 0
		_golpes_no_ar = ESGOTADO
		return true
	_encerrar_golpe()
	estado = "mergulhando"
	_golpe_atual = _golpes.mergulho
	_combo = 0
	_tempo_estado = 0.0
	_altura_mergulho = global_position.y
	_virar_para_o_golpe()
	_anim.play("OverhandThrow", 0.08, 0.0)
	_anim.seek(POSE_MERGULHO, true)
	_acender(1.0)
	_tween_corpo = create_tween()
	_tween_corpo.tween_method(_inclinar_corpo, 0.0, -0.6, float(COMBATE.ar.mergulho.espera))
	return true

func _processar_mergulho(delta: float) -> void:
	var regra: Dictionary = COMBATE.ar.mergulho
	_tempo_estado += delta
	if _tempo_estado < float(regra.espera):
		velocity = Vector3.UP * 1.5
		return
	if is_on_floor() or _tempo_estado > DURACAO_MAXIMA_MERGULHO:
		var queda := _altura_mergulho - global_position.y
		_iniciar_golpe("mergulho", clampf(queda / float(regra.altura_cheia), 0.0, 1.0))
		_tremor = 3.0
		EfeitosCombate.faiscas(get_tree().root, global_position + Vector3.UP * 0.2, Vector3.UP, 26, Espada.COR_FORTE, 11.0)
		EfeitosCombate.poeira(get_tree().root, global_position, 1.0)
		return
	velocity = Vector3.DOWN * float(regra.velocidade)
	var mirado := _inimigo_a_frente(-_frente_golpe.z, 7.0)
	if mirado != null:
		var ate := mirado.global_position - global_position
		var tempo_de_queda := maxf(-ate.y, 0.5) / float(regra.velocidade)
		ate.y = 0.0
		velocity += ate.limit_length(maxf(ate.length() - DISTANCIA_DE_PARAR, 0.0)).limit_length(float(regra.avanco_maximo) * tempo_de_queda) / tempo_de_queda
	for peca in _partes_do_golpe():
		peca.riscar(Espada.COR_FORTE)

func _processar_esquiva(delta: float) -> void:
	_tempo_estado += delta
	if invulneravel and _tempo_estado >= DURACAO_INVULNERAVEL:
		invulneravel = false
	# Arranca mais forte e já sai do rolamento perto do passo da corrida, no mesmo espaço percorrido.
	var ritmo := VELOCIDADE_ESQUIVA * lerpf(1.3, 0.7, minf(_tempo_estado / DURACAO_ESQUIVA, 1.0))
	velocity.x = _direcao_esquiva.x * ritmo
	velocity.z = _direcao_esquiva.z * ritmo
	if _tempo_estado >= DURACAO_ESQUIVA:
		_liberar()

func esquivar(direcao: Vector3) -> bool:
	if _comprometido():
		_guardar_clique("esquiva")
		return false
	if not estado in ["livre", "atacando", "carregando"] or _no_ar:
		return false
	if not folego.gastar(CUSTO_ESQUIVA):
		return false
	_encerrar_golpe()
	var plano := Vector3(direcao.x, 0.0, direcao.z)
	_direcao_esquiva = plano.normalized() if plano.length() > 0.0 else -_visual.basis.z
	estado = "esquivando"
	invulneravel = true
	Som.tocar("esquiva", global_position)
	_tempo_estado = 0.0
	_visual.basis = Basis.looking_at(_direcao_esquiva, Vector3.UP) # ver achado 1 em _mover
	var clipe := _anim.get_animation("Roll")
	var velocidade := (clipe.length / DURACAO_ESQUIVA) if clipe else 1.0
	_tocar_animacao("Roll", false, velocidade)
	return true

func atacar(tipo: String) -> bool:
	if estado in ["atacando", "aparando", "esquivando", "usando"]:
		_guardar_clique(tipo)
		return false
	if estado != "livre":
		return false
	if _resta_golpe > 0.0:
		_guardar_clique(tipo)
		return false
	if _golpes_no_ar >= ESGOTADO:
		return false
	if _pode_atacar_no_ar() and (tipo == "pesado" or _golpes_no_ar >= int(COMBATE.ar.ataque.golpes)):
		return _iniciar_mergulho()
	if tipo == "leve":
		_combo += 1
		_iniciar_golpe("leve%d" % _combo)
		_combo %= _finalizadores().size()
	else:
		_iniciar_golpe(_finalizador())
		_combo = 0
	return true

## Segurar no meio da sequência dá um golpe pesado diferente conforme quantos leves já saíram.
func _finalizador() -> String:
	return _finalizadores()[_combo]

## Um por golpe leve da sequência: o tamanho desta lista é o da sequência.
func _finalizadores() -> Array:
	return _regras.get("finalizadores", COMBATE.finalizadores)

## Golpe pesado com a lâmina ainda por descer: nem esquiva nem aparo o cancelam.
func _comprometido() -> bool:
	return estado == "atacando" and _golpe_atual.get("pesado", false) and _pos_golpe <= float(_golpe_atual["janela_ate"])

func _guardar_clique(acao: String) -> void:
	_clique_guardado = acao
	_tempo_clique_guardado = float(COMBATE.guarda_clique)

## Devolve o controle e executa o que o jogador apertou enquanto não podia agir.
func _liberar() -> void:
	_encerrar_golpe()
	estado = "livre"
	_tempo_sem_atacar = 0.0
	var guardado := _clique_guardado
	_clique_guardado = ""
	_tempo_clique_guardado = 0.0
	match guardado:
		"pular":
			pular()
		"esquiva":
			esquivar(_direcao_movimento_atual())
		"aparar":
			aparar(_direcao_entrada())
		"leve":
			if _segurando < float(COMBATE.segurar):
				atacar("leve")
			elif is_on_floor():
				_iniciar_carga()
			elif not (_pode_atacar_no_ar() and _iniciar_mergulho()):
				atacar("leve")
		"pesado":
			atacar("pesado")
		_:
			if guardado.begins_with("hab"):
				usar_habilidade(guardado.to_int())

## Desfaz o que o golpe mexeu no corpo. Todo caminho que sai de um golpe passa por aqui.
func _encerrar_golpe() -> void:
	if estado in ["atacando", "carregando", "mergulhando"]:
		_visual.basis = _frente_golpe
	_golpe_aereo = false
	if _tween_corpo:
		_tween_corpo.kill()
	_inclinar_corpo(0.0)
	_visual.position.y = 0.0
	_anim.speed_scale = 1.0
	_velocidade_anim_salva = 1.0
	_carga = 0.0
	for monstro in _atravessados:
		if is_instance_valid(monstro):
			remove_collision_exception_with(monstro)
	_atravessados.clear()
	for peca in _pecas:
		peca.definir_carga(0.0)
		peca.parar_de_riscar()

func _virar_para_o_golpe() -> void:
	var direcao := _direcao_movimento_atual()
	if _regras.has("mira"): # de longe se atira para onde a câmera olha, mesmo andando para trás
		direcao = Basis(Vector3.UP, _pivot.rotation.y) * Vector3.FORWARD
	var mirado := _mirado(direcao)
	if mirado != null:
		direcao = mirado.ponto_perto(global_position) - global_position
		direcao.y = 0.0
	if direcao.length() > 0.01:
		_visual.basis = Basis.looking_at(direcao, Vector3.UP) # ver achado 1 em _mover
	_frente_golpe = _visual.basis

## Quem o golpe procura: a mira travada, ou o mais perto de onde se aponta.
func _mirado(direcao: Vector3) -> Monstro:
	if alvo != null and is_instance_valid(alvo) and alvo.estado != "morto":
		return alvo
	if not _regras.has("mira"):
		return _inimigo_a_frente(direcao)
	return _inimigo_a_frente(direcao, float(_regras.mira.alcance), deg_to_rad(float(_regras.mira.arco_graus)))

func _inimigo_a_frente(direcao: Vector3, menor: float = ALCANCE_AJUDA, arco: float = ARCO_AJUDA) -> Monstro:
	var melhor: Monstro = null
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var ate := monstro.ponto_perto(global_position) - global_position
		ate.y = 0.0
		if monstro.estado != "morto" and ate.length() < menor and ate.angle_to(direcao) <= arco / 2.0:
			menor = ate.length()
			melhor = monstro
	return melhor

func _iniciar_golpe(chave: String, carga: float = 0.0) -> void:
	var golpe: Dictionary = _golpes[chave]
	var da_pose := estado == "carregando"
	_encerrar_golpe()
	estado = "atacando"
	_golpe_atual = golpe
	_decidindo = _segurando >= 0.0
	_golpe_aereo = _pode_atacar_no_ar()
	# O contragolpe e o mergulho param onde estão: o embalo levaria o herói para longe de quem aparou.
	_embalo = Vector3.ZERO if chave in ["aparo", "mergulho"] else _no_plano(velocity)
	_resta_golpe = 0.0
	_golpes_no_ar += int(_golpe_aereo)
	_carga = carga
	_acertos = 0
	_alvos_acertados.clear()
	if golpe.get("atravessa", false): # passa por dentro de quem espeta; chefe grande ainda barra
		for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
			if monstro.interrompivel():
				add_collision_exception_with(monstro)
				_atravessados.append(monstro)
	if chave == "aparo":
		_frente_golpe = _visual.basis # já virado para quem foi aparado
	else:
		_virar_para_o_golpe()
	_pos_golpe = float(golpe.get("pose", golpe["inicio"]) if da_pose else golpe["inicio"])
	if golpe["anim"] == "": # o arco: a pose dos braços é dele, as pernas seguem andando
		return
	_anim.play(golpe["anim"], 0.1, float(golpe.get("ritmo", 1.0)))
	_anim.seek(_pos_golpe, true)

func _processar_ataque(delta: float) -> void:
	var golpe := _golpe_atual
	_embalo = _embalo.move_toward(Vector3.ZERO, FREIO * delta)
	if _regras.has("anda") and not golpe.has("avanco"):
		_andar_mirando(delta)
		if _pos_golpe < float(golpe["janela_de"]):
			_virar_para_o_golpe()
	elif is_on_floor():
		velocity.x = _embalo.x
		velocity.z = _embalo.z
	var janela_de := float(golpe["janela_de"])
	var janela_ate := float(golpe["janela_ate"])
	var freio := 1.0
	var vira_carga: bool = not golpe.get("pesado", false) and (is_on_floor() or _golpe_aereo)
	if _segurando > TEMPO_CLIQUE_CURTO and _pos_golpe < janela_de and vira_carga:
		if _segurando >= float(COMBATE.segurar) and golpe != _golpes.aparo:
			if is_on_floor():
				_combo = posmod(_combo - 1, _finalizadores().size()) # o leve que virou carga não conta na sequência
				_iniciar_carga()
				return
			if _iniciar_mergulho():
				return
		freio = RITMO_SEGURANDO
	if _golpe_aereo:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		velocity.y = maxf(velocity.y, -float(COMBATE.ar.ataque.queda))
	var antes := _pos_golpe
	_pos_golpe += delta * float(golpe.get("ritmo", 1.0)) * freio
	# Arma ligeira chega ao acerto antes de se saber se é clique ou carga: espera ali, com o braço armado.
	if _decidindo and vira_carga and antes < janela_de and _segurando >= 0.0 and _segurando < float(COMBATE.segurar) and _pos_golpe >= janela_de:
		_pos_golpe = maxf(antes, janela_de - 0.001)
		freio = 0.0
	if golpe["anim"] != "": # sem animação própria, quem toca são as pernas do arqueiro
		_anim.speed_scale = freio
	# Do começo do golpe ao fim da janela: o corpo avança, gira e salta junto com a lâmina.
	var inicio := float(golpe.get("pose", golpe["inicio"]))
	var disparo := maxf(janela_de - 0.07, inicio)
	if antes <= disparo and _pos_golpe > disparo:
		if not golpe.has("projetil"): # o tiro tem o som dele
			Som.tocar("golpe_pesado" if golpe.get("forte", false) else "golpe_leve", global_position)
	var feito := clampf((_pos_golpe - inicio) / (janela_ate - inicio), 0.0, 1.0)
	var feito_antes := clampf((antes - inicio) / (janela_ate - inicio), 0.0, 1.0)
	_visual.basis = _frente_golpe.rotated(Vector3.UP, deg_to_rad(float(golpe.get("giro", 0.0))) * smoothstep(inicio, float(golpe.get("giro_ate", janela_ate)), _pos_golpe))
	_visual.position.y = float(golpe.get("salto", 0.0)) * sin(PI * minf(feito * 1.15, 1.0))
	if is_on_floor() and feito > feito_antes and (float(golpe.get("avanco", 0.0)) < 0.0 or golpe.get("atravessa", false) or not _colado_no_inimigo()):
		var avanco := -_frente_golpe.z * float(golpe.get("avanco", 0.0)) * (feito - feito_antes) / delta
		velocity.x += avanco.x
		velocity.z += avanco.z
	# Compara com o quadro anterior: numa janela curta, um quadro lento pularia por cima dela inteira.
	if _pos_golpe >= janela_de and antes <= janela_ate:
		_repetir(golpe, clampf((_pos_golpe - janela_de) / (janela_ate - janela_de), 0.0, 1.0))
		if not golpe.has("projetil"):
			_tentar_acertar(golpe)
	if golpe.has("onda") and antes < janela_ate and _pos_golpe >= janela_ate:
		_tremor = 2.0
		EfeitosCombate.onda(get_tree().root, global_position, float(golpe["onda"]), Espada.COR_FORTE)
	# O rastro só nasce quando a lâmina dispara; o recuo do braço não risca nada.
	if _pos_golpe >= janela_de - 0.07 and antes < janela_ate:
		for peca in _partes_do_golpe():
			peca.riscar(Espada.COR_FORTE if golpe.get("forte", false) else Espada.COR_LEVE)
	elif _pos_golpe >= janela_ate + 0.05:
		for peca in _pecas:
			peca.parar_de_riscar()
	var falta := float(golpe["livre"]) - _pos_golpe
	if falta <= 0.0:
		_liberar()
	elif _pos_golpe > janela_ate and _quer_sair(_pos_golpe - janela_ate):
		_resta_golpe = falta / float(golpe.get("ritmo", 1.0))
		_liberar()

## Golpe de vários acertos: a janela se divide em partes iguais, e em cada uma todos podem ser feridos de
## novo, ou sai mais um tiro.
func _repetir(golpe: Dictionary, feito: float) -> void:
	var vezes := int(golpe.get("acertos", 1))
	while _acertos < mini(int(feito * vezes) + 1, vezes):
		_acertos += 1
		_alvos_acertados.clear()
		if golpe.has("projetil"):
			_atirar(golpe)
		if golpe.has("rajada"): # os socos se alternam
			var soco: Array = golpe.rajada[_acertos % golpe.rajada.size()]
			_anim.play(soco[0], 0.04, float(soco[2]))
			_anim.seek(float(soco[1]), true)

func _atirar(golpe: Dictionary) -> void:
	var regra: Dictionary = golpe.projetil
	var de := _arco().boca() if _arco() else _pecas[0].to_global(Vector3.UP * _pecas[0].comprimento)
	var ate := _ponto_mirado(de)
	# Com a parede entre o herói e a ponta da arma, o tiro nasce do lado de cá.
	var peito := global_position + Vector3.UP * 1.2
	if not Monstro.raio_no_cenario(self, peito, de).is_empty():
		de = peito
	var leque := int(regra.get("leque", 1))
	var feridos: Array[Monstro] = []
	for i in leque:
		var desvio := deg_to_rad(float(regra.get("abertura", 0.0))) * (i / (leque - 1.0) - 0.5) if leque > 1 else 0.0
		Projetil.soltar(self, golpe, _carga, de, ate, desvio, Jogo.partida.inventario.espada)._feridos_no_leque = feridos
	Som.tocar(regra.som, de)
	EfeitosCombate.clarao(get_tree().root, de, 1.3 if golpe.get("forte", false) else 0.7, Espada.COR_FORTE if regra.tipo == "flecha" and golpe.get("forte", false) else (Espada.COR_LEVE if regra.tipo == "flecha" else Forja.LUZ_CAJADO[Jogo.partida.inventario.espada - 1]), 0.18)
	_tremor = maxf(_tremor, 1.2 if golpe.get("forte", false) else 0.4)

## O peito de quem está na mira, já onde ele vai estar; sem ninguém, longe à frente e na altura da câmera.
func _ponto_mirado(de: Vector3) -> Vector3:
	var frente := -_frente_golpe.z
	var mirado := _mirado(frente)
	if mirado == null:
		var longe := de + frente * 25.0
		longe.y += 25.0 * tan(clampf(_pivot.rotation.x, 0.0, 0.9)) if is_on_floor() else -25.0 * 0.35
		return longe
	var onde := mirado.ponto_perto(global_position) + Vector3.UP * minf(mirado.altura() * 0.6, 2.5)
	return onde + _no_plano(mirado.velocity) * de.distance_to(onde) / float(_golpe_atual.get("projetil", {"velocidade": 40.0}).velocidade)

## O arqueiro anda enquanto atira: o corpo fica para o alvo e as pernas vão para onde as teclas pedem.
func _andar_mirando(delta: float) -> void:
	if not is_on_floor():
		return
	var direcao := _direcao_entrada()
	_aproximar_velocidade(direcao * VELOCIDADE_ANDAR * float(_regras.anda) * _fator_do_passo(), (ACELERACAO if direcao != Vector3.ZERO else FREIO) * delta)
	var local := _frente_golpe.inverse() * _no_plano(velocity)
	if local.length() < 0.4:
		_arco().rumo_das_pernas = 0.0
		_tocar_animacao(espera_de(_arma), true)
		return
	# Para trás a passada toca ao contrário, e as pernas nunca cruzam mais de um quarto de volta.
	var para_tras := local.z > 0.1
	var rumo := atan2(-local.x, -local.z) if not para_tras else atan2(local.x, local.z)
	_arco().rumo_das_pernas = lerp_angle(_arco().rumo_das_pernas, rumo, 1.0 - exp(-14.0 * delta))
	if not _tocando("Trote"):
		_anim.play("Trote", MISTURA_PASSADA)
	_anim.speed_scale = clampf(local.length() / float(PASSADAS.Trote), 0.5, 1.6) * (-1.0 if para_tras else 1.0)

func _puxar_o_arco() -> void:
	var arco := _arco()
	if arco == null:
		return
	var atira: bool = estado == "carregando" or (estado == "atacando" and _golpe_atual.has("projetil"))
	arco.mirando = atira or (estado == "livre" and _tempo_sem_atacar < 0.5 and not _no_ar and not Input.is_action_pressed("correr") and arco._mira > 0.0)
	if not atira:
		arco.puxada = move_toward(arco.puxada, 0.0, 0.2)
		arco.rumo_das_pernas = 0.0 if estado == "livre" else arco.rumo_das_pernas
		return
	var de := global_position + Vector3.UP * 1.37
	var ate := _ponto_mirado(de) - de
	arco.inclinacao = lerpf(arco.inclinacao, atan2(ate.y, _no_plano(ate).length()), 0.35)
	if estado == "carregando":
		arco.puxada = 1.0
		return
	var vezes := int(_golpe_atual.get("acertos", 1))
	var de_pos := float(_golpe_atual.janela_de)
	if vezes > 1 and _acertos > 0: # entre um tiro e outro da chuva de flechas
		arco.puxada = fposmod((_pos_golpe - de_pos) / (float(_golpe_atual.janela_ate) - de_pos) * vezes, 1.0) if _acertos < vezes else 0.0
	else:
		arco.puxada = smoothstep(0.15, 0.95, _pos_golpe / de_pos) if _acertos == 0 else 0.0

## A lâmina já passou: esquivar, pular ou aparar cortam o resto na hora, e andar logo depois. Golpe
## guardado não corta nada, para a sequência manter o ritmo.
func _quer_sair(depois_da_janela: float) -> bool:
	if _clique_guardado in ["esquiva", "pular", "aparar"]:
		return true
	return _clique_guardado == "" and is_on_floor() and depois_da_janela >= SAIDA_ANDANDO and _direcao_entrada() != Vector3.ZERO

## O avanço do golpe para antes de empurrar quem está na frente.
func _colado_no_inimigo() -> bool:
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var ate := monstro.global_position - global_position
		if monstro.estado != "morto" and ate.length() < DISTANCIA_DE_PARAR and ate.dot(-_frente_golpe.z) > 0.0:
			return true
	return false

func _iniciar_carga() -> void:
	_encerrar_golpe()
	estado = "carregando"
	_golpe_atual = _golpes[_finalizador()]
	_virar_para_o_golpe()
	var pose: Array = _golpe_atual.get("carga", [_golpe_atual["anim"], _golpe_atual.get("pose", 0.0)])
	if pose[0] != "":
		_anim.play(pose[0], 0.12, 0.0)
		_anim.seek(float(pose[1]), true)

func _processar_carga(delta: float) -> void:
	var antes := _carga
	_carga = minf(_carga + delta / float(COMBATE.carga_cheia), 1.0)
	_acender(_carga)
	_virar_para_o_golpe()
	if _carga == 1.0 and antes < 1.0:
		EfeitosCombate.clarao(_pecas[0], Vector3.UP * _pecas[0].comprimento * 0.7, 1.4, Espada.COR_FORTE, 0.3)
	if _segurando < 0.0:
		var chave := _finalizador()
		_combo = 0
		_iniciar_golpe(chave, _carga)

## Botão direito: um passo rápido na direção das teclas, ou a guarda firme no lugar sem direção. O
## golpe recebido nos primeiros instantes é devolvido (ver `_devolver_golpe`); errar custa fôlego e
## deixa o herói exposto até o fim do movimento.
func aparar(direcao: Vector3) -> bool:
	if _comprometido():
		_guardar_clique("aparar")
		return false
	if not estado in ["livre", "atacando", "carregando"]:
		return false
	if not folego.gastar(float(COMBATE.aparo.custo_folego)):
		return false
	_encerrar_golpe()
	estado = "aparando"
	_tempo_estado = 0.0
	_direcao_passo = direcao
	var ameaca := _inimigo_mais_perto(ALCANCE_AJUDA)
	var frente := ameaca.ponto_perto(global_position) - global_position if ameaca else direcao
	frente.y = 0.0
	if frente.length() > 0.01:
		_visual.basis = Basis.looking_at(frente, Vector3.UP)
	_anim.play("Sword_Block", 0.05, 1.6)
	_anim.seek(0.08, true)
	EfeitosCombate.clarao(_pecas[0], Vector3.UP * _pecas[0].comprimento * 0.6, 0.6, Espada.COR_LEVE, 0.2)
	return true

func _inimigo_mais_perto(alcance: float) -> Monstro:
	var melhor: Monstro = null
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var distancia := global_position.distance_to(monstro.ponto_perto(global_position))
		if monstro.estado != "morto" and distancia < alcance:
			alcance = distancia
			melhor = monstro
	return melhor

func _processar_aparo(delta: float) -> void:
	_tempo_estado += delta
	# Na janela o passo é constante: adiantá-lo afastaria do alcance o golpe que segue o aparo.
	if _direcao_passo == Vector3.ZERO:
		_parar_no_chao(delta)
	elif _tempo_estado >= float(COMBATE.aparo.duracao_passo):
		_parar_no_chao(delta * 4.0) # assenta em três quadros, em vez de estancar
	elif is_on_floor():
		velocity.x = _direcao_passo.x * float(COMBATE.aparo.velocidade_passo)
		velocity.z = _direcao_passo.z * float(COMBATE.aparo.velocidade_passo)
	if _tempo_estado >= float(COMBATE.aparo.duracao):
		_liberar()

func _devolver_golpe(dano: int, atacante: Node3D) -> void:
	var regra: Dictionary = COMBATE.aparo
	folego.repor(float(regra.custo_folego))
	energia.repor(float(regra.energia))
	_tempo_protegido = float(regra.protegido)
	var ponto := global_position + Vector3.UP * 1.2 - _visual.basis.z * 0.6
	if atacante != null:
		var direcao := atacante.global_position - global_position
		direcao.y = 0.0
		if direcao.length() > 0.01:
			_visual.basis = Basis.looking_at(direcao, Vector3.UP)
			ponto = global_position + Vector3.UP * 1.2 + direcao.limit_length(0.7)
	_iniciar_golpe("aparo")
	if atacante is Monstro:
		atacante.atordoar(float(regra.atordoa))
		atacante.empurrar(-_visual.basis.z * float(regra.empurrao))
		ferir(atacante, roundi(dano * float(regra.devolucao)), false, EfeitosCombate.COR_APARO, 1.0, true)
		atacante.congelar(0.05)
	congelar(0.05)
	EfeitosCombate.clarao(get_tree().root, ponto, 2.6, EfeitosCombate.COR_APARO, 0.35)
	EfeitosCombate.faiscas(get_tree().root, ponto, Vector3.UP - _visual.basis.z, 28, EfeitosCombate.COR_APARO, 10.0)
	Som.tocar("aparo", ponto)
	_tremor = 1.5
	_aproximar_camera(12.0, 0.4)
	Engine.time_scale = ESCALA_CAMERA_LENTA
	get_tree().create_timer(DURACAO_CAMERA_LENTA, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
	aparou.emit(atacante)

## Fecha o campo de visão num golpe e volta devagar.
func _aproximar_camera(graus: float, duracao: float) -> void:
	if _tween_camera:
		_tween_camera.kill()
	_tween_camera = create_tween().set_ignore_time_scale()
	_tween_camera.tween_property(self, "abertura_camera", -graus, duracao * 0.2).set_ease(Tween.EASE_OUT)
	_tween_camera.tween_property(self, "abertura_camera", 0.0, duracao * 0.8).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

func _tentar_acertar(golpe: Dictionary) -> void:
	# A espada atinge todo inimigo vivo dentro do alcance e do arco à frente — com ou sem mira
	# travada. A mira só decide o alvo da câmera/UI e para onde o personagem vira ao golpear; ela
	# nunca restringe quem a lâmina alcança (ver "Decisões tomadas").
	var alcance := float(golpe.get("alcance", ALCANCE_LEVE))
	var arco := deg_to_rad(float(golpe.get("arco_graus", rad_to_deg(ARCO_JOGADOR))))
	var girado := _visual.basis
	_visual.basis = _frente_golpe # o arco conta a partir da frente do golpe, não do corpo girando
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto" or monstro in _alvos_acertados:
			continue
		var onde := Vector3.INF
		for ponto: Vector3 in monstro.pontos_do_corpo(global_position):
			var ate := ponto - global_position
			if _golpe_aereo and absf(ate.y) <= float(COMBATE.ar.ataque.alcance_vertical):
				ate.y = 0.0 # do alto a lâmina desce até quem está embaixo
			if ate.length() <= alcance and no_arco_frontal(ponto, arco):
				onde = ponto
				break
		if onde == Vector3.INF:
			continue
		_alvos_acertados.append(monstro)
		if golpe == _golpes.mergulho:
			monstro.velocity.y = -float(COMBATE.ar.mergulho.velocidade) # quem estava no alto é cravado no chão
		if _golpe_aereo:
			monstro.erguer(global_position.y - monstro.global_position.y + float(COMBATE.ar.ataque.acima_do_heroi))
		var direcao := onde - global_position
		direcao.y = 0.0
		acertar_monstro(golpe, _carga, monstro, direcao, onde + Vector3.UP * minf(1.1, monstro.altura() * 0.6) - direcao.normalized() * 0.3, true)
	_visual.basis = girado

## Pública para o projétil: dano, empurrão e efeitos de um golpe que encontrou `monstro` em `ponto`. De
## perto o herói também sente a pausa do impacto.
func acertar_monstro(golpe: Dictionary, carga: float, monstro: Monstro, direcao: Vector3, ponto: Vector3, de_perto: bool) -> void:
	if monstro.intocavel():
		monstro.receber_golpe(0, self, false)
		EfeitosCombate.faiscas(get_tree().root, ponto, direcao + Vector3.UP * 0.4, 8, Espada.COR_LEVE)
		return
	var interrompe: bool = golpe.get("interrompe", false)
	var mult := float(golpe["mult"]) * (1.0 + carga * float(COMBATE.bonus_carga))
	# Mergulhar sem parar não pode atordoar e dobrar o dano do seguinte: quem abre a guarda assim tem de variar o golpe.
	var mergulho: bool = golpe == _golpes.mergulho
	var critico: bool = golpe.get("pesado", false) and not (mergulho and monstro.atordoado_por_mergulho) and monstro.aproveitar_atordoado()
	if critico:
		mult *= float(COMBATE.dano_em_atordoado)
	direcao = _no_plano(direcao).normalized()
	monstro.empurrar(direcao * float(golpe.get("empurrao", 0.0)))
	var forte: bool = golpe.get("forte", false)
	var cor := Espada.COR_FORTE if forte else Espada.COR_LEVE
	ferir(monstro, calcular_dano(mult), interrompe or (de_perto and _golpe_aereo), cor if forte else Color.WHITE, 1.8 if critico else 1.0, de_perto)
	if golpe.has("quebra") and not critico and monstro.interrompivel():
		monstro.atordoar(float(golpe.quebra))
		monstro.atordoado_por_mergulho = mergulho
	if not interrompe:
		energia.repor(BONUS_ENERGIA_LEVE_ACERTADO)
	var duracao := float(golpe.get("pausa", DURACAO_CONGELAMENTO_PESADO if forte else DURACAO_CONGELAMENTO))
	monstro.congelar(duracao)
	if de_perto:
		congelar(duracao)
		_tremor = 1.6 if forte else 1.0
	if critico:
		_aproximar_camera(8.0, 0.35)
	EfeitosCombate.clarao(get_tree().root, ponto, 1.7 if forte else 1.0, cor, 0.22)
	EfeitosCombate.faiscas(get_tree().root, ponto, direcao + Vector3.UP * 0.4, 16 if forte else 8, cor)

## Pública: dano de um golpe do herói com este multiplicador, já com o que estiver ativo nele.
func calcular_dano(mult: float) -> int:
	return Combate.dano(dano_base, nivel, mult * fator_dano * float(_atributos.dano))

## Pública, para habilidades: o mesmo, mais o que a técnica do herói acrescenta.
func calcular_dano_de_habilidade(mult: float) -> int:
	return calcular_dano(mult * float(_atributos.habilidade))

## Pública: o único caminho do dano do herói a um monstro (espada, aparo e habilidades). Fere, pisca,
## mostra o número, conta o golpe e registra o abate. `com_a_arma`: é ela que toca o corpo, e não magia ou tiro.
func ferir(monstro: Monstro, dano: int, interrompe: bool = false, cor: Color = Color.WHITE, escala_numero: float = 1.0, com_a_arma: bool = false) -> void:
	if monstro.estado == "morto":
		return
	if monstro.intocavel():
		monstro.receber_golpe(0, self, false)
		return
	var critico: bool = float(_atributos.sorte) > 0.0 and sorteio.call() < float(_atributos.sorte)
	if critico:
		dano = roundi(dano * float(COMBATE.dano_critico))
	monstro.cortado = com_a_arma and not _arma in ARMAS_SEM_FIO
	monstro.receber_golpe(dano, self, interrompe)
	Som.tocar("acerto", monstro.global_position)
	if monstro.estado == "morto":
		registrar_abate(monstro)
	monstro.flash()
	NumeroDano.mostrar(get_tree().root, monstro.ponto_perto(global_position), dano, cor, escala_numero, critico)
	if critico:
		EfeitosCombate.critico(get_tree().root, monstro.ponto_perto(global_position) + Vector3.UP * minf(1.2, monstro.altura() * 0.6))
	_contador.somar(dano)

## Pública para habilidades (ex.: Respiração da Água, com arco próprio de 180°) reaproveitarem o
## mesmo cone frontal do golpe de espada, sem duplicar a conta do ângulo.
func no_arco_frontal(alvo_global: Vector3, arco_rad: float) -> bool:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() < 0.01 or arco_rad >= TAU: # volta inteira: o arredondamento perderia quem está bem atrás
		return true
	# `_visual.basis` é sempre atribuído com `Basis.looking_at(direcao, UP)`, sem use_model_front
	# (ver `_mover`, `esquivar`, `_iniciar_golpe`) — isso alinha o -Z local à direção pretendida, e
	# é -Z local que heroi.glb (VRM/glTF) usa como rosto (medido pelos ossos da cabeça/olhos: ver
	# code review ciclo 2, achado 1). A frente real em mundo é, portanto, -basis.z, não +basis.z.
	var frente := -_visual.basis.z
	frente.y = 0.0
	return frente.normalized().angle_to(direcao.normalized()) <= arco_rad / 2.0

## Pública para habilidades decidirem a orientação de efeitos visuais e deslocamento.
func direcao_frente() -> Vector3:
	return -_visual.basis.z

## Pública para quem precisa saber se algo está dentro do campo de visão real da câmera (ex.:
## Grupo, Tarefa 9, decidindo se pode reaparecer sem o jogador estar olhando) — ao contrário de
## `no_arco_frontal`, que usa a direção do personagem, não a da câmera (livre por mouse look).
func camera_ve(ponto_global: Vector3) -> bool:
	if global_position.distance_to(ponto_global) > DISTANCIA_MAXIMA_VISAO:
		return false
	return _camera.is_position_in_frustum(ponto_global)

## Pública para habilidades ancorarem efeito visual na mesma mão que segura a espada (ex.: a fita
## da Respiração da Água), para que o efeito acompanhe o golpe de verdade em vez de ficar fixo no
## mundo.
func anexar_na_mao(no: Node3D) -> void:
	_anexo_mao.add_child(no)

## Pública para habilidades tocarem uma animação de golpe do jogador (ex.: os cortes da Respiração
## da Água) sem duplicar o controle do AnimationPlayer em cada habilidade. `inicio` pula os
## primeiros segundos da animação, como o próprio combo do jogador já faz para o leve 3 (GOLPES).
## Com `ritmo` 0 fica parada na pose de `inicio`.
func tocar_animacao_de_golpe(nome: StringName, inicio: float = 0.0, ritmo: float = 1.0) -> void:
	_anim.play(nome, -1 if ritmo == 1.0 else 0.08, ritmo) # sem _tocar_animacao: o fim do golpe anterior pode ser esta mesma animação
	_anim.seek(inicio, true)

## Pública para habilidades saberem em que ponto da animação do golpe atual o jogador está (ex.:
## a Respiração da Água decide a janela de acerto e quando devolver o controle por isso — ver
## code review do ciclo 1, achado 2: um relógio próprio na habilidade, incrementado por delta a
## cada _process, dessincroniza para sempre do avanço real da animação assim que
## tocar_animacao_de_golpe é chamado fora do laço normal de processamento: o primeiro quadro
## conta o delta inteiro no relógio da habilidade, mas a animação só começa a avançar no quadro
## seguinte — ler a posição direto da fonte elimina esse desvio por completo).
func posicao_na_animacao() -> float:
	return _anim.current_animation_position

## Pública: a espada na mão, para habilidades riscarem o rastro dela na cor que quiserem.
func espada() -> Espada:
	return _espada

func congelar(segundos: float) -> void:
	if _tempo_congelado <= 0.0:
		_velocidade_anim_salva = _anim.speed_scale
	_tempo_congelado = maxf(_tempo_congelado, segundos)
	_anim.speed_scale = 0.0

func _travar_mira() -> void:
	if alvo != null and is_instance_valid(alvo):
		alvo = null
		return
	# Plano, "Valores iniciais": "Mira trava até 15 m, no inimigo mais perto do centro da tela" —
	# não o mais próximo do jogador. Projeta cada monstro vivo na tela e compara a distância ao
	# centro da viewport, descartando quem está atrás da câmera.
	var centro := get_viewport().get_visible_rect().get_center()
	var melhor: Monstro = null
	var menor_distancia_tela := INF
	for monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto":
			continue
		if global_position.distance_to(monstro.ponto_perto(global_position)) > ALCANCE_MIRA:
			continue
		if _camera.is_position_behind(monstro.global_position):
			continue
		var distancia_tela := _camera.unproject_position(monstro.global_position).distance_to(centro)
		if distancia_tela < menor_distancia_tela:
			menor_distancia_tela = distancia_tela
			melhor = monstro
	alvo = melhor

func receber_golpe(dano: int, origem: Node3D) -> void:
	if estado == "aparando" and _tempo_estado <= float(COMBATE.aparo.janela) and not (origem is Monstro and not origem.golpe_aparavel):
		_devolver_golpe(dano, origem)
		return
	if estado == "esquivando" and _tempo_estado <= JANELA_ESQUIVA_PERFEITA:
		energia.repor(BONUS_ENERGIA_ESQUIVA_PERFEITA)
		if origem is Monstro:
			origem.desacelerar(FATOR_DESACELERACAO_ESQUIVA_PERFEITA, DURACAO_DESACELERACAO_ESQUIVA_PERFEITA)
	if invulneravel or _tempo_protegido > 0.0 or estado == "caido":
		return
	_encerrar_golpe()
	_combo = 0
	_contador.zerar()
	vida = maxi(vida - Armadura.reduzir(dano, Jogo.partida.armaduras, Jogo.partida.atributos().defesa), 0)
	_tremor = 1.5
	vida_mudou.emit(vida, vida_maxima)
	if vida == 0:
		estado = "caido"
		_tocar_animacao("Death01")
		caiu.emit()
	else:
		estado = "ferido"
		_tempo_estado = 0.0
		_tocar_animacao("Hit_Chest")

## Pública: Mundo.levar_para_pousada() chama isto na derrota e ao carregar uma partida salva —
## cura cheio e tira do estado "caido", emitindo vida_mudou (senão a barra do HUD não atualiza).
func curar_completamente() -> void:
	vida = vida_maxima
	invulneravel = false # pode ter sido levado para a pousada no meio de uma esquiva
	_encerrar_golpe()
	estado = "livre"
	_tocar_animacao(espera_de(_arma), true)
	vida_mudou.emit(vida, vida_maxima)

func _tocar_animacao(nome: StringName, loop: bool = false, velocidade: float = 1.0) -> void:
	if _anim.current_animation == nome and is_equal_approx(_anim.speed_scale, velocidade):
		return
	if _tempo_congelado <= 0.0:
		_anim.speed_scale = 1.0 # a passada o deixa no ritmo do pé
	_anim.play(nome, -1, velocidade)
	if loop:
		var clipe := _anim.get_animation(nome)
		if clipe:
			clipe.loop_mode = Animation.LOOP_LINEAR

func _ao_terminar_animacao(nome: StringName) -> void:
	if nome == "Hit_Chest" and estado == "ferido":
		estado = "livre"

## Mantém nivel, vida_maxima e dano_base em dia com `Jogo.partida` (Tarefa 7: "Ligar Jogador à
## Partida: vida máxima, nível e dano da espada"). Chamada ao entrar em cena e de novo sempre que
## a progressão mudar; nunca mexe em "vida" — curar é responsabilidade de quem cuida disso (a
## Pousada, na Tarefa 11), não deste sincronismo.
## Pública: quem muda os pontos de atributo no meio do jogo chama isto.
func atualizar_atributos() -> void:
	_sincronizar_com_partida()
	vida = mini(vida, vida_maxima)
	vida_mudou.emit(vida, vida_maxima)

func _sincronizar_com_partida() -> void:
	var partida := Jogo.partida
	nivel = partida.progressao.nivel
	_atributos = partida.atributos()
	vida_maxima = vida_maxima_de(partida)
	_dimensionar(folego, FOLEGO_BASE, float(_atributos.folego))
	_dimensionar(energia, ENERGIA_BASE, float(_atributos.energia))
	var itens: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_ITENS))
	dano_base = partida.inventario.dano_da_espada(itens)
	_armar(Personagem.arma(partida.personagem), partida.inventario.espada)
	if is_node_ready() and _armaduras_no_corpo != partida.armaduras:
		vestir_armaduras()

func vestir_armaduras() -> void:
	_armaduras_no_corpo = Jogo.partida.armaduras.duplicate()
	Armadura.vestir(_visual, Jogo.partida.personagem, _armaduras_no_corpo)

## Reserva e recuperação crescem juntas: encher do zero leva o mesmo tempo em toda classe.
static func _dimensionar(recurso: Recurso, base: Vector2, fator: float) -> void:
	var cheio := recurso.atual >= recurso.maximo
	recurso.maximo = base.x * fator
	recurso.por_segundo = base.y * fator
	recurso.atual = recurso.maximo if cheio else minf(recurso.atual, recurso.maximo)

## Pública: relê `Partida.equipadas` e `Partida.suprema`. Quem muda o equipamento chama isto.
func reequipar() -> void:
	for i in habilidades.size():
		habilidades[i] = _criar_habilidade(Jogo.partida.equipadas[i])
	suprema_equipada = _criar_habilidade(Jogo.partida.suprema)

## Cada habilidade é criada uma vez só: tirada da casa, continua recarregando e termina o que começou.
func _criar_habilidade(id: String) -> Habilidade:
	if _habilidades_criadas.has(id):
		return _habilidades_criadas[id]
	var caminho := "res://habilidades/%s.tscn" % id
	if id == "" or not ResourceLoader.exists(caminho):
		return null
	var nova: Habilidade = load(caminho).instantiate()
	add_child(nova)
	_habilidades_criadas[id] = nova
	return nova

## Pública: uma cena que toma o controle agora cortaria uma habilidade, com a recarga já gasta.
func habilidade_em_curso() -> bool:
	return estado == "usando" or _habilidades_criadas.values().any(func(h: Habilidade) -> bool: return h.aberta())

## Casas 0 a 3; a seguinte é a suprema. Apertada no meio de um golpe, sai assim que ele termina.
func usar_habilidade(casa: int) -> bool:
	var habilidade: Habilidade = (habilidades + [suprema_equipada])[casa]
	if habilidade == null:
		return false
	if estado in ["atacando", "aparando", "esquivando", "usando"]:
		_guardar_clique("hab%d" % casa)
		return false
	if estado != "livre":
		return false
	_encerrar_golpe() # a cambalhota do pulo duplo pode estar no meio
	return habilidade.usar(self)

func usar_pocao() -> bool:
	if not estado in COM_CONTROLE or vida >= vida_maxima or not Jogo.partida.inventario.remover("pocao", 1):
		return false
	var itens: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_ITENS))
	vida = mini(vida + int(itens.pocao.cura), vida_maxima)
	EfeitosCombate.cura(self)
	vida_mudou.emit(vida, vida_maxima)
	pocao_usada.emit()
	Som.tocar("pocao", global_position)
	return true

## Pública, para habilidades: desloca o corpo inteiro em linha reta até `destino`, acompanhando o
## relevo, e para antes de parede, névoa, muro invisível ou borda sem chão. Devolve onde parou.
func mover_ate(destino: Vector3, atravessa_monstros: bool = false) -> Vector3:
	var caminho := destino - global_position
	caminho.y = 0.0
	var passos := ceili(caminho.length() / PASSO_DESLOCAMENTO)
	var no_chao := is_on_floor()
	var visitados: Array[Vector3] = [global_position]
	var monstros: Array[Node] = []
	if atravessa_monstros:
		monstros = get_tree().get_nodes_in_group("monstros")
	for monstro in monstros:
		add_collision_exception_with(monstro)
	collision_mask |= CAMADA_NEVOA
	for i in passos:
		if no_chao:
			move_and_collide(Vector3.UP * ALTURA_DEGRAU)
		var bateu := move_and_collide(caminho / passos)
		if no_chao:
			move_and_collide(Vector3.DOWN * ALTURA_DEGRAU * 2.0)
		if not _ha_chao_embaixo():
			break
		visitados.append(global_position)
		if bateu:
			break
	collision_mask &= ~CAMADA_NEVOA
	for monstro in monstros:
		remove_collision_exception_with(monstro)
	# Nunca termina dentro de um inimigo que atravessou: volta pelo caminho até sair dele.
	while atravessa_monstros and visitados.size() > 1 and _encostado_em_monstro(visitados[-1]):
		visitados.pop_back()
	global_position = visitados[-1]
	return global_position

func _encostado_em_monstro(ponto: Vector3) -> bool:
	var raio_proprio: float = ($CollisionShape3D.shape as CapsuleShape3D).radius
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var ate := ponto - monstro.global_position
		var folga := raio_proprio + monstro.raio() + FOLGA_DE_MONSTRO
		if monstro.estado != "morto" and ate.y < monstro.altura() and Vector2(ate.x, ate.z).length() < folga:
			return true
	return false

func _ha_chao_embaixo() -> bool:
	var raio := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 40.0, 1, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(raio).is_empty()

## Pública: tanto o golpe de espada (`_tentar_acertar`) quanto habilidades que também matam (ex.:
## Respiração da Água, em `respiracao_agua.gd::_acertar`) chamam isto quando o golpe delas mata —
## registra o feito "matou" e credita a recompensa do abate por `ganhar_recompensa`. Entregar
## missão é do quadro de missões (issue 12, `mundo/quadro_missoes.gd`), não daqui.
func registrar_abate(monstro: Monstro) -> void:
	var partida := Jogo.partida
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_MONSTROS))[monstro.id]
	partida.feitos.registrar("matou", monstro.id, local_atual(), partida.relogio.dia)
	partida.inventario.saquear(dados.get("itens", {}))
	ganhar_recompensa(int(dados.xp), int(dados.ouro))

## Pública: qualquer feito registrado por jogador.gd ou grupo.gd usa isto em vez de um local fixo —
## a arena não tem nó "mundo", e por isso continua funcionando com o mesmo "arena" de sempre.
func local_atual() -> String:
	var mundo := get_tree().get_first_node_in_group("mundo")
	return mundo.local_de(global_position) if mundo else "arena"

## Pública: ponto único para "ganhar xp e ouro, sincronizar e salvar se subiu de nível" — usado
## pelo abate (acima) e, mais tarde, pela entrega de missão (issue 12) chamar em vez de duplicar
## esta conta (code review da Tarefa 7, achado 2).
func ganhar_recompensa(xp: int, ouro: int) -> void:
	var partida := Jogo.partida
	partida.inventario.ouro += ouro
	if partida.progressao.ganhar(xp) > 0:
		Som.tocar("subir_nivel")
		_sincronizar_com_partida()
		Jogo.salvar()
