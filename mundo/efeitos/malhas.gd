class_name Malhas
extends RefCounted
## Malhas orgânicas feitas por código: orelhas, narizes, presas, espinhos e coroas dos goblins.

## Tubo de seção oval que segue "pontos"; "raios" dá a meia largura (x) e a meia espessura (y) em
## cada ponto. Raio 0 na ponta fecha em bico. "lateral" é a direção da largura.
static func tubo(pontos: Array, raios: Array, lateral: Vector3, lados: int = 8) -> ArrayMesh:
	if pontos.size() < 5:
		var suave := _suavizar(pontos, raios)
		pontos = suave[0]
		raios = suave[1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ultimo := pontos.size() - 1
	for i in pontos.size():
		var tangente: Vector3 = (pontos[mini(i + 1, ultimo)] - pontos[maxi(i - 1, 0)]).normalized()
		var espessura := tangente.cross(lateral).normalized()
		var largura := espessura.cross(tangente).normalized()
		for lado in lados + 1:
			var angulo := TAU * lado / lados
			var raio: Vector2 = raios[i]
			st.set_uv(Vector2(float(lado) / lados, float(i) / ultimo))
			st.set_normal((largura * cos(angulo) * maxf(raio.y, 0.001) + espessura * sin(angulo) * maxf(raio.x, 0.001)).normalized())
			st.add_vertex(pontos[i] + largura * cos(angulo) * raio.x + espessura * sin(angulo) * raio.y)
	_ligar_aneis(st, pontos.size(), lados + 1)
	return st.commit()

## Poucos pontos viram uma curva: três trechos entre cada par.
static func _suavizar(pontos: Array, raios: Array) -> Array:
	const TRECHOS := 3
	var ultimo := pontos.size() - 1
	var novos := []
	var novos_raios := []
	for i in ultimo:
		for j in TRECHOS:
			var t := float(j) / TRECHOS
			novos.append(pontos[i].cubic_interpolate(pontos[i + 1], pontos[maxi(i - 1, 0)], pontos[mini(i + 2, ultimo)], t))
			novos_raios.append(raios[i].lerp(raios[i + 1], t))
	novos.append(pontos[ultimo])
	novos_raios.append(raios[ultimo])
	return [novos, novos_raios]

## Aro com pontas, do tamanho de uma cabeça: "raio" oval (x, z), "altura" do aro e das pontas.
static func coroa(raio: Vector2, altura: float, ponta: float, pontas: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var passos := pontas * 4
	# Quatro anéis: fora embaixo, fora em cima, dentro em cima, dentro embaixo.
	for anel in 4:
		var fora := anel < 2
		var em_cima := anel == 1 or anel == 2
		for passo in passos + 1:
			var angulo := TAU * passo / passos
			var direcao := Vector3(sin(angulo), 0.0, cos(angulo))
			var y := 0.0
			var abre := 1.0
			if em_cima:
				# As pontas da frente são mais altas, como numa coroa forjada para ser vista de baixo.
				var bico := pow(1.0 - absf(fposmod(passo / 4.0, 1.0) - 0.5) * 2.0, 1.3)
				y = altura + ponta * bico * (0.75 + 0.25 * cos(angulo))
				abre = 1.0 + 0.16 * bico
			var folga := 0.0 if fora else 0.035
			st.set_normal(direcao if fora else -direcao)
			st.set_uv(Vector2(float(passo) / passos, y))
			st.add_vertex(Vector3(direcao.x * (raio.x * abre - folga), y, direcao.z * (raio.y * abre - folga)))
	_ligar_aneis(st, 4, passos + 1)
	return st.commit()

## Pano de capa: preso em cima, curvado em volta das costas e rasgado na barra. UV.y vai de 0 no
## ombro a 1 na barra; é o que o shader da capa usa para balançar só o que está solto.
static func capa(largura_topo: float, largura_barra: float, comprimento: float, curva: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COLUNAS := 24
	const LINHAS := 14
	for linha in LINHAS + 1:
		var v := float(linha) / LINHAS
		for coluna in COLUNAS + 1:
			var u := float(coluna) / COLUNAS
			var lado := u * 2.0 - 1.0
			var largura := lerpf(largura_topo, largura_barra, v) * 0.5
			var rasgo := v * v * (0.05 * sin(u * 31.0) + 0.07 * absf(sin(u * 12.0 + 1.0)))
			var dobra := 0.035 * v * sin(u * 26.0)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(lado * largura, -v * comprimento + rasgo, curva * lado * lado * (1.0 - 0.5 * v) + dobra - 0.12 * v))
	_ligar_aneis(st, LINHAS + 1, COLUNAS + 1)
	st.generate_normals()
	return st.commit()

static func _ligar_aneis(st: SurfaceTool, aneis: int, por_anel: int) -> void:
	for anel in aneis - 1:
		for i in por_anel - 1:
			var a := anel * por_anel + i
			var b := a + por_anel
			for indice in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(indice)
