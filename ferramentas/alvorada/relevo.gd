extends "res://ferramentas/mundo/relevo.gd"
## O desenho da Floresta da Alvorada e do morro de Secondil: um vale que serpenteia da garganta de
## Firstia (z = -122) até a paliçada (z = 374), subindo de 0 a 18 m. Só `assar.gd` desta pasta usa.

## Clareiras ligadas umas às outras: x, z, raio. A borda do vale é a união delas.
const VALE := {
	"garganta": [Vector3(0, -130, 7), Vector3(0, -88, 8)],
	"portal": [Vector3(0, -88, 8), Vector3(-2, -72, 24)],
	"campina": [Vector3(-2, -72, 24), Vector3(-38, -28, 40)],
	"bosque": [Vector3(-38, -28, 40), Vector3(24, 18, 37)],
	"arvore_oca": [Vector3(24, 18, 37), Vector3(2, 72, 42)],
	"cogumelos": [Vector3(2, 72, 42), Vector3(-66, 104, 30)],
	"forte": [Vector3(24, 18, 37), Vector3(68, 112, 32)],
	"forte_volta": [Vector3(68, 112, 32), Vector3(4, 130, 30)],
	"barranco": [Vector3(2, 72, 42), Vector3(0, 190, 36)],
	"cogumelos_volta": [Vector3(-66, 104, 30), Vector3(-10, 140, 26)],
	"cascata": [Vector3(0, 200, 34), Vector3(-66, 220, 30)],
	"toca": [Vector3(0, 220, 34), Vector3(62, 218, 30)],
	"trilha_alta": [Vector3(0, 190, 36), Vector3(0, 278, 42)],
	"cascata_volta": [Vector3(-66, 220, 30), Vector3(-10, 276, 32)],
	"ante_portas": [Vector3(0, 278, 42), Vector3(0, 352, 38)],
}

const CAMINHOS_ALVORADA := [
	# Trilha principal: garganta, campina, árvore oca, ponte do barranco, portão.
	[Vector2(0, -128), Vector2(0, -92), Vector2(-4, -72), Vector2(-20, -50), Vector2(-26, -22), Vector2(-8, 2), Vector2(18, 20), Vector2(24, 44), Vector2(8, 66), Vector2(-5, 96), Vector2(3, 126), Vector2(0, 148), Vector2(0, 184), Vector2(-8, 206), Vector2(5, 236), Vector2(-2, 266), Vector2(5, 300), Vector2(0, 334), Vector2(0, 374)],
	# Roda de cogumelos, a oeste, e a volta para a ponte.
	[Vector2(8, 66), Vector2(-20, 76), Vector2(-46, 92), Vector2(-62, 106), Vector2(-52, 128), Vector2(-26, 138), Vector2(3, 126)],
	# Forte dos barretes vermelhos, a leste.
	[Vector2(24, 44), Vector2(42, 66), Vector2(56, 88), Vector2(64, 104)],
	[Vector2(58, 122), Vector2(36, 134), Vector2(3, 126)],
	# Cascata e de volta à trilha alta.
	[Vector2(-8, 206), Vector2(-32, 208), Vector2(-58, 216), Vector2(-54, 240), Vector2(-28, 258), Vector2(-2, 266)],
	# Toca do tigre.
	[Vector2(5, 236), Vector2(26, 228), Vector2(48, 218)],
	# Beira do lago.
	[Vector2(-26, -22), Vector2(-44, -18), Vector2(-52, -12)],
	# Ruas de Secondil.
	[Vector2(0, 374), Vector2(0, 394), Vector2(0, 412), Vector2(0, 428), Vector2(0, 446), Vector2(0, 462)],
	[Vector2(-42, 398), Vector2(-22, 394), Vector2(0, 394), Vector2(22, 394), Vector2(42, 399)],
	[Vector2(-46, 429), Vector2(-22, 428), Vector2(0, 428), Vector2(22, 428), Vector2(46, 430)],
	[Vector2(-28, 460), Vector2(0, 459), Vector2(28, 460)],
]

## Paliçada, a partir do lado leste do portão e em volta da cidade.
const PALICADA := [
	Vector2(5, 374), Vector2(27, 377), Vector2(46, 389), Vector2(56, 410), Vector2(56, 438), Vector2(45, 461), Vector2(23, 475),
	Vector2(-23, 475), Vector2(-45, 461), Vector2(-56, 438), Vector2(-56, 410), Vector2(-46, 389), Vector2(-27, 377), Vector2(-5, 374),
]
const PRACA := Vector2(0, 428)
const RAIO_PRACA := 11.0
## Altura dos três patamares da cidade, e as faixas de z em que um sobe ao outro.
const PATAMAR_BAIXO := 12.0
const PATAMAR_MEIO := 15.0
const PATAMAR_ALTO := 18.0
const DEGRAUS := [Vector2(408, 410), Vector2(444, 446)] # fora da rua: arrimo de toras, montado por secondil.gd
const RAMPAS := [Vector2(399, 415), Vector2(438, 454)] # na rua principal: 3 m em 16 m

const LAGOA := Vector2(-64, -36)
const RAIO_LAGOA := Vector2(19, 15)
const NIVEL_LAGOA := -0.6
## x, z e nível da água: cascata a nordeste, barranco, mata do oeste, lagoa da campina.
const CORREGO := [
	Vector3(-112, 236, 9.2), Vector3(-94, 234, 8.8), Vector3(-76, 226, 8.0), Vector3(-66, 206, 7.4), Vector3(-50, 190, 6.6),
	Vector3(-26, 174, 5.2), Vector3(0, 166, 4.0), Vector3(28, 168, 3.6), Vector3(46, 178, 3.4),
]
const CORREGO_BAIXO := [Vector3(-118, 10, 2.6), Vector3(-96, 2, 2.0), Vector3(-78, -6, 0.6), Vector3(-66, -22, -0.5), Vector3(-64, -32, -0.6)]
const POCO := Vector2(-68, 224) # a cascata cai aqui

## O portal por onde se chega de Firstia, e onde o túnel dele acaba.
const BOCA_DE_FIRSTIA := Vector2(0.0, -113.5)
const FUNDO_DO_TUNEL := -121.5

## Altura do fundo do vale ao longo de z.
const PERFIL := [
	Vector2(-130, 8.5), Vector2(-96, 8.0), Vector2(-70, 5.5), Vector2(-34, 1.4), Vector2(4, 2.2), Vector2(60, 5.0), Vector2(120, 8.0),
	Vector2(190, 9.0), Vector2(240, 11.0), Vector2(300, 9.8), Vector2(350, 10.4), Vector2(374, 12.0), Vector2(510, 18.0),
]
## Chão nivelado: x, z, raio plano, transição, altura somada ao que havia.
const PLANOS := [
	[Vector4(68, 112, 15, 22), 3.0], [Vector4(-66, 104, 10, 8), 0.0], [Vector4(0, 72, 11, 9), 0.0], [Vector4(62, 218, 12, 9), 1.5],
	[Vector4(0, 278, 14, 10), 0.0], [Vector4(-24, 296, 6, 6), 2.5], [Vector4(-30, 44, 7, 8), 3.5], [Vector4(-4, -72, 8, 8), 0.0],
]

var d_cidade := PackedFloat32Array()
var _corrego := []
var _corrego_baixo := []


func _init() -> void:
	super()
	_caminhos.clear()
	for caminho in CAMINHOS_ALVORADA:
		_caminhos.append(suavizar(PackedVector2Array(caminho)))
	_corrego = _leito(CORREGO)
	_corrego_baixo = _leito(CORREGO_BAIXO)
	_alturas_patamar.clear()
	for plano in PLANOS:
		_alturas_patamar[plano] = _natural(plano[0].x, plano[0].y) + plano[1]


static func _leito(pontos: Array) -> Array:
	var plano := PackedVector2Array()
	for p in pontos:
		plano.append(Vector2(p.x, p.y))
	var linha := suavizar(plano)
	var niveis := PackedFloat32Array()
	for i in linha.size():
		var t := i / 8.0
		var k := mini(int(t), pontos.size() - 2)
		niveis.append(lerpf(pontos[k].z, pontos[k + 1].z, t - k))
	return [linha, niveis]


func corregos() -> Array:
	return [_corrego, _corrego_baixo]


static func perfil(z: float) -> float:
	for i in PERFIL.size() - 1:
		if z < PERFIL[i + 1].x:
			return lerpf(PERFIL[i].y, PERFIL[i + 1].y, smoothstep(PERFIL[i].x, PERFIL[i + 1].x, z))
	return PERFIL[-1].y


## Negativo dentro da paliçada.
static func cidade(p: Vector2) -> float:
	var perto := 1e9
	for i in PALICADA.size():
		perto = minf(perto, p.distance_to(Geometry2D.get_closest_point_to_segment(p, PALICADA[i], PALICADA[(i + 1) % PALICADA.size()])))
	return -perto if Geometry2D.is_point_in_polygon(p, PackedVector2Array(PALICADA)) else perto


static func altura_da_cidade(p: Vector2) -> float:
	var rua := 1.0 - smoothstep(3.5, 5.5, absf(p.x))
	var h := PATAMAR_BAIXO
	for i in 2:
		h += 3.0 * lerpf(smoothstep(DEGRAUS[i].x, DEGRAUS[i].y, p.y), clampf((p.y - RAMPAS[i].x) / (RAMPAS[i].y - RAMPAS[i].x), 0.0, 1.0), rua)
	return h


func _lagoa(p: Vector2) -> float:
	return (((p - LAGOA) / RAIO_LAGOA).length() - 1.0) * RAIO_LAGOA.x + _miudo.get_noise_2d(p.x * 1.3, p.y * 1.3) * 7.0


func limite(p: Vector2) -> float:
	var d := 1e9
	for nome in VALE:
		var a: Vector3 = VALE[nome][0]
		var b: Vector3 = VALE[nome][1]
		var de := Vector2(a.x, a.y)
		var ate := Vector2(b.x, b.y)
		var t := clampf((p - de).dot(ate - de) / (ate - de).length_squared(), 0.0, 1.0)
		d = _unir(d, p.distance_to(de.lerp(ate, t)) - lerpf(a.z, b.z, t), 12.0)
	d += _miudo.get_noise_2d(p.x * 0.6, p.y * 0.6) * 10.0 * smoothstep(-92.0, -70.0, p.y) * (1.0 - smoothstep(335.0, 360.0, p.y))
	# Atrás do túnel que vem de Firstia, a serra fecha a garganta.
	return maxf(_unir(d, cidade(p) - 5.0, 8.0), FUNDO_DO_TUNEL - p.y)


func _natural(x: float, z: float) -> float:
	var h := perfil(z)
	var solto := smoothstep(-96.0, -70.0, z) * (1.0 - smoothstep(330.0, 366.0, z))
	h += (_grande.get_noise_2d(x * 1.5, z * 1.5) * 6.0 + _miudo.get_noise_2d(x, z) * 0.8) * solto
	return h


func _altura_em(p: Vector2, agua: Array, borda: float, dentro: float) -> float:
	var h := _natural(p.x, p.y)
	for plano in PLANOS:
		var v: Vector4 = plano[0]
		var d := p.distance_to(Vector2(v.x, v.y))
		if d < v.z + v.w:
			h = lerpf(_alturas_patamar[plano], h, smoothstep(v.z, v.z + v.w, d))
	# A campina é uma bacia: dali se vê a mata subir para todos os lados.
	h = lerpf(0.5, h, smoothstep(16.0, 44.0, p.distance_to(Vector2(-44, -30))))
	for a in agua: # [distância, nível, largura da margem]
		h = lerpf(a[1] + 0.45, h, smoothstep(4.0, a[2], a[0]))
		h = lerpf(a[1] - 0.5, h, smoothstep(1.0, 4.2, a[0]))
	var lago := _lagoa(p)
	h = lerpf(NIVEL_LAGOA + 0.35, h, smoothstep(1.5, 14.0, lago))
	h = lerpf(NIVEL_LAGOA - 1.3, h, smoothstep(-8.0, 1.5, lago))
	var poco := p.distance_to(POCO)
	h = lerpf(7.9 - 1.1, h, smoothstep(3.0, 9.0, poco))
	h = lerpf(altura_da_cidade(p), h, smoothstep(0.0, 14.0, dentro))
	# Fosso de estacas diante da paliçada, menos na rua do portão.
	if p.y < 392.0 and dentro > 0.0:
		h -= 2.2 * (1.0 - smoothstep(1.5, 4.0, absf(dentro - 6.0))) * smoothstep(4.0, 7.0, absf(p.x))
	if borda > 0.0:
		var topo := 20.0 + _pedra.get_noise_2d(p.x * 0.35, p.y * 0.35) * 10.0
		# Dois lances de rocha com uma prateleira no meio, onde crescem árvores.
		var lance := 0.42 + _grande.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.35
		var recuo := 9.5 + _miudo.get_noise_2d(p.x * 0.8, p.y * 0.8) * 5.0
		var subida := lance * smoothstep(0.0, 4.5, borda) + (1.0 - lance) * smoothstep(recuo, recuo + 5.5, borda)
		h += topo * subida + _pedra.get_noise_2d(p.x, p.y) * 4.0 * subida + borda * 0.14
	return h


func calcular() -> void:
	for lista in [alturas, d_caminho, d_agua, d_limite, d_cidade]:
		lista.resize(COLUNAS * LINHAS)
	for j in LINHAS:
		for i in COLUNAS:
			var p := Mundo.INICIO_TERRENO + Vector2(i, j) * PASSO
			var k := j * COLUNAS + i
			var menor := maxf(p.distance_to(PRACA) - RAIO_PRACA, 0.0)
			for caminho in _caminhos:
				menor = minf(menor, _perto(p, caminho).x)
			var agua := []
			var molhado := maxf(_lagoa(p) + 1.4, 0.0) # margem de capim, com pouco barro
			for par in [[_corrego, 11.0], [_corrego_baixo, 15.0]]:
				var perto := _perto(p, par[0][0])
				agua.append([perto.x, par[0][1][int(perto.y)], par[1]])
				molhado = minf(molhado, perto.x)
			molhado = minf(molhado, maxf(p.distance_to(POCO) - 6.0, 0.0))
			var borda := limite(p)
			var dentro := cidade(p)
			d_caminho[k] = maxf(menor, (FUNDO_DO_TUNEL - p.y) * 2.0)
			d_agua[k] = molhado
			d_limite[k] = borda
			d_cidade[k] = dentro
			alturas[k] = _altura_em(p, agua, borda, dentro)
	alturas_do_sorteio = alturas
