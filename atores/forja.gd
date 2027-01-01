class_name Forja
extends RefCounted
## Modelos das armas feitos por código, um por nível (1 a 3): lâminas gêmeas, espada longa, machado,
## lança, manoplas, cajado e flecha. Lâmina e haste ao longo de +Y, com o cabo na origem. O arco tem arquivo próprio,
## porque se dobra (ver `arco.gd`).

## Por nível: metal do corpo, fio, enfeite, couro do cabo e a luz das runas (preta: sem luz).
const CORES := [
	{"corpo": Color(0.55, 0.36, 0.20), "fio": Color(0.86, 0.66, 0.42), "enfeite": Color(0.42, 0.27, 0.15), "couro": Color(0.28, 0.17, 0.11), "luz": Color.BLACK},
	{"corpo": Color(0.42, 0.48, 0.56), "fio": Color(0.88, 0.93, 0.97), "enfeite": Color(0.80, 0.62, 0.28), "couro": Color(0.16, 0.24, 0.40), "luz": Color.BLACK},
	{"corpo": Color(0.13, 0.13, 0.19), "fio": Color(0.72, 0.76, 0.86), "enfeite": Color(0.88, 0.70, 0.32), "couro": Color(0.34, 0.08, 0.12), "luz": Color(0.30, 0.85, 1.0)},
]
const LUZ_CAJADO := [Color(0.45, 0.95, 0.65), Color(0.35, 0.70, 1.0), Color(0.80, 0.45, 1.0)]


## Sabre curto de um gume só, que curva para trás. Os dentes do dorso crescem com o nível.
static func sabre(nivel: int) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var raiz := Node3D.new()
	var comprimento: float = [0.58, 0.64, 0.70][nivel - 1]
	var perfil := []
	for i in 10:
		var t := i / 9.0
		var curva := -0.13 * t * t # a ponta foge do fio
		var meia := (0.032 + 0.018 * sin(PI * minf(t * 1.1, 1.0))) * (1.0 - pow(maxf(t - 0.55, 0.0) / 0.45, 2.0))
		perfil.append([0.06 + comprimento * t, curva + maxf(meia, 0.0), curva - maxf(meia, 0.0) * 0.75, 0.011 * (1.0 - t * 0.6)])
	_lamina(raiz, perfil, cores, 0.5, 0.0)
	if nivel >= 2:
		for i in nivel + 1: # dentes do dorso
			var y := 0.17 + 0.075 * i
			_lasca(raiz, Vector3(-0.024 - 0.13 * pow((y - 0.06) / comprimento, 2.0), y, 0.0), Vector3(-0.045, 0.045, 0.0), 0.024, cores.corpo)
	_cabo(raiz, 0.16, 0.017, cores)
	# Guarda em gancho, que protege os dedos do lado do fio.
	_tubo(raiz, [Vector3(-0.055, 0.075, 0.0), Vector3(0.0, 0.045, 0.0), Vector3(0.075, 0.03, 0.0), Vector3(0.085, -0.06, 0.0)], [0.007, 0.014, 0.011, 0.004], cores.enfeite)
	return raiz


## Espada de duas mãos: lâmina larga com canaleta, guarda em asas e cabo comprido.
static func montante(nivel: int) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var raiz := Node3D.new()
	var comprimento: float = [1.22, 1.30, 1.38][nivel - 1]
	var largura: float = [0.076, 0.088, 0.108][nivel - 1]
	var perfil := []
	for i in 14:
		var t := i / 13.0
		var meia := largura * (1.0 - 0.18 * t)
		if nivel >= 2 and t < 0.16: # estreita acima da guarda, onde a outra mão pega
			meia *= lerpf(0.55, 1.0, smoothstep(0.08, 0.16, t))
		if nivel == 3: # dois recortes dão a silhueta de chama
			meia *= 1.0 - 0.16 * exp(-pow((t - 0.42) * 16.0, 2.0)) - 0.13 * exp(-pow((t - 0.68) * 16.0, 2.0))
		meia *= 1.0 - smoothstep(0.86, 1.0, t)
		perfil.append([0.10 + comprimento * t, meia, -meia, 0.017 * (1.0 - t * 0.5)])
	_lamina(raiz, perfil, cores, 0.62, 0.20)
	_cabo(raiz, 0.34, 0.019, cores)
	for lado: float in [-1.0, 1.0]:
		var abre: float = [0.15, 0.19, 0.23][nivel - 1] * lado
		_tubo(raiz, [Vector3(0.0, 0.085, 0.0), Vector3(abre * 0.5, 0.075, 0.0), Vector3(abre * 0.85, 0.10, 0.0), Vector3(abre, 0.17 if nivel > 1 else 0.11, 0.0)], [0.026, 0.020, 0.014, 0.002 if nivel > 1 else 0.012], cores.enfeite)
		if nivel == 3: # segunda asa, menor, para baixo
			_tubo(raiz, [Vector3(0.0, 0.07, 0.0), Vector3(abre * 0.35, 0.045, 0.0), Vector3(abre * 0.55, 0.0, 0.0)], [0.018, 0.012, 0.001], cores.enfeite)
	_pedra(raiz, Vector3(0.0, 0.085, 0.0), Vector3(0.022, 0.030, 0.032), cores.luz if nivel == 3 else cores.fio, nivel == 3)
	return raiz


## Machado de duas mãos: haste longa e cabeça em meia-lua. No nível 3 são duas luas.
static func machado(nivel: int) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var raiz := Node3D.new()
	var topo: float = [0.84, 0.90, 0.96][nivel - 1]
	_tubo(raiz, [Vector3(0.0, -0.42, 0.0), Vector3(0.012, 0.10, 0.0), Vector3(-0.006, 0.55, 0.0), Vector3(0.0, topo + 0.06, 0.0)], [0.020, 0.017, 0.018, 0.021], Color(cores.couro).lerp(Color(0.32, 0.21, 0.14), 0.6))
	for i in 9: # couro onde as duas mãos pegam
		_aro(raiz, Vector3(0.006, -0.30 + 0.045 * i, 0.0), Vector2(0.024, 0.024), 0.034, Color(cores.couro).lightened(0.12 * (i % 2)), 0.12, Vector3.UP)
	_pedra(raiz, Vector3(0.0, -0.44, 0.0), Vector3(0.032, 0.036, 0.032), cores.enfeite, false)
	_lua(raiz, topo - 0.10, 1.0, [0.27, 0.32, 0.31][nivel - 1], [0.19, 0.23, 0.25][nivel - 1], cores)
	if nivel == 3:
		_lua(raiz, topo - 0.10, -1.0, 0.24, 0.19, cores)
	else: # contrapeso em bico
		_lasca(raiz, Vector3(-0.02, topo - 0.10, 0.0), Vector3(-0.15 - 0.03 * nivel, -0.02, 0.0), 0.085, cores.corpo)
	for y: float in [topo - 0.17, topo - 0.03]: # cintas que prendem a cabeça
		_aro(raiz, Vector3(0.0, y, 0.0), Vector2(0.034, 0.030), 0.034, cores.enfeite, 0.0, Vector3.UP)
	if nivel >= 2:
		_lasca(raiz, Vector3(0.0, topo + 0.04, 0.0), Vector3(0.0, 0.17, 0.0), 0.05, cores.fio, PI / 2.0)
	_pedra(raiz, Vector3(0.0, topo - 0.10, 0.0), Vector3(0.036, 0.046, 0.038), cores.luz if nivel == 3 else cores.enfeite, nivel == 3)
	return raiz


## Cabeça de machado: nasce estreita na haste (x = 0, à altura `y`) e abre até o fio curvo.
static func _lua(raiz: Node3D, y: float, lado: float, fora: float, meia_altura: float, cores: Dictionary) -> void:
	var corpo := SurfaceTool.new()
	var fio := SurfaceTool.new()
	var risco := SurfaceTool.new()
	for st: SurfaceTool in [corpo, fio, risco]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
	var n := 12
	for i in n:
		for face: float in [1.0, -1.0]:
			var a := _raio_da_lua(-1.0 + 2.0 * i / n, y, lado, fora, meia_altura, face)
			var b := _raio_da_lua(-1.0 + 2.0 * (i + 1) / n, y, lado, fora, meia_altura, face)
			for k in a.size() - 1:
				_quadro([corpo, risco, corpo, fio][k], a[k], a[k + 1], b[k + 1], b[k], face * lado < 0.0)
	var acesa: bool = cores.luz != Color.BLACK
	_peca(raiz, _fechar(corpo), cores.corpo, false, true)
	_peca(raiz, _fechar(fio), cores.fio, false, true)
	_peca(raiz, _fechar(risco), cores.luz if acesa else Color(cores.enfeite), acesa, true)


static func _raio_da_lua(t: float, y: float, lado: float, fora: float, meia_altura: float, face: float) -> Array[Vector3]:
	var raiz_ := Vector3(0.015 * lado, y + 0.055 * t, 0.022 * face)
	# As pontas da lua passam da altura da haste e voltam um pouco para ela.
	var ponta_ := Vector3(fora * (1.0 - 0.34 * t * t) * lado, y + meia_altura * (t + 0.10 * t * t * t), 0.0)
	var pontos: Array[Vector3] = [raiz_]
	for passo: Array in [[0.50, 0.018], [0.58, 0.018], [0.80, 0.014]]:
		var p := raiz_.lerp(ponta_, passo[0])
		p.y = y + lerpf(0.055 * t, ponta_.y - y, pow(passo[0], 1.7))
		p.z = float(passo[1]) * face
		pontos.append(p)
	pontos.append(ponta_)
	return pontos


## Lança: haste comprida, folha larga com duas asas e um pano preso embaixo da folha.
static func lanca(nivel: int) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var raiz := Node3D.new()
	var haste := Color(0.34, 0.23, 0.15) if nivel == 1 else Color(cores.couro).darkened(0.25)
	_tubo(raiz, [Vector3(0.0, -0.80, 0.0), Vector3(0.0, 0.10, 0.0), Vector3(0.0, 0.98, 0.0)], [0.014, 0.017, 0.015], haste)
	for i in 8:
		_aro(raiz, Vector3(0.0, -0.44 + 0.07 * i, 0.0), Vector2(0.022, 0.022), 0.045, Color(cores.couro).lightened(0.12 * (i % 2)), 0.0, Vector3.UP)
	_lasca(raiz, Vector3(0.0, -0.78, 0.0), Vector3(0.0, -0.13, 0.0), 0.042, cores.enfeite)
	var comprimento: float = [0.36, 0.42, 0.50][nivel - 1]
	var perfil := []
	for i in 11:
		var t := i / 10.0
		var meia: float = [0.040, 0.046, 0.050][nivel - 1] * (0.45 + 0.55 * sin(PI * minf(t * 2.0 + 0.1, 0.5))) * (1.0 - smoothstep(0.42, 1.0, t))
		if nivel == 3: # cintura no meio da folha
			meia *= 1.0 - 0.28 * exp(-pow((t - 0.36) * 11.0, 2.0))
		perfil.append([1.0 + comprimento * t, meia, -meia, 0.014 * (1.0 - t * 0.6)])
	_lamina(raiz, perfil, cores, 0.55, 0.20 if nivel > 1 else 0.0)
	_aro(raiz, Vector3(0.0, 0.97, 0.0), Vector2(0.026, 0.026), 0.07, cores.enfeite, 0.0, Vector3.UP)
	if nivel >= 2: # asas que seguram quem foi espetado
		for lado: float in [-1.0, 1.0]:
			_tubo(raiz, [Vector3(0.0, 0.98, 0.0), Vector3(0.075 * lado, 0.99, 0.0), Vector3((0.11 + 0.02 * nivel) * lado, 1.07 + 0.02 * nivel, 0.0)], [0.016, 0.013, 0.001], cores.enfeite)
	var pano := Color(0.74, 0.18, 0.16) if nivel != 2 else Color(0.20, 0.34, 0.62)
	for i in 3: # fitas
		var giro := TAU * i / 3.0
		var fora := Vector3.RIGHT.rotated(Vector3.UP, giro)
		_peca(raiz, Malhas.tubo([Vector3(0.0, 0.93, 0.0) + fora * 0.016, Vector3(0.0, 0.86, 0.0) + fora * 0.055, Vector3(0.0, 0.76, 0.0) + fora * 0.050, Vector3(0.0, 0.68, 0.0) + fora * 0.075], [Vector2(0.016, 0.004), Vector2(0.021, 0.004), Vector2(0.018, 0.004), Vector2(0.004, 0.002)], fora.cross(Vector3.UP)), pano.lightened(0.08 * i), false, true)
	if nivel == 3:
		_pedra(raiz, Vector3(0.0, 1.0, 0.0), Vector3(0.022, 0.030, 0.026), cores.luz, true)
	return raiz


## Manopla da mão `lado` (1 direita, -1 esquerda), em coordenadas do osso da mão: os dedos vão para
## X * lado e o polegar para -Z. Nível 1 são faixas de pano; depois, placas de metal.
static func manopla(nivel: int, lado: float) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var raiz := Node3D.new()
	var pano := Color(0.78, 0.20, 0.17) if nivel == 1 else Color(cores.couro)
	for i in 7: # faixas enroladas no antebraço e na palma, uma por cima da outra
		var x := -0.145 + 0.026 * i
		var raio := lerpf(0.048, 0.037, i / 6.0)
		_aro(raiz, Vector3(x * lado, -0.002, 0.0), Vector2(raio, raio * 0.94), 0.014, pano.lightened(0.10 * (i % 2)), 0.22 * lado * (1.0 if i % 2 else -1.0))
	_aro(raiz, Vector3(0.045 * lado, -0.004, 0.0), Vector2(0.047, 0.031), 0.017, pano, 0.0)
	_aro(raiz, Vector3(0.072 * lado, -0.006, 0.0), Vector2(0.048, 0.031), 0.015, pano.lightened(0.10), 0.0)
	if nivel == 1:
		_tubo(raiz, [Vector3(-0.15 * lado, -0.03, 0.03), Vector3(-0.19 * lado, -0.07, 0.05), Vector3(-0.20 * lado, -0.13, 0.05)], [0.010, 0.014, 0.004], pano) # ponta solta
		return raiz
	# Placa do dorso da mão, escamas do antebraço e pontas nos nós dos dedos.
	_chapa(raiz, Vector3(0.045 * lado, 0.032, 0.0), Vector3(0.088, 0.020, 0.084), cores.corpo)
	_chapa(raiz, Vector3(0.045 * lado, 0.043, 0.0), Vector3(0.050, 0.012, 0.050), cores.enfeite)
	for i in 3:
		_chapa(raiz, Vector3((-0.03 - 0.045 * i) * lado, 0.040 + 0.006 * i, 0.0), Vector3(0.058, 0.018, 0.070 + 0.010 * i), cores.fio if i == 1 else cores.corpo)
	for i in 4:
		var onde := Vector3(0.098 * lado, 0.020, -0.033 + 0.022 * i)
		if nivel == 2:
			_chapa(raiz, onde, Vector3(0.030, 0.028, 0.019), cores.fio)
		else:
			_lasca(raiz, onde, Vector3(0.062 * lado, 0.016, 0.0), 0.021, cores.fio)
	if nivel == 3:
		_lasca(raiz, Vector3(-0.12 * lado, 0.055, 0.0), Vector3(-0.11 * lado, 0.06, 0.0), 0.05, cores.enfeite)
		_pedra(raiz, Vector3(0.045 * lado, 0.053, 0.0), Vector3(0.016, 0.010, 0.016), cores.luz, true)
	return raiz


## Cajado com garras em volta de um cristal aceso. `ponta()` é o meio do cristal.
static func cajado(nivel: int) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var luz: Color = LUZ_CAJADO[nivel - 1]
	var raiz := Node3D.new()
	var madeira: Color = [Color(0.36, 0.23, 0.14), Color(0.22, 0.17, 0.20), Color(0.15, 0.12, 0.20)][nivel - 1]
	var torto := 0.022 if nivel == 1 else 0.006
	_tubo(raiz, [Vector3(0.0, -0.90, 0.0), Vector3(torto, -0.45, 0.0), Vector3(-torto, 0.10, torto), Vector3(torto, 0.50, 0.0), Vector3(0.0, 0.74, 0.0)], [0.012, 0.017, 0.018, 0.018, 0.024], madeira)
	_aro(raiz, Vector3(0.0, 0.70, 0.0), Vector2(0.034, 0.034), 0.030, cores.enfeite, 0.0, Vector3.UP)
	_aro(raiz, Vector3(0.0, 0.10, 0.0), Vector2(0.026, 0.026), 0.12, cores.couro, 0.0, Vector3.UP)
	_aro(raiz, Vector3(0.0, -0.84, 0.0), Vector2(0.022, 0.022), 0.07, cores.enfeite, 0.0, Vector3.UP)
	var meio := Vector3.UP * ponta(nivel)
	var garras: int = [3, 4, 5][nivel - 1]
	for i in garras:
		var fora := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / garras)
		var abre: float = [0.085, 0.10, 0.12][nivel - 1]
		_tubo(raiz, [Vector3(0.0, 0.72, 0.0) + fora * 0.018, Vector3(0.0, 0.79, 0.0) + fora * abre, Vector3(0.0, meio.y + 0.03, 0.0) + fora * abre * 1.05, Vector3(0.0, meio.y + 0.13, 0.0) + fora * abre * 0.45], [0.015, 0.014, 0.010, 0.001], madeira if nivel == 1 else cores.enfeite)
	_pedra(raiz, meio, Vector3(0.042, 0.085, 0.042) * (1.0 + 0.12 * (nivel - 1)), luz, true)
	if nivel == 3: # lascas soltas em roda do cristal
		for i in 3:
			var onde := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.5) / 3.0) * 0.17
			_pedra(raiz, meio + onde + Vector3.UP * 0.05 * (i - 1), Vector3(0.014, 0.034, 0.014), luz, true)
	return raiz


static func ponta(nivel: int) -> float:
	return [0.88, 0.89, 0.91][nivel - 1]


## Flecha com a ponta na origem, apontada para -Z.
static func flecha(nivel: int) -> Node3D:
	var cores: Dictionary = CORES[nivel - 1]
	var raiz := Node3D.new()
	_tubo(raiz, [Vector3(0.0, 0.0, -0.05), Vector3(0.0, 0.0, 0.40), Vector3(0.0, 0.0, 0.80)], [0.007, 0.007, 0.007], Color(0.50, 0.36, 0.22))
	for giro: float in [0.0, PI / 2.0]:
		_lasca(raiz, Vector3(0.0, 0.0, 0.045), Vector3(0.0, 0.0, -0.11), 0.040, cores.fio, giro)
	for i in 3:
		var fora := Vector3.UP.rotated(Vector3.BACK, TAU * i / 3.0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: Vector3 in [Vector3(0.0, 0.0, 0.62), Vector3(0.0, 0.0, 0.78), Vector3(0.0, 0.0, 0.80) + fora * 0.038, Vector3(0.0, 0.0, 0.62), Vector3(0.0, 0.0, 0.80) + fora * 0.038, Vector3(0.0, 0.0, 0.67) + fora * 0.034]:
			st.add_vertex(v)
		st.generate_normals()
		_peca(raiz, st.commit(), Color(0.80, 0.22, 0.18) if i == 0 else Color(0.92, 0.90, 0.84), false, true)
	return raiz


## Estações de baixo para cima: [y, x do fio, x do dorso, meia espessura]. Os chanfros pegam a luz e o
## miolo fica na cor do metal; `canaleta` afunda uma faixa no meio, que nas armas raras é acesa.
static func _lamina(raiz: Node3D, perfil: Array, cores: Dictionary, miolo: float, canaleta: float) -> void:
	var corpo := SurfaceTool.new()
	var fio := SurfaceTool.new()
	var runa := SurfaceTool.new()
	for st: SurfaceTool in [corpo, fio, runa]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
	for i in perfil.size() - 1:
		for face: float in [1.0, -1.0]:
			var a := _secao(perfil[i], miolo, canaleta, face)
			var b := _secao(perfil[i + 1], miolo, canaleta, face)
			for k in a.size() - 1:
				var st: SurfaceTool = fio if k == 0 or k == a.size() - 2 else (runa if k == 2 and i > 1 and i < perfil.size() * 0.7 else corpo)
				_quadro(st, a[k], a[k + 1], b[k + 1], b[k], face > 0.0)
	var acesa: bool = cores.luz != Color.BLACK
	_peca(raiz, _fechar(corpo), cores.corpo)
	_peca(raiz, _fechar(fio), cores.fio)
	if canaleta > 0.0:
		_peca(raiz, _fechar(runa), cores.luz if acesa else Color(cores.corpo).darkened(0.35), acesa)


static func _secao(linha: Array, miolo: float, canaleta: float, face: float) -> Array[Vector3]:
	var y: float = linha[0]
	var meio: float = (linha[1] + linha[2]) / 2.0
	var meia: float = (linha[1] - linha[2]) / 2.0
	var z: float = float(linha[3]) * face
	var pontos: Array[Vector3] = [Vector3(linha[1], y, 0.0), Vector3(meio + meia * miolo, y, z)]
	if canaleta > 0.0:
		pontos.append_array([Vector3(meio + meia * canaleta, y, z * 0.75), Vector3(meio - meia * canaleta, y, z * 0.75)])
	pontos.append_array([Vector3(meio - meia * miolo, y, z), Vector3(linha[2], y, 0.0)])
	return pontos


static func _quadro(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, direto: bool) -> void:
	for v: Vector3 in ([a, b, c, a, c, d] if direto else [a, c, b, a, d, c]):
		st.add_vertex(v)


static func _fechar(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


## Cabo enrolado em couro, com anéis e um pomo. `comprimento` desce a partir da guarda.
static func _cabo(raiz: Node3D, comprimento: float, raio: float, cores: Dictionary) -> void:
	var baixo := 0.05 - comprimento
	_tubo(raiz, [Vector3(0.0, 0.07, 0.0), Vector3(0.0, baixo, 0.0)], [raio, raio * 0.9], cores.couro)
	var voltas := int(comprimento / 0.032)
	for i in voltas:
		_aro(raiz, Vector3(0.0, baixo + comprimento * (i + 0.5) / voltas, 0.0), Vector2.ONE * raio * 1.12, 0.010, Color(cores.couro).lightened(0.18), 0.25, Vector3.UP)
	_pedra(raiz, Vector3(0.0, baixo - 0.012, 0.0), Vector3.ONE * raio * 1.6, cores.enfeite, false)


static func _tubo(raiz: Node3D, pontos: Array, raios: Array, cor: Color) -> void:
	var ovais := raios.map(func(r: float) -> Vector2: return Vector2(r, r))
	var lateral := Vector3.BACK if absf((pontos[-1] - pontos[0]).normalized().z) < 0.9 else Vector3.RIGHT
	_peca(raiz, Malhas.tubo(pontos, ovais, lateral), cor)


## Faixa em volta de um eixo (X se não for dito), um pouco tombada por `torto`.
static func _aro(raiz: Node3D, onde: Vector3, raio: Vector2, largura: float, cor: Color, torto: float, eixo := Vector3.RIGHT) -> void:
	var tubo := CylinderMesh.new()
	tubo.top_radius = 1.0
	tubo.bottom_radius = 1.0
	tubo.height = largura
	tubo.radial_segments = 14
	tubo.rings = 0
	var no := _peca(raiz, tubo, cor)
	no.position = onde
	var em_pe := Basis(Vector3.BACK, PI / 2.0) if eixo == Vector3.RIGHT else Basis.IDENTITY
	no.basis = Basis(Vector3.BACK if eixo == Vector3.UP else Vector3.UP, torto) * em_pe * Basis.from_scale(Vector3(raio.y, 1.0, raio.x))


## Placa de cantos quebrados.
static func _chapa(raiz: Node3D, onde: Vector3, tamanho: Vector3, cor: Color) -> void:
	var prisma := CylinderMesh.new()
	prisma.top_radius = 0.40
	prisma.bottom_radius = 0.56
	prisma.height = 1.0
	prisma.radial_segments = 6
	prisma.rings = 0
	var no := _peca(raiz, prisma, cor)
	no.position = onde
	no.scale = tamanho


## Espinho chato de base `largura` que sai de `onde` na direção e no tamanho de `para`.
static func _lasca(raiz: Node3D, onde: Vector3, para: Vector3, largura: float, cor: Color, giro: float = 0.0) -> void:
	var espinho := CylinderMesh.new()
	espinho.top_radius = 0.0
	espinho.bottom_radius = 0.5
	espinho.height = 1.0
	espinho.radial_segments = 4
	espinho.rings = 0
	var no := _peca(raiz, espinho, cor)
	no.position = onde + para / 2.0
	no.basis = Basis(Quaternion(Vector3.UP, para.normalized())) * Basis(Vector3.UP, giro) * Basis.from_scale(Vector3(largura, para.length(), largura * 0.4))


static func _pedra(raiz: Node3D, onde: Vector3, raio: Vector3, cor: Color, acesa: bool) -> void:
	var gema := SphereMesh.new()
	gema.radius = 1.0
	gema.height = 2.0
	gema.radial_segments = 6
	gema.rings = 2
	var no := _peca(raiz, gema, cor, acesa)
	no.position = onde
	no.scale = raio


static func _peca(raiz: Node3D, malha: Mesh, cor: Color, acesa: bool = false, dois_lados: bool = false) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	if acesa:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = cor.lightened(0.25)
		material.emission_enabled = true
		material.emission = cor
		material.emission_energy_multiplier = 1.6
	if dois_lados:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var no := MeshInstance3D.new()
	no.mesh = malha
	no.material_override = material
	raiz.add_child(no)
	if not acesa:
		Aparencia.aplicar(no)
		for i in malha.get_surface_count(): # de perto o contorno da arma vira serrilha, como na espada
			no.get_surface_override_material(i).next_pass = null
	return no
