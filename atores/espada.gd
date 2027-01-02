class_name Espada
extends Node3D
## A espada na mão do herói: o modelo comprado, o rastro que a lâmina deixa no golpe e o brilho da
## carga. Filha do osso da mão (ver `Jogador._equipar_espada`), com a lâmina ao longo de +Y.

const COR_LEVE := Color(0.75, 0.92, 1.0)
const COR_FORTE := Color(1.0, 0.72, 0.25)
const COR_AGUA := Color(0.25, 0.6, 1.0)
const DURACAO_RASTRO := 0.2
const PASSOS_ENTRE_AMOSTRAS := 6
# Fração da lâmina onde o rastro começa: perto do cabo ela quase não se move e só suja o desenho.
const BASE_RASTRO := 0.2
const SHADER_RASTRO := "shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float borda = smoothstep(0.0, 1.0, UV.y);
	float fio = smoothstep(0.80, 0.97, UV.y);
	ALBEDO = mix(COLOR.rgb, vec3(1.0), fio) * (1.0 + fio);
	ALPHA = COLOR.a * mix(borda * borda * 0.65, 1.0, fio);
}"

var comprimento: float = 0.9

var _malhas: Array[MeshInstance3D] = []
var _brilho := StandardMaterial3D.new()
var _luz := OmniLight3D.new()
var _rastro := MeshInstance3D.new()
var _amostras: Array = [] # cada item: [cabo, ponta, idade], em posição global
var _cor_rastro := COR_LEVE
var _riscando := false
var _carga := 0.0
var _cor_carga := COR_FORTE
var _corpo: CharacterBody3D

func _ready() -> void:
	var acima := get_parent()
	while acima != null and not acima is CharacterBody3D:
		acima = acima.get_parent()
	_corpo = acima
	_brilho.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brilho.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brilho.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_luz.omni_range = 4.0
	_luz.visible = false
	add_child(_luz)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SHADER_RASTRO
	_rastro.material_override = material
	_rastro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rastro.top_level = true # os vértices já são posições do mundo
	add_child(_rastro)

## `dados` é a linha da espada em dados/itens.json.
func vestir(dados: Dictionary) -> void:
	for antiga in _malhas:
		antiga.queue_free()
	_malhas.clear()
	var cena: Node3D = load(dados.modelo).instantiate()
	var escala := float(dados.escala)
	for original: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		var malha := MeshInstance3D.new()
		malha.mesh = original.mesh
		malha.scale = Vector3.ONE * escala
		add_child(malha)
		Aparencia.aplicar(malha)
		# Na câmera do jogo o contorno tem menos de um pixel na lâmina e vira uma fila de pontos pretos.
		for i in malha.mesh.get_surface_count():
			var material: ShaderMaterial = malha.get_surface_override_material(i)
			material.next_pass = null
			var do_kit := original.mesh.surface_get_material(i) as BaseMaterial3D
			material.set_shader_parameter("cor_do_vertice", do_kit != null and do_kit.vertex_color_use_as_albedo)
		_malhas.append(malha)
		comprimento = malha.mesh.get_aabb().end.y * escala
	cena.free()
	_luz.position.y = comprimento * 0.6

## Cabo e ponta da lâmina, em posição global.
func pontos() -> Array[Vector3]:
	var onde := global_transform
	if _corpo: # o corpo é desenhado entre dois tiques da física, e o rastro tem de sair da lâmina que se vê
		onde.origin += _corpo.get_global_transform_interpolated().origin - _corpo.global_position
	return [onde * Vector3(0.0, comprimento * BASE_RASTRO, 0.0), onde * Vector3(0.0, comprimento, 0.0)]

func riscar(cor: Color) -> void:
	_cor_rastro = cor
	_riscando = true

func parar_de_riscar() -> void:
	_riscando = false

## 0 apaga; 1 é a carga cheia, que pulsa.
func definir_carga(carga: float, cor: Color = COR_FORTE) -> void:
	_carga = carga
	_cor_carga = cor
	_luz.light_color = cor
	_luz.visible = carga > 0.0
	for malha in _malhas:
		malha.material_overlay = _brilho if carga > 0.0 else null

func _process(delta: float) -> void:
	if _carga > 0.0:
		var pulso := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.03) if _carga >= 1.0 else 1.0
		_brilho.albedo_color = Color(_cor_carga, _carga * pulso)
		_luz.light_energy = _carga * 2.5 * pulso
	for amostra in _amostras:
		amostra[2] += delta
	while not _amostras.is_empty() and _amostras[0][2] > DURACAO_RASTRO:
		_amostras.pop_front()
	if _riscando:
		var agora := pontos()
		# Parada (pausa no impacto) não acrescenta nada: duas amostras iguais só gastam triângulos.
		if _amostras.is_empty() or agora[1].distance_to(_amostras[-1][1]) > 0.02:
			_amostras.append([agora[0], agora[1], 0.0])
	_rastro.mesh = _malha_rastro() if _amostras.size() >= 2 else null

## A lâmina gira muitos graus entre dois quadros. Ligar as amostras em linha reta daria um leque de
## pontas quadradas: entre elas a direção faz uma curva que passa pelas vizinhas e o arco sai redondo.
func _malha_rastro() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _amostras.size() - 1:
		var a: Array = _amostras[i]
		var b: Array = _amostras[i + 1]
		var antes: Array = _amostras[maxi(i - 1, 0)]
		var depois: Array = _amostras[mini(i + 2, _amostras.size() - 1)]
		var lamina_a: Vector3 = a[1] - a[0]
		var lamina_b: Vector3 = b[1] - b[0]
		var ultimo := 1 if i == _amostras.size() - 2 else 0
		for passo in PASSOS_ENTRE_AMOSTRAS + ultimo:
			var t := passo / float(PASSOS_ENTRE_AMOSTRAS)
			var cabo: Vector3 = a[0].cubic_interpolate(b[0], antes[0], depois[0], t)
			var direcao := lamina_a.normalized().cubic_interpolate(lamina_b.normalized(), (antes[1] - antes[0]).normalized(), (depois[1] - depois[0]).normalized(), t).normalized()
			var forca := 1.0 - lerpf(a[2], b[2], t) / DURACAO_RASTRO
			st.set_color(Color(_cor_rastro, clampf(forca, 0.0, 1.0)))
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(cabo)
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(cabo + direcao * lerpf(lamina_a.length(), lamina_b.length(), t))
	return st.commit()
