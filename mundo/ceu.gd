class_name Ceu
extends Node3D

## Sol, lua, céu e neblina seguindo o Relogio da partida, e o clima mudando com a profundidade da
## floresta. A noite fica azulada, nunca preta; só a caçada de Lycaon a escurece mais, por "escuridao".

const TRANSICAO := 60.0 # segundos de fade entre dia e noite

## Cores e números por hora do dia. "clarao" é a força da luz principal (sol ou lua).
const HORAS := {
	"amanhecer": {
		"topo": Color(0.30, 0.50, 0.82), "horizonte": Color(0.98, 0.78, 0.62), "luz": Color(1.0, 0.80, 0.58), "clarao": 1.0,
		"ambiente": Color(0.58, 0.58, 0.72), "forca_ambiente": 0.75, "neblina": Color(0.90, 0.78, 0.72),
		"nuvem_clara": Color(1.0, 0.90, 0.80), "nuvem_escura": Color(0.72, 0.62, 0.74),
	},
	"dia": {
		"topo": Color(0.16, 0.44, 0.86), "horizonte": Color(0.68, 0.85, 0.96), "luz": Color(1.0, 0.95, 0.84), "clarao": 1.45,
		"ambiente": Color(0.60, 0.70, 0.86), "forca_ambiente": 0.80, "neblina": Color(0.70, 0.83, 0.92),
		"nuvem_clara": Color(1.0, 1.0, 1.0), "nuvem_escura": Color(0.70, 0.79, 0.90),
	},
	"entardecer": {
		"topo": Color(0.24, 0.38, 0.70), "horizonte": Color(1.0, 0.70, 0.38), "luz": Color(1.0, 0.74, 0.44), "clarao": 1.45,
		"ambiente": Color(0.56, 0.56, 0.74), "forca_ambiente": 0.78, "neblina": Color(0.95, 0.72, 0.50),
		"nuvem_clara": Color(1.0, 0.76, 0.52), "nuvem_escura": Color(0.56, 0.38, 0.52),
	},
	"noite": {
		"topo": Color(0.025, 0.05, 0.16), "horizonte": Color(0.10, 0.18, 0.36), "luz": Color(0.55, 0.68, 1.0), "clarao": 0.55,
		"ambiente": Color(0.26, 0.36, 0.66), "forca_ambiente": 0.62, "neblina": Color(0.09, 0.15, 0.30),
		"nuvem_clara": Color(0.24, 0.31, 0.50), "nuvem_escura": Color(0.08, 0.11, 0.24),
	},
}
## Quando cada paleta vale por inteiro; entre um ponto e outro as cores se misturam.
const AGENDA := [
	[0.0, "amanhecer"], [90.0, "dia"], [500.0, "dia"], [640.0, "entardecer"], [675.0, "entardecer"],
	[Relogio.INICIO_NOITE, "noite"], [Relogio.DURACAO_DIA - TRANSICAO, "noite"], [Relogio.DURACAO_DIA, "amanhecer"],
]

## O que o encontro com Lycaon faz da noite: quase preta, sem lua nem estrelas.
const ESCURO := {
	"topo": Color(0.010, 0.015, 0.036), "horizonte": Color(0.016, 0.024, 0.056), "luz": Color(0.48, 0.58, 0.85), "clarao": 0.16,
	"ambiente": Color(0.20, 0.26, 0.42), "forca_ambiente": 0.34, "neblina": Color(0.016, 0.024, 0.056),
	"nuvem_clara": Color(0.022, 0.030, 0.060), "nuvem_escura": Color(0.006, 0.009, 0.020),
}
const SATURACAO_ESCURA := 0.85

# Neblina por profundidade: nos campos se vê a floresta e a cidade; no fundo da mata o ar fecha.
const NEBLINA_ABERTA := Vector2(60.0, 460.0) # início e fim, em metros
const NEBLINA_MATA := Vector2(8.0, 95.0)
const FOLGA_DA_NEBLINA := 1.2
const COR_MATA_DIA := Color(0.20, 0.33, 0.32)
const COR_MATA_NOITE := Color(0.05, 0.09, 0.17)

@onready var _sol: DirectionalLight3D = $Sol
@onready var _ambiente: WorldEnvironment = $Ambiente
@onready var _vagalumes: GPUParticles3D = $Vagalumes
@onready var _folhas: GPUParticles3D = $Folhas

## 0 = o céu da hora, 1 = a treva de Lycaon por inteiro. Quem manda é a névoa dele; como tudo aqui é
## refeito a cada quadro, voltar a 0 devolve o céu normal sem nada para desfazer.
var escuridao: float = 0.0

var _material := ShaderMaterial.new()
var _mata: float = 0.0
var _perda_de_cor: float = 0.0


func _ready() -> void:
	add_to_group("ceu")
	_material.shader = preload("res://mundo/ceu.gdshader")
	_material.set_shader_parameter("ruido", preload("res://mundo/terreno/ruido.png"))
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_SKY
	ambiente.sky = Sky.new()
	ambiente.sky.sky_material = _material
	# A luz ambiente vem de uma cor, não do céu: assim o cubemap do céu, caro de refazer a cada
	# quadro com nuvens andando, pode ser mínimo e atrasado sem ninguém notar.
	ambiente.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	ambiente.sky.radiance_size = Sky.RADIANCE_SIZE_32
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	ambiente.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	ambiente.tonemap_white = 1.6
	ambiente.glow_enabled = true
	ambiente.glow_intensity = 0.35
	ambiente.glow_hdr_threshold = 1.1
	ambiente.adjustment_enabled = true
	ambiente.adjustment_saturation = 1.0
	ambiente.adjustment_contrast = 1.04
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_depth_curve = 0.9
	ambiente.fog_sky_affect = 0.0
	_ambiente.environment = ambiente
	# Encher o mapa de sombra com a folhagem é o maior custo da mata, e ele cresce com os pixels do mapa.
	# A primeira faixa vai até 7 m: o herói e quem luta com ele ficam na parte mais nítida.
	# O tamanho só vale em potência de 2; qualquer outro é arredondado.
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sol.directional_shadow_max_distance = 36.0
	RenderingServer.directional_shadow_atlas_set_size(1024, true)
	_sol.directional_shadow_split_1 = 0.2
	_sol.directional_shadow_blend_splits = true
	_sol.shadow_normal_bias = 1.6
	_atualizar(0.0)


func _exit_tree() -> void:
	# O parâmetro é do jogo inteiro: sem isto, sair no meio da caçada deixaria a próxima partida cinza.
	RenderingServer.global_shader_parameter_set("perda_de_cor", 0.0)


func _process(_delta: float) -> void:
	if Jogo.partida != null:
		_atualizar(Jogo.partida.relogio.segundos)


## 0 = dia pleno, 1 = noite plena, com fade suave de TRANSICAO segundos nas duas bordas.
func _fator_noite(segundos: float) -> float:
	var anoitece := smoothstep(Relogio.INICIO_NOITE - TRANSICAO, Relogio.INICIO_NOITE, segundos)
	return anoitece * (1.0 - smoothstep(Relogio.DURACAO_DIA - TRANSICAO, Relogio.DURACAO_DIA, segundos))


## Quanto o ponto está fechado pela mata: 0 nos campos, 1 no fundo, meio-termo na clareira.
static func profundidade(z: float) -> float:
	return smoothstep(165.0, 215.0, z) * 0.45 + smoothstep(240.0, 310.0, z) * 0.55 - smoothstep(392.0, 412.0, z) * 0.35


func _paleta(segundos: float) -> Dictionary:
	var i := 0
	while i < AGENDA.size() - 2 and segundos >= AGENDA[i + 1][0]:
		i += 1
	var t := smoothstep(AGENDA[i][0], AGENDA[i + 1][0], segundos)
	var a: Dictionary = HORAS[AGENDA[i][1]]
	var b: Dictionary = HORAS[AGENDA[i + 1][1]]
	var mistura := {}
	for chave in a:
		mistura[chave] = lerp(a[chave], b[chave], t)
	return mistura


func _direcao(elevacao: float, volta: float) -> Vector3:
	return Vector3(cos(elevacao) * cos(volta), sin(elevacao), -cos(elevacao) * sin(volta))


func _atualizar(segundos: float) -> void:
	# Na treva não amanhece: a hora fica presa na noite, e o dia só aparece quando ela se abre.
	var presa := smoothstep(0.0, EscuridaoLycaon.NO_COMECO, escuridao)
	var noite := lerpf(_fator_noite(segundos), 1.0, presa)
	var p := _paleta(segundos)
	for chave in ESCURO:
		p[chave] = lerp(lerp(p[chave], HORAS["noite"][chave], presa), ESCURO[chave], escuridao)
	if escuridao != _perda_de_cor:
		_perda_de_cor = escuridao
		RenderingServer.global_shader_parameter_set("perda_de_cor", escuridao)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_mata = profundidade(camera.global_position.z)
		_vagalumes.global_position = camera.global_position
		_folhas.global_position = camera.global_position + Vector3.UP * 5.0
	# O sol nasce a leste, passa por trás de quem olha para a floresta e se põe a oeste.
	var dia := clampf(segundos / Relogio.INICIO_NOITE, 0.0, 1.0)
	var sol := _direcao(deg_to_rad(7.0 + 52.0 * sin(dia * PI)), lerpf(0.35, PI - 0.35, dia))
	var lua := _direcao(deg_to_rad(42.0), 2.2)
	_sol.look_at_from_position(Vector3.ZERO, -(sol if noite < 0.5 else lua))
	_sol.light_color = p["luz"]
	# A luz troca de dono no meio da transição; ali ela está apagada, para a sombra não pular.
	_sol.light_energy = p["clarao"] * absf(1.0 - 2.0 * noite) * lerpf(1.0, 0.5, _mata)
	_sol.visible = _sol.light_energy > 0.01
	_material.set_shader_parameter("topo", p["topo"])
	_material.set_shader_parameter("horizonte", p["horizonte"])
	_material.set_shader_parameter("cor_sol", p["luz"])
	_material.set_shader_parameter("nuvem_clara", p["nuvem_clara"])
	_material.set_shader_parameter("nuvem_escura", p["nuvem_escura"])
	_material.set_shader_parameter("direcao_sol", sol)
	_material.set_shader_parameter("direcao_lua", lua)
	_material.set_shader_parameter("noite", noite)
	_material.set_shader_parameter("escuridao", escuridao)
	var ambiente := _ambiente.environment
	ambiente.ambient_light_color = (p["ambiente"] as Color).lerp(COR_MATA_DIA.lerp(p["ambiente"], 0.6), _mata * (1.0 - noite))
	ambiente.ambient_light_energy = p["forca_ambiente"] * lerpf(1.0, 0.8, _mata * (1.0 - noite))
	var cor_mata := COR_MATA_DIA.lerp(p["neblina"], 0.25).lerp(COR_MATA_NOITE, noite).lerp(p["neblina"], escuridao)
	ambiente.fog_light_color = (p["neblina"] as Color).lerp(cor_mata, _mata)
	ambiente.fog_depth_begin = lerpf(NEBLINA_ABERTA.x, NEBLINA_MATA.x, _mata)
	ambiente.fog_depth_end = lerpf(NEBLINA_ABERTA.y, NEBLINA_MATA.y, _mata)
	ambiente.fog_sky_affect = _mata * 0.9
	ambiente.adjustment_saturation = lerpf(1.0, SATURACAO_ESCURA, escuridao)
	if camera: # depois da neblina não há o que ver: cidade e árvores distantes nem são desenhadas
		camera.far = ambiente.fog_depth_end * FOLGA_DA_NEBLINA
	var fora: bool = camera != null and camera.global_position.z > Mundo.Z_PORTAO
	_vagalumes.emitting = fora and escuridao == 0.0 and (noite > 0.5 or _mata > 0.8)
	_folhas.emitting = fora and _mata > 0.2
