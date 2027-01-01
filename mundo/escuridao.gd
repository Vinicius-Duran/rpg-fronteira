class_name EscuridaoLycaon
extends Node3D
## A treva da caçada: a névoa em volta e rente ao chão, o céu que se apaga e a luz que ainda deixa ler a
## luta. Ela se fecha devagar, afunda até o fim, dá um passo a mais quando o clone surge e só se abre,
## com a lua, no reconhecimento. Tudo é refeito a cada passo a partir do estado do encontro: não há o
## que desfazer quando ele termina, seja como for.

const ALTURA := 2.0 * 4.0 * Lycaon.ESCALA # o dobro do lobo, que tem 4 m no modelo de origem
const LONGE := 3.0 # raios: mais que isto não se anda enquanto ela abre, só caindo e acordando na pousada
const DURACAO := 4.0 # segundos para fechar ou abrir por inteiro
const NO_COMECO := 0.58
const NO_FIM := 0.90
const PASSO_DO_CLONE := 0.10
# Sombra e luz da névoa. De fora, à noite, ela é um banco azulado; na treva vira quase preta, com um
# resto de luz embaixo: é contra essa faixa que o lobo preto se recorta.
const NEVOA_NOITE := [Color(0.07, 0.10, 0.21), Color(0.20, 0.27, 0.48)]
const NEVOA_TREVA := [Color(0.016, 0.024, 0.056), Color(0.16, 0.20, 0.33)]
const BRASA := 1.9 # quanto os olhos ardem a mais no fundo da treva

var escuro: float = 0.0
var camadas: Array[MeshInstance3D] = []

var _raio: float
var _pintado := [] # o que as camadas já têm, para não regravar a cada passo
var _lua: SpotLight3D
var _halo: OmniLight3D

func _init(raio: float) -> void:
	_raio = raio
	var ruido := NoiseTexture2D.new()
	ruido.width = 256
	ruido.height = 256
	ruido.seamless = true
	ruido.noise = FastNoiseLite.new()
	ruido.noise.frequency = 0.012
	ruido.noise.fractal_octaves = 4
	for r in [raio, raio + 2.5]:
		var muralha := CylinderMesh.new()
		muralha.top_radius = r
		muralha.bottom_radius = r
		muralha.height = ALTURA
		muralha.radial_segments = 48
		muralha.rings = 1
		muralha.cap_top = false
		muralha.cap_bottom = false
		_camada(muralha, ALTURA / 2.0 - 0.8, ruido, false)
	for altura in [0.35, 0.9]:
		var bruma := PlaneMesh.new()
		bruma.size = Vector2.ONE * raio * 2.0
		_camada(bruma, altura, ruido, true)
	_lua = SpotLight3D.new()
	_lua.light_color = Color(0.72, 0.84, 1.0)
	_lua.spot_range = 45.0
	_lua.spot_angle = 48.0
	_lua.spot_attenuation = 0.4
	_lua.visible = false
	add_child(_lua)
	_lua.look_at_from_position(Vector3(6.0, 26.0, 8.0), Vector3.ZERO)
	# O último resto de luz fica com o herói: sem ele, o chão onde pisa e o golpe que vem somem.
	_halo = OmniLight3D.new()
	_halo.light_color = Color(0.62, 0.74, 1.0)
	_halo.omni_range = 10.0
	_halo.omni_attenuation = 1.2
	_halo.visible = false
	add_child(_halo)

func _camada(malha: Mesh, altura: float, ruido: Texture2D, rasteira: bool) -> void:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.position.y = altura
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.visible = false
	no.material_override = Efeitos._material(preload("res://mundo/efeitos/nevoa.gdshader"))
	no.material_override.render_priority = -1 # marca de golpe e rastro dos olhos são pintados por cima
	no.material_override.set_shader_parameter("ruido", ruido)
	no.material_override.set_shader_parameter("rasteira", rasteira)
	no.material_override.set_shader_parameter("raio", _raio)
	no.material_override.set_shader_parameter("altura", ALTURA)
	add_child(no)
	camadas.append(no)

## "forca" é a presença da névoa, "dissipar" quanto o reconhecimento já a abriu.
func atualizar(delta: float, forca: float, cacando: bool, progresso: float, dissipar: float, lobos: Array, heroi: Vector3) -> void:
	var alvo := 0.0
	if cacando:
		alvo = lerpf(NO_COMECO, NO_FIM, progresso) + PASSO_DO_CLONE * float(lobos.size() > 1)
	# O teto pelo "dissipar" é o que impede a treva de voltar quando a cena do reconhecimento acaba.
	escuro = minf(move_toward(escuro, alvo, delta / DURACAO), 1.0 - dissipar)
	var perto := heroi.distance_to(global_position) < _raio * LONGE
	if not perto:
		escuro = 0.0
	var ceu: Ceu = get_tree().get_first_node_in_group("ceu")
	if ceu:
		ceu.escuridao = escuro
	var densa := forca * (1.0 if cacando else 0.75) * (1.0 - dissipar)
	# Parada, longe ou de dia, a névoa não grava nada; o herói só interessa a quem está perto.
	var pintar := [densa, escuro, heroi if perto and densa > 0.01 else Vector3.ZERO]
	if pintar != _pintado:
		_pintado = pintar
		for camada in camadas:
			camada.visible = densa > 0.01
			camada.material_override.set_shader_parameter("forca", densa)
			camada.material_override.set_shader_parameter("cor", NEVOA_NOITE[0].lerp(NEVOA_TREVA[0], escuro))
			camada.material_override.set_shader_parameter("clara", NEVOA_NOITE[1].lerp(NEVOA_TREVA[1], escuro))
			camada.material_override.set_shader_parameter("escuridao", escuro)
			camada.material_override.set_shader_parameter("heroi", heroi)
	_lua.light_energy = 3.7 * dissipar
	_lua.visible = dissipar > 0.0
	_halo.global_position = heroi + Vector3.UP * 3.2
	_halo.light_energy = 1.1 * escuro
	_halo.visible = escuro > 0.0

## A cor dos olhos na caçada: brasa que arde mais quanto mais escuro fica.
func brasa() -> Color:
	var c := CorpoLobo.COR_CACA
	# Só o vermelho cresce: com os três juntos a brasa viraria amarela.
	return Color(c.r * lerpf(1.0, BRASA, escuro), c.g * (1.0 - 0.5 * escuro), c.b * (1.0 - 0.5 * escuro))
