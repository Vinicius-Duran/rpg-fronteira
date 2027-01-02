class_name EfeitosCombate
extends RefCounted
## Efeitos curtos de combate. Cada função cria o próprio nó e o apaga quando termina.

const COR_APARO := Color(1.0, 0.85, 0.45)
const COR_AVISO := Color(1.0, 0.35, 0.2)
const COR_ESTRELA := Color(1.0, 0.85, 0.15)
const SHADER_CLARAO := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, cull_disabled;
uniform vec4 cor : source_color;
uniform float forca = 1.0;
uniform float giro = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= length(MODEL_MATRIX[0].xyz);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p = mat2(vec2(cos(giro), sin(giro)), vec2(-sin(giro), cos(giro))) * p;
	float pontas = clamp(1.0 - (sqrt(abs(p.x)) + sqrt(abs(p.y))), 0.0, 1.0);
	float miolo = exp(-dot(p, p) * 30.0);
	float v = (pontas * 3.0 + miolo) * forca;
	ALBEDO = mix(cor.rgb, vec3(1.0), clamp(v - 0.6, 0.0, 1.0)) * v;
}"
const SHADER_ONDA := "shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec4 cor : source_color;
uniform float forca = 1.0;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float anel = smoothstep(0.55, 0.92, r) * (1.0 - smoothstep(0.94, 1.0, r));
	ALBEDO = mix(cor.rgb, vec3(1.0), anel * anel * 0.6);
	ALPHA = anel * forca;
}"

static var _codigos := {}

static func _material(codigo: String, cor: Color) -> ShaderMaterial:
	if not _codigos.has(codigo):
		var shader := Shader.new()
		shader.code = codigo
		_codigos[codigo] = shader
	var material := ShaderMaterial.new()
	material.shader = _codigos[codigo]
	material.set_shader_parameter("cor", cor)
	material.set_shader_parameter("forca", 1.0) # o Tween lê o valor atual, que sem isto é nulo
	material.set_shader_parameter("giro", 0.0)
	return material

static func _chapa(pai: Node, posicao: Vector3, tamanho: float, material: ShaderMaterial) -> MeshInstance3D:
	var chapa := MeshInstance3D.new()
	chapa.mesh = QuadMesh.new()
	chapa.mesh.size = Vector2(tamanho, tamanho)
	chapa.material_override = material
	chapa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chapa.position = posicao
	pai.add_child(chapa)
	return chapa

## Estrela de luz de quatro pontas que estoura e some. `posicao` é local a `pai`.
static func clarao(pai: Node, posicao: Vector3, tamanho: float, cor: Color, duracao: float) -> void:
	var material := _material(SHADER_CLARAO, cor)
	material.set_shader_parameter("giro", randf() * PI)
	var chapa := _chapa(pai, posicao, tamanho, material)
	var tween := chapa.create_tween()
	tween.tween_property(chapa, "scale", Vector3.ONE, duracao * 0.3).from(Vector3.ONE * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(material, "shader_parameter/forca", 0.0, duracao * 0.7).from(1.0)
	tween.tween_callback(chapa.queue_free)

## Golpe crítico: estrela vermelha grande por trás da luz comum, e fagulhas douradas para todo lado.
static func critico(raiz: Node, posicao: Vector3) -> void:
	clarao(raiz, posicao, 3.4, Color(1.0, 0.22, 0.12), 0.32)
	clarao(raiz, posicao, 1.9, COR_ESTRELA, 0.24)
	faiscas(raiz, posicao, Vector3.UP, 24, COR_ESTRELA, 12.0)

## Lampejo na arma do inimigo: hora de apertar o botão de aparar.
static func aviso(pai: Node, posicao: Vector3, tamanho: float, duracao: float) -> void:
	var material := _material(SHADER_CLARAO, COR_AVISO)
	var chapa := _chapa(pai, posicao, tamanho, material)
	var tween := chapa.create_tween().set_parallel()
	tween.tween_property(chapa, "scale", Vector3.ONE, duracao * 0.35).from(Vector3.ONE * 0.2).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "shader_parameter/giro", PI / 2.0, duracao).from(0.0)
	tween.tween_property(material, "shader_parameter/forca", 0.0, duracao * 0.5).from(1.6).set_delay(duracao * 0.5)
	tween.chain().tween_callback(chapa.queue_free)

## Fagulhas que saltam do ponto do impacto.
static func faiscas(raiz: Node, posicao: Vector3, direcao: Vector3, quantidade: int, cor: Color, velocidade: float = 7.0) -> void:
	var p := CPUParticles3D.new()
	p.mesh = BoxMesh.new()
	p.mesh.size = Vector3(0.025, 0.22, 0.025)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = cor.lightened(0.4)
	material.emission_enabled = true
	material.emission = cor
	p.mesh.material = material
	p.particle_flag_align_y = true
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = quantidade
	p.lifetime = 0.35
	p.direction = direcao
	p.spread = 70.0
	p.initial_velocity_min = velocidade * 0.4
	p.initial_velocity_max = velocidade
	p.gravity = Vector3(0.0, -9.0, 0.0)
	p.damping_min = 4.0
	p.damping_max = 8.0
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curva
	raiz.add_child(p)
	p.global_position = posicao
	p.emitting = true
	p.finished.connect(p.queue_free)

## Anel que se abre rente ao chão.
static func onda(raiz: Node, posicao: Vector3, raio: float, cor: Color, duracao: float = 0.4) -> void:
	var material := _material(SHADER_ONDA, cor)
	var chapa := _chapa(raiz, posicao + Vector3.UP * 0.06, raio * 2.0, material)
	chapa.rotation.x = -PI / 2.0
	var tween := chapa.create_tween().set_parallel()
	tween.tween_property(chapa, "scale", Vector3.ONE, duracao).from(Vector3.ONE * 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "shader_parameter/forca", 0.0, duracao).from(1.0).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(chapa.queue_free)

## Estrelas girando sobre a cabeça de quem está tonto. Quem chama guarda o nó e o apaga.
static func estrelas(pai: Node3D, altura: float, raio: float) -> Node3D:
	var roda := Node3D.new()
	roda.position.y = altura
	pai.add_child(roda)
	for i in 4:
		var angulo := TAU * i / 4.0
		for camada in 2: # o contorno escuro atrás dá o traço de desenho
			var estrela := MeshInstance3D.new()
			estrela.mesh = _malha_estrela(raio * (0.52 if camada == 0 else 0.38))
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.albedo_color = Color(0.15, 0.08, 0.02) if camada == 0 else COR_ESTRELA
			material.render_priority = camada
			material.no_depth_test = true
			estrela.material_override = material
			estrela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			estrela.position = Vector3(cos(angulo), 0.0, sin(angulo)) * raio
			roda.add_child(estrela)
	roda.create_tween().set_loops().tween_property(roda, "rotation:y", TAU, 0.9).from(0.0)
	return roda

static func _malha_estrela(raio: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		for vertice in [Vector3.ZERO, _ponta_estrela(i, raio), _ponta_estrela(i + 1, raio)]:
			st.add_vertex(vertice)
	return st.commit()

static func _ponta_estrela(i: int, raio: float) -> Vector3:
	var angulo := PI / 2.0 + TAU * i / 10.0
	return Vector3(cos(angulo), sin(angulo), 0.0) * (raio if i % 2 == 0 else raio * 0.45)

static func _apagado(cor: Color, soma: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if soma else BaseMaterial3D.BLEND_MODE_MIX
	material.vertex_color_use_as_albedo = true
	material.albedo_color = cor
	return material

## Silhueta parada do corpo (cena do modelo) na pose deste instante, que some aos poucos. Leva o que o
## corpo veste agora, com os ossos no mesmo lugar, e não o que está nas mãos: assar a malha na pose custava mais de 100 ms por vulto.
static func vulto(raiz: Node, corpo: Node3D, cor: Color, duracao: float) -> void:
	var material := _apagado(cor, false)
	var copia: Node3D = load(corpo.scene_file_path).instantiate()
	for malha in copia.find_children("*", "MeshInstance3D", true, false):
		malha.free()
	var de: Skeleton3D = corpo.find_child("Skeleton3D", true, false)
	var para: Skeleton3D = copia.find_child("Skeleton3D", true, false)
	raiz.add_child(copia)
	copia.global_transform = corpo.global_transform
	para.transform = de.transform
	for osso in de.get_bone_count():
		para.set_bone_pose(osso, de.get_bone_pose(osso))
	for malha: MeshInstance3D in de.find_children("*", "MeshInstance3D", true, false):
		if not malha.visible or (malha.skin == null and not _preso_no_corpo(malha)):
			continue
		var sombra := MeshInstance3D.new()
		sombra.mesh = malha.mesh
		sombra.skin = malha.skin
		sombra.material_override = material
		sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		para.add_child(sombra)
		sombra.skeleton = NodePath("..") if malha.skin else NodePath()
		sombra.transform = de.global_transform.affine_inverse() * malha.global_transform
	var tween := copia.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, duracao)
	tween.tween_callback(copia.queue_free)

## Cabelo, máscara e cauda: presos na cabeça ou no quadril.
static func _preso_no_corpo(malha: Node) -> bool:
	while malha and not malha is BoneAttachment3D:
		malha = malha.get_parent()
	return malha != null and malha.bone_name in ["J_Bip_C_Head", "J_Bip_C_Hips"]

## Riscos finos espalhados num cilindro em volta de `posicao`, todos na direção de `velocidade`.
static func riscos(raiz: Node, posicao: Vector3, velocidade: Vector3, quantidade: int, cor: Color, comprimento: float, duracao: float, soma: bool = false, grossura: float = 0.03) -> void:
	var p := CPUParticles3D.new()
	p.mesh = BoxMesh.new()
	p.mesh.size = Vector3(grossura, comprimento, grossura)
	p.mesh.material = _apagado(Color.WHITE, soma)
	p.color = cor
	p.particle_flag_align_y = true
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = quantidade
	p.lifetime = duracao
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.8, 0.45)
	p.direction = velocidade.normalized()
	p.spread = 3.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = velocidade.length() * 0.4
	p.initial_velocity_max = velocidade.length()
	p.scale_amount_min = 0.4
	p.scale_amount_curve = _curva_que_some()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(p)
	p.global_position = posicao
	p.emitting = true
	p.finished.connect(p.queue_free)

static func _curva_que_some() -> Curve:
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	return curva

## Mancha redonda e macia, sempre de frente para a câmera e que some antes de cobrir a tela.
static func _fumaca() -> StandardMaterial3D:
	var material := _apagado(Color.WHITE, false)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true # sem isto, as que ainda não nasceram (escala zero) aparecem
	material.proximity_fade_enabled = true # sem corte reto onde encosta no chão
	material.proximity_fade_distance = 0.5
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = 1.5
	material.distance_fade_max_distance = 4.0
	var degrade := GradientTexture2D.new()
	degrade.fill = GradientTexture2D.FILL_RADIAL
	degrade.fill_from = Vector2(0.5, 0.5)
	degrade.fill_to = Vector2(0.5, 0.0)
	degrade.gradient = Gradient.new()
	degrade.gradient.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.45), Color(1.0, 1.0, 1.0, 0.0)])
	degrade.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	material.albedo_texture = degrade
	return material

## Anel de poeira que rola para fora do ponto de impacto.
static func poeira(raiz: Node, posicao: Vector3, raio: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = QuadMesh.new()
	p.mesh.size = Vector2.ONE * 0.9
	p.mesh.material = _fumaca()
	p.local_coords = true # a aceleração radial conta a partir da origem das partículas
	p.amount = 34
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = raio
	p.emission_ring_inner_radius = raio * 0.6
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 40.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_max = 1.2
	p.radial_accel_min = 8.0
	p.radial_accel_max = 14.0
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var cores := Gradient.new()
	cores.set_color(0, Color(0.72, 0.66, 0.58, 0.55))
	cores.set_color(1, Color(0.72, 0.66, 0.58, 0.0))
	p.color_ramp = cores
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raiz.add_child(p)
	p.global_position = posicao + Vector3.UP * 0.3
	p.emitting = true
	p.finished.connect(p.queue_free)

## Brilhos verdes que sobem em volta de quem bebeu a poção.
static func cura(corpo: Node3D) -> void:
	var verde := Color(0.35, 1.0, 0.5)
	riscos(corpo, corpo.global_position + Vector3.UP * 0.7, Vector3.UP * 2.6, 26, verde, 0.16, 0.8, true)
	onda(corpo, Vector3.ZERO, 1.2, verde, 0.6)
	clarao(corpo, Vector3.UP * 1.1, 1.8, verde, 0.35)
