class_name VazioIlimitado
extends Habilidade
## Suprema: um domínio em volta do herói. Quem está dentro para de agir; o mundo vira espaço escuro.
## A esfera cresce do herói e engole a câmera, e só com a câmera dentro é que o cenário some: a troca
## nunca aparece.

const CAMADA := 1 << 18 # o que continua visível lá dentro: gente, monstros e efeitos novos
const LUZ := Color(0.62, 0.74, 1.0)
# Dois dedos erguidos diante do rosto (o herói olha para -Z).
const POSE := {
	"giros": {"J_Bip_C_Spine": Vector3(3, 0, 0), "J_Bip_C_Neck": Vector3(-6, 0, 0)},
	"alcancar": {"J_Bip_R_UpperArm": [Vector3(0.05, 1.40, -0.27), Vector3(1.0, -0.8, 0.1)]},
	"mirar": {
		"J_Bip_R_Hand": Vector3(-0.15, 1.0, -0.05),
		"J_Bip_R_Ring1": Vector3(-0.3, -0.5, -1.0), "J_Bip_R_Ring2": Vector3(0.0, -1.0, 0.5),
		"J_Bip_R_Little1": Vector3(-0.3, -0.5, -1.0), "J_Bip_R_Little2": Vector3(0.0, -1.0, 0.5),
	},
}

var _jogador: Jogador
var _aberto: bool = false
var _tempo: float = 0.0
var _esfera: MeshInstance3D
var _piso: MeshInstance3D
var _postura: Postura
var _ambiente: Environment
var _dentro: bool = false
var _mascara: int
var _aros: Dictionary = {} # Monstro -> aro sobre a cabeça enquanto está parado

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_aberto = true
	_tempo = 0.0
	jogador.estado = "usando"
	jogador.invulneravel = true
	jogador.velocity = Vector3.ZERO
	jogador.tocar_animacao_de_golpe("Sword_Idle")
	_montar()
	jogador.tremer(1.5)
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro.estado != "morto" and monstro.global_position.distance_to(jogador.global_position) <= float(_definicao["raio"]):
			monstro.paralisar(float(_definicao["duracao"]))
			_marcar(monstro)

func _physics_process(delta: float) -> void:
	if not _aberto:
		return
	_tempo += delta
	var transicao := float(_definicao["transicao"])
	var duracao := float(_definicao["duracao"])
	if _jogador.estado == "caido" or _tempo >= duracao + transicao:
		_fechar()
		return
	if _postura and _tempo >= transicao + 0.25:
		_soltar_heroi()
	# Abre em 0,4 s, fica 6 s contados da paralisia e fecha em 0,4 s.
	var t := minf(_tempo / transicao, clampf((duracao + transicao - _tempo) / transicao, 0.0, 1.0))
	var raio := maxf(float(_definicao["raio"]) * t * t * (3.0 - 2.0 * t), 0.01)
	_esfera.scale = Vector3.ONE * raio
	_piso.scale = Vector3(raio * 2.0, 1.0, raio * 2.0)
	for monstro in _aros.keys():
		if not is_instance_valid(monstro) or monstro._tempo_paralisia <= 0.0 or monstro.estado == "morto":
			_aros[monstro].queue_free()
			_aros.erase(monstro)
		else:
			_aros[monstro].rotate_y(delta * 2.0)

## No quadro desenhado, e não na física: a câmera é a deste quadro.
func _process(delta: float) -> void:
	super._process(delta)
	if _aberto:
		var camera := _jogador._camera
		_trocar_mundo(camera.global_position.distance_to(_esfera.global_position) < _esfera.scale.x * 0.98)

func _exit_tree() -> void:
	if _aberto:
		_fechar()

func _soltar_heroi() -> void:
	_postura.queue_free()
	_postura = null
	_jogador.invulneravel = false
	if _jogador.estado == "usando":
		_jogador.estado = "livre"

func _fechar() -> void:
	_aberto = false
	_trocar_mundo(false)
	if _postura:
		_soltar_heroi()
	_esfera.queue_free()
	_piso.queue_free()
	for aro in _aros.values():
		aro.queue_free()
	_aros.clear()

## Com a câmera dentro da esfera só se desenha a CAMADA.
func _trocar_mundo(dentro: bool) -> void:
	if dentro == _dentro:
		return
	_dentro = dentro
	var camera := _jogador._camera
	if dentro:
		_mascara = camera.cull_mask
		_incluir(_jogador)
		get_tree().get_nodes_in_group("monstros").map(_incluir)
		get_tree().node_added.connect(_incluir_novo)
		camera.cull_mask = CAMADA
		camera.environment = _ambiente
	else:
		get_tree().node_added.disconnect(_incluir_novo)
		camera.cull_mask = _mascara
		camera.environment = null

func _incluir(no: Node) -> void:
	for visivel: VisualInstance3D in no.find_children("*", "VisualInstance3D", true, false):
		visivel.layers |= CAMADA

## Avisos de golpe, números e faíscas que nascem durante o domínio também precisam aparecer.
func _incluir_novo(no: Node) -> void:
	if no is VisualInstance3D:
		no.layers |= CAMADA

# --- Aparência ---

func _montar() -> void:
	var mundo := _jogador.get_parent()
	_esfera = MeshInstance3D.new()
	_esfera.mesh = SphereMesh.new()
	_esfera.mesh.radius = 1.0
	_esfera.mesh.height = 2.0
	_esfera.material_override = Efeitos._material(preload("res://mundo/efeitos/vazio.gdshader"))
	_esfera.material_override.set_shader_parameter("centro", _jogador.direcao_frente() + Vector3.UP * 0.34)
	_esfera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_esfera.scale = Vector3.ONE * 0.01
	_esfera.layers |= CAMADA
	mundo.add_child(_esfera)
	_esfera.global_position = _jogador.global_position + Vector3.UP * 1.0
	_piso = Efeitos._chapa(mundo, preload("res://mundo/efeitos/vazio_chao.gdshader"), Vector2.ONE * float(_definicao["raio"]) * 2.0)
	_piso.layers = CAMADA
	_piso.global_position = _jogador.global_position + Vector3.UP * 0.02
	_postura = Postura.new()
	_postura.giros = POSE["giros"]
	_postura.alcancar = POSE["alcancar"]
	_postura.mirar = POSE["mirar"]
	_postura.influence = 0.0
	_jogador._visual.find_child("Skeleton3D", true, false).add_child(_postura)
	create_tween().tween_property(_postura, "influence", 1.0, 0.12)
	_ambiente = Environment.new()
	_ambiente.background_mode = Environment.BG_COLOR
	_ambiente.background_color = Color.BLACK
	_ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_ambiente.ambient_light_color = LUZ
	_ambiente.ambient_light_energy = 0.55

## Aro de luz girando sobre quem não consegue agir: some no instante em que ele acorda.
func _marcar(monstro: Monstro) -> void:
	if monstro._tempo_paralisia <= 0.0: # Lycaon
		return
	var forma := monstro.get_node("CollisionShape3D") as CollisionShape3D
	var alto: float = forma.position.y + forma.shape.get("height") * 0.5 if forma.shape is CapsuleShape3D else 1.0
	var aro := MeshInstance3D.new()
	var malha := TorusMesh.new()
	malha.inner_radius = 0.42
	malha.outer_radius = 0.48
	malha.rings = 24
	malha.ring_segments = 5
	aro.mesh = malha
	aro.material_override = AparenciaGoblin.luminoso(Color(0.6, 0.82, 1.0), 1.3)
	aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aro.position.y = alto + 0.45
	aro.rotation.x = 0.25
	monstro.add_child(aro)
	_aros[monstro] = aro
