class_name CorpoLobo
extends Node
## Corpo de Lycaon: o modelo só traz uma respiração, então patas, coluna, cabeça e cauda são
## animadas aqui. As patas ficam plantadas no chão (dois ossos por perna) e o corpo se move sobre
## elas; o passo acompanha a velocidade de verdade, e nada desliza. Lycaon escolhe a pose e a
## velocidade; o resto acontece sozinho.

## Osso de cima e osso da pata: dianteiras e traseiras, lado +X e lado -X.
const PATAS := [["Bone.017", "Bone.019"], ["Bone.014", "Bone.016"], ["Bone.008", "Bone.010"], ["Bone.011", "Bone.013"]]
const CAUDA := ["Bone.004", "Bone.005", "Bone.006", "Bone.007"]
# Instante do ciclo em que cada pata toca o chão.
const PASSO := [0.25, 0.75, 0.0, 0.5]
const GALOPE := [0.0, 0.14, 0.5, 0.64]
const VELOCIDADE_GALOPE := Vector2(3.8, 6.0) # onde o passo começa e termina de virar galope
const COR_CACA := Color(1.0, 0.16, 0.08)
const COR_PAZ := Color(0.25, 0.62, 1.0)
const COR_CLONE := Color(0.22, 0.30, 0.46) # sem brilho: o que separa o clone do caçador de longe
const SOLIDEZ_CLONE := 0.7

## Medidas do lobo de origem (Lycaon.ESCALA aumenta tudo junto) e graus. "baixo"/"frente" movem o tronco; "inclinar" positivo abaixa o focinho; "patas"
## é [dianteiras, traseiras] como (frente, alto) e só vale na medida de "solto" (0 = no chão).
const NEUTRA := {"baixo": 0.0, "frente": 0.0, "inclinar": 0.0, "lombo": 0.0, "pescoco": 0.0, "cabeca": 0.0, "torcer": 0.0, "boca": 0.0, "cauda": 0.0, "solto": 0.0, "dianteiras": Vector2.ZERO, "traseiras": Vector2.ZERO}
const POSES := {
	"neutra": {},
	"espreita": {"baixo": 0.42, "inclinar": 3.0, "pescoco": 24.0, "cabeca": -14.0, "cauda": 12.0},
	"armar_mordida": {"baixo": 0.58, "frente": -0.75, "inclinar": -4.0, "lombo": 8.0, "pescoco": 4.0, "cabeca": 4.0, "boca": 0.55, "cauda": -25.0},
	"morder": {"baixo": 0.42, "frente": 0.75, "inclinar": 7.0, "lombo": -8.0, "pescoco": 16.0, "cabeca": -10.0, "boca": 1.0, "cauda": 10.0},
	"fechar": {"baixo": 0.5, "frente": 0.55, "inclinar": 9.0, "pescoco": 24.0, "cabeca": 6.0, "torcer": 24.0, "cauda": 10.0},
	"armar_salto": {"baixo": 0.95, "frente": -0.6, "inclinar": 3.0, "lombo": 10.0, "pescoco": 14.0, "cabeca": -14.0, "boca": 0.25, "cauda": -30.0},
	"subir": {"frente": 0.2, "inclinar": -30.0, "lombo": -12.0, "pescoco": 8.0, "cabeca": 10.0, "boca": 0.6, "cauda": 20.0, "solto": 1.0, "dianteiras": Vector2(0.75, 1.25), "traseiras": Vector2(-0.75, 0.1)},
	"cair": {"inclinar": 24.0, "lombo": 14.0, "pescoco": -14.0, "cabeca": -8.0, "boca": 1.0, "cauda": -35.0, "solto": 1.0, "dianteiras": Vector2(0.75, 0.1), "traseiras": Vector2(0.55, 0.95)},
	"pousar": {"baixo": 0.95, "frente": 0.35, "inclinar": 7.0, "lombo": 10.0, "pescoco": 4.0, "cabeca": -12.0, "cauda": -20.0},
	"recuar": {"baixo": 0.55, "frente": -0.7, "inclinar": -8.0, "lombo": 14.0, "pescoco": -6.0, "cabeca": 18.0, "torcer": -30.0, "boca": 0.4, "cauda": 30.0},
	"mergulhar": {"baixo": 1.0, "inclinar": 9.0, "pescoco": 16.0, "cabeca": 0.0, "cauda": -10.0},
	"altiva": {"inclinar": -3.0, "pescoco": -12.0, "cabeca": 10.0, "cauda": 8.0},
	"reverencia": {"baixo": 0.5, "frente": -0.3, "inclinar": 7.0, "pescoco": 16.0, "cabeca": 6.0, "cauda": 15.0},
	"uivar": {"baixo": 0.25, "inclinar": -14.0, "pescoco": -26.0, "cabeca": -26.0, "boca": 0.7, "cauda": 20.0},
}

## Velocidade no chão, nos eixos do lobo (+Z é a frente), e giro em rad/s.
var velocidade: Vector3 = Vector3.ZERO
var giro: float = 0.0
## Para onde a cabeça olha; null deixa a cabeça com a pose.
var olhar: Variant = null
var ritmo: float = 1.0
var parado: bool = false # golpe em pausa: nada se mexe

var _escala: float = 1.0
var _sombra: bool = false
var _pelos: Array[ShaderMaterial] = []
var _pecas: Array[MeshInstance3D] = [] # dentes, goela e olhos
var _dono: Node3D
var _esqueleto: Skeleton3D
var _postura := Postura.new()
var _para_ossos: Transform3D # das medidas de origem, no espaço do dono, para o do esqueleto
var _descanso: Array[Vector3] = []
var _atual: Dictionary = NEUTRA.duplicate()
var _de: Dictionary = NEUTRA
var _para: Dictionary = NEUTRA
var _tempo_pose: float = 0.0
var _duracao_pose: float = 0.0
var _fase: float = 0.0
var _tempo: float = 0.0
var _passada: float = 0.0
var _rapidez: float = 0.0
var _olhar_atual: Vector2 = Vector2.ZERO
var _cabeca: Node3D
var _mandibula: Node3D
var _olhos: StandardMaterial3D
var _luz_olhos: OmniLight3D
var _rastros: Array[Rastro] = []
var _fumacas: Array[CPUParticles3D] = []

static func vestir(dono: Node3D, visual: Node3D, escala: float, sombra: bool) -> CorpoLobo:
	var corpo := CorpoLobo.new()
	corpo._escala = escala
	corpo._sombra = sombra
	corpo._dono = dono
	corpo._esqueleto = visual.find_child("Skeleton3D", true, false)
	# Medido com tudo parado na origem do dono: a conta vale para sempre, o modelo não muda de lugar.
	corpo._para_ossos = (dono.global_transform.affine_inverse() * corpo._esqueleto.global_transform).affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * escala), Vector3.ZERO)
	for pata in PATAS:
		corpo._descanso.append(corpo._para_ossos.affine_inverse() * corpo._esqueleto.get_bone_global_rest(corpo._esqueleto.find_bone(pata[1])).origin)
	corpo._esqueleto.add_child(corpo._postura)
	dono.add_child(corpo)
	corpo._montar(visual)
	return corpo

func ir(nome: String, duracao: float) -> void:
	_de = _atual.duplicate()
	_para = NEUTRA.merged(POSES[nome], true)
	_tempo_pose = 0.0
	_duracao_pose = duracao * sqrt(_escala)

func cor_dos_olhos(cor: Color) -> void:
	_olhos.albedo_color = Color(cor.r * 1.4, cor.g * 1.4, cor.b * 1.4)
	_luz_olhos.light_color = cor
	for rastro in _rastros:
		rastro.colorir(cor)

func riscar_olhos(ativo: bool) -> void:
	for rastro in _rastros:
		rastro.ativo = ativo and not _sombra

## Mudou de lugar num corte de câmera: a fita não pode ligar um ponto ao outro.
func apagar_riscos() -> void:
	for rastro in _rastros:
		rastro.ativo = false
		rastro._amostras.clear()

func soltar_fumaca(ativa: bool) -> void:
	for fumaca in _fumacas:
		fumaca.emitting = ativa

## 0 = desfeito, 1 = inteiro.
func solidez(valor: float) -> void:
	for pelo in _pelos:
		pelo.set_shader_parameter("solidez", valor)
	for peca in _pecas:
		peca.transparency = 1.0 - valor
		if peca.material_override != _olhos:
			peca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if valor > 0.5 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## O corpo se abre em pontos entre a câmera e este lugar: enorme como é, taparia o jogador.
func abrir_vista(ponto: Vector3) -> void:
	for pelo in _pelos:
		pelo.set_shader_parameter("heroi", ponto)

## Clarão do acerto, de 0 a 1.
func clarao(forca: float) -> void:
	for pelo in _pelos:
		pelo.set_shader_parameter("clarao", forca)

func boca() -> Vector3:
	return _mandibula.to_global(Vector3(0.8, 0.0, 0.0))

func ponto_dos_olhos() -> Node3D:
	return _cabeca

func _process(delta: float) -> void:
	if parado:
		return
	delta *= ritmo
	_tempo += delta
	_tempo_pose += delta
	var t := smoothstep(0.0, 1.0, _tempo_pose / _duracao_pose) if _duracao_pose > 0.0 else 1.0
	for canal in _atual:
		_atual[canal] = lerp(_de[canal], _para[canal], t)
	_andar(delta / ritmo) # a velocidade já chega com o ritmo
	_dobrar(delta)

## Avança o ciclo do passo na medida do chão percorrido.
func _andar(delta: float) -> void:
	var plana := Vector3(velocidade.x, 0.0, velocidade.z) / _escala
	_rapidez = lerpf(_rapidez, maxf(plana.length(), absf(giro) * 0.9), 1.0 - exp(-14.0 * delta))
	var galope := _galope()
	_passada = clampf(0.25 + _rapidez * sqrt(_escala) * 0.14, 0.0, 0.92) * smoothstep(0.15, 0.8, _rapidez)
	var apoio := lerpf(0.62, 0.36, galope)
	if _passada > 0.01:
		_fase = fposmod(_fase + delta * _rapidez * apoio / (2.0 * maxf(_passada, 0.2)), 1.0)
	var alto := lerpf(0.3, 0.55, galope) * smoothstep(0.15, 0.8, _rapidez)
	for i in PATAS.size():
		var u := fposmod(_fase + lerpf(PASSO[i], GALOPE[i], galope), 1.0)
		var pisada := _descanso[i]
		# O chão passa debaixo de cada pata conforme o corpo anda e gira: longe do meio, o giro pesa mais.
		var direcao := (plana + Vector3.UP.cross(pisada) * giro) / maxf(_rapidez, 0.3)
		if u < apoio:
			pisada += direcao * lerpf(_passada, -_passada, u / apoio)
		else:
			var no_ar := (u - apoio) / (1.0 - apoio)
			pisada += direcao * lerpf(-_passada, _passada, smoothstep(0.0, 1.0, no_ar)) + Vector3.UP * alto * sin(PI * no_ar)
		var solta: Vector2 = _atual["dianteiras" if i < 2 else "traseiras"]
		pisada = pisada.lerp(_descanso[i] + Vector3(0.0, solta.y, solta.x), _atual["solto"])
		# O joelho destas patas dobra sempre para a frente (+X do esqueleto).
		_postura.alcancar[PATAS[i][0]] = [_para_ossos * pisada, Vector3.RIGHT]
		_postura.mirar[PATAS[i][1]] = Vector3(1.0, 0.0, -0.9 * float(_atual["solto"]))

## Pernas mais longas galopam a uma velocidade maior, mas não na mesma proporção: cresce com a raiz.
func _galope() -> float:
	return smoothstep(VELOCIDADE_GALOPE.x, VELOCIDADE_GALOPE.y, _rapidez * sqrt(_escala))

## Tronco, cabeça e cauda. No esqueleto X é a frente, Y o lado e Z o alto.
func _dobrar(delta: float) -> void:
	var galope := _galope()
	var andando := smoothstep(0.15, 1.5, _rapidez)
	var volta := TAU * _fase
	var balanco := lerpf(0.05 * sin(volta * 2.0), 0.16 * sin(volta + 0.6), galope) * andando
	var baixo: float = _atual["baixo"] + 0.12 * andando + 0.18 * galope - balanco
	_postura.mover["Bone"] = _para_ossos.basis * Vector3(0.0, -baixo, _atual["frente"])
	var arfar := 6.0 * sin(volta - 0.5) * galope
	_postura.giros["Bone"] = Vector3(0.0, _atual["inclinar"] + arfar, 0.0)
	_postura.giros["Bone.001"] = Vector3(2.5 * sin(volta) * andando * (1.0 - galope), _atual["lombo"] + 9.0 * cos(volta - 0.5) * galope, 0.0)
	var alvo := Vector2.ZERO
	if olhar != null:
		var local: Vector3 = _dono.global_transform.affine_inverse() * (olhar as Vector3) / _escala - Vector3(0.0, 2.6, 1.2)
		alvo.x = clampf(rad_to_deg(atan2(local.x, local.z)), -75.0, 75.0)
		alvo.y = clampf(rad_to_deg(atan2(-local.y, Vector2(local.x, local.z).length())), -20.0, 38.0)
	_olhar_atual = _olhar_atual.lerp(alvo, 1.0 - exp(-9.0 * delta))
	_postura.giros["Bone.002"] = Vector3(0.0, _atual["pescoco"] - arfar * 0.5, _olhar_atual.x * 0.4)
	_postura.giros["Bone.003"] = Vector3(_atual["torcer"], _atual["cabeca"] + _olhar_atual.y - (_atual["inclinar"] + _atual["pescoco"]) * 0.6 * float(olhar != null) - arfar * 0.5, _olhar_atual.x * 0.6)
	for i in CAUDA.size():
		_postura.giros[CAUDA[i]] = Vector3(0.0, -_atual["cauda"] * 0.4, 5.0 * sin(_tempo * 2.2 - i * 0.7))
	_mandibula.rotation.z = -deg_to_rad(38.0) * float(_atual["boca"])
	_luz_olhos.light_energy = 0.0 if _sombra else 0.4 + 0.08 * sin(_tempo * 3.0)

# --- Aparência ---

func _montar(visual: Node3D) -> void:
	var pelo := ShaderMaterial.new()
	pelo.shader = preload("res://mundo/aparencia/lobo.gdshader")
	_pelos.append(pelo)
	for malha: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		malha.material_override = pelo
	pelo.set_shader_parameter("escala", _escala)
	var modelo := visual.global_transform.affine_inverse() * _esqueleto.global_transform
	_cabeca = _suporte("Bone.003", modelo)
	_montar_cabeca(pelo)
	_montar_juba(modelo)
	for lugar in [["Bone.003", Vector3(2.9, 4.6, -0.31)], ["Bone.001", Vector3(0.4, 3.6, -0.31)], ["Bone.006", Vector3(-4.0, 2.2, -0.31)]]:
		_montar_fumaca(_suporte(lugar[0], modelo), lugar[1])
	if _sombra:
		solidez(SOLIDEZ_CLONE)

## Nó preso ao osso cujas coordenadas são as do modelo em repouso (X é a frente, Y o alto).
func _suporte(osso: String, modelo: Transform3D) -> Node3D:
	var anexo := BoneAttachment3D.new()
	anexo.bone_name = osso
	_esqueleto.add_child(anexo)
	var no := Node3D.new()
	no.transform = (modelo * _esqueleto.get_bone_global_rest(_esqueleto.find_bone(osso))).affine_inverse()
	anexo.add_child(no)
	return no

func _peca(pai: Node3D, malha: Mesh, material: Material) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = material
	if material is StandardMaterial3D:
		material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER # some colado na câmera, como o pelo
		material.distance_fade_min_distance = _escala
		material.distance_fade_max_distance = 3.0 * _escala
		_pecas.append(no)
	pai.add_child(no)
	return no

func _montar_cabeca(pelo: ShaderMaterial) -> void:
	_olhos = AparenciaGoblin.luminoso(COR_CACA)
	var marfim := StandardMaterial3D.new()
	marfim.albedo_color = Color(0.80, 0.84, 0.92)
	marfim.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var goela := AparenciaGoblin.luminoso(Color(0.35, 0.02, 0.03), 1.0)
	_mandibula = Node3D.new()
	_mandibula.position = Vector3(3.36, 3.88, -0.31)
	_cabeca.add_child(_mandibula)
	_peca(_mandibula, Malhas.tubo([Vector3(-0.12, 0.02, 0.0), Vector3(0.35, -0.10, 0.0), Vector3(0.80, -0.17, 0.0), Vector3(0.93, -0.12, 0.0)],
		[Vector2(0.26, 0.12), Vector2(0.21, 0.10), Vector2(0.13, 0.07), Vector2(0.03, 0.03)], Vector3.BACK), pelo)
	_peca(_mandibula, Malhas.tubo([Vector3(-0.05, 0.10, 0.0), Vector3(0.35, 0.0, 0.0), Vector3(0.76, -0.09, 0.0)],
		[Vector2(0.20, 0.05), Vector2(0.16, 0.04), Vector2(0.06, 0.03)], Vector3.BACK), goela)
	for lado in [-1.0, 1.0]:
		# Olhos em fenda, caídos para o focinho.
		var olho := _peca(_cabeca, Malhas.tubo([Vector3(3.44, 4.78, -0.31 + lado * 0.56), Vector3(3.68, 4.66, -0.31 + lado * 0.50), Vector3(3.88, 4.48, -0.31 + lado * 0.30)],
			[Vector2(0.01, 0.01), Vector2(0.075, 0.06), Vector2(0.01, 0.01)], Vector3.UP), _olhos)
		olho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rastros.append(Rastro.criar(_cabeca, Vector3(3.6, 4.55, -0.31 + lado * 0.50), Vector3(3.6, 4.70, -0.31 + lado * 0.50), COR_CACA))
		for presa in [[4.16, 3.86, 0.17, 0.30], [3.98, 3.84, 0.22, 0.15], [3.82, 3.84, 0.25, 0.14]]:
			_peca(_cabeca, Malhas.tubo([Vector3(presa[0], presa[1], -0.31 + lado * presa[2]), Vector3(presa[0] - 0.03, presa[1] - presa[3], -0.31 + lado * presa[2])],
				[Vector2(0.045, 0.045), Vector2.ZERO], Vector3.BACK, 6), marfim)
		_peca(_mandibula, Malhas.tubo([Vector3(0.72, -0.12, lado * 0.09), Vector3(0.76, 0.10, lado * 0.11)], [Vector2(0.04, 0.04), Vector2.ZERO], Vector3.BACK, 6), marfim)
	_luz_olhos = OmniLight3D.new()
	_luz_olhos.position = Vector3(4.3, 4.6, -0.31)
	_luz_olhos.light_color = COR_CACA
	_luz_olhos.omni_range = 3.5 * _escala
	_cabeca.add_child(_luz_olhos)

## Juba e crista de sombra: tufos em bico que ondulam como chama, da testa à cauda.
func _montar_juba(modelo: Transform3D) -> void:
	var sombra := ShaderMaterial.new()
	sombra.shader = preload("res://mundo/aparencia/lobo.gdshader")
	sombra.set_shader_parameter("ondular", 1.0)
	sombra.set_shader_parameter("escala", _escala)
	_pelos.append(sombra)
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 7
	# [osso, de, até, quantos, comprimento, abertura para os lados]
	for trecho in [
		["Bone.003", Vector3(3.15, 4.95, 0.0), Vector3(2.35, 4.60, 0.0), 14, 0.95, 0.46],
		["Bone.002", Vector3(2.45, 4.30, 0.0), Vector3(1.25, 4.05, 0.0), 20, 1.15, 0.62],
		["Bone.001", Vector3(1.05, 3.85, 0.0), Vector3(-0.9, 3.62, 0.0), 14, 0.85, 0.34],
		["Bone", Vector3(-1.1, 3.60, 0.0), Vector3(-2.4, 3.55, 0.0), 8, 0.7, 0.26],
		["Bone.005", Vector3(-3.1, 3.0, 0.0), Vector3(-3.8, 2.4, 0.0), 7, 0.8, 0.22],
		["Bone.007", Vector3(-4.3, 1.95, 0.0), Vector3(-5.1, 1.65, 0.0), 7, 0.9, 0.18],
	]:
		var st := SurfaceTool.new()
		for i in int(trecho[3]):
			var lado := sorte.randf_range(-1.0, 1.0)
			var base: Vector3 = (trecho[1] as Vector3).lerp(trecho[2], float(i) / int(trecho[3])) + Vector3(0.0, -0.45 * lado * lado * float(trecho[5]) - 0.06, -0.31 + lado * float(trecho[5]))
			var longo: float = trecho[4] * sorte.randf_range(0.65, 1.1)
			var fora := Vector3(-0.85, 0.62 - 0.55 * absf(lado), lado * 0.55).normalized()
			var tufo := Malhas.tubo([base, base + fora * longo * 0.5, base + fora * longo * 0.85 + Vector3(-longo * 0.35, longo * 0.02, 0.0)],
				[Vector2(0.17, 0.11), Vector2(0.12, 0.07), Vector2.ZERO], fora.cross(Vector3.UP).normalized(), 5)
			st.append_from(tufo, 0, Transform3D.IDENTITY)
		_peca(_suporte(trecho[0], modelo), st.commit(), sombra)

func _montar_fumaca(pai: Node3D, ponto: Vector3) -> void:
	var p := Efeitos.aura(pai, 0.6, 0.7, 22, Color(0.04, 0.06, 0.13, 0.42), 2.1, true)
	p.mesh.material = Efeitos._material_de_nuvem()
	p.position = ponto
	p.lifetime = 1.7
	p.color_ramp = Efeitos._sumir()
	p.gravity = Vector3(0.0, 0.35, 0.0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	_fumacas.append(p)
