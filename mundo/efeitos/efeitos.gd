class_name Efeitos
extends RefCounted
## Efeitos de luta que se montam, tocam e somem sozinhos. "pai" é sempre quem deve levá-los embora:
## se o chefe ou a cena sumir, o efeito some junto.

const MARCA := preload("res://mundo/efeitos/marca_chao.gdshader")
const ONDA := preload("res://mundo/efeitos/onda.gdshader")
const RACHADURA := preload("res://mundo/efeitos/rachadura.gdshader")
const FOGO := preload("res://mundo/efeitos/fogo.gdshader")
const BRILHO := preload("res://mundo/efeitos/brilho.gdshader")

const COR_APARAVEL := Color(1.0, 0.66, 0.16)
const COR_PERIGO := Color(1.0, 0.10, 0.13)
# Acima do chão o bastante para não brigar com ele de longe.
const ALTURA_CHAO := 0.06

## Aviso no chão. "forma": "circulo" (tamanho.x = diâmetro), "leque" (idem, com "angulo" em graus)
## ou "faixa" (largura x comprimento, saindo da origem para +Z do pai).
static func marca(pai: Node3D, forma: String, tamanho: Vector2, angulo: float, aparavel: bool) -> MeshInstance3D:
	var no := _chapa(pai, MARCA, tamanho)
	no.position.y = ALTURA_CHAO
	if forma == "faixa":
		no.position.z = tamanho.y / 2.0
	var material: ShaderMaterial = no.material_override
	material.set_shader_parameter("forma", ["circulo", "faixa", "leque"].find(forma))
	material.set_shader_parameter("meio_angulo", deg_to_rad(angulo) / 2.0)
	material.set_shader_parameter("cor", COR_APARAVEL if aparavel else COR_PERIGO)
	material.set_shader_parameter("perigo", not aparavel)
	return no

static func apagar_marca(no: MeshInstance3D, duracao: float = 0.18) -> void:
	if no == null or not is_instance_valid(no):
		return
	var tween := no.create_tween()
	_tween_parametro(tween, no.material_override, "apagar", 0.0, 1.0, duracao)
	tween.tween_callback(no.queue_free)

static func onda(pai: Node3D, posicao: Vector3, raio: float, cor: Color, duracao: float = 0.5) -> void:
	var no := _chapa(pai, ONDA, Vector2.ONE * raio * 2.0)
	no.global_position = posicao + Vector3.UP * (ALTURA_CHAO + 0.03)
	no.material_override.set_shader_parameter("cor", cor)
	var tween := no.create_tween()
	_tween_parametro(tween, no.material_override, "progresso", 0.05, 1.0, duracao).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_callback(no.queue_free)

## Fendas em brasa (ou sulco) que esfriam e somem. Devolve o nó, para quem precisar girar.
static func rachadura(pai: Node3D, posicao: Vector3, tamanho: Vector2, brasa: Color, duracao: float = 7.0, sulco: bool = false) -> MeshInstance3D:
	var no := _chapa(pai, RACHADURA, tamanho)
	no.global_position = posicao + Vector3.UP * (ALTURA_CHAO - 0.02)
	no.rotation.y = 0.0 if sulco else randf() * TAU
	var material: ShaderMaterial = no.material_override
	material.set_shader_parameter("brasa", brasa)
	material.set_shader_parameter("sulco", sulco)
	var tween := no.create_tween()
	_tween_parametro(tween, material, "calor", 1.0, 0.0, duracao * 0.5).set_ease(Tween.EASE_IN)
	_tween_parametro(tween, material, "apagar", 0.0, 1.0, duracao * 0.5)
	tween.tween_callback(no.queue_free)
	return no

static func brilho(pai: Node3D, posicao: Vector3, cor: Color, tamanho: float = 2.2, duracao: float = 0.3) -> void:
	var no := MeshInstance3D.new()
	no.mesh = QuadMesh.new()
	no.material_override = _material(BRILHO)
	no.material_override.set_shader_parameter("cor", cor)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(no)
	no.position = posicao
	no.scale = Vector3.ONE * tamanho * 0.2
	var tween := no.create_tween()
	tween.tween_property(no, "scale", Vector3.ONE * tamanho, duracao * 0.35).set_ease(Tween.EASE_OUT)
	tween.tween_property(no, "scale", Vector3.ONE * 0.01, duracao * 0.65).set_ease(Tween.EASE_IN)
	tween.tween_callback(no.queue_free)

## Nuvens de poeira: saem do chão, incham e se desfazem.
static func poeira(pai: Node3D, posicao: Vector3, raio: float, quantidade: int, cor := Color(0.70, 0.62, 0.48)) -> void:
	var p := _particulas(pai, posicao, quantidade, 0.9)
	p.mesh = QuadMesh.new()
	p.mesh.material = _material_de_nuvem()
	p.color = Color(_na_luz_do_dia(cor), 0.7)
	p.color_ramp = _sumir()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.1
	p.emission_ring_radius = raio * 0.5
	p.emission_ring_inner_radius = raio * 0.2
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = raio * 0.8
	p.initial_velocity_max = raio * 1.8
	p.damping_min = raio * 2.0
	p.damping_max = raio * 3.0
	p.gravity = Vector3(0.0, 0.6, 0.0)
	p.scale_amount_min = raio * 0.4
	p.scale_amount_max = raio * 0.8
	p.scale_amount_curve = _curva([Vector2(0.0, 0.3), Vector2(0.3, 0.8), Vector2(1.0, 1.0)])

## Pedaços de terra e pedra arremessados.
static func pedras(pai: Node3D, posicao: Vector3, forca: float, quantidade: int, cor := Color(0.33, 0.27, 0.22)) -> void:
	var p := _particulas(pai, posicao, quantidade, 1.1)
	var pedra := SphereMesh.new()
	pedra.radial_segments = 5
	pedra.rings = 2
	pedra.radius = 0.5
	pedra.height = 0.8
	p.mesh = pedra
	p.mesh.material = _material_de_particula(true)
	p.color = cor
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	p.direction = Vector3.UP
	p.spread = 48.0
	p.initial_velocity_min = forca * 0.5
	p.initial_velocity_max = forca
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.particle_flag_rotate_y = true
	p.gravity = Vector3(0.0, -16.0, 0.0)
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.42

## Riscos de luz que voam do ponto do impacto.
static func faiscas(pai: Node3D, posicao: Vector3, forca: float, quantidade: int, cor: Color) -> void:
	var p := _particulas(pai, posicao, quantidade, 0.45)
	var risco := BoxMesh.new()
	risco.size = Vector3(0.04, 0.45, 0.04)
	p.mesh = risco
	p.mesh.material = _material_de_particula(false)
	p.color = cor
	p.particle_flag_align_y = true
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = forca * 0.4
	p.initial_velocity_max = forca
	p.gravity = Vector3(0.0, -9.0, 0.0)
	p.scale_amount_curve = _curva([Vector2(0.0, 1.0), Vector2(1.0, 0.0)])

## Labareda parada em "posicao" (base da chama). Fica com quem chamou.
static func fogo(pai: Node3D, posicao: Vector3, tamanho: Vector2) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = QuadMesh.new()
	no.material_override = _material(FOGO)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(no)
	no.scale = Vector3(tamanho.x, tamanho.y, 1.0)
	no.position = posicao + Vector3.UP * tamanho.y * 0.5
	return no

## Partículas que sobem sem parar em volta de um corpo (aura, brasas, fumaça). Fica com quem chamou.
static func aura(pai: Node3D, raio: float, altura: float, quantidade: int, cor: Color, tamanho: float, acesa: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = quantidade
	p.lifetime = 1.3
	p.local_coords = false
	if acesa:
		p.mesh = QuadMesh.new()
		p.mesh.material = _material_de_luz()
	else:
		var bola := SphereMesh.new()
		bola.radial_segments = 8
		bola.rings = 4
		bola.radius = 0.5
		bola.height = 1.0
		p.mesh = bola
		p.mesh.material = _material_de_particula(true)
	p.color = cor
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(raio, altura * 0.4, raio)
	p.position.y = altura * 0.45
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.0, 1.2, 0.0)
	p.scale_amount_min = tamanho * 0.4
	p.scale_amount_max = tamanho
	p.scale_amount_curve = _curva([Vector2(0.0, 0.2), Vector2(0.3, 1.0), Vector2(1.0, 0.0)])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(p)
	return p

static func _particulas(pai: Node3D, posicao: Vector3, quantidade: int, duracao: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = quantidade
	p.lifetime = duracao
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(p)
	p.global_position = posicao
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p

static func _material_de_particula(com_luz: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	if com_luz:
		material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	else:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

## Ponto de luz macio, somado à imagem.
static func _material_de_luz() -> StandardMaterial3D:
	return _material_macio([0.0, 0.25, 1.0], [1.0, 0.55, 0.0], BaseMaterial3D.BLEND_MODE_ADD)

## Tufo de borda quase firme, que se desfaz onde encosta no chão. Sem luz da cena (um disco virado
## para a câmera ficaria preto contra o sol): quem escurece à noite é `_na_luz_do_dia`.
static func _material_de_nuvem() -> StandardMaterial3D:
	var material := _material_macio([0.0, 0.55, 0.85, 1.0], [1.0, 0.95, 0.2, 0.0], BaseMaterial3D.BLEND_MODE_MIX)
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 0.4
	return material

static func _na_luz_do_dia(cor: Color) -> Color:
	return cor.darkened(0.7) if Jogo.partida and Jogo.partida.relogio.eh_noite() else cor

## Disco sempre virado para a câmera, com a opacidade caindo do centro para a borda.
static func _material_macio(distancias: Array, opacidades: Array, mistura: BaseMaterial3D.BlendMode) -> StandardMaterial3D:
	var material := _material_de_particula(false)
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array(distancias)
	degrade.colors = PackedColorArray(opacidades.map(func(a: float) -> Color: return Color(1.0, 1.0, 1.0, a)))
	var textura := GradientTexture2D.new()
	textura.gradient = degrade
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 64
	textura.height = 64
	material.albedo_texture = textura
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = mistura
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	return material

static func _sumir() -> Gradient:
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	degrade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	return degrade

static func _curva(pontos: Array) -> Curve:
	var curva := Curve.new()
	for ponto in pontos:
		curva.add_point(ponto)
	return curva

static func _chapa(pai: Node3D, shader: Shader, tamanho: Vector2) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE
	no.mesh = plano
	no.material_override = _material(shader)
	no.material_override.set_shader_parameter("tamanho", tamanho)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(no)
	no.scale = Vector3(tamanho.x, 1.0, tamanho.y)
	return no

static func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

# "shader_parameter/x" só existe como propriedade depois que o parâmetro recebe um valor.
static func _tween_parametro(tween: Tween, material: ShaderMaterial, nome: String, de: float, ate: float, duracao: float) -> PropertyTweener:
	material.set_shader_parameter(nome, de)
	return tween.tween_property(material, "shader_parameter/" + nome, ate, duracao)
