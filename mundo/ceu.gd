class_name Ceu
extends Node3D

## Sol, céu e neblina seguindo o Relogio da partida (ver plano, Tarefa 10, Step 4). A noite fica
## azulada, nunca preta — "legível" aqui quer dizer luz ambiente e neblina ainda visíveis.

# Mesma distância usada como limite em jogador.gd::camera_ve (DISTANCIA_MAXIMA_VISAO): a neblina
# precisa esconder o bastante para esse limite fazer sentido, mas nunca um monstro já grudado no
# jogador (PERCEPCAO/DESISTENCIA de monstro.gd somam no máximo ~32 m, bem dentro do início abaixo).
const DISTANCIA_NEBLINA_INICIO := 30.0
const DISTANCIA_NEBLINA_FIM := 65.0

const TRANSICAO := 60.0 # segundos de fade entre dia e noite

const COR_SOL_DIA := Color(1.0, 0.95, 0.85)
const COR_SOL_NOITE := Color(0.55, 0.65, 0.95)
const COR_CEU_DIA_TOPO := Color(0.35, 0.60, 0.92)
const COR_CEU_DIA_HORIZONTE := Color(0.75, 0.85, 0.95)
const COR_CEU_NOITE_TOPO := Color(0.03, 0.05, 0.14)
const COR_CEU_NOITE_HORIZONTE := Color(0.10, 0.14, 0.28)
const COR_NEBLINA_DIA := Color(0.78, 0.84, 0.80)
const COR_NEBLINA_NOITE := Color(0.12, 0.16, 0.30)
const COR_AMBIENTE_DIA := Color(0.55, 0.62, 0.72)
const COR_AMBIENTE_NOITE := Color(0.10, 0.13, 0.25)

const ROTACAO_DIA := Vector3(-55.0, 35.0, 0.0)
const ROTACAO_NOITE := Vector3(-18.0, 35.0, 0.0)

@onready var _sol: DirectionalLight3D = $Sol
@onready var _ambiente: WorldEnvironment = $Ambiente


func _ready() -> void:
	add_to_group("ceu")
	var ambiente := Environment.new()
	ambiente.background_mode = Environment.BG_SKY
	var material := ProceduralSkyMaterial.new()
	ambiente.sky = Sky.new()
	ambiente.sky.sky_material = material
	# A cor do céu muda a cada quadro (fade dia/noite): o modo automático escolhe REALTIME e
	# recalcula o cubemap de irradiância inteiro todo quadro, caro com vários monstros ativos.
	# INCREMENTAL espalha esse recálculo em vários quadros — mas, como ele só converge depois de
	# alguns quadros, a luz ambiente dependente do céu (AMBIENT_SOURCE_SKY) saía preta em partes à
	# sombra logo após a cena carregar, antes do cubemap terminar de convergir. AMBIENT_SOURCE_COLOR
	# abaixo tira a luz ambiente dessa dependência (ela já não precisa do cubemap do céu, só da cor
	# interpolada em _atualizar); o próprio céu (o que se vê ao olhar para cima) continua vindo do
	# ProceduralSkyMaterial normalmente.
	ambiente.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	ambiente.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.ambient_light_color = COR_AMBIENTE_DIA
	ambiente.ambient_light_energy = 1.0
	ambiente.fog_enabled = true
	ambiente.fog_mode = Environment.FOG_MODE_DEPTH
	ambiente.fog_depth_begin = DISTANCIA_NEBLINA_INICIO
	ambiente.fog_depth_end = DISTANCIA_NEBLINA_FIM
	_ambiente.environment = ambiente
	_atualizar(0.0)


func _process(_delta: float) -> void:
	if Jogo.partida == null:
		return
	_atualizar(_fator_noite(Jogo.partida.relogio.segundos))


## 0 = dia pleno, 1 = noite plena, com fade suave de TRANSICAO segundos nas duas bordas.
func _fator_noite(segundos: float) -> float:
	var inicio := Relogio.INICIO_NOITE
	var fim := Relogio.DURACAO_DIA
	if segundos < inicio - TRANSICAO:
		return 0.0
	if segundos < inicio:
		return (segundos - (inicio - TRANSICAO)) / TRANSICAO
	if segundos < fim - TRANSICAO:
		return 1.0
	if segundos < fim:
		return 1.0 - (segundos - (fim - TRANSICAO)) / TRANSICAO
	return 0.0


func _atualizar(fator_noite: float) -> void:
	_sol.rotation_degrees = ROTACAO_DIA.lerp(ROTACAO_NOITE, fator_noite)
	_sol.light_color = COR_SOL_DIA.lerp(COR_SOL_NOITE, fator_noite)
	_sol.light_energy = lerpf(1.15, 0.4, fator_noite)
	var ambiente := _ambiente.environment
	var material: ProceduralSkyMaterial = ambiente.sky.sky_material
	material.sky_top_color = COR_CEU_DIA_TOPO.lerp(COR_CEU_NOITE_TOPO, fator_noite)
	material.sky_horizon_color = COR_CEU_DIA_HORIZONTE.lerp(COR_CEU_NOITE_HORIZONTE, fator_noite)
	material.ground_bottom_color = material.sky_horizon_color
	material.ground_horizon_color = material.sky_horizon_color
	ambiente.fog_light_color = COR_NEBLINA_DIA.lerp(COR_NEBLINA_NOITE, fator_noite)
	ambiente.fog_light_energy = lerpf(1.0, 0.5, fator_noite)
	ambiente.ambient_light_color = COR_AMBIENTE_DIA.lerp(COR_AMBIENTE_NOITE, fator_noite)
