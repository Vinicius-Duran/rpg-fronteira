class_name Jogador
extends CharacterBody3D

signal vida_mudou(vida: int, maxima: int)
signal caiu

const VELOCIDADE_ANDAR := 3.5
const VELOCIDADE_CORRER := 6.0
const CUSTO_FOLEGO_CORRER := 10.0
const VELOCIDADE_ESQUIVA := 8.0
const DURACAO_ESQUIVA := 0.45
const DURACAO_INVULNERAVEL := 0.25
const CUSTO_ESQUIVA := 25.0
const SENSIBILIDADE_MOUSE := 0.01
const INCLINACAO_MAXIMA := deg_to_rad(75)

var vida: int = 100
var vida_maxima: int = 100
var folego: Recurso = Recurso.new(100.0, 25.0)
var energia: Recurso = Recurso.new(100.0, 5.0)
var invulneravel: bool = false
var estado: String = "livre"

var _tempo_estado: float = 0.0
var _direcao_esquiva: Vector3 = Vector3.ZERO
var _gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _visual: Node3D = $RogueHooded
@onready var _anim: AnimationPlayer = $RogueHooded/AnimationPlayer
@onready var _pivot: Node3D = %CameraPivot
@onready var _braco: SpringArm3D = %SpringArm3D

func _ready() -> void:
	add_to_group("jogador")
	_anim.animation_finished.connect(_ao_terminar_animacao)
	_braco.add_excluded_object(get_rid())
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_pivot.rotation.x = clampf(_pivot.rotation.x - event.screen_relative.y * SENSIBILIDADE_MOUSE, -INCLINACAO_MAXIMA, INCLINACAO_MAXIMA)
		_pivot.rotation.y -= event.screen_relative.x * SENSIBILIDADE_MOUSE

func _physics_process(delta: float) -> void:
	folego.avancar(delta)
	energia.avancar(delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravidade * delta
	match estado:
		"livre":
			_mover(delta)
		"esquivando":
			_processar_esquiva(delta)
		_:
			velocity.x = 0.0
			velocity.z = 0.0
	move_and_slide()

func _mover(delta: float) -> void:
	var entrada := Vector2(
		Input.get_action_strength("direita") - Input.get_action_strength("esquerda"),
		Input.get_action_strength("tras") - Input.get_action_strength("frente")
	)
	if entrada.length() == 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
		_tocar_animacao("Idle", true)
		return
	var direcao := (Basis(Vector3.UP, _pivot.rotation.y) * Vector3(entrada.x, 0.0, entrada.y)).normalized()
	var correndo := Input.is_action_pressed("correr") and folego.gastar(CUSTO_FOLEGO_CORRER * delta)
	var velocidade := VELOCIDADE_CORRER if correndo else VELOCIDADE_ANDAR
	velocity.x = direcao.x * velocidade
	velocity.z = direcao.z * velocidade
	_visual.basis = Basis.looking_at(direcao, Vector3.UP, true)
	_tocar_animacao("Running_A" if correndo else "Walking_A", true)

func _processar_esquiva(delta: float) -> void:
	_tempo_estado += delta
	if invulneravel and _tempo_estado >= DURACAO_INVULNERAVEL:
		invulneravel = false
	velocity.x = _direcao_esquiva.x * VELOCIDADE_ESQUIVA
	velocity.z = _direcao_esquiva.z * VELOCIDADE_ESQUIVA
	if _tempo_estado >= DURACAO_ESQUIVA:
		estado = "livre"

func esquivar(direcao: Vector3) -> bool:
	if estado != "livre":
		return false
	if not folego.gastar(CUSTO_ESQUIVA):
		return false
	var plano := Vector3(direcao.x, 0.0, direcao.z)
	_direcao_esquiva = plano.normalized() if plano.length() > 0.0 else _visual.basis.z
	estado = "esquivando"
	invulneravel = true
	_tempo_estado = 0.0
	_tocar_animacao(_animacao_esquiva(_direcao_esquiva))
	return true

func receber_golpe(dano: int, origem: Node3D) -> void:
	if invulneravel or estado == "caido":
		return
	vida = maxi(vida - dano, 0)
	vida_mudou.emit(vida, vida_maxima)
	if vida == 0:
		estado = "caido"
		_tocar_animacao("Death_A")
		caiu.emit()
	else:
		estado = "ferido"
		_tocar_animacao("Hit_A")

func _animacao_esquiva(direcao: Vector3) -> String:
	var frente := _visual.basis.z
	var lado := -_visual.basis.x
	if absf(direcao.dot(frente)) >= absf(direcao.dot(lado)):
		return "Dodge_Forward" if direcao.dot(frente) >= 0.0 else "Dodge_Backward"
	return "Dodge_Right" if direcao.dot(lado) >= 0.0 else "Dodge_Left"

func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	if _anim.current_animation == nome:
		return
	_anim.play(nome)
	if loop:
		var clipe := _anim.get_animation(nome)
		if clipe:
			clipe.loop_mode = Animation.LOOP_LINEAR

func _ao_terminar_animacao(nome: StringName) -> void:
	if nome == "Hit_A" and estado == "ferido":
		estado = "livre"
