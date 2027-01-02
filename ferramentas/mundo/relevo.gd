extends RefCounted
## O desenho do terreno de fora: por onde passam estrada, trilhas e riacho, até onde dá para andar
## e a altura de cada ponto. Só `assar.gd` usa; o jogo lê o resultado já calculado.

const PASSO := Mundo.PASSO_TERRENO
const COLUNAS := Mundo.COLUNAS_TERRENO
const LINHAS := Mundo.LINHAS_TERRENO

const LYCAON := Vector2(-27.0, 350.0)
const ARENA := Vector2(0.0, 437.0)
const MIRANTE := Vector2(37.0, 212.0)
const LAGO := Vector2(-76.0, 98.0)
const RAIO_LAGO := Vector2(30.0, 34.0)
const NIVEL_LAGO := -0.9

## A saída para Alvorada: da trilha do fundo até a boca do túnel, rasgada no paredão leste.
const DESFILADEIRO := [Vector2(22, 352), Vector2(34, 357), Vector2(47, 352), Vector2(59, 350), Vector2(70, 355), Vector2(82, 356), Vector2(95, 356)]
const BOCA := Vector2(83.0, 356.0)

const CIDADE := Rect2(-48.0, -60.0, 96.0, 100.0)

const CAMINHOS := [
	# Estrada: portão, ponte, posto da guarda.
	[Vector2(0, 38), Vector2(0, 54), Vector2(7, 74), Vector2(5, 94), Vector2(-3, 112), Vector2(-3, 129), Vector2(1, 145), Vector2(0, 162)],
	# Trilha principal até a clareira do rei.
	[Vector2(0, 162), Vector2(-5, 182), Vector2(6, 202), Vector2(11, 226), Vector2(6, 252), Vector2(7, 276), Vector2(-3, 300), Vector2(-6, 314), Vector2(10, 332), Vector2(22, 352), Vector2(13, 376), Vector2(0, 396), Vector2(0, 416)],
	# Ruína, mirante, acampamento e área de Lycaon.
	[Vector2(6, 202), Vector2(-14, 212), Vector2(-30, 226), Vector2(-38, 236)],
	[Vector2(11, 226), Vector2(24, 226), Vector2(33, 220), Vector2(37, 212)],
	[Vector2(7, 276), Vector2(20, 288), Vector2(33, 298)],
	[Vector2(10, 332), Vector2(-4, 340), Vector2(-14, 346)],
	# Ligação de trás: da ruína ao fundo, sem passar pela trilha principal.
	[Vector2(-38, 244), Vector2(-46, 268), Vector2(-40, 296), Vector2(-22, 308), Vector2(-6, 314)],
	# Caminhos das fazendas e do píer.
	[Vector2(7, 74), Vector2(22, 78), Vector2(38, 82), Vector2(56, 88), Vector2(63, 104)],
	[Vector2(3, 62), Vector2(-14, 64), Vector2(-30, 66), Vector2(-42, 84), Vector2(-45, 96)],
]

## x, z e nível da água, da nascente (penhasco oeste) até o lago.
const RIACHO := [
	Vector3(-78, 287, 2.6), Vector3(-62, 284, 2.4), Vector3(-42, 274, 2.0), Vector3(-16, 262, 1.6),
	Vector3(8, 253, 1.3), Vector3(32, 250, 1.1), Vector3(54, 240, 0.8), Vector3(59, 212, 0.5),
	Vector3(53, 184, 0.2), Vector3(42, 164, 0.0), Vector3(30, 147, -0.2), Vector3(12, 134, -0.4),
	Vector3(-3, 129, -0.5), Vector3(-22, 122, -0.65), Vector3(-38, 112, -0.8), Vector3(-52, 104, -0.9),
]

## Lugares que precisam de chão nivelado: x, z, raio plano, faixa de transição.
const PATAMARES := [
	Vector4(36, 70, 8, 8), Vector4(54, 86, 9, 8), Vector4(63, 110, 6, 8), Vector4(-32, 56, 8, 8),
	Vector4(0, 151, 13, 10), Vector4(-39, 240, 13, 10), Vector4(36, 302, 17, 12), Vector4(-9, 316, 5, 6),
]

var _grande := FastNoiseLite.new()
var _miudo := FastNoiseLite.new()
var _pedra := FastNoiseLite.new()
var _caminhos: Array[PackedVector2Array] = []
var _riacho := PackedVector2Array()
var _nivel_riacho := PackedFloat32Array()
var _alturas_patamar := {}
var _desfiladeiro := suavizar(PackedVector2Array(DESFILADEIRO))

# Uma casa por vértice da grade.
var alturas := PackedFloat32Array()
var alturas_do_sorteio := PackedFloat32Array() # antes de nivelar a área de Lycaon e de abrir o desfiladeiro; ver assar.gd
var d_caminho := PackedFloat32Array()
var d_desfiladeiro := PackedFloat32Array() # à parte de d_caminho, que entra no sorteio das plantas
var d_agua := PackedFloat32Array()
var d_limite := PackedFloat32Array()


func _init() -> void:
	for par in [[_grande, 0.013, 1], [_miudo, 0.05, 2], [_pedra, 0.06, 3]]:
		par[0].seed = par[2]
		par[0].frequency = par[1]
		par[0].fractal_octaves = 3
	for caminho in CAMINHOS:
		_caminhos.append(suavizar(PackedVector2Array(caminho)))
	var plano := PackedVector2Array()
	for p in RIACHO:
		plano.append(Vector2(p.x, p.y))
	_riacho = suavizar(plano)
	for i in _riacho.size():
		var t := float(i) / 8.0
		var k := mini(int(t), RIACHO.size() - 2)
		_nivel_riacho.append(lerpf(RIACHO[k].z, RIACHO[k + 1].z, t - k))
	for p in PATAMARES:
		_alturas_patamar[p] = _natural(p.x, p.y)


## Curva que passa por todos os pontos, com 8 trechos entre cada par.
static func suavizar(pontos: PackedVector2Array) -> PackedVector2Array:
	var saida := PackedVector2Array()
	for i in pontos.size() - 1:
		var antes := pontos[maxi(i - 1, 0)]
		var depois := pontos[mini(i + 2, pontos.size() - 1)]
		for k in 8:
			saida.append(pontos[i].cubic_interpolate(pontos[i + 1], antes, depois, k / 8.0))
	saida.append(pontos[-1])
	return saida


func riacho() -> Array:
	return [_riacho, _nivel_riacho]


static func _perto(p: Vector2, linha: PackedVector2Array) -> Vector2:
	var melhor := 1e9
	var indice := 0
	for i in linha.size() - 1:
		var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, linha[i], linha[i + 1]))
		if d < melhor:
			melhor = d
			indice = i
	return Vector2(sqrt(melhor), indice)


static func _caixa(p: Vector2, centro: Vector2, meio: Vector2, canto: float) -> float:
	var q := (p - centro).abs() - meio + Vector2(canto, canto)
	return q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - canto


static func _unir(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


static func _lago(p: Vector2) -> float:
	return (((p - LAGO) / RAIO_LAGO).length() - 1.0) * RAIO_LAGO.x


## Distância ao meio do desfiladeiro.
func desfiladeiro(p: Vector2) -> float:
	return _perto(p, _desfiladeiro).x


## Negativo onde se anda, positivo dentro do penhasco (fora o desfiladeiro, aberto depois).
func limite(p: Vector2) -> float:
	var d := _caixa(p, Vector2(4, 100), Vector2(74, 60), 14.0)
	d = _unir(d, _lago(p) - 3.0, 10.0)
	d = _unir(d, _caixa(p, Vector2(sin(p.y * 0.025) * 5.0, 274), Vector2(63, 120), 22.0), 14.0)
	d += _miudo.get_noise_2d(p.x * 0.6, p.y * 0.6) * 9.0 * smoothstep(48.0, 70.0, p.y) * (1.0 - smoothstep(375.0, 390.0, p.y))
	d = _unir(d, _caixa(p, Vector2(0, 400), Vector2(8.5, 22), 3.0), 8.0)
	d = _unir(d, p.distance_to(ARENA) - 35.0, 6.0)
	return d


func _natural(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := _grande.get_noise_2d(x, z) * lerpf(2.2, 6.5, smoothstep(140.0, 200.0, z))
	h += _miudo.get_noise_2d(x, z) * 0.5
	h += 8.5 * (1.0 - smoothstep(4.0, 23.0, p.distance_to(MIRANTE)))
	h *= smoothstep(0.0, 26.0, _caixa(p, CIDADE.get_center(), CIDADE.size / 2.0, 0.0))
	h *= smoothstep(28.0, 46.0, p.distance_to(LYCAON))
	h *= smoothstep(36.0, 56.0, p.distance_to(ARENA))
	return h


func _altura(p: Vector2, agua: Vector2, borda: float) -> float:
	if CIDADE.grow(0.01).has_point(p):
		return 0.0
	var h := _natural(p.x, p.y)
	for pat in PATAMARES:
		var d := p.distance_to(Vector2(pat.x, pat.y))
		if d < pat.z + pat.w:
			h = lerpf(_alturas_patamar[pat], h, smoothstep(pat.z, pat.z + pat.w, d))
	# Riacho: margem baixa, leito raso (dá para atravessar a pé).
	var nivel := _nivel_riacho[int(agua.y)]
	h = lerpf(nivel + 0.45, h, smoothstep(4.0, 17.0, agua.x))
	h = lerpf(nivel - 0.5, h, smoothstep(1.0, 4.2, agua.x))
	var lago := _lago(p)
	h = lerpf(NIVEL_LAGO + 0.4, h, smoothstep(2.0, 18.0, lago))
	h = lerpf(-3.0, h, smoothstep(-13.0, 1.5, lago))
	# Penhasco em volta de tudo; atrás da cidade o morro sobe devagar.
	var cidade := _caixa(p, CIDADE.get_center(), CIDADE.size / 2.0, 0.0)
	var topo := 19.0 + _pedra.get_noise_2d(p.x * 0.35, p.y * 0.35) * 9.0
	if p.y < 40.0:
		# Sobe já colado na muralha: qualquer folga vira uma canaleta para trás da cidade.
		var crista := 13.0 * smoothstep(0.0, PASSO, absf(p.x) - 48.0) * smoothstep(22.0, 38.0, p.y)
		return maxf(crista + _pedra.get_noise_2d(p.x, p.y) * 2.0 * minf(crista, 1.0), topo * smoothstep(0.0, 52.0, cidade))
	if borda > 0.0:
		var subida := smoothstep(0.0, 9.0, borda)
		h += topo * subida + _pedra.get_noise_2d(p.x, p.y) * 4.0 * subida + borda * 0.12
		if absf(p.x) > 48.0 and p.y < 60.0:
			h = maxf(h, 13.0 * smoothstep(0.0, 6.0, borda))
	return h


func calcular() -> void:
	for lista in [alturas, d_caminho, d_agua, d_limite, d_desfiladeiro]:
		lista.resize(COLUNAS * LINHAS)
	for j in LINHAS:
		for i in COLUNAS:
			var p := Mundo.INICIO_TERRENO + Vector2(i, j) * PASSO
			var k := j * COLUNAS + i
			var menor := 1e9
			for caminho in _caminhos:
				menor = minf(menor, _perto(p, caminho).x)
			var agua := _perto(p, _riacho)
			var borda := limite(p)
			d_caminho[k] = menor
			d_agua[k] = minf(agua.x, maxf(_lago(p), 0.0))
			d_limite[k] = borda if p.y >= 40.0 else maxf(borda, 1.0)
			alturas[k] = _altura(p, agua, borda)
			d_desfiladeiro[k] = desfiladeiro(p)
	# Lycaon é comprido: a cauda passa dos 32 m da névoa, e o pé do paredão recua para ela caber.
	alturas_do_sorteio = alturas.duplicate()
	for j in LINHAS:
		for i in COLUNAS:
			alturas[j * COLUNAS + i] *= smoothstep(38.0, 46.0, (Mundo.INICIO_TERRENO + Vector2(i, j) * PASSO).distance_to(LYCAON))
	# O fundo do desfiladeiro é o chão que haveria ali sem paredão; as paredes sobem em 3 m.
	for k in alturas.size():
		if d_desfiladeiro[k] < 8.0 and d_limite[k] > 0.0:
			var p := Mundo.INICIO_TERRENO + Vector2(k % COLUNAS, floori(float(k) / COLUNAS)) * PASSO
			var largura := 3.6 + _pedra.get_noise_2d(p.x * 2.0, p.y * 2.0) * 1.6
			largura = maxf(largura, 4.4 * smoothstep(77.0, 81.0, p.x)) # dentro do túnel o piso vai de parede a parede
			alturas[k] = lerpf(minf(_natural(p.x, p.y), alturas[k]), alturas[k], smoothstep(largura, largura + 3.0, d_desfiladeiro[k]))
