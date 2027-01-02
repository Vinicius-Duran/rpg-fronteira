class_name Criatura
extends Monstro
## Monstro com modelo próprio (modelos/criaturas, feito por ferramentas/criaturas), nos mesmos clipes
## que Monstro já toca. Vira o corpo aos poucos, acerta a passada com o chão e avança no golpe. Em
## dados/monstros.json: "passadas" (metros por segundo que cada clipe cobre) e "avanco" (metros do bote).

const GIRO := 11.0 # rad/s
const LENTO := 2.4 # abaixo disto, quem tem Walking_A anda em vez de correr

@export var cor_olhos := Color("ffd21f")
@export var forca_olhos := 1.5
@export var osso_da_arma := "head"
@export var ponta_da_arma := Vector3.ZERO # no espaço do osso

var _esqueleto: Skeleton3D
var _olhos: StandardMaterial3D


func _montar_aparencia() -> void:
	_anim.playback_default_blend_time = 0.12
	_esqueleto = _visual.find_child("Skeleton3D", true, false)
	_olhos = AparenciaGoblin.luminoso(cor_olhos, forca_olhos)
	for malha: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		Aparencia.aplicar(malha)
		malha.set_surface_override_material(1, _olhos) # 0 é o corpo, 1 são os olhos (ver comum.py)
	_visual.scale *= randf_range(0.95, 1.06)


func _ponto_da_arma() -> Vector3:
	return _esqueleto.global_transform * (_esqueleto.get_bone_global_pose(_esqueleto.find_bone(osso_da_arma)) * ponta_da_arma)


func _olhar_para(alvo: Vector3) -> void:
	var d := alvo - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = rotate_toward(rotation.y, atan2(d.x, d.z), GIRO * get_physics_process_delta_time())


func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	var ritmo := 1.0
	if nome == &"Running_A":
		var rapidez := Vector2(velocity.x, velocity.z).length()
		if rapidez < LENTO and _anim.has_animation(&"Walking_A"):
			nome = &"Walking_A"
		ritmo = clampf(rapidez / float(_dados["passadas"][nome]), 0.6, 1.9)
	super(nome, loop)
	if _tempo_congelado > 0.0:
		_velocidade_anim_salva = ritmo
	else:
		_anim.speed_scale = ritmo


## Acompanha o herói até o lampejo; dali em diante a mira não muda, e sair do lugar livra do golpe.
func _processar_preparando(delta: float) -> void:
	super(delta)
	if estado != "preparando" or _jogador == null:
		return
	var falta := float(_dados["preparacao"]) - _tempo_estado
	if falta > ANTECEDENCIA_AVISO:
		_olhar_para(_jogador.global_position)
	elif falta <= CONTATO_DO_GOLPE and global_position.distance_to(_jogador.global_position) > raio() + 0.8:
		var bote := global_basis.z * float(_dados["avanco"]) / CONTATO_DO_GOLPE
		velocity.x = bote.x
		velocity.z = bote.z


## Da mesma espécie, vivos e a até `metros`; sem contar ele próprio.
func _companheiros(metros: float) -> Array[Criatura]:
	var achados: Array[Criatura] = []
	for outro in get_tree().get_nodes_in_group("monstros"):
		if outro != self and outro is Criatura and outro.id == id and outro.estado != "morto" and global_position.distance_to(outro.global_position) <= metros:
			achados.append(outro)
	return achados
