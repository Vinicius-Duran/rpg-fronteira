extends Habilidade
## O sangue acelera: por alguns segundos o herói solta vapor, fica com a pele em brasa e corre e bate mais.

const COR_PELE := Color(1.0, 0.5, 0.42)
const DURACAO_POSE := 0.45
const POSE := 0.2

var _jogador: Jogador
var _resta: float = 0.0
var _tempo_pose: float = -1.0
var _vapor: CPUParticles3D
var _peles: Array[ShaderMaterial] = []
var _ate_vulto: float = 0.0

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_resta = float(_definicao["duracao"])
	_tempo_pose = 0.0
	jogador.estado = "usando"
	jogador.tocar_animacao_de_golpe("Jump_Land", POSE, 0.15)
	jogador.vida -= roundi(jogador.vida * float(_definicao["custo_vida"]))
	jogador.vida = maxi(jogador.vida, 1)
	jogador.vida_gasta.emit()
	jogador.vida_mudou.emit(jogador.vida, jogador.vida_maxima)
	jogador.fator_velocidade = float(_definicao["fator_velocidade"])
	jogador.fator_dano = float(_definicao["fator_dano"])
	if not jogador.caiu.is_connected(_acabar):
		jogador.caiu.connect(_acabar)
	_pintar_pele(COR_PELE)
	_vapor = _criar_vapor()
	jogador.add_child(_vapor)
	jogador.tremer(2.5)
	jogador._aproximar_camera(9.0, 0.6)
	EfeitosCombate.onda(get_tree().root, jogador.global_position, 3.0, Color(1.0, 0.8, 0.78), 0.45)
	EfeitosCombate.riscos(get_tree().root, jogador.global_position + Vector3.UP * 0.8, Vector3.UP * 6.0, 30, Color(1.0, 0.75, 0.7, 0.8), 0.7, 0.5)

func _physics_process(delta: float) -> void:
	if _tempo_pose >= 0.0:
		_tempo_pose += delta
		if _jogador.estado != "usando":
			_tempo_pose = -1.0
		elif _tempo_pose >= DURACAO_POSE:
			_tempo_pose = -1.0
			_jogador._liberar()
	if _resta <= 0.0:
		return
	_resta -= delta
	_ate_vulto -= delta
	if _ate_vulto <= 0.0 and Vector2(_jogador.velocity.x, _jogador.velocity.z).length() > 4.0:
		_ate_vulto = 0.12
		EfeitosCombate.vulto(get_tree().root, _jogador._visual, Color(1.0, 0.45, 0.4, 0.28), 0.22)
	if _resta <= 0.0:
		_acabar()

func _acabar() -> void:
	_resta = 0.0
	_jogador.fator_velocidade = 1.0
	_jogador.fator_dano = 1.0
	_pintar_pele(Color.WHITE)
	if is_instance_valid(_vapor):
		_vapor.emitting = false
		get_tree().create_timer(_vapor.lifetime).timeout.connect(_vapor.queue_free)
		_vapor = null

func _pintar_pele(cor: Color) -> void:
	if _peles.is_empty():
		for malha: MeshInstance3D in _jogador._visual.find_children("*", "MeshInstance3D", true, false):
			if malha.mesh == null: # o rastro da espada, depois do primeiro golpe
				continue
			for i in malha.get_surface_override_material_count():
				var original := malha.mesh.surface_get_material(i)
				if original != null and original.resource_name.ends_with("SKIN"):
					_peles.append(malha.get_surface_override_material(i))
	for pele in _peles:
		pele.set_shader_parameter("cor_albedo", cor)

func _criar_vapor() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 80
	p.lifetime = 0.8
	p.mesh = QuadMesh.new()
	p.mesh.size = Vector2(0.7, 0.7)
	p.mesh.material = EfeitosCombate._fumaca()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.7, 0.3)
	p.position.y = 0.9
	p.direction = Vector3.UP
	p.spread = 25.0
	p.gravity = Vector3(0.0, 1.5, 0.0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	var cores := Gradient.new()
	cores.set_color(0, Color(1.0, 0.86, 0.84, 0.17))
	cores.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	p.color_ramp = cores
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
