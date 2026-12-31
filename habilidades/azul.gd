extends Habilidade
## Um ponto azul que entorta o ar e arrasta todos em volta para si; no fim se fecha e fere quem juntou.

const COR := Color(0.12, 0.4, 1.0)
const ALTURA := 1.2
const ACIMA := 0.9 # flutua sobre quem puxa, para o miolo não sumir atrás deles
const DURACAO_POSE := 0.4
const DURACAO_FIM := 0.2
const RAIO_VISUAL := 2.3
const SHADER := preload("res://habilidades/azul.gdshader")

var _jogador: Jogador
var _tempo_pose: float = -1.0
var _esfera: MeshInstance3D = null
var _tempo: float = 0.0
var _puxados: Array[Monstro] = []

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_tempo_pose = 0.0
	_tempo = 0.0
	_puxados.clear()
	jogador.estado = "usando"
	jogador._virar_para_o_golpe()
	jogador.tocar_animacao_de_golpe("Spell_Simple_Shoot")
	_montar(_ponto() + Vector3.UP * ACIMA)

## Em cima do alvo travado, ou à frente até a primeira parede, na altura do peito acima do chão.
func _ponto() -> Vector3:
	var de := _jogador.global_position + Vector3.UP * ALTURA
	var alcance := float(_definicao["distancia"])
	var direcao := _jogador.direcao_frente()
	if is_instance_valid(_jogador.alvo) and _jogador.alvo.estado != "morto":
		alcance = minf(alcance, _jogador.global_position.distance_to(_jogador.alvo.global_position))
	var parede := _raio(de, de + direcao * (alcance + 0.8))
	if not parede.is_empty():
		alcance = maxf(de.distance_to(parede.position) - 0.8, 0.0)
	var ponto := de + direcao * alcance
	var chao := _raio(ponto + Vector3.UP * 2.0, ponto + Vector3.DOWN * 12.0)
	return ponto if chao.is_empty() else chao.position + Vector3.UP * ALTURA

func _raio(de: Vector3, ate: Vector3) -> Dictionary:
	var ignorados: Array[RID] = [_jogador.get_rid()]
	for monstro: CollisionObject3D in get_tree().get_nodes_in_group("monstros"):
		ignorados.append(monstro.get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, 1, ignorados))

func _montar(ponto: Vector3) -> void:
	_esfera = MeshInstance3D.new()
	_esfera.mesh = QuadMesh.new()
	_esfera.mesh.size = Vector2.ONE * RAIO_VISUAL * 2.0
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_esfera.material_override = material
	_esfera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_esfera.top_level = true
	add_child(_esfera)
	_esfera.global_position = ponto
	var luz := OmniLight3D.new()
	luz.light_color = COR
	luz.light_energy = 5.0
	luz.omni_range = float(_definicao["raio"])
	_esfera.add_child(luz)
	_esfera.add_child(_poeira_sugada())
	EfeitosCombate.clarao(get_tree().root, ponto, 3.0, COR, 0.3)

func _poeira_sugada() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 0.6
	p.mesh = BoxMesh.new()
	p.mesh.size = Vector3(0.05, 0.6, 0.05)
	p.mesh.material = EfeitosCombate._apagado(Color.WHITE, true)
	p.color = Color(0.08, 0.3, 1.0, 1.0)
	p.particle_flag_align_y = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 4.0
	p.direction = Vector3.ZERO
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -24.0
	p.radial_accel_max = -20.0
	p.tangential_accel_min = 6.0
	p.tangential_accel_max = 10.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _physics_process(delta: float) -> void:
	if _tempo_pose >= 0.0:
		_tempo_pose += delta
		if _jogador.estado != "usando":
			_tempo_pose = -1.0
		elif _tempo_pose >= DURACAO_POSE: # o Azul continua sozinho enquanto o herói luta
			_tempo_pose = -1.0
			_jogador._liberar()
	if _esfera != null:
		_puxar(delta)

func _puxar(delta: float) -> void:
	var antes := _tempo
	_tempo += delta
	var duracao := float(_definicao["duracao"])
	if _tempo < duracao:
		_esfera.scale = Vector3.ONE * minf(_tempo / 0.2, 1.0) * (1.0 + 0.06 * sin(_tempo * 30.0))
		_jogador.tremer(0.5)
		for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
			if monstro.estado != "morto" and monstro.global_position.distance_to(_esfera.global_position) <= float(_definicao["raio"]):
				monstro.puxar(_esfera.global_position)
				if not monstro in _puxados:
					_puxados.append(monstro)
		return
	if antes < duracao:
		_fechar()
	_esfera.scale = Vector3.ONE * maxf(1.0 - (_tempo - duracao) / DURACAO_FIM, 0.01)
	if _tempo >= duracao + DURACAO_FIM:
		_esfera.queue_free()
		_esfera = null

func _fechar() -> void:
	var raiz := get_tree().root
	var ponto := _esfera.global_position
	EfeitosCombate.clarao(raiz, ponto, 5.0, COR, 0.4)
	EfeitosCombate.faiscas(raiz, ponto, Vector3.UP, 40, COR, 14.0)
	EfeitosCombate.onda(raiz, ponto - Vector3.UP * (ALTURA + ACIMA), 3.6, COR, 0.45)
	_jogador.tremer(3.0)
	for monstro in _puxados:
		if is_instance_valid(monstro) and monstro.estado != "morto":
			monstro.erguer(0.5)
			_jogador.ferir(monstro, _jogador.calcular_dano(float(_definicao["multiplicador"])), true, COR, 1.2)
