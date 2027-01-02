extends Habilidade
## A lâmina se cobre de energia e o corte sai voando: uma lua crescente que atravessa quem encontrar.

const COR := Color(0.2, 0.55, 1.0)
const ALTURA := 1.05
# Deitada de todo, a câmera de trás só veria um risco.
const EMPINADA := deg_to_rad(48.0)
const TOMBADA := deg_to_rad(32.0)
const DURACAO_FIM := 0.18
const SHADER := preload("res://habilidades/getsuga.gdshader")

var _jogador: Jogador
var _golpe: Dictionary
var _pos_anterior: float = 0.0
var _cortando := false
var _lua: MeshInstance3D = null
var _luz: OmniLight3D
var _direcao: Vector3
var _andou: float = 0.0
var _fim: float = 0.0 # tempo desde que parou; zero enquanto voa
var _atingidos: Array[Monstro] = []
var _ate_poeira: float = 0.0

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_cortando = true
	_golpe = Jogador.GOLPES.leve2
	_pos_anterior = 0.0
	jogador.estado = "usando"
	jogador._virar_para_o_golpe()
	jogador.tocar_animacao_de_golpe(_golpe["anim"])
	jogador.espada().definir_carga(1.0, COR)
	EfeitosCombate.clarao(jogador.espada(), Vector3.UP * jogador.espada().comprimento * 0.7, 1.6, COR, 0.25)

func _physics_process(delta: float) -> void:
	if _cortando:
		_cortar()
	if _lua != null:
		_voar(delta)

func _cortar() -> void:
	if _jogador.estado != "usando":
		_parar_de_cortar()
		return
	var pos := _jogador.posicao_na_animacao()
	if pos >= float(_golpe["janela_de"]) - 0.07:
		_jogador.espada().riscar(COR)
	if _pos_anterior < float(_golpe["janela_ate"]) and pos >= float(_golpe["janela_ate"]):
		_soltar()
	_pos_anterior = pos
	if pos >= float(_golpe["livre"]):
		_parar_de_cortar()
		_jogador._liberar()

func _parar_de_cortar() -> void:
	_cortando = false
	_jogador.espada().definir_carga(0.0)
	_jogador.espada().parar_de_riscar()

func _soltar() -> void:
	if _lua != null:
		_lua.queue_free()
	_direcao = _jogador.direcao_frente()
	_andou = 0.0
	_fim = 0.0
	_atingidos.clear()
	_lua = MeshInstance3D.new()
	_lua.mesh = _malha_crescente(float(_definicao["raio"]))
	var material := ShaderMaterial.new()
	material.shader = SHADER
	_lua.material_override = material
	_lua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lua.top_level = true
	add_child(_lua)
	# Colado na parede, nasce antes dela e se desfaz ali mesmo.
	var peito := _jogador.global_position + Vector3.UP * ALTURA
	var parede := Monstro.raio_no_cenario(self, peito, peito + _direcao * 0.8)
	_lua.global_position = peito + _direcao * 0.8 if parede.is_empty() else parede.position - _direcao * 0.1
	_lua.basis = Basis.looking_at(_direcao, Vector3.UP) * Basis(Vector3.BACK, TOMBADA) * Basis(Vector3.RIGHT, EMPINADA)
	_luz = OmniLight3D.new()
	_luz.light_color = COR
	_luz.light_energy = 5.0
	_luz.omni_range = 7.0
	_lua.add_child(_luz)
	_jogador.tremer(1.8)
	EfeitosCombate.clarao(get_tree().root, _lua.global_position, 2.4, COR, 0.25)

func _voar(delta: float) -> void:
	if _fim > 0.0:
		_fim += delta
		_lua.material_override.set_shader_parameter("forca", 1.0 - _fim / DURACAO_FIM)
		_lua.scale = Vector3.ONE * (1.0 + _fim)
		if _fim >= DURACAO_FIM:
			_lua.queue_free()
			_lua = null
		return
	var passo := _direcao * float(_definicao["velocidade"]) * delta
	var de := _lua.global_position
	var parede := Monstro.raio_no_cenario(self, de, de + passo + _direcao * 0.4)
	_andou += passo.length()
	var ate: Vector3 = de + passo if parede.is_empty() else parede.position - _direcao * 0.1
	# Acompanha o relevo sem subir em quem está no caminho.
	var chao := Monstro.raio_no_cenario(self, ate + Vector3.UP * 1.5, ate + Vector3.DOWN * 4.0)
	if not chao.is_empty():
		ate.y = move_toward(ate.y, chao.position.y + ALTURA, 14.0 * delta)
		_levantar_poeira(chao.position, delta)
	_lua.global_position = ate
	_lua.scale = Vector3.ONE * minf(0.55 + _andou * 0.25, 1.0)
	_acertar()
	if not parede.is_empty() or _andou >= float(_definicao["distancia"]):
		_fim = 0.001
		if not parede.is_empty():
			EfeitosCombate.clarao(get_tree().root, parede.position, 2.4, COR, 0.3)
			EfeitosCombate.faiscas(get_tree().root, parede.position, -_direcao, 24, COR, 9.0)

func _levantar_poeira(chao: Vector3, delta: float) -> void:
	_ate_poeira -= delta
	if _ate_poeira <= 0.0:
		_ate_poeira = 0.05
		EfeitosCombate.riscos(get_tree().root, chao + Vector3.UP * 0.5, Vector3.UP * 2.5 - _direcao * 3.0, 7, Color(0.3, 0.6, 1.0, 0.8), 0.35, 0.4, true)

func _acertar() -> void:
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto" or monstro in _atingidos:
			continue
		var ate := monstro.ponto_perto(_lua.global_position) + Vector3.UP * minf(monstro.altura(), 4.0) / 2.0 - _lua.global_position
		var adiante := ate.dot(_direcao)
		if absf(adiante) > 1.0 or (ate - _direcao * adiante).length() > float(_definicao["raio"]):
			continue
		if not Monstro.raio_no_cenario(self, _lua.global_position, _lua.global_position + ate).is_empty():
			continue # do outro lado de uma parede
		_atingidos.append(monstro)
		monstro.empurrar(_direcao * float(_definicao["empurrao"]))
		_jogador.ferir(monstro, _jogador.calcular_dano_de_habilidade(float(_definicao["multiplicador"])), true, COR, 1.3, true)
		monstro.congelar(0.08)
		_jogador.tremer(1.5)
		var ponto := monstro.ponto_perto(_lua.global_position) + Vector3.UP * minf(1.1, monstro.altura() * 0.6)
		EfeitosCombate.clarao(get_tree().root, ponto, 2.2, COR, 0.25)
		EfeitosCombate.faiscas(get_tree().root, ponto, _direcao + Vector3.UP * 0.4, 18, COR, 9.0)

## Lua deitada no plano XZ, com a barriga para -Z. UV.x vai de ponta a ponta; UV.y, de dentro para fora.
static func _malha_crescente(raio: float) -> ArrayMesh:
	const PASSOS := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in PASSOS + 1:
		var t := i / float(PASSOS)
		var angulo := lerpf(-1.9, 1.9, t)
		var fora := Vector3(sin(angulo), 0.0, -cos(angulo)) * raio
		var grossura := raio * 0.75 * pow(cos(angulo * PI / 3.8), 0.8) + 0.001
		for borda in [[0.0, fora - fora.normalized() * grossura], [1.0, fora]]:
			st.set_uv(Vector2(t, borda[0]))
			st.add_vertex(borda[1])
	return st.commit()
