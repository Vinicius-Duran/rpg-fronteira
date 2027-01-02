class_name Alvorada
extends Floresta
## A Floresta da Alvorada, entre a garganta de Firstia e a paliçada de Secondil. O cenário vem pronto
## de `cenario.scn`, calculado por `ferramentas/alvorada/assar.gd`. Grupos, baús e marcadores moram na
## cena com y = 0, como na mata de Firstia. A luz própria dela são os feixes de sol e o pólen.

const PASTA := "res://mundo/regioes/alvorada/"
const COR_DO_POLEN := Color(1.0, 0.90, 0.55)
const Z_DA_VILA := 366.0

var _raios: ShaderMaterial
var _polen: GPUParticles3D


func _ready() -> void:
	var cenario: Node3D = load(PASTA + "cenario.scn").instantiate()
	add_child(cenario)
	for lote: MultiMeshInstance3D in cenario.get_node("Vegetacao").get_children():
		_vestir(lote)
	_raios = (cenario.get_node("Raios") as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
	_criar_polen()
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().get_navigation_map(), 0.01)
	if ResourceLoader.exists(PASTA + "navegacao.res"):
		var regiao := NavigationRegion3D.new()
		regiao.name = "Navegacao"
		regiao.navigation_layers = NAVEGACAO_FLORESTA | NAVEGACAO_CAMPOS
		regiao.navigation_mesh = load(PASTA + "navegacao.res")
		add_child(regiao)


func _process(_delta: float) -> void:
	var sol := sol_em(Jogo.partida.relogio.segundos if Jogo.partida else Relogio.DURACAO_DIA * 0.25)
	_raios.set_shader_parameter("forca", sol)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_polen.global_position = camera.global_position
		_polen.emitting = sol > 0.1 and camera.global_position.z < Z_DA_VILA


## Quanto há de sol entre as copas: cresce na primeira luz e se apaga antes da noite.
static func sol_em(segundos: float) -> float:
	return smoothstep(0.0, 40.0, segundos) * (1.0 - smoothstep(Relogio.INICIO_NOITE - 80.0, Relogio.INICIO_NOITE, segundos))


func _criar_polen() -> void:
	_polen = GPUParticles3D.new()
	_polen.name = "Polen"
	_polen.amount = 140
	_polen.lifetime = 9.0
	_polen.preprocess = 9.0
	_polen.visibility_aabb = AABB(Vector3(-16, -8, -16), Vector3(32, 16, 32))
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 4.5, 14)
	p.direction = Vector3(1, 0.3, 0.6)
	p.spread = 60.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.35
	p.gravity = Vector3.ZERO
	p.turbulence_enabled = true
	p.turbulence_noise_strength = 0.35
	p.scale_min = 0.5
	p.scale_max = 1.4
	var rampa := Gradient.new()
	rampa.set_color(0, Color(COR_DO_POLEN, 0.0))
	rampa.set_color(1, Color(COR_DO_POLEN, 0.0))
	rampa.add_point(0.3, Color(COR_DO_POLEN, 0.85))
	rampa.add_point(0.7, Color(COR_DO_POLEN, 0.85))
	p.color_ramp = GradientTexture1D.new()
	p.color_ramp.gradient = rampa
	_polen.process_material = p
	var ponto := GradientTexture2D.new()
	ponto.gradient = Gradient.new()
	ponto.gradient.set_color(0, Color.WHITE)
	ponto.gradient.set_color(1, Color(1, 1, 1, 0))
	ponto.fill = GradientTexture2D.FILL_RADIAL
	ponto.fill_from = Vector2(0.5, 0.5)
	ponto.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = ponto
	m.disable_fog = true
	var folha := QuadMesh.new()
	folha.size = Vector2.ONE * 0.06
	folha.material = m
	_polen.draw_pass_1 = folha
	_polen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_polen)
