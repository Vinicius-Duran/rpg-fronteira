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

static var _som_aparo: AudioStreamWAV

## Tinido de metal: sete parciais desafinados entre si, como um sino pequeno, que somem em tempos diferentes.
static func som_aparo(raiz: Node, posicao: Vector3) -> void:
	if _som_aparo == null:
		_som_aparo = _sintetizar_tinido()
	var som := AudioStreamPlayer3D.new()
	som.stream = _som_aparo
	som.unit_size = 12.0
	raiz.add_child(som)
	som.global_position = posicao
	som.finished.connect(som.queue_free)
	som.play()

static func _sintetizar_tinido() -> AudioStreamWAV:
	const TAXA := 22050
	var bytes := PackedByteArray()
	bytes.resize(TAXA * 2)
	for i in TAXA:
		var t := i / float(TAXA)
		var valor := randf_range(-0.5, 0.5) * exp(-t * 120.0)
		for k in 7:
			valor += sin(TAU * 1450.0 * [1.0, 1.51, 2.09, 2.73, 3.31, 4.18, 5.4][k] * t) * exp(-t * (5.0 + k * 4.0)) / (k + 2.0)
		bytes.encode_s16(i * 2, int(clampf(valor * 0.5, -1.0, 1.0) * 32000))
	var som := AudioStreamWAV.new()
	som.format = AudioStreamWAV.FORMAT_16_BITS
	som.mix_rate = TAXA
	som.data = bytes
	return som
