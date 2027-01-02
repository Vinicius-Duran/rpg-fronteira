extends "res://ferramentas/mundo/paisagem.gd"
## As construções da Floresta da Alvorada: o que o herói encontra entre a garganta e a paliçada.

const Vale := preload("res://ferramentas/alvorada/relevo.gd")
const ARVORE_OCA := Vector2(-3, 75)
## Copas que saem de dentro do tronco oco: espécie, x, z, escala, quanto afunda.
const COPA_OCA := [
	["CommonTree_5@sol", -3, 75, 3.0, -7.5], ["CommonTree_3@sol", -5, 74, 2.6, -8.0], ["CommonTree_1@sol", -1, 76, 2.7, -7.8],
	["CommonTree_4@sol", -4, 77, 2.5, -8.0], ["CommonTree_2@sol", -3, 73, 2.5, -8.0],
]
const FORTE := Vector2(68, 112)
const TOCA := Vector2(62, 218)
const RODA := Vector2(-66, 104)
const CACADORES := Vector2(30, 300)


func tudo() -> Array[Node3D]:
	return [
		_tunel(), _portal(), _arvore_oca(), _roda_de_cogumelos(), _forte(), _ponte(Vector2(0, 166), 11.0, 4.4), _toca(),
		_cacadores(), _vigias(), _estacas_do_portao(), _marcos_dos_batedores(),
	]


## Raiz ou galho grosso que passa pelos pontos, afinando.
func _raiz_viva(o: Obra, pontos: Array, grosso: float, fino: float, solida := false, mat := "madeira") -> void:
	var curva := Curve3D.new()
	for i in pontos.size():
		var braco: Vector3 = (pontos[mini(i + 1, pontos.size() - 1)] - pontos[maxi(i - 1, 0)]) / 6.0
		curva.add_point(pontos[i], -braco, braco)
	var n := maxi(int(curva.get_baked_length() / 0.8), 4)
	for i in n:
		var t := [float(i) / n, float(i + 1) / n]
		var a := curva.sample_baked(t[0] * curva.get_baked_length())
		var b := curva.sample_baked(t[1] * curva.get_baked_length())
		o.vara(a, b + (b - a) * 0.12, lerpf(grosso, fino, t[0]), lerpf(grosso, fino, t[1]), mat, solida)


func _toras(o: Obra, nome: String, base: Transform3D) -> void:
	o.malha(Toras.malha(nome), base, Toras.material_osso() if nome.get_slice("_", 0) in ["costela", "chifre", "cranio"] else Toras.material())


# --- Entrada ---

## O outro lado do túnel que começa na mata de Firstia: o mesmo portal antigo, com sorteio próprio.
func _tunel() -> Node3D:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 5
	return _boca_de_tunel(chao(Vale.BOCA_DE_FIRSTIA.x, Vale.BOCA_DE_FIRSTIA.y), 0.0, sorte).fechar("TunelDeFirstia")


## Duas raízes vivas que se cruzam sobre a saída da garganta: a porta da floresta.
func _portal() -> Node3D:
	var o := Obra.new(chao(-1, -86), 8.0)
	for s: float in [-1.0, 1.0]:
		_raiz_viva(o, [Vector3(s * 9.5, -1.0, s * 1.0), Vector3(s * 7.2, 3.6, 0.6 * s), Vector3(s * 4.0, 7.2, 0), Vector3(-s * 1.0, 8.8, -0.5 * s), Vector3(-s * 5.5, 7.6, -0.8 * s), Vector3(-s * 8.8, 4.2, -1.6 * s), Vector3(-s * 10.5, 0.0, -2.5 * s)], 1.15, 0.4)
		_raiz_viva(o, [Vector3(s * 12.0, -0.6, 2.0), Vector3(s * 8.4, 1.3, 1.4), Vector3(s * 6.4, 4.4, 0.6), Vector3(s * 3.4, 8.0, 0.4)], 0.6, 0.25)
		_raiz_viva(o, [Vector3(s * 7.4, 3.4, 0), Vector3(s * 5.6, 1.0, 1.8), Vector3(s * 5.2, -0.4, 3.0)], 0.42, 0.16)
		o.solido(Obra.t(s * 8.2, 2.0, 0), Vector3(3.0, 6.0, 2.6))
		for i in 7:
			var x := s * (1.0 + i * 1.05)
			o.peca("vila/Prop_Vine%d" % [1, 2, 4, 5, 6][i % 5], Obra.t(x, 8.6 - absf(x) * absf(x) * 0.055, 0.6 * (1 if i % 2 else -1), 180.0 * (i % 2), 1.3))
	return o.fechar("Portal")


# --- Árvore oca ---

## Tronco de 9 m de boca feito de raízes que sobem torcidas, aberto do lado da trilha e de trás.
func _arvore_oca() -> Node3D:
	var o := Obra.new(chao(ARVORE_OCA.x, ARVORE_OCA.y), 0.0)
	var n := 16
	for i in n:
		var a := TAU * i / n
		if i in [0, 1, 8]: # portas: a da trilha, para leste, e a dos fundos
			continue
		var ponto := func(r: float, y: float, torce: float) -> Vector3: return Vector3(cos(a + torce) * r, y, sin(a + torce) * r)
		_raiz_viva(o, [ponto.call(6.6 + (i % 3) * 0.9, -0.7, -0.12), ponto.call(4.7, 1.4, 0.0), ponto.call(3.9, 4.5, 0.08), ponto.call(3.3, 8.0, 0.2), ponto.call(3.6, 11.5, 0.38), ponto.call(5.4, 14.0, 0.5)], 0.95 + 0.15 * (i % 2), 0.5)
		o.solido(Transform3D(Basis(Vector3.UP, -a), ponto.call(4.5, 3.0, 0.0)), Vector3(1.5, 7.0, 1.9))
	# Verga das portas: raízes que se fecham em arco.
	for par in [[0.0, 0.9], [PI, 0.55]]:
		for s: float in [-1.0, 1.0]:
			var de := Vector3(cos(par[0] + 0.2 + s * par[1]) * 4.4, 2.2, sin(par[0] + 0.2 + s * par[1]) * 4.4)
			var alto := Vector3(cos(par[0] + 0.2) * 3.9, 5.2, sin(par[0] + 0.2) * 3.9)
			_raiz_viva(o, [de, de.lerp(alto, 0.6) + Vector3.UP * 0.8, alto, alto + Vector3.UP * 5.0], 0.7, 0.6)
	# Dentro: altar dos primeiros batedores, com velas e bandeirolas.
	o.caixa(Obra.t(0.2, 0.25, 0.6, 20), Vector3(1.6, 0.5, 1.0), "pedra", true)
	for v in [[-0.3, 0.55, 0.4], [0.5, 0.55, 0.9], [0.2, 0.55, 0.5]]:
		o.peca("objetos/Candle_2", Obra.t(v[0], v[1], v[2], v[0] * 90))
	o.fogo(Vector3(0.2, 0.75, 0.6), 0.3)
	for i in 5:
		o.peca("objetos/Banner_2_Cloth", Obra.t(cos(i * 1.2 + 1.2) * 2.9, 5.4, sin(i * 1.2 + 1.2) * 2.9, rad_to_deg(-i * 1.2 - 1.2) - 90.0, 0.8))
	return o.fechar("ArvoreOca")


# --- Roda de cogumelos ---

func _roda_de_cogumelos() -> Node3D:
	var o := Obra.new()
	var luzes := []
	var modelo: Node = load("res://modelos/natureza/Mushroom_Common.gltf").instantiate()
	var cogumelo: Array = Mundo.primeira_malha(modelo)
	modelo.free()
	var chapeus := [Color(1.0, 0.55, 0.42), Color(1.0, 0.74, 0.40), Color(0.96, 0.48, 0.56)].map(func(cor: Color) -> Material:
		var m := (cogumelo[0] as Mesh).surface_get_material(0).duplicate() as BaseMaterial3D
		m.albedo_color = cor
		return m)
	for i in 13:
		var a := TAU * i / 13.0
		if i in [0, 9]: # por onde a trilha entra e sai
			continue
		var p := RODA + Vector2(cos(a), sin(a)) * _rng.randf_range(10.0, 12.0)
		# A trilha atravessa a roda: nenhum pé cai em cima dela.
		if p.distance_to(Vector2(-58, 101)) < 4.0 or p.distance_to(Vector2(-60, 111)) < 4.0:
			continue
		var tam := _rng.randf_range(5.0, 9.5)
		var base := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.09, 0.09)) * Basis.from_scale(Vector3(tam, tam * 1.35, tam)), chao(p.x, p.y) + Vector3.DOWN * 0.15)
		o.malha(cogumelo[0], base * cogumelo[1], chapeus[i % 3])
		o.solido(Transform3D(Basis.IDENTITY, base.origin + Vector3.UP * 1.3), Vector3(1.0, 2.6, 1.0))
		if i % 3 == 1:
			luzes.append(base.origin + Vector3.UP * 1.6)
	for i in 40:
		var p := RODA + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(8.5, 14.0)
		o.malha(cogumelo[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * _rng.randf_range(1.0, 3.0)), chao(p.x, p.y)) * cogumelo[1], chapeus[i % 3])
	var no := o.fechar("RodaDeCogumelos")
	for onde in luzes:
		var luz := OmniLight3D.new()
		luz.position = onde
		luz.light_color = Color("7fe8d2")
		luz.light_energy = 1.3
		luz.omni_range = 7.0
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 45.0
		luz.distance_fade_length = 12.0
		no.add_child(luz, true)
	return no


# --- Forte dos barretes vermelhos ---

func _forte() -> Node3D:
	var o := Obra.new()
	var n := 14
	for i in n:
		if i in [5, 8]: # entradas: a trilha da árvore oca e a da ponte
			continue
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var pa := FORTE + Vector2(cos(a), sin(a)) * 15.5
		var pb := FORTE + Vector2(cos(b), sin(b)) * 15.5
		_palicada(o, pa, pb, 3.4)
	for i in [5, 6, 8, 9]:
		var a: float = TAU * i / n
		var p := FORTE + Vector2(cos(a), sin(a)) * 16.6
		_totem(o, chao(p.x, p.y), rad_to_deg(atan2(cos(a), sin(a))), 4.2)
		_tocha(o, chao(FORTE.x + cos(a) * 14.0, FORTE.y + sin(a) * 14.0), 2.6)
	_fogueira(o, chao(FORTE.x, FORTE.y), 1.9)
	for m in [[40.0, 3.2, 4.6], [-15.0, 2.5, 3.6], [95.0, 2.6, 3.8], [-75.0, 2.3, 3.4]]:
		var d := Vector2.from_angle(deg_to_rad(m[0]))
		var p := FORTE + d * 10.5
		_barraca_goblin(o, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), chao(p.x, p.y)), m[1], m[2])
	_estandarte(o, chao(FORTE.x + 6, FORTE.y + 3), -110.0, 7.0)
	_estandarte(o, chao(FORTE.x + 2, FORTE.y - 8), 170.0, 6.0)
	var alto := FORTE + Vector2(9.5, -9.5)
	_toras(o, "torre_5", Transform3D(Basis(Vector3.UP, -PI / 4.0), chao(alto.x, alto.y)))
	o.solido(Transform3D(Basis(Vector3.UP, -PI / 4.0), chao(alto.x, alto.y) + Vector3.UP * 3.0), Vector3(3.6, 6.0, 3.6))
	_estandarte(o, chao(alto.x, alto.y) + Vector3.UP * 5.2, -135.0, 3.6)
	for item in [["objetos/Cage_Small", -6, 9], ["objetos/Crate_Wooden", 10, 5.5], ["objetos/Barrel", 10.6, 4.2], ["objetos/WeaponStand", -3, -9.5], ["objetos/Barrel_Apples", 1.5, 11.5], ["objetos/Crate_Wooden", 11, -3]]:
		o.peca(item[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(FORTE.x + item[1], FORTE.y + item[2])))
	_espetos(o, chao(50, 104), chao(54, 98), 1.7, Vector3(-1, 0, -0.4))
	_espetos(o, chao(50, 122), chao(52, 128), 1.7, Vector3(-1, 0, 0.2))
	for i in 18:
		var p := FORTE + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(3.0, 12.0)
		_osso_solto(o, chao(p.x, p.y))
	return o.fechar("ForteDosBarretes")


# --- Toca do tigre ---

## Gruta de rochas empilhadas contra o paredão, com ossadas na frente.
func _toca() -> Node3D:
	var o := Obra.new(chao(TOCA.x + 14, TOCA.y), -90.0)
	# x para os lados da boca, z para fora: [x, y, z, giro, escala x, y, z]
	for r in [[-6.0, -0.8, 0, 20, 4.6, 5.0, 4.4], [6.2, -0.8, 0.4, 200, 4.4, 5.4, 4.6], [-4.6, -0.5, -5.0, 90, 4.4, 5.6, 4.4], [4.8, -0.5, -5.0, 300, 4.6, 5.2, 4.4], [0, -0.5, -8.5, 140, 5.2, 6.4, 4.6], [0.3, 5.0, -2.8, 65, 6.4, 3.4, 5.4]]:
		var base := Transform3D(Basis(Vector3.UP, deg_to_rad(r[3])) * Basis.from_scale(Vector3(r[4], r[5], r[6])), Vector3(r[0], r[1], r[2]))
		o.peca("natureza/Rock_Medium_%d" % (1 + int(absf(r[3])) % 3), base)
		if r[1] < 1.0:
			o.solido(Obra.t(r[0] * 1.05, 2.5, r[2]), Vector3(5.0, 7.0, 5.0))
	for i in 5:
		for s: float in [-1.0, 1.0]:
			_toras(o, "costela", Transform3D(Basis(Vector3.UP, 0.0 if s < 0.0 else PI) * Basis.from_scale(Vector3.ONE * (0.42 - absf(i - 2) * 0.05)), Vector3(-9.0 + s * 1.5, 0, 9.0 + i * 1.3)))
	_toras(o, "cranio", Transform3D(Basis.from_euler(Vector3(0.1, -0.5, 0.2)) * Basis.from_scale(Vector3.ONE * 0.7), Vector3(-9.2, 0.45, 16.6)))
	for i in 34:
		_osso_solto(o, Vector3(_rng.randf_range(-7, 7), 0.0, _rng.randf_range(0, 15)))
	return o.fechar("TocaDoTigre")


# --- Gente de Secondil ---

func _cacadores() -> Node3D:
	var o := Obra.new()
	var c := CACADORES
	_fogueira(o, chao(c.x, c.y), 1.1)
	for m in [[20.0, "lona", "couro"], [110.0, "lona_azul", "lona"]]:
		var d := Vector2.from_angle(deg_to_rad(m[0]))
		var p := c + d * 5.6
		_tenda(o, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), chao(p.x, p.y)), 3.6, 4.2, 2.6, m[1], m[2])
	# Peles esticadas e a caça da manhã.
	for i in 3:
		var base := Transform3D(Basis(Vector3.UP, 0.5 + i * 0.35), chao(c.x - 1.5 + i * 2.4, c.y - 6.4 + i * 0.5))
		for s: float in [-0.9, 0.9]:
			o.vara(base * Vector3(s, -0.2, 0), base * Vector3(s * 0.86, 2.3, 0), 0.07, 0.06, "madeira_escura", true)
		for y: float in [0.35, 2.1]:
			o.vara(base * Vector3(-1.0, y, 0), base * Vector3(1.0, y, 0), 0.05, 0.05, "madeira")
		o.pano(base * Vector3(-0.62, 1.98, 0), base * Vector3(0.62, 1.98, 0), base * Vector3(0.7, 0.5, 0.02), base * Vector3(-0.7, 0.5, 0.02), "couro" if i % 2 else "couro_escuro")
	for item in [["objetos/Barrel", -4.5, 3.0], ["objetos/Crate_Wooden", -5.0, 1.6], ["objetos/WeaponStand", 2.6, -3.4], ["objetos/Bag", -4.2, 4.0]]:
		o.peca(item[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(c.x + item[1], c.y + item[2])))
	for a: float in [2.6, 3.9, 5.2]:
		var p := c + Vector2.from_angle(a) * 2.6
		var l := Vector2.from_angle(a + PI / 2.0) * 1.0
		o.vara(chao(p.x - l.x, p.y - l.y) + Vector3.UP * 0.2, chao(p.x + l.x, p.y + l.y) + Vector3.UP * 0.2, 0.25, 0.25, "madeira", true)
	return o.fechar("AcampamentoDosCacadores")


## Plataformas de tocaia: marcos que se veem por cima da mata.
func _vigias() -> Node3D:
	var o := Obra.new()
	for v in [[-30, 44, 6, 120.0], [-24, 296, 7, 60.0], [20, 148, 6, 200.0]]:
		var base := Transform3D(Basis(Vector3.UP, deg_to_rad(v[3])), chao(v[0], v[1]))
		_toras(o, "torre_%d" % v[2], base)
		_toras(o, "telhado_2x2_110_6a5841", base * Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 1.25)), Vector3(0, v[2] + 2.5, 0)))
		o.solido(base * Obra.t(0, v[2] / 2.0 + 0.5, 0), Vector3(3.8, v[2] + 1.0, 3.8))
		o.peca("objetos/Banner_2_Cloth", base * Obra.t(0, v[2] - 0.3, 1.9, 0, 1.5))
	return o.fechar("Vigias")


## Cavaletes de estacas no fosso, e o corredor de estandartes que leva ao portão.
func _estacas_do_portao() -> Node3D:
	var o := Obra.new()
	for s: float in [-1.0, 1.0]:
		for par in [[Vector2(9, 367.5), Vector2(17, 368.6)], [Vector2(18.5, 369), Vector2(27, 370.5)], [Vector2(29.5, 371.5), Vector2(38, 377)], [Vector2(40, 378.5), Vector2(48, 383.5)]]:
			_espetos(o, chao(s * par[0].x, par[0].y), chao(s * par[1].x, par[1].y), 2.0, Vector3(0, 0, -1))
		for z: float in [344.0, 356.0, 366.0]:
			var pe := chao(s * 4.6, z)
			o.vara(pe + Vector3.DOWN * 0.3, pe + Vector3.UP * 4.6, 0.13, 0.09, "madeira_escura", true)
			o.vara(pe + Vector3(0, 4.3, -0.1), pe + Vector3(s * 1.3, 4.3, -0.1), 0.05, 0.05, "madeira_escura")
			o.peca("objetos/Banner_2_Cloth", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 1.35), pe + Vector3(s * 0.72, 4.25, -0.14)))
	return o.fechar("EstacasDoPortao")


## Postes dos batedores, com lanterna e pano azul: seguindo de um a outro chega-se à cidade.
func _marcos_dos_batedores() -> Node3D:
	var o := Obra.new()
	for m in [[3.6, -96, 90], [-16.5, -61, 60], [-22, -28, 60], [14, 11, 0], [27.5, 38, -60], [-8.5, 99, 90], [3.8, 150, -90], [-4, 186, 90], [8.5, 232, -90], [-5.5, 263, 90], [8.8, 300, -90], [4.2, 330, -90]]:
		var base := Transform3D(Basis(Vector3.UP, deg_to_rad(m[2])), chao(m[0], m[1]))
		o.vara(base * Vector3(0, -0.3, 0), base * Vector3(0, 2.9, 0), 0.11, 0.08, "madeira_escura", true)
		o.peca("objetos/Lantern_Wall", base * Obra.t(0, 1.4, 0.06, 0, 0.9))
		o.caixa(base * Obra.t(0, 1.64, 0.74), Vector3(0.1, 0.16, 0.1), "brasa")
		o.peca("objetos/Banner_2_Cloth", base * Obra.t(0, 2.75, -0.12, 180, 0.7))
	for m in [[19.5, 47.5, 20], [6.5, 130, 200], [-12.5, 203, 100]]: # bifurcações
		_placa(o, Vector2(m[0], m[1]), m[2])
	return o.fechar("MarcosDosBatedores")
