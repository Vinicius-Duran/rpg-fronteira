class_name Toras
extends RefCounted

## Carpintaria de Secondil: paredes de toras, telhados de tabuinhas, torres e paliçada, tudo gerado
## aqui. As paredes seguem a grade do kit de `modelos/vila` (2 m de largura, 3 m de altura, face de
## fora em +Z), então portas e janelas do kit encaixam. Quem usa pede pelo nome, como as outras peças:
##   "tora/parede_7a5a3c"   parede, porta, janela, fresta ou quina, e a cor da madeira
##   "tora/oitao_6_100_7a5a3c"   empena: largura, altura do telhado em %, cor
##   "tora/telhado_6x8_100_5b4936"   largura x comprimento, altura em %, cor
##   "tora/torre_7"   torre de vigia com o piso a 7 m; o telhado é outra peça
##   "tora/estaca", "tora/guarda", "tora/assoalho", "tora/costela", "tora/chifre" e "tora/cranio"

const PASSO := 0.3
const RAIO := 0.168
const RECUO := -0.08 # do eixo das toras até a face da parede
const LADOS := 8
const VAO := {"porta": [0.66, -1.0, 2.26], "janela": [0.74, 0.98, 2.48], "fresta": [0.38, 1.0, 2.5]} # meia largura, de, até
const BEIRAL := Vector2(0.9, 0.8) # quanto o telhado passa da parede: nas águas e nas empenas

static var _materiais := {}

var _forma := SurfaceTool.new()
var _sorte := RandomNumberGenerator.new()


func _init(semente := 1) -> void:
	_sorte.seed = semente
	_forma.begin(Mesh.PRIMITIVE_TRIANGLES)


## `nome` sem o "tora/".
static func malha(nome: String) -> ArrayMesh:
	var partes := nome.split("_")
	var obra := Toras.new(hash(nome))
	match partes[0]:
		"parede", "porta", "janela", "fresta":
			obra._parede(partes[0], Color(partes[1]))
		"quina":
			obra._quina(Color(partes[1]))
		"oitao":
			obra._oitao(float(partes[1]), float(partes[2]) / 100.0 * Construtor.INCLINACAO, Color(partes[3]))
		"telhado":
			var planta := partes[1].split_floats("x")
			obra._telhado(Vector2(planta[0], planta[1]), float(partes[2]) / 100.0 * Construtor.INCLINACAO, Color(partes[3]))
		"estaca":
			obra._estaca()
		"torre":
			obra._torre(float(partes[1]))
		"guarda":
			obra._guarda_corpo()
		"assoalho":
			obra._assoalho()
		"costela":
			obra._osso([Vector3(0, -0.5, 0), Vector3(1.5, 2.6, 0), Vector3(1.7, 5.4, 0), Vector3(0.6, 7.9, 0), Vector3(-1.7, 9.3, 0)], 0.34, 0.09)
		"chifre":
			obra._osso([Vector3.ZERO, Vector3(1.1, 0.0, 0.1), Vector3(1.9, 0.6, 0.3), Vector3(2.1, 1.6, 0.6)], 0.24, 0.03)
		"cranio":
			obra._cranio()
	return obra.fechar(material_osso() if partes[0] in ["costela", "chifre", "cranio"] else material())


func fechar(feito_de: Material) -> ArrayMesh:
	# O lado de fora de cada triângulo é o da normal: virado ao contrário, o motor inverte a luz.
	var partes := _forma.commit_to_arrays()
	var onde: PackedVector3Array = partes[Mesh.ARRAY_VERTEX]
	var normais: PackedVector3Array = partes[Mesh.ARRAY_NORMAL]
	var indices := PackedInt32Array(range(onde.size()))
	for i in range(0, onde.size(), 3):
		if (onde[i + 1] - onde[i]).cross(onde[i + 2] - onde[i]).dot(normais[i]) > 0.0:
			indices[i + 1] = i + 2
			indices[i + 2] = i + 1
	partes[Mesh.ARRAY_INDEX] = indices
	_forma.clear()
	_forma.create_from_arrays(partes)
	_forma.deindex()
	_forma.index()
	var pronta := _forma.commit()
	pronta.surface_set_material(0, feito_de)
	return pronta


static func material_osso() -> StandardMaterial3D:
	if not _materiais.has("osso"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.75
		m.albedo_color = Color(1.0, 0.93, 0.78)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materiais["osso"] = m
	return _materiais["osso"]


static func material() -> StandardMaterial3D:
	if not _materiais.has("tora"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = load("res://modelos/cidade/grao_madeira.png")
		m.albedo_color = Color(1.5, 1.42, 1.26) # o veio escurece; isto devolve o mel da madeira
		m.roughness = 0.95
		m.metallic_specular = 0.2
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materiais["tora"] = m
	return _materiais["tora"]


func sortear_cor(cor: Color, quanto := 0.10) -> Color:
	var v := 1.0 + _sorte.randf_range(-quanto, quanto)
	return Color(cor.r * v, cor.g * v, cor.b * v * _sorte.randf_range(0.94, 1.04))


# --- Formas ---

func _ponto(onde: Vector3, normal: Vector3, uv: Vector2, cor: Color) -> void:
	_forma.set_normal(normal)
	_forma.set_uv(uv)
	_forma.set_color(cor)
	_forma.add_vertex(onde)


## Tora entre dois pontos. `bico` termina em ponta, em metros além de `b`; `fim` é a cor em `b`, se for outra.
func tora(a: Vector3, b: Vector3, ra: float, rb: float, cor: Color, pontas := true, bico := 0.0, lados := LADOS, fim := Color.TRANSPARENT) -> void:
	if fim.a == 0.0:
		fim = cor
	var eixo := (b - a).normalized()
	var x := eixo.cross(Vector3.FORWARD if absf(eixo.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(eixo)
	var comprido := a.distance_to(b)
	var miolo := cor.lerp(Color("d9b98a"), 0.55)
	var vira := _sorte.randf()
	for i in lados:
		var n := [x.rotated(eixo, TAU * i / lados), x.rotated(eixo, TAU * (i + 1) / lados)]
		var u := [float(i) / lados + vira, float(i + 1) / lados + vira]
		for k in [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]:
			var normal: Vector3 = n[k[0]]
			_ponto((b if k[1] else a) + normal * (rb if k[1] else ra), normal, Vector2(u[k[0]], k[1] * comprido * 0.5), fim if k[1] else cor)
		if pontas:
			for k in [1, 0, 2]:
				_ponto(a if k == 2 else a + n[k] * ra, -eixo, Vector2(0.5, 0.5), miolo)
			if bico <= 0.0:
				for k in [0, 1, 2]:
					_ponto(b if k == 2 else b + n[k] * rb, eixo, Vector2(0.5, 0.5), miolo)
		if bico > 0.0:
			for k in [0, 1, 2]:
				_ponto(b + eixo * bico if k == 2 else b + n[k] * rb, (n[mini(k, 1)] + eixo * 0.4).normalized(), Vector2(u[mini(k, 1)], 0.3 * float(k == 2)), miolo)


## Tábua: caixa com o veio no maior lado.
func tabua(onde: Transform3D, tamanho: Vector3, cor: Color) -> void:
	var comprida := tamanho.max_axis_index()
	for eixo in 3:
		for lado: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[eixo] = lado
			var u := Vector3.ZERO
			u[(eixo + 1) % 3] = 1.0
			var v := n.cross(u)
			for c in [[-1, -1], [1, -1], [-1, 1], [-1, 1], [1, -1], [1, 1]]:
				var p: Vector3 = (n + u * c[0] + v * c[1]) * tamanho / 2.0
				var ao_longo := p[comprida] * 0.5
				var outro := p[(comprida + 1) % 3] + p[(comprida + 2) % 3]
				_ponto(onde * p, (onde.basis * n).normalized(), Vector2(outro * 0.8, ao_longo), cor)


# --- Casas ---

func _raio(i: int) -> float:
	return RAIO * (1.0 + 0.10 * sin(i * 2.7))


func _cor_da_fiada(cor: Color, i: int) -> Color:
	var v := 1.0 + 0.13 * sin(i * 4.1) + 0.05 * sin(i * 9.7)
	return Color(cor.r * v, cor.g * v, cor.b * v * (1.0 - 0.05 * sin(i * 3.3)))


func _parede(tipo: String, cor: Color) -> void:
	var vao: Array = VAO.get(tipo, [0.0, 0.0, 0.0])
	for i in int(Construtor.ANDAR / PASSO):
		var y := (i + 0.5) * PASSO
		var c := _cor_da_fiada(cor, i)
		if vao[0] > 0.0 and y > vao[1] and y < vao[2]:
			for s: float in [-1.0, 1.0]:
				tora(Vector3(s, y, RECUO), Vector3(s * vao[0], y, RECUO), _raio(i), _raio(i), c)
		else:
			tora(Vector3(-1.0, y, RECUO), Vector3(1.0, y, RECUO), _raio(i), _raio(i), c, false)


## Pontas que se cruzam para fora da quina: uma fiada é desta parede, a seguinte é da vizinha.
func _quina(cor: Color) -> void:
	for i in int(Construtor.ANDAR / PASSO):
		var y := (i + 0.5) * PASSO
		var c := _cor_da_fiada(cor, i)
		var sobra := 0.34 + 0.05 * sin(i * 5.3)
		if i % 2 == 0:
			tora(Vector3(-0.2, y, RECUO), Vector3(sobra, y, RECUO), _raio(i), _raio(i), c)
		else:
			tora(Vector3(RECUO, y, -0.2), Vector3(RECUO, y, sobra), _raio(i), _raio(i), c)


func _oitao(largura: float, inclinacao: float, cor: Color) -> void:
	var i := 0
	while true:
		var y := (i + 0.5) * PASSO
		var meia := largura / 2.0 - (y - PASSO) / inclinacao
		if meia < 0.25:
			break
		tora(Vector3(-meia, y, RECUO), Vector3(meia, y, RECUO), _raio(i), _raio(i), _cor_da_fiada(cor, i))
		i += 1


## Tabuinhas em fiadas que se cobrem, cumeeira de tora e tábuas de empena cruzadas em chifre.
func _telhado(planta: Vector2, inclinacao: float, cor: Color) -> void:
	var meia := planta.x / 2.0 + BEIRAL.x
	var fundo := planta.y / 2.0 + BEIRAL.y
	var cume := planta.x / 2.0 * inclinacao + 0.55 * inclinacao
	var desce := Vector2(1.0, -inclinacao).normalized()
	var agua := meia / desce.x
	var fiadas := ceili(agua / 0.44)
	var musgo := Color("6f7f35")
	for lado: float in [-1.0, 1.0]:
		var ao_longo := Vector3(lado * desce.x, desce.y, 0.0)
		var normal := Vector3(lado * -desce.y, desce.x, 0.0)
		var forro := Transform3D(Basis(ao_longo, normal, ao_longo.cross(normal)), Vector3(0.0, cume - 0.1, 0.0) + ao_longo * agua / 2.0)
		tabua(forro, Vector3(agua, 0.06, fundo * 2.0), cor.darkened(0.35))
		for i in fiadas:
			var z := -fundo
			while z < fundo - 0.05:
				var larga := minf(_sorte.randf_range(0.26, 0.5), fundo - z)
				var de := i * agua / fiadas - 0.12
				var ate := (i + 1) * agua / fiadas + _sorte.randf_range(-0.03, 0.11)
				var verde := smoothstep(0.35, 0.9, sin(z * 0.9 + i * 0.5 + lado) * 0.5 + sin(z * 2.3 - i * 0.8) * 0.3 + 0.35) * 0.55
				var c := sortear_cor(cor, 0.2).lerp(musgo, verde * _sorte.randf_range(0.5, 1.0))
				var alto := Vector3(0.0, cume, 0.0) + ao_longo * maxf(de, 0.0) + normal * 0.01
				var baixo := Vector3(0.0, cume, 0.0) + ao_longo * ate + normal * _sorte.randf_range(0.07, 0.11)
				var solta := larga - 0.02
				var a := alto + Vector3(0, 0, z)
				var b := baixo + Vector3(0, 0, z)
				_quad(a, a + Vector3(0, 0, solta), b, b + Vector3(0, 0, solta), normal, c)
				_quad(b, b + Vector3(0, 0, solta), b - normal * 0.1, b - normal * 0.1 + Vector3(0, 0, solta), ao_longo, c.darkened(0.45))
				z += larga
	var madeira := cor.lightened(0.12)
	tora(Vector3(0, cume + 0.05, -fundo - 0.25), Vector3(0, cume + 0.05, fundo + 0.25), 0.15, 0.15, madeira)
	for s: float in [-1.0, 1.0]:
		for lado: float in [-1.0, 1.0]:
			var ao_longo := Vector3(lado * desce.x, desce.y, 0.0)
			var normal := Vector3(lado * -desce.y, desce.x, 0.0)
			var sobe := 0.95 # o que passa do cume e vira o chifre
			var centro := Vector3(0.0, cume, s * (fundo + 0.05 + 0.04 * lado)) + ao_longo * (agua + 0.1 - sobe) / 2.0
			tabua(Transform3D(Basis(ao_longo, normal, ao_longo.cross(normal)), centro), Vector3(agua + 0.1 + sobe, 0.26, 0.07), madeira)
	# Caibros à vista no beiral.
	for i in int(fundo * 2.0 / 0.9):
		for lado: float in [-1.0, 1.0]:
			var ao_longo := Vector3(lado * desce.x, desce.y, 0.0)
			var z := -fundo + 0.5 + i * 0.9
			var beira := Vector3(0.0, cume - 0.2, z) + ao_longo * agua
			tora(beira - ao_longo * 1.3, beira - ao_longo * 0.05, 0.06, 0.06, madeira.darkened(0.15), true, 0.0, 5)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, cor: Color) -> void:
	var larga := a.distance_to(b)
	var alta := a.distance_to(c)
	var vira := _sorte.randf()
	for v in [[a, 0.0, 0.0], [b, larga, 0.0], [c, 0.0, alta], [c, 0.0, alta], [b, larga, 0.0], [d, larga, alta]]:
		_ponto(v[0], normal, Vector2(v[1] * 0.8 + vira, v[2] * 0.5), cor)


## Estaca da paliçada, de 1 m de altura mais a ponta: quem usa estica.
func _estaca() -> void:
	tora(Vector3.ZERO, Vector3(0, 0.9, 0), 0.5, 0.46, Color("86694a"), false, 0.1, 7)


## Trecho de 2 m de guarda-corpo, com o pé na origem.
func _guarda_corpo() -> void:
	var cor := Color("7b5c3d")
	for x: float in [-0.95, 0.95]:
		tora(Vector3(x, -0.1, 0), Vector3(x, 1.12, 0), 0.07, 0.06, cor, true, 0.0, 6)
	for y: float in [0.55, 1.02]:
		tora(Vector3(-1.05, y, 0.03), Vector3(1.05, y + 0.02, 0.03), 0.05, 0.045, sortear_cor(cor), true, 0.0, 6)


## Estrado de 2 m por 2 m com tábuas desiguais; a face de cima fica em y = 0.
func _assoalho() -> void:
	var x := -1.0
	while x < 0.95:
		var larga := minf(_sorte.randf_range(0.2, 0.34), 1.0 - x)
		tabua(Transform3D(Basis(Vector3.UP, _sorte.randf_range(-0.008, 0.008)), Vector3(x + larga / 2.0, -0.04 - _sorte.randf() * 0.012, _sorte.randf_range(-0.03, 0.03))),
			Vector3(larga - 0.025, 0.08, 2.0), sortear_cor(Color("85684a"), 0.16))
		x += larga


func _torre(alto: float) -> void:
	var cor := Color("7d5d3e")
	var pe := 2.1
	var cima := 1.45
	var canto := func(i: int, y: float) -> Vector3:
		var meia := lerpf(pe, cima, y / alto)
		return Vector3(meia * [-1, 1, 1, -1][i], y, meia * [-1, -1, 1, 1][i])
	for i in 4:
		tora(canto.call(i, -0.6), canto.call(i, alto), 0.2, 0.16, sortear_cor(cor))
		var a: Vector3 = canto.call(i, alto)
		tora(a, Vector3(a.x, alto + 2.6, a.z), 0.12, 0.1, sortear_cor(cor))
		var j := (i + 1) % 4
		for faixa in 2:
			var de := alto * (0.08 + 0.44 * faixa)
			var ate := alto * (0.5 + 0.44 * faixa)
			tora(canto.call(i, de), canto.call(j, ate), 0.085, 0.075, sortear_cor(cor), true, 0.0, 6)
			tora(canto.call(j, de), canto.call(i, ate), 0.085, 0.075, sortear_cor(cor), true, 0.0, 6)
			tora(canto.call(i, ate), canto.call(j, ate), 0.1, 0.1, sortear_cor(cor), true, 0.0, 6)
		var b: Vector3 = canto.call(j, alto)
		# Parapeito de meias estacas, mais alto que o piso.
		for k in 9:
			var p := a.lerp(b, (k + 0.5) / 9.0) * Vector3(1.14, 1.0, 1.14)
			tora(p + Vector3(0, -0.35, 0), p + Vector3(0, 1.0 + _sorte.randf() * 0.12, 0), 0.14, 0.13, sortear_cor(cor, 0.14), false, 0.16, 6)
	for k in 12:
		tabua(Transform3D(Basis.IDENTITY, Vector3(-1.65 + k * 0.3, alto, 0.0)), Vector3(0.28, 0.1, 3.5), sortear_cor(cor, 0.15))
	for lado: float in [-0.28, 0.28]:
		tora(Vector3(lado, -0.2, pe + 0.55), Vector3(lado, alto + 0.9, cima + 0.32), 0.05, 0.05, cor, true, 0.0, 5)
	for k in int(alto / 0.38):
		var y := 0.3 + k * 0.38
		var z := lerpf(pe + 0.55, cima + 0.32, (y + 0.2) / (alto + 1.1))
		tora(Vector3(-0.34, y, z), Vector3(0.34, y, z), 0.032, 0.032, cor.lightened(0.15), true, 0.0, 5)


## Osso curvo que afina do primeiro ao último ponto.
func _osso(pontos: Array, grosso: float, fino: float) -> void:
	var curva := Curve3D.new()
	for i in pontos.size():
		var braco: Vector3 = (pontos[mini(i + 1, pontos.size() - 1)] - pontos[maxi(i - 1, 0)]) / 6.0
		curva.add_point(pontos[i], -braco, braco)
	var passos := 16
	for i in passos:
		var t := [float(i) / passos, float(i + 1) / passos]
		var cor := [Color("9c8a63").lerp(Color("e6dbbd"), smoothstep(0.0, 6.0, i)), Color("9c8a63").lerp(Color("e6dbbd"), smoothstep(0.0, 6.0, i + 1))]
		tora(curva.sample_baked(t[0] * curva.get_baked_length()), curva.sample_baked(t[1] * curva.get_baked_length()),
			lerpf(grosso, fino, t[0] * t[0]), lerpf(grosso, fino, t[1] * t[1]), cor[0], false, 0.3 if i == passos - 1 else 0.0, 9, cor[1])


## Crânio de fera com 3 m do cocuruto ao focinho, virado para +Z: anéis ovais ao longo do osso, com
## arcadas e maçãs salientes, órbitas fundas, narinas e dentes.
func _cranio() -> void:
	# z, altura do centro, meia largura, meia altura
	var aneis := [[-1.15, 0.25, 0.05, 0.05], [-1.0, 0.25, 0.55, 0.42], [-0.6, 0.3, 0.86, 0.66], [-0.1, 0.28, 0.95, 0.72], [0.3, 0.15, 0.86, 0.66],
		[0.6, 0.0, 0.64, 0.52], [1.0, -0.14, 0.46, 0.40], [1.45, -0.24, 0.38, 0.32], [1.8, -0.3, 0.34, 0.24], [1.95, -0.32, 0.05, 0.05]]
	var lados := 18
	var osso := Color("e2d6b6")
	var ponto := func(i: int, j: int) -> Vector3:
		var a := TAU * j / lados
		var r: Array = aneis[i]
		var x := sin(a)
		var y := cos(a)
		# Topo aplainado e fundo cavado, como em caveira de porco do mato.
		return Vector3(x * r[2] * (1.0 - 0.18 * maxf(y, 0.0)), r[1] + y * r[3] * (0.9 if y > 0.0 else 0.75), r[0])
	for i in aneis.size() - 1:
		for j in lados:
			var q := [ponto.call(i, j), ponto.call(i, j + 1), ponto.call(i + 1, j), ponto.call(i + 1, j + 1)]
			for k: int in [0, 1, 2, 2, 1, 3]:
				var n: Vector3 = (q[k] - Vector3(0, aneis[i][1], q[k].z)).normalized()
				_ponto(q[k], n, Vector2.ZERO, osso.darkened(0.12 * float(q[k].y < 0.0) + 0.04 * (i % 2)))
	for s: float in [-1.0, 1.0]:
		_bola(Vector3(s * 0.66, 0.22, 0.42), Vector3(0.26, 0.24, 0.24), Color("1c1510"))
		_bola(Vector3(s * 0.17, -0.2, 1.84), Vector3(0.1, 0.13, 0.1), Color("1c1510"))
		tora(Vector3(s * 0.9, 0.42, -0.1), Vector3(s * 0.62, 0.56, 0.62), 0.16, 0.1, osso.lightened(0.1))
		tora(Vector3(s * 0.98, 0.0, -0.3), Vector3(s * 0.62, -0.1, 0.75), 0.13, 0.1, osso)
		for k in 6:
			var z := 0.7 + k * 0.2
			tora(Vector3(s * (0.44 - k * 0.025), -0.36, z), Vector3(s * (0.42 - k * 0.025), -0.56, z), 0.07, 0.05, osso.lightened(0.2), false, 0.08, 6)


func _bola(centro: Vector3, raio: Vector3, cor: Color) -> void:
	for i in 6:
		for j in 10:
			for k in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
				var polo: float = PI * (i + k[0]) / 6.0
				var a: float = TAU * (j + k[1]) / 10.0
				var n := Vector3(sin(polo) * cos(a), cos(polo), sin(polo) * sin(a))
				_ponto(centro + n * raio, n, Vector2.ZERO, cor)
