class_name Jogador
extends CharacterBody3D

signal vida_mudou(vida: int, maxima: int)
signal caiu
signal pocao_usada

const VELOCIDADE_ANDAR := 3.5
const VELOCIDADE_CORRER := 6.0
const CUSTO_FOLEGO_CORRER := 10.0
# Gravidade própria, mais forte que a do projeto: com 9,8 um pulo de 2 m dura 1,3 s e parece flutuar.
# Com estes dois números o pulo sobe 2 m e dura 0,9 s.
const GRAVIDADE := 20.0
const VELOCIDADE_PULO := 9.0
const VELOCIDADE_ESQUIVA := 8.0
const DURACAO_ESQUIVA := 0.45
const DURACAO_INVULNERAVEL := 0.25
const CUSTO_ESQUIVA := 25.0
const SENSIBILIDADE_MOUSE := 0.01
const INCLINACAO_MAXIMA := deg_to_rad(75)

const JANELA_ESQUIVA_PERFEITA := 0.15
const BONUS_ENERGIA_ESQUIVA_PERFEITA := 20.0
const FATOR_DESACELERACAO_ESQUIVA_PERFEITA := 0.3
const DURACAO_DESACELERACAO_ESQUIVA_PERFEITA := 1.0

const ALCANCE_LEVE := 2.0
const ALCANCE_PESADO := 2.4
const ARCO_JOGADOR := deg_to_rad(120.0)
const ALCANCE_MIRA := 15.0
const DURACAO_CONGELAMENTO := 0.06
const DURACAO_CONGELAMENTO_PESADO := 0.1
const DURACAO_GUARDA_CLIQUE := 0.2
const BONUS_ENERGIA_LEVE_ACERTADO := 4.0

const CAMINHO_MONSTROS := "res://dados/monstros.json"
const CAMINHO_ITENS := "res://dados/itens.json"
# Além disso a neblina do mundo já esconde (ver mundo/ceu.gd::DISTANCIA_NEBLINA): sem este limite,
# camera_ve() considerava "visto" qualquer ponto dentro do cone da câmera, mesmo a centenas de
# metros numa trilha reta — o que travava o reaparecimento de um Grupo para sempre (Grupo._pode_
# reaparecer usa camera_ve para não reaparecer monstro debaixo do nariz do jogador).
const DISTANCIA_MAXIMA_VISAO := 50.0

# Tempos dos golpes, medidos na animação original (ver plano, "Valores iniciais"). "inicio" é
# onde a reprodução começa a tocar (o leve 3 pula os primeiros 0,25 s); "janela_de"/"janela_ate"
# e "livre" também estão em tempo de animação original — por isso descontam "inicio" na hora de
# comparar com o tempo decorrido desde o clique (ver `_processar_ataque`).
const GOLPES := {
	"leve1": {"anim": "Sword_Regular_A", "inicio": 0.0, "janela_de": 0.22, "janela_ate": 0.28, "livre": 0.43, "mult": 1.0},
	"leve2": {"anim": "Sword_Regular_B", "inicio": 0.0, "janela_de": 0.22, "janela_ate": 0.30, "livre": 0.53, "mult": 1.0},
	"leve3": {"anim": "Sword_Regular_C", "inicio": 0.25, "janela_de": 0.62, "janela_ate": 0.67, "livre": 0.95, "mult": 1.4},
	"pesado": {"anim": "Sword_Attack", "inicio": 0.0, "janela_de": 0.38, "janela_ate": 0.47, "livre": 0.90, "mult": 1.8},
}

var vida: int = 100
var vida_maxima: int = 100
var nivel: int = 1
var dano_base: int = 12
var folego: Recurso = Recurso.new(100.0, 25.0)
var energia: Recurso = Recurso.new(100.0, 5.0)
var invulneravel: bool = false
var estado: String = "livre"
var alvo: Monstro = null

## Casas 1 a 4 e a suprema (R): Habilidade ou null. Ver `reequipar`.
var habilidades: Array = [null, null, null, null]
var suprema_equipada: Habilidade = null

var habilidade_hab1: Habilidade
var _anexo_mao: BoneAttachment3D
var _lamina: MeshInstance3D
var _tempo_estado: float = 0.0
var _direcao_esquiva: Vector3 = Vector3.ZERO
var _combo_leve: int = 0
var _golpe_atual: Dictionary = {}
var _alvos_acertados: Array[Monstro] = []
var _clique_guardado: String = ""
var _tempo_clique_guardado: float = 0.0
var _tempo_congelado: float = 0.0
var _velocidade_anim_salva: float = 1.0
var _tremor: float = 0.0
var _no_ar: bool = false

@onready var _visual: Node3D = $Heroi
@onready var _anim: AnimationPlayer = $Heroi/AnimationPlayer
@onready var _pivot: Node3D = %CameraPivot
@onready var _braco: SpringArm3D = %SpringArm3D
@onready var _camera: Camera3D = _braco.get_node("Camera3D")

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
	_equipar_espada()
	for malha in _visual.find_children("*", "MeshInstance3D", true, false):
		Aparencia.aplicar(malha)
	# A Partida (com partida.equipadas) só existe a partir da Tarefa 7/8; até lá, a tecla hab1
	# aciona direto a Respiração da Água, para o autor poder testar a habilidade no portão desta
	# tarefa (ver "Decisões tomadas" do IMPLEMENTACAO.md). Pública (sem "_") para o HUD ler a
	# recarga dela.
	habilidade_hab1 = preload("res://habilidades/respiracao_agua.tscn").instantiate()
	add_child(habilidade_hab1)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _equipar_espada() -> void:
	var skel := _visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	var anexo := BoneAttachment3D.new()
	anexo.bone_name = "J_Bip_R_Hand"
	skel.add_child(anexo)
	_anexo_mao = anexo
	var lamina := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = Vector3(0.9, 0.05, 0.03)
	lamina.mesh = malha
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.75, 0.76, 0.78)
	material.metallic = 0.8
	material.roughness = 0.3
	lamina.material_override = material
	# A espada estende a partir da palma (origem do osso da mão) ao longo do eixo local que
	# aponta para os dedos (ver ferramentas/_debugmao2.gd: filhos da mão têm local.x ≈ +0,07).
	lamina.position = Vector3(0.47, 0.0, 0.0)
	anexo.add_child(lamina)
	_lamina = lamina

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_pivot.rotation.x = clampf(_pivot.rotation.x - event.screen_relative.y * SENSIBILIDADE_MOUSE, -INCLINACAO_MAXIMA, INCLINACAO_MAXIMA)
		_pivot.rotation.y -= event.screen_relative.x * SENSIBILIDADE_MOUSE
	if event.is_action_pressed("leve"):
		atacar("leve")
	elif event.is_action_pressed("pesado"):
		atacar("pesado")
	elif event.is_action_pressed("esquiva"):
		esquivar(_direcao_movimento_atual())
	elif event.is_action_pressed("pular"):
		pular()
	elif event.is_action_pressed("mira"):
		_travar_mira()
	elif event.is_action_pressed("hab1"):
		habilidade_hab1.usar(self)

func _physics_process(delta: float) -> void:
	if _tempo_congelado > 0.0:
		_tempo_congelado = maxf(_tempo_congelado - delta, 0.0)
		if _tempo_congelado == 0.0:
			_anim.speed_scale = _velocidade_anim_salva
		return
	if _tempo_clique_guardado > 0.0:
		_tempo_clique_guardado = maxf(_tempo_clique_guardado - delta, 0.0)
		if _tempo_clique_guardado == 0.0:
			_clique_guardado = ""
	folego.avancar(delta)
	energia.avancar(delta)
	# "velocity.y <= 0": no quadro do pulo o corpo ainda está no chão, e zerar aqui o cancelaria.
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= GRAVIDADE * delta
	match estado:
		"livre":
			_mover(delta)
		"esquivando":
			_processar_esquiva(delta)
		"atacando":
			_processar_ataque(delta)
			_parar_no_chao()
		_:
			_parar_no_chao()
	move_and_slide()
	if _no_ar and is_on_floor():
		_no_ar = false
		if estado == "livre":
			_tocar_animacao("Jump_Land")
	elif not is_on_floor():
		_no_ar = true

func _process(delta: float) -> void:
	if _tremor <= 0.0:
		return
	_tremor = maxf(_tremor - delta * 6.0, 0.0)
	_camera.h_offset = randf_range(-1.0, 1.0) * _tremor * 0.04
	_camera.v_offset = randf_range(-1.0, 1.0) * _tremor * 0.04
	if _tremor == 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0

## Pública: chefes e supremas sacodem a câmera.
func tremer(forca: float) -> void:
	_tremor = maxf(_tremor, forca)

## No ar o embalo do pulo continua durante golpe, habilidade e dano; no chão o herói para.
func _parar_no_chao() -> void:
	if is_on_floor():
		velocity.x = 0.0
		velocity.z = 0.0

func _direcao_movimento_atual() -> Vector3:
	var entrada := Vector2(
		Input.get_action_strength("direita") - Input.get_action_strength("esquerda"),
		Input.get_action_strength("tras") - Input.get_action_strength("frente")
	)
	if entrada.length() == 0.0:
		return -_visual.basis.z
	return (Basis(Vector3.UP, _pivot.rotation.y) * Vector3(entrada.x, 0.0, entrada.y)).normalized()

func _mover(delta: float) -> void:
	var entrada := Vector2(
		Input.get_action_strength("direita") - Input.get_action_strength("esquerda"),
		Input.get_action_strength("tras") - Input.get_action_strength("frente")
	)
	if entrada.length() == 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		if _no_ar:
			_animar_no_ar()
		elif not _tocando("Jump_Land"):
			_tocar_animacao("Sword_Idle", true)
		return
	var direcao := (Basis(Vector3.UP, _pivot.rotation.y) * Vector3(entrada.x, 0.0, entrada.y)).normalized()
	var correndo := Input.is_action_pressed("correr") and folego.gastar(CUSTO_FOLEGO_CORRER * delta)
	var velocidade := VELOCIDADE_CORRER if correndo else VELOCIDADE_ANDAR
	velocity.x = direcao.x * velocidade
	velocity.z = direcao.z * velocidade
	# Sem use_model_front: heroi.glb (VRM/glTF) olha para -Z local, não +Z (medido pelos ossos —
	# ver code review ciclo 2, achado 1). Com use_model_front=true, o código antigo alinhava o +Z
	# do modelo à direção de movimento e o personagem corria de costas.
	_visual.basis = Basis.looking_at(direcao, Vector3.UP)
	if _no_ar:
		_animar_no_ar()
	else:
		_tocar_animacao("Jog_Fwd" if correndo else "Walk", true)

func _animar_no_ar() -> void:
	if not _tocando("Jump_Start"):
		_tocar_animacao("Jump_Loop", true)

func _tocando(nome: StringName) -> bool:
	return _anim.is_playing() and _anim.current_animation == nome

func pular() -> bool:
	if estado == "atacando":
		_guardar_clique("pular")
		return false
	if estado != "livre" or not is_on_floor():
		return false
	velocity.y = VELOCIDADE_PULO
	_no_ar = true
	_tocar_animacao("Jump_Start")
	return true

func _processar_esquiva(delta: float) -> void:
	_tempo_estado += delta
	if invulneravel and _tempo_estado >= DURACAO_INVULNERAVEL:
		invulneravel = false
	velocity.x = _direcao_esquiva.x * VELOCIDADE_ESQUIVA
	velocity.z = _direcao_esquiva.z * VELOCIDADE_ESQUIVA
	if _tempo_estado >= DURACAO_ESQUIVA:
		estado = "livre"

func esquivar(direcao: Vector3) -> bool:
	if estado != "livre" or _no_ar:
		return false
	if not folego.gastar(CUSTO_ESQUIVA):
		return false
	var plano := Vector3(direcao.x, 0.0, direcao.z)
	_direcao_esquiva = plano.normalized() if plano.length() > 0.0 else -_visual.basis.z
	estado = "esquivando"
	invulneravel = true
	_tempo_estado = 0.0
	_visual.basis = Basis.looking_at(_direcao_esquiva, Vector3.UP) # ver achado 1 em _mover
	var clipe := _anim.get_animation("Roll")
	var velocidade := (clipe.length / DURACAO_ESQUIVA) if clipe else 1.0
	_tocar_animacao("Roll", false, velocidade)
	return true

func atacar(tipo: String) -> bool:
	if estado == "atacando":
		_guardar_clique(tipo)
		return false
	if estado != "livre":
		return false
	_iniciar_golpe(tipo)
	return true

func _guardar_clique(acao: String) -> void:
	_clique_guardado = acao
	_tempo_clique_guardado = DURACAO_GUARDA_CLIQUE

func _iniciar_golpe(tipo: String) -> void:
	var chave := tipo
	if tipo == "leve":
		chave = "leve%d" % (_combo_leve + 1)
		_combo_leve = (_combo_leve + 1) % 3
	else:
		_combo_leve = 0
	var golpe: Dictionary = GOLPES[chave]
	estado = "atacando"
	_tempo_estado = 0.0
	_golpe_atual = golpe
	_alvos_acertados.clear()
	# Mira travada: vira para o alvo ao iniciar o golpe. Sem isso, o arco de 120° quase nunca
	# alcançaria o inimigo travado (decisão registrada em "Decisões tomadas").
	if alvo != null and is_instance_valid(alvo) and alvo.estado != "morto":
		var direcao_alvo := alvo.global_position - global_position
		direcao_alvo.y = 0.0
		if direcao_alvo.length() > 0.01:
			_visual.basis = Basis.looking_at(direcao_alvo, Vector3.UP) # ver achado 1 em _mover
	_tocar_animacao(golpe["anim"])
	var inicio: float = golpe["inicio"]
	if inicio > 0.0:
		_anim.seek(inicio, true)

func _processar_ataque(delta: float) -> void:
	_tempo_estado += delta
	var golpe: Dictionary = _golpe_atual
	var inicio: float = golpe["inicio"]
	var janela_de: float = golpe["janela_de"] - inicio
	var janela_ate: float = golpe["janela_ate"] - inicio
	var livre: float = golpe["livre"] - inicio
	if _tempo_estado >= janela_de and _tempo_estado <= janela_ate:
		var mult: float = golpe["mult"]
		_tentar_acertar(mult, mult >= 1.8)
	if _tempo_estado >= livre:
		estado = "livre"
		if _clique_guardado != "":
			var guardado := _clique_guardado
			_clique_guardado = ""
			_tempo_clique_guardado = 0.0
			if guardado == "pular":
				pular()
			else:
				atacar(guardado)

func _tentar_acertar(mult: float, interrompe: bool) -> void:
	# A espada atinge todo inimigo vivo dentro do alcance e do arco de 120° à frente — com ou sem
	# mira travada. A mira só decide o alvo da câmera/UI e, pelo `_iniciar_golpe`, para onde o
	# personagem vira ao golpear; ela nunca restringe quem a lâmina alcança (ver "Decisões
	# tomadas").
	var alcance := ALCANCE_PESADO if interrompe else ALCANCE_LEVE
	for monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto" or monstro in _alvos_acertados:
			continue
		if global_position.distance_to(monstro.global_position) > alcance:
			continue
		if not _no_arco(monstro.global_position):
			continue
		_alvos_acertados.append(monstro)
		var dano := Combate.dano(dano_base, nivel, mult)
		monstro.receber_golpe(dano, self, interrompe)
		if monstro.estado == "morto":
			registrar_abate(monstro)
		if not interrompe:
			energia.repor(BONUS_ENERGIA_LEVE_ACERTADO)
		var duracao := DURACAO_CONGELAMENTO_PESADO if interrompe else DURACAO_CONGELAMENTO
		congelar(duracao)
		monstro.congelar(duracao)
		monstro.flash()
		_tremor = 1.0
		NumeroDano.mostrar(get_tree().root, monstro.global_position, dano)

func _no_arco(alvo_global: Vector3) -> bool:
	return no_arco_frontal(alvo_global, ARCO_JOGADOR)

## Pública para habilidades (ex.: Respiração da Água, com arco próprio de 180°) reaproveitarem o
## mesmo cone frontal do golpe de espada, sem duplicar a conta do ângulo.
func no_arco_frontal(alvo_global: Vector3, arco_rad: float) -> bool:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() < 0.01:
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
func tocar_animacao_de_golpe(nome: StringName, inicio: float = 0.0) -> void:
	_tocar_animacao(nome)
	if inicio > 0.0:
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

## Pública para habilidades desenharem um rastro real da lâmina (ex.: a fita da Respiração da
## Água — ver code review do ciclo 1, achado 3): hilt e ponta em posição global, lidos da mesma
## espada montada em `_equipar_espada`, para o rastro acompanhar o braço de verdade quadro a
## quadro, em vez de ficar preso a um plano fixo do osso.
func pontos_lamina() -> Array[Vector3]:
	var meio_comprimento: float = (_lamina.mesh as BoxMesh).size.x / 2.0
	var centro: float = _lamina.position.x
	var t := _anexo_mao.global_transform
	return [t * Vector3(centro - meio_comprimento, 0.0, 0.0), t * Vector3(centro + meio_comprimento, 0.0, 0.0)]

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
		if global_position.distance_to(monstro.global_position) > ALCANCE_MIRA:
			continue
		if _camera.is_position_behind(monstro.global_position):
			continue
		var distancia_tela := _camera.unproject_position(monstro.global_position).distance_to(centro)
		if distancia_tela < menor_distancia_tela:
			menor_distancia_tela = distancia_tela
			melhor = monstro
	alvo = melhor

func receber_golpe(dano: int, origem: Node3D) -> void:
	if estado == "esquivando" and _tempo_estado <= JANELA_ESQUIVA_PERFEITA:
		energia.repor(BONUS_ENERGIA_ESQUIVA_PERFEITA)
		if origem is Monstro:
			origem.desacelerar(FATOR_DESACELERACAO_ESQUIVA_PERFEITA, DURACAO_DESACELERACAO_ESQUIVA_PERFEITA)
	if invulneravel or estado == "caido":
		return
	vida = maxi(vida - dano, 0)
	_tremor = 1.5
	vida_mudou.emit(vida, vida_maxima)
	if vida == 0:
		estado = "caido"
		_tocar_animacao("Death01")
		caiu.emit()
	else:
		estado = "ferido"
		_tocar_animacao("Hit_Chest")

## Pública: Mundo.levar_para_pousada() chama isto na derrota e ao carregar uma partida salva —
## cura cheio e tira do estado "caido", emitindo vida_mudou (senão a barra do HUD não atualiza).
func curar_completamente() -> void:
	vida = vida_maxima
	estado = "livre"
	_tocar_animacao("Sword_Idle", true)
	vida_mudou.emit(vida, vida_maxima)

func _tocar_animacao(nome: StringName, loop: bool = false, velocidade: float = 1.0) -> void:
	if _anim.current_animation == nome and is_equal_approx(_anim.speed_scale, velocidade):
		return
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
func _sincronizar_com_partida() -> void:
	var partida := Jogo.partida
	nivel = partida.progressao.nivel
	vida_maxima = Progressao.vida_max(nivel)
	var itens: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_ITENS))
	var espada: Dictionary = itens.espadas[partida.inventario.espada - 1]
	dano_base = int(espada.dano)

## Pública: relê `Partida.equipadas` e `Partida.suprema`. Quem muda o equipamento chama isto.
func reequipar() -> void:
	for antiga in habilidades + [suprema_equipada]:
		if antiga != null:
			antiga.queue_free()
	for i in habilidades.size():
		habilidades[i] = _criar_habilidade(Jogo.partida.equipadas[i])
	suprema_equipada = _criar_habilidade(Jogo.partida.suprema)

func _criar_habilidade(id: String) -> Habilidade:
	var caminho := "res://habilidades/%s.tscn" % id
	if id == "" or not ResourceLoader.exists(caminho):
		return null
	var nova: Habilidade = load(caminho).instantiate()
	add_child(nova)
	return nova

## Pública: tanto o golpe de espada (`_tentar_acertar`) quanto habilidades que também matam (ex.:
## Respiração da Água, em `respiracao_agua.gd::_acertar`) chamam isto quando o golpe delas mata —
## registra o feito "matou" e credita a recompensa do abate por `ganhar_recompensa`. Entregar
## missão é do quadro de missões (issue 12, `mundo/quadro_missoes.gd`), não daqui.
func registrar_abate(monstro: Monstro) -> void:
	var partida := Jogo.partida
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_MONSTROS))[monstro.id]
	partida.feitos.registrar("matou", monstro.id, local_atual(), partida.relogio.dia)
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
		_sincronizar_com_partida()
		Jogo.salvar()
