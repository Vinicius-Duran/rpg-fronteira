class_name Kamehameha
extends Habilidade
## Suprema: junta luz nas mãos e solta um feixe que varre tudo à frente até a primeira parede. O
## herói gira devagar com a câmera enquanto dispara e não pode ser derrubado no meio.

const COR := Color(0.12, 0.5, 1.0)
const GIRO_POR_SEGUNDO := 55.0
const ALTURA_MAOS := 1.3
const DURACAO_SAIDA := 0.18 # o feixe corre das mãos até o alcance
const DURACAO_FIM := 0.3
const ABERTURA_CARGA := -10.0
const ABERTURA_DISPARO := 2.0
# De trás, o corpo esconderia o feixe: a câmera desliza para a direita, e sobe.
const DESVIO_CAMERA := Vector3(2.3, 0.45, 0.0)
const RECUO_CAMERA := 0.4
const RAIO_VISUAL := 1.2
# Mãos em concha ao lado do quadril; depois os dois braços esticados à frente (-Z é a frente).
const POSE_CARGA := {
	"luz": Vector3(0.27, 0.97, -0.15),
	"giros": {"J_Bip_C_Spine": Vector3(-8, -22, 0), "J_Bip_C_UpperChest": Vector3(-6, -24, 0), "J_Bip_C_Neck": Vector3(8, 40, 0)},
	"alcancar": {
		"J_Bip_R_UpperArm": [Vector3(0.27, 0.93, 0.0), Vector3(0.6, 0.0, 1.0)],
		"J_Bip_L_UpperArm": [Vector3(0.19, 1.0, -0.11), Vector3(-0.6, -0.8, -0.4)],
	},
	"mirar": {"J_Bip_R_Hand": Vector3(0.1, -0.5, -1.0), "J_Bip_L_Hand": Vector3(0.4, 0.7, -0.7)},
}
const POSE_DISPARO := {
	"luz": Vector3(0.0, 1.31, -0.72),
	"giros": {"J_Bip_C_Spine": Vector3(-6, 0, 0), "J_Bip_C_UpperChest": Vector3(-5, 0, 0)},
	"alcancar": {
		"J_Bip_R_UpperArm": [Vector3(0.045, 1.33, -0.50), Vector3(1.0, -0.6, 0.0)],
		"J_Bip_L_UpperArm": [Vector3(-0.045, 1.27, -0.50), Vector3(-1.0, -0.6, 0.0)],
	},
	"mirar": {"J_Bip_R_Hand": Vector3(0.25, 0.9, -0.5), "J_Bip_L_Hand": Vector3(-0.25, -0.9, -0.5)},
}

enum { PARADA, CARREGANDO, DISPARANDO }

var _etapa: int = PARADA
var _tempo: float = 0.0
var _tempo_golpe: float = 0.0
var _jogador: Jogador
var _atingidos: Array[Monstro] = []
var _postura: Postura
var _maos: Vector3
var _maos_alvo: Vector3
var _raiz: Node3D # nas mãos, com -Z para onde o feixe vai
var _bola: MeshInstance3D
var _halo: MeshInstance3D
var _feixe: MeshInstance3D
var _brilho_feixe: MeshInstance3D
var _ponta: MeshInstance3D
var _luzes: Array[OmniLight3D] = []
var _sulco: MeshInstance3D
var _veu: ShaderMaterial
var _abertura: float
var _pivo: Vector3
var _braco: float
var _lado: float = 0.0

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_etapa = CARREGANDO
	_atingidos.clear()
	_tempo = 0.0
	jogador.estado = "usando"
	jogador.invulneravel = true
	jogador._anexo_mao.visible = false
	jogador.tocar_animacao_de_golpe("Sword_Idle")
	if _lado == 0.0: # senão a câmera ainda está voltando do uso anterior
		_abertura = jogador._camera.fov
		_pivo = jogador._pivot.position
		_braco = jogador._braco.spring_length
	_virar(TAU)
	_maos = POSE_CARGA["luz"]
	_montar()
	_posar(POSE_CARGA)
	create_tween().tween_property(_postura, "influence", 1.0, 0.18)
	_abrir_camera(ABERTURA_CARGA, float(_definicao["carga"]))
	create_tween().tween_method(_desviar_camera, _lado, 1.0, 0.7).set_trans(Tween.TRANS_SINE)

func _physics_process(delta: float) -> void:
	if _etapa == PARADA:
		return
	if _jogador.estado != "usando": # caiu do mundo ou foi levado para a pousada
		_terminar()
		return
	_tempo += delta
	_desviar_camera(_lado)
	_virar(deg_to_rad(GIRO_POR_SEGUNDO) * delta)
	_acompanhar_maos()
	if _etapa == CARREGANDO:
		_carregar()
	else:
		_disparar(delta)

func _exit_tree() -> void:
	if _etapa != PARADA:
		_terminar()

## Para o alvo travado, ou para onde a câmera olha.
func _virar(passo: float) -> void:
	var direcao := Basis(Vector3.UP, _jogador._pivot.rotation.y) * Vector3.FORWARD
	if is_instance_valid(_jogador.alvo) and _jogador.alvo.estado != "morto":
		direcao = _jogador.alvo.global_position - _jogador.global_position
	var visual := _jogador._visual
	visual.rotation = Vector3(0.0, rotate_toward(visual.rotation.y, atan2(-direcao.x, -direcao.z), passo), 0.0)

func _carregar() -> void:
	var t := clampf(_tempo / float(_definicao["carga"]), 0.0, 1.0)
	var pulso := 1.0 + 0.12 * sin(_tempo * 38.0) * t
	_bola.visible = true
	_bola.scale = Vector3.ONE * lerpf(0.03, 0.30, t * t) * pulso
	_halo.scale = Vector3.ONE * lerpf(0.2, 2.6, t) * pulso
	_luzes[0].light_energy = lerpf(0.0, 1.4, t * t)
	_veu.set_shader_parameter("forca", t * 0.5)
	_jogador.tremer(t * 0.8)
	if t == 1.0:
		_soltar()

func _soltar() -> void:
	_etapa = DISPARANDO
	_tempo = 0.0
	_tempo_golpe = float(_definicao["intervalo"]) # o primeiro acerto sai junto com o feixe
	_posar(POSE_DISPARO)
	_abrir_camera(ABERTURA_DISPARO, 0.12)
	_feixe.visible = true
	_brilho_feixe.visible = true
	_ponta.visible = true
	_raiz.get_node("Aspirar").emitting = false
	_jogador.tremer(5.0)
	var chao := _jogador.global_position
	Efeitos.onda(_jogador.get_parent(), chao, 5.0, COR.lightened(0.4), 0.5)
	Efeitos.poeira(_jogador.get_parent(), chao, 1.8, 14)
	Efeitos.pedras(_jogador.get_parent(), chao, 6.0, 10)
	_sulco = Efeitos.rachadura(_jogador.get_parent(), chao, Vector2(2.2, float(_definicao["alcance"])), Color(0.3, 0.7, 1.0), 9.0, true)

func _disparar(delta: float) -> void:
	var duracao := float(_definicao["duracao"])
	if _tempo >= duracao - 0.001:
		_terminar()
		return
	var alcance := _alcance_livre()
	var comprimento := maxf(alcance * minf(_tempo / DURACAO_SAIDA, 1.0), 0.1)
	# Nasce estourando, segura e afina de repente no fim.
	var largura := RAIO_VISUAL * (1.0 + 0.5 * maxf(1.0 - _tempo / 0.25, 0.0)) * clampf((duracao - _tempo) / DURACAO_FIM, 0.05, 1.0)
	_esticar(_feixe, comprimento, largura)
	_esticar(_brilho_feixe, comprimento, largura * 1.5)
	_ponta.position = Vector3(0.0, 0.0, -comprimento)
	_ponta.scale = Vector3.ONE * largura * (2.2 + 0.25 * sin(_tempo * 47.0))
	_bola.scale = Vector3.ONE * largura * 0.5
	_halo.scale = Vector3.ONE * largura * 3.0
	for i in _luzes.size():
		_luzes[i].light_energy = (1.2 if i == 0 else 4.0) * largura
		_luzes[i].position.z = -comprimento * i / (_luzes.size() - 1.0)
	_veu.set_shader_parameter("forca", 0.5 * clampf((duracao - _tempo) / DURACAO_FIM, 0.0, 1.0))
	_marcar_chao(comprimento)
	_jogador.tremer(1.8)
	_tempo_golpe += delta
	if _tempo_golpe >= float(_definicao["intervalo"]) - 0.001:
		_tempo_golpe -= float(_definicao["intervalo"])
		_acertar(alcance)

func _acertar(alcance: float) -> void:
	var frente := _jogador.direcao_frente()
	var ponta := _raiz.global_position + frente * alcance
	Efeitos.faiscas(_jogador.get_parent(), ponta, 9.0, 10, Color(0.6, 0.85, 1.0))
	if alcance < float(_definicao["alcance"]):
		Efeitos.pedras(_jogador.get_parent(), ponta, 6.0, 5)
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var ate := monstro.global_position - _jogador.global_position
		ate.y = 0.0
		var adiante := ate.dot(frente)
		if monstro.estado == "morto" or adiante < 0.0 or adiante > alcance + float(_definicao["raio"]):
			continue
		if ate.distance_to(frente * adiante) > float(_definicao["raio"]):
			continue
		var dano := Combate.dano(_jogador.dano_base, _jogador.nivel, float(_definicao["multiplicador"]))
		monstro.receber_golpe(dano, _jogador, true)
		if monstro.estado == "morto":
			_jogador.registrar_abate(monstro)
		if not monstro in _atingidos: # um clarão só: piscar a cada acerto faria mal aos olhos
			_atingidos.append(monstro)
			monstro.flash()
		NumeroDano.mostrar(get_tree().root, monstro.global_position + Vector3(randf_range(-0.9, 0.9), randf_range(0.0, 0.7), randf_range(-0.9, 0.9)), dano)
		Efeitos.faiscas(_jogador.get_parent(), monstro.global_position + Vector3.UP * ALTURA_MAOS - frente * 0.8, 9.0, 12, Color(0.6, 0.85, 1.0))

## Até a primeira parede; monstros não param o feixe.
func _alcance_livre() -> float:
	var alcance := float(_definicao["alcance"])
	var de := _jogador.global_position + Vector3.UP * ALTURA_MAOS
	var raio := PhysicsRayQueryParameters3D.create(de, de + _jogador.direcao_frente() * alcance, 1, [_jogador.get_rid()])
	for monstro: CollisionObject3D in get_tree().get_nodes_in_group("monstros"):
		raio.exclude += [monstro.get_rid()]
	var batida := get_world_3d().direct_space_state.intersect_ray(raio)
	return alcance if batida.is_empty() else de.distance_to(batida["position"])

func _terminar() -> void:
	_etapa = PARADA
	_jogador.invulneravel = false
	_jogador._anexo_mao.visible = true
	if _jogador.estado == "usando":
		_jogador.estado = "livre"
	_postura.queue_free()
	_raiz.queue_free()
	_veu = null
	_luzes.clear()
	if is_inside_tree():
		_abrir_camera(0.0, 0.6)
		create_tween().tween_method(_desviar_camera, _lado, 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	else:
		_jogador._camera.fov = _abertura
		_desviar_camera(0.0)

# --- Aparência ---

func _montar() -> void:
	_postura = Postura.new()
	_postura.influence = 0.0
	_jogador._visual.find_child("Skeleton3D", true, false).add_child(_postura)
	_raiz = Node3D.new()
	add_child(_raiz)
	_raiz.top_level = true
	_acompanhar_maos()
	_halo = MeshInstance3D.new()
	_halo.mesh = QuadMesh.new()
	_halo.material_override = Efeitos._material(Efeitos.BRILHO)
	_halo.material_override.set_shader_parameter("cor", COR)
	_raiz.add_child(_halo)
	_bola = _esfera()
	_ponta = _esfera()
	_feixe = _cilindro(0.34, 1.0)
	_brilho_feixe = _cilindro(0.0, 0.3)
	_brilho_feixe.sorting_offset = -1.0
	for i in 4:
		var luz := OmniLight3D.new()
		luz.light_color = Color(0.35, 0.65, 1.0)
		luz.light_energy = 0.0
		luz.omni_range = 8.0
		_raiz.add_child(luz)
		_luzes.append(luz)
	_aspirar()
	var camada := CanvasLayer.new()
	camada.layer = 0 # acima do mundo, abaixo do HUD
	_raiz.add_child(camada)
	var tela := ColorRect.new()
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veu = ShaderMaterial.new()
	_veu.shader = preload("res://mundo/efeitos/veu.gdshader")
	tela.material = _veu
	camada.add_child(tela)

## Riscos de luz puxados para as mãos durante a carga.
func _aspirar() -> void:
	var p := CPUParticles3D.new()
	p.name = "Aspirar"
	p.amount = 40
	p.lifetime = 0.45
	var risco := BoxMesh.new()
	risco.size = Vector3(0.02, 0.28, 0.02)
	p.mesh = risco
	p.mesh.material = Efeitos._material_de_particula(false)
	p.color = Color(0.45, 0.8, 1.0)
	p.particle_flag_align_y = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 1.5
	p.direction = Vector3.ZERO
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -16.0
	p.radial_accel_max = -13.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz.add_child(p)

func _esfera() -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var bola := SphereMesh.new()
	bola.radial_segments = 32
	bola.rings = 16
	no.mesh = bola
	no.material_override = Efeitos._material(preload("res://mundo/efeitos/esfera.gdshader"))
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.visible = false
	_raiz.add_child(no)
	return no

func _cilindro(miolo: float, forca: float) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var tubo := CylinderMesh.new()
	tubo.top_radius = 1.0
	tubo.bottom_radius = 1.0
	tubo.height = 1.0
	tubo.radial_segments = 24
	tubo.rings = 40
	tubo.cap_top = false
	tubo.cap_bottom = false
	no.mesh = tubo
	no.material_override = Efeitos._material(preload("res://mundo/efeitos/feixe.gdshader"))
	no.material_override.set_shader_parameter("miolo", miolo)
	no.material_override.set_shader_parameter("forca", forca)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.visible = false
	_raiz.add_child(no)
	return no

func _esticar(tubo: MeshInstance3D, comprimento: float, largura: float) -> void:
	tubo.material_override.set_shader_parameter("comprimento", comprimento)
	# O eixo do cilindro é Y: deita para -Z.
	tubo.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled_local(Vector3(largura, comprimento, largura)), Vector3(0.0, 0.0, -comprimento / 2.0))

## O sulco gira com o feixe e acompanha a inclinação do terreno.
func _marcar_chao(comprimento: float) -> void:
	if not is_instance_valid(_sulco):
		return
	var de := _jogador.global_position
	var ate := de + _jogador.direcao_frente() * comprimento
	ate.y = Mundo.altura_em(ate.x, ate.z)
	_sulco.look_at_from_position((de + ate) / 2.0 + Vector3.UP * Efeitos.ALTURA_CHAO, ate + Vector3.UP * Efeitos.ALTURA_CHAO)
	_sulco.scale = Vector3(2.2, 1.0, maxf(de.distance_to(ate), 0.1))

## Lido da pose pedida, não do osso: a posição que o esqueleto devolve é a de antes da Postura.
func _acompanhar_maos() -> void:
	var visual := _jogador._visual
	var esqueleto := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	_maos = _maos.lerp(_maos_alvo, 0.35) if _postura.alcancar else _maos
	_raiz.global_transform = Transform3D(visual.global_basis.orthonormalized(), esqueleto.global_transform * _maos)

func _posar(pose: Dictionary) -> void:
	_postura.giros = pose["giros"]
	_postura.alcancar = pose["alcancar"]
	_postura.mirar = pose["mirar"]
	_maos_alvo = pose["luz"]

func _abrir_camera(graus: float, duracao: float) -> void:
	create_tween().tween_property(_jogador._camera, "fov", _abertura + graus, duracao).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

## "lado" vai de 0 (atrás do herói) a 1 (de lado, vendo o feixe).
func _desviar_camera(lado: float) -> void:
	_lado = lado
	_jogador._pivot.position = _pivo + Basis(Vector3.UP, _jogador._pivot.rotation.y) * DESVIO_CAMERA * lado
	_jogador._braco.spring_length = _braco + RECUO_CAMERA * lado
