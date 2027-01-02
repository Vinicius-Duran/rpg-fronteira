class_name Morador
extends AnimatableBody3D

## Gente de Firstia: corpo e cabelo VRoid montados pelo que dados/moradores.json diz, animação de
## espera própria, olhar que segue o herói e falas que mudam com a hora e com as missões. Não luta e
## não apanha. O corpo fica na camada dos muros invisíveis: barra o herói sem espremer a câmera dele.
## Quem decide o que a conversa oferece é interface/conversa.gd.

const PASTA := "res://modelos/moradores/"
const CAMINHO_DADOS := "res://dados/moradores.json"
const ALTURA_QUADRIL_HEROI := 1.008
## Raio em que o morador acompanha o herói com a cabeça, e além do qual a animação para.
const DISTANCIA_OLHAR := 5.0
## Quanto o tronco de quem conversa sentado vira para cada lado; a cabeça completa.
const GIRO_DO_TRONCO := 35.0
const DISTANCIA_SONO := 45.0
## Folga em volta do corpo ao decidir se ele está na tela: cobre o tamanho dele e a sombra que projeta.
const FOLGA_DA_TELA := 3.0
const DISTANCIA_VISIVEL := 90.0
const VELOCIDADE_PASSEIO := 1.25
## Todo passante anda à direita da linha: quem vem em sentido contrário passa ao lado.
const DESVIO_DIREITA := 0.35

static var _dados: Dictionary = {}

var id: String = ""
var dados: Dictionary
## Circuito de quem passeia; nulo para quem fica no posto.
var rota: Curve3D = null
var percorrido: float = 0.0
var conversando: bool = false

var _anim: AnimationPlayer
var _olhar: LookAtModifier3D
var _tronco: LookAtModifier3D # só em quem fica sentado
var _rosto: MeshInstance3D
var _jogador: Node3D
var _ate_piscar: float = 2.0
var _giro_do_posto: float = 0.0
var _giro_alvo: float = 0.0
var _proxima_fala: int = 0


static func todos() -> Dictionary:
	if _dados.is_empty():
		_dados = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DADOS))
	return _dados


static func criar(p_id: String) -> Morador:
	var novo: Morador = load("res://atores/morador.tscn").instantiate()
	novo.id = p_id
	novo.name = p_id
	novo.dados = todos()[p_id]
	return novo


func _ready() -> void:
	add_to_group("moradores")
	if not dados.get("calado", false):
		add_to_group("interagiveis")
	_giro_do_posto = rotation.y
	_giro_alvo = rotation.y
	_ate_piscar = randf_range(1.0, 5.0)
	_montar()
	_tocar(_espera(), randf())


func _montar() -> void:
	var corpo: Node3D = load(PASTA + "corpo_%s.glb" % dados.corpo).instantiate()
	add_child(corpo)
	var esqueleto := corpo.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	# As animações gravam a posição do quadril do herói; a escala do movimento a leva para este corpo.
	esqueleto.motion_scale = esqueleto.get_bone_rest(esqueleto.find_bone("J_Bip_C_Hips")).origin.y / ALTURA_QUADRIL_HEROI
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		var peca := String(malha.name)
		if peca in dados.get("sem", []):
			malha.visible = false
			continue
		_vestir(malha, peca, dados.corpo)
		if peca == "rosto":
			_rosto = malha
			# Rosto, olhos e boca são uma malha só: o contorno sairia por dentro da boca.
			malha.get_surface_override_material(0).next_pass = null
	_por_cabelo(esqueleto)
	for acessorio: Dictionary in dados.get("acessorios", []):
		_por_acessorio(esqueleto, acessorio)
	for malha: MeshInstance3D in corpo.find_children("*", "MeshInstance3D", true, false):
		malha.visibility_range_end = DISTANCIA_VISIVEL
	corpo.scale = Vector3.ONE * float(dados.get("escala", 1.0))
	_anim = AnimationPlayer.new()
	corpo.add_child(_anim)
	_anim.playback_default_blend_time = 0.35
	_anim.add_animation_library("", load("res://modelos/animacoes/moradores.res"))
	if sentado():
		_tronco = _virar_osso(esqueleto, "J_Bip_C_Chest", GIRO_DO_TRONCO * 2.0, 10.0)
	_olhar = _virar_osso(esqueleto, "J_Bip_C_Head", 110.0, 40.0)


## Os limites, em graus, são a soma dos dois lados.
func _virar_osso(esqueleto: Skeleton3D, osso: String, para_os_lados: float, para_cima: float) -> LookAtModifier3D:
	var vira := LookAtModifier3D.new()
	esqueleto.add_child(vira)
	vira.bone_name = osso
	vira.forward_axis = SkeletonModifier3D.BONE_AXIS_MINUS_Z
	vira.primary_rotation_axis = Vector3.AXIS_Y
	vira.use_angle_limitation = true
	vira.symmetry_limitation = true
	vira.primary_limit_angle = deg_to_rad(para_os_lados)
	vira.secondary_limit_angle = deg_to_rad(para_cima)
	vira.influence = 0.0
	return vira


func sentado() -> bool:
	return _espera() == "sentado"


## Aplica o desenho e a cor. `trajes` troca a textura de uma peça pela de outro traje; `cores` a tinge.
func _vestir(malha: MeshInstance3D, peca: String, origem: String) -> void:
	var traje: String = dados.get("trajes", {}).get(peca, origem)
	Aparencia.aplicar(malha, load(PASTA + "%s_%s.png" % [peca, traje]))
	var cor := Color(String(dados.get("cores", {}).get("pele" if peca == "rosto" else peca, "#ffffff")))
	if cor == Color.WHITE:
		return
	for i in malha.get_surface_override_material_count():
		malha.get_surface_override_material(i).set_shader_parameter("cor_albedo", cor)


func _por_cabelo(esqueleto: Skeleton3D) -> void:
	if not dados.has("cabelo"):
		return
	var cabelo: Node3D = load(PASTA + "cabelo_%s.glb" % dados.cabelo).instantiate()
	var fora: Array = dados.get("sem", [])
	for malha: MeshInstance3D in cabelo.find_children("*", "MeshInstance3D", true, false):
		if String(malha.name) in fora:
			malha.visible = false
		else:
			_vestir(malha, malha.name, dados.cabelo)
			if malha.name == "nuca":
				for i in malha.get_surface_override_material_count():
					malha.get_surface_override_material(i).set_shader_parameter("cor_albedo", Color(String(dados.cores.cabelo)))
	_no_osso(esqueleto, "J_Bip_C_Head").add_child(cabelo)


func _por_acessorio(esqueleto: Skeleton3D, a: Dictionary) -> void:
	var no: Node3D = load(a.modelo).instantiate()
	no.position = Vector3(a.posicao[0], a.posicao[1], a.posicao[2])
	no.rotation_degrees = Vector3(a.giro[0], a.giro[1], a.giro[2])
	var escala: Variant = a.escala
	no.scale = Vector3(escala[0], escala[1], escala[2]) if escala is Array else Vector3.ONE * float(escala)
	for malha: MeshInstance3D in no.find_children("*", "MeshInstance3D", true, false):
		Aparencia.aplicar(malha)
	_no_osso(esqueleto, a.osso).add_child(no)


func _no_osso(esqueleto: Skeleton3D, osso: String) -> BoneAttachment3D:
	var anexo := BoneAttachment3D.new()
	anexo.bone_name = osso
	esqueleto.add_child(anexo)
	return anexo


func _espera() -> String:
	return "andando" if rota else String(dados.get("espera", "parado"))


func _tocar(nome: String, inicio: float = 0.0) -> void:
	_anim.play(nome)
	if inicio > 0.0: # gente lado a lado não pode respirar em coro
		_anim.seek(inicio * _anim.current_animation_length, true)


func _process(delta: float) -> void:
	if _jogador == null or not is_instance_valid(_jogador):
		_jogador = get_tree().get_first_node_in_group("jogador")
		if _jogador == null:
			return
		if not conversando: # na conversa quem está sentado já olha para a câmera dela
			_olhar_para(_jogador.get_node("%CameraPivot"))
	var distancia := global_position.distance_to(_jogador.global_position)
	_anim.active = distancia < DISTANCIA_SONO and (distancia < DISTANCIA_OLHAR or _na_tela())
	# Só parar o AnimationPlayer não basta: o Skeleton3D continuaria refazendo a pose inteira a cada quadro.
	_anim.get_parent().process_mode = Node.PROCESS_MODE_INHERIT if _anim.active else Node.PROCESS_MODE_DISABLED
	if not _anim.active:
		return
	var quer_olhar: bool = conversando or (distancia < DISTANCIA_OLHAR and not dados.get("distraido", false))
	_olhar.influence = move_toward(_olhar.influence, 0.85 if quer_olhar else 0.0, delta * 2.5)
	if _tronco:
		_tronco.influence = move_toward(_tronco.influence, 1.0 if conversando else 0.0, delta * 2.5)
	rotation.y = lerp_angle(rotation.y, _giro_alvo, 1.0 - exp(-7.0 * delta))
	_piscar(delta)


## Refazer o esqueleto é o que um morador custa: fora da tela, ou na rua com o herói em casa fechada, ele espera.
func _na_tela() -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	if camera.cull_mask & _rosto.layers == 0:
		return false
	for plano: Plane in camera.get_frustum():
		if plano.distance_to(global_position) > FOLGA_DA_TELA:
			return false
	return true


func _physics_process(delta: float) -> void:
	if rota == null or conversando or _jogador == null:
		return
	var adiante := rota.sample_baked(fposmod(percorrido + 0.6, rota.get_baked_length()))
	var direcao := adiante - rota.sample_baked(percorrido)
	direcao.y = 0.0
	# Com o herói no caminho, espera ele passar em vez de empurrá-lo.
	var ate_heroi := _jogador.global_position - global_position
	var barrado := ate_heroi.length() < 1.3 and direcao.normalized().dot(ate_heroi.normalized()) > 0.3
	var quer := "parado" if barrado else "andando"
	if _anim.current_animation != quer:
		_tocar(quer)
	if barrado:
		return
	percorrido = fposmod(percorrido + VELOCIDADE_PASSEIO * delta, rota.get_baked_length())
	position = rota.sample_baked(percorrido) + basis.x.normalized() * DESVIO_DIREITA
	if direcao.length() > 0.05:
		_giro_alvo = Basis.looking_at(direcao).get_euler().y


func _piscar(delta: float) -> void:
	_ate_piscar -= delta
	if _ate_piscar < -0.14:
		_ate_piscar = randf_range(2.0, 6.0)
	_rosto.set("blend_shapes/piscar", clampf(1.0 - absf(_ate_piscar + 0.07) / 0.07, 0.0, 1.0))
	var falando: bool = conversando and get_tree().get_first_node_in_group("conversa_falando") != null
	_rosto.set("blend_shapes/falar", absf(sin(Time.get_ticks_msec() * 0.013)) * 0.6 if falando else 0.0)
	_rosto.set("blend_shapes/sorrir", 0.35 if conversando and not falando and dados.get("sorri", true) else 0.0)


# --- Conversa ---

func rotulo_interacao() -> String:
	return "" if conversando else Conversa.TEXTOS.interacao.falar % dados.nome


func interagir(_quem: Node3D) -> void:
	Conversa.abrir(self)


## Sentado, conversa sem levantar, virado para `camera`: o herói pode estar às costas dele.
func comecar_conversa(com: Node3D, camera: Camera3D = null) -> void:
	conversando = true
	if sentado():
		if camera:
			_olhar_para(camera)
		return
	var direcao := com.global_position - global_position
	direcao.y = 0.0
	if direcao.length() > 0.01:
		var pai_giro := (get_parent() as Node3D).global_rotation.y if get_parent() is Node3D else 0.0
		_giro_alvo = Basis.looking_at(direcao).get_euler().y - pai_giro
	# Quem segura lança ou cajado fica na própria pose: o gesto de conversa deitaria o objeto.
	var maos_ocupadas: bool = dados.get("acessorios", []).any(func(a: Dictionary) -> bool: return a.osso.ends_with("Hand"))
	if not maos_ocupadas:
		_tocar("conversando")


func _olhar_para(alvo: Node3D) -> void:
	_olhar.target_node = _olhar.get_path_to(alvo)
	if _tronco:
		_tronco.target_node = _tronco.get_path_to(alvo)


func altura_do_rosto() -> float:
	var esqueleto := _olhar.get_skeleton()
	var cabeca := esqueleto.find_bone("J_Bip_C_Head")
	# Quem conserta está agachado agora e se levanta para conversar.
	var pose := esqueleto.get_bone_global_rest(cabeca) if _espera() == "consertando" else esqueleto.get_bone_global_pose(cabeca)
	return (esqueleto.global_transform * pose).origin.y + 0.08


func terminar_conversa() -> void:
	conversando = false
	if is_instance_valid(_jogador):
		_olhar_para(_jogador.get_node("%CameraPivot"))
	_giro_alvo = _giro_do_posto
	_tocar(_espera())


## A próxima fala, em rodízio. A noite e as missões entregues abrem falas próprias, que vêm antes das
## de sempre; mudar de conjunto recomeça o rodízio.
func proxima_fala() -> String:
	var falas := falas_de_agora(Jogo.partida)
	var fala: String = falas[_proxima_fala % falas.size()]
	_proxima_fala += 1
	return fala


func falas_de_agora(partida: Partida) -> Array:
	var falas: Array = []
	var por_missao: Dictionary = dados.falas.get("missoes", {})
	for entregues in range(partida.missoes.indice, 0, -1):
		if por_missao.has(str(entregues)):
			falas.append_array(por_missao[str(entregues)])
			break
	if partida.relogio.eh_noite():
		falas.append_array(dados.falas.get("noite", []))
	falas.append_array(dados.falas.sempre)
	return falas
