class_name Monstro
extends CharacterBody3D

signal morreu(monstro: Monstro)

const CAMINHO_DADOS := "res://dados/monstros.json"
const PERCEPCAO := 12.0
const DESISTENCIA := 20.0
const ARCO_ATAQUE := deg_to_rad(90.0)
const DURACAO_FERIDO := 0.3
const COR_PELE := Color(0.35, 0.55, 0.25)

@export var id: String = "goblin"

var vida: int
var estado: String = "parado"
var fator_velocidade: float = 1.0

var _dados: Dictionary
var _origem: Vector3
var _tempo_estado: float = 0.0
var _tempo_paralisia: float = 0.0
var _tempo_desaceleracao: float = 0.0
var _jogador: Node3D
var _gravidade: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _nav: NavigationAgent3D = $NavigationAgent3D
@onready var _visual: Node3D = $Rogue
@onready var _anim: AnimationPlayer = $Rogue/AnimationPlayer

static func _carregar_dados() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DADOS))

func _ready() -> void:
	add_to_group("monstros")
	_origem = global_position
	_dados = _carregar_dados()[id]
	vida = int(_dados["vida"])
	_jogador = get_tree().get_first_node_in_group("jogador")
	_colorir_de_verde()
	_adicionar_orelhas()
	_tocar_animacao("Idle", true)

func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravidade * delta

	if _tempo_desaceleracao > 0.0:
		_tempo_desaceleracao = maxf(_tempo_desaceleracao - delta, 0.0)
		if _tempo_desaceleracao == 0.0:
			fator_velocidade = 1.0

	if _tempo_paralisia > 0.0:
		_tempo_paralisia = maxf(_tempo_paralisia - delta, 0.0)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	match estado:
		"parado":
			_processar_parado()
		"perseguindo":
			_processar_perseguindo()
		"preparando":
			_processar_preparando(delta)
		"atacando":
			_processar_atacando(delta)
		"ferido":
			_processar_ferido(delta)
		"morto":
			velocity.x = 0.0
			velocity.z = 0.0
	move_and_slide()

func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if estado == "morto":
		return
	vida = maxi(vida - dano, 0)
	if vida == 0:
		estado = "morto"
		velocity = Vector3.ZERO
		_tocar_animacao("Death_A")
		morreu.emit(self)
		return
	if interrompe and bool(_dados.get("interrompivel", true)) and estado in ["preparando", "atacando"]:
		estado = "ferido"
		_tempo_estado = 0.0
		_tocar_animacao("Hit_A")

func paralisar(segundos: float) -> void:
	_tempo_paralisia = maxf(_tempo_paralisia, segundos)

func desacelerar(fator: float, segundos: float) -> void:
	fator_velocidade = fator
	_tempo_desaceleracao = segundos

func puxar(ponto: Vector3) -> void:
	# ponytail: puxão só dá um impulso na direção do ponto; sem trajetória própria.
	# A habilidade "Azul" (Tarefa 8) é quem vai precisar de algo mais elaborado, se precisar.
	var direcao := ponto - global_position
	direcao.y = 0.0
	if direcao.length() > 0.01:
		velocity.x = direcao.normalized().x * 10.0
		velocity.z = direcao.normalized().z * 10.0

func _processar_parado() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _jogador and global_position.distance_to(_jogador.global_position) <= PERCEPCAO:
		estado = "perseguindo"

func _processar_perseguindo() -> void:
	if _jogador == null:
		return
	var distancia := global_position.distance_to(_jogador.global_position)
	if distancia > DESISTENCIA:
		estado = "parado"
		velocity.x = 0.0
		velocity.z = 0.0
		return
	_olhar_para(_jogador.global_position)
	if distancia <= float(_dados["alcance"]):
		estado = "preparando"
		_tempo_estado = 0.0
		velocity.x = 0.0
		velocity.z = 0.0
		return
	_nav.target_position = _jogador.global_position
	var proximo := _nav.get_next_path_position()
	var direcao := proximo - global_position
	direcao.y = 0.0
	var velocidade := float(_dados["velocidade"]) * fator_velocidade
	if direcao.length() > 0.05:
		direcao = direcao.normalized()
		velocity.x = direcao.x * velocidade
		velocity.z = direcao.z * velocidade
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	_tocar_animacao("Running_A", true)

func _processar_preparando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _tempo_estado >= float(_dados["preparacao"]):
		if _jogador and global_position.distance_to(_jogador.global_position) <= float(_dados["alcance"]) and _no_cone(_jogador.global_position):
			_jogador.receber_golpe(int(_dados["dano"]), self)
		estado = "atacando"
		_tempo_estado = 0.0
		_tocar_animacao("1H_Melee_Attack_Slice_Horizontal")

func _processar_atacando(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _tempo_estado >= float(_dados["intervalo"]):
		estado = "perseguindo"
		_tempo_estado = 0.0

func _processar_ferido(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_tempo_estado += delta
	if _tempo_estado >= DURACAO_FERIDO:
		estado = "perseguindo"
		_tempo_estado = 0.0

func _no_cone(alvo_global: Vector3) -> bool:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() < 0.01:
		return true
	var frente := -global_transform.basis.z
	frente.y = 0.0
	return frente.normalized().angle_to(direcao.normalized()) <= ARCO_ATAQUE / 2.0

func _olhar_para(alvo_global: Vector3) -> void:
	var direcao := alvo_global - global_position
	direcao.y = 0.0
	if direcao.length() > 0.05:
		look_at(global_position + direcao, Vector3.UP)

func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	if _anim == null or not _anim.has_animation(nome):
		return
	if _anim.current_animation == nome and _anim.is_playing():
		return
	_anim.play(nome)
	var clipe := _anim.get_animation(nome)
	if clipe:
		clipe.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE

func _colorir_de_verde() -> void:
	var verde := StandardMaterial3D.new()
	verde.albedo_color = COR_PELE
	for nome in ["Rogue_Body", "Rogue_Head", "Rogue_ArmLeft", "Rogue_ArmRight"]:
		var malha := _visual.find_child(nome, true, false) as MeshInstance3D
		if malha:
			malha.material_override = verde

func _adicionar_orelhas() -> void:
	var skel := _visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = COR_PELE
	for lado in [-1.0, 1.0]:
		var anexo := BoneAttachment3D.new()
		anexo.bone_name = "head"
		skel.add_child(anexo)
		var orelha := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.04
		cone.height = 0.12
		orelha.mesh = cone
		orelha.material_override = material
		orelha.position = Vector3(lado * 0.09, 0.22, -0.02)
		orelha.rotation_degrees = Vector3(0.0, 0.0, lado * -20.0)
		anexo.add_child(orelha)
