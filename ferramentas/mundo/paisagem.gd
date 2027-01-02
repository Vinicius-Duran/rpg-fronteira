extends RefCounted
## As construções de fora: fazendas, moinho, ponte, posto da guarda, ruína, acampamento e a arena do
## rei. Cada função devolve um nó pronto. Só `assar.gd` usa.

const Obra := preload("res://ferramentas/mundo/obra.gd")
const Relevo := preload("res://ferramentas/mundo/relevo.gd")

## Plantações: retângulo (x, z, largura, comprimento) e o que cresce.
const LAVOURAS := [
	[Rect2(17, 92, 30, 26), "trigo"], [Rect2(14, 52, 14, 13), "horta"],
	[Rect2(-38, 74, 24, 24), "trigo"], [Rect2(-20, 46, 13, 11), "horta"],
]

var _rng := RandomNumberGenerator.new()
var _alturas: PackedFloat32Array


func _init(alturas: PackedFloat32Array) -> void:
	_alturas = alturas
	_rng.seed = 21


func chao(x: float, z: float) -> Vector3:
	return Vector3(x, Mundo.ler_grade(_alturas, x, z), z)


func tudo() -> Array[Node3D]:
	return [
		_casa(Vector2(36, 70), -90.0, 6, 8, "CasaLeste"), _celeiro(Vector2(54, 86), 180.0),
		_casa(Vector2(-32, 56), 90.0, 4, 6, "CasaOeste"), _moinho(Vector2(63, 111), -150.0),
		_cercas(), _tralhas_da_fazenda(), _espantalho(Vector2(30, 104)), _espantalho(Vector2(-27, 85)),
		_ponte(), _pier(), _posto(), _barricadas_da_floresta(), _ruina(), _marcos(),
		_acampamento(), _emboscada(), _mirante(), _passagem(), _arena(),
		_desfiladeiro(),
	]


# --- Fazendas ---

func _paredes(o: Obra, largura: int, fundo: int, andares: int, mat: String, porta: String) -> void:
	for andar in andares:
		var y := andar * 3.0
		var tipo := mat if andar == 0 else "Plaster"
		for lado in 4:
			var vao := largura if lado % 2 == 0 else fundo
			var longe := (fundo if lado % 2 == 0 else largura) / 2.0
			for i in vao / 2:
				var base := Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO) * Obra.t(-vao / 2.0 + 1.0 + i * 2.0, y, longe)
				if lado == 0 and andar == 0 and i == (vao / 2) / 2:
					o.peca("vila/Wall_%s_Door_Flat" % tipo, base)
					o.peca("vila/DoorFrame_Flat_WoodDark", base)
					o.peca("vila/" + porta, base * Obra.t(-0.5, 0, 0))
				elif (i + lado) % 2 == 0:
					o.peca("vila/Wall_%s_Window_Wide_Flat" % tipo, base)
					o.peca("vila/Window_Wide_Flat1", base)
					o.peca("vila/WindowShutters_Wide_Flat_Open", base)
				else:
					o.peca("vila/Wall_%s" % ("Plaster_WoodGrid" if tipo == "Plaster" else "UnevenBrick_Straight"), base)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				o.peca("vila/Corner_Exterior_Wood", Obra.t(sx * largura / 2.0, y, sz * fundo / 2.0))
	o.solido(Obra.t(0, andares * 1.5, 0), Vector3(largura + 0.3, andares * 3.0, fundo + 0.3))


func _telhado(o: Obra, largura: int, fundo: int, y: float) -> void:
	o.peca("vila/Roof_RoundTiles_%dx%d" % [largura, fundo], Obra.t(0, y, 0))
	for giro in [0.0, 180.0]:
		o.peca("vila/Roof_Front_Brick%d" % largura, Obra.t(0, y, 0, giro) * Obra.t(0, 0, fundo / 2.0))
	_aguas(o, largura, fundo, y)


## Duas águas sólidas, para ninguém atravessar a telha pulando de um lugar alto.
func _aguas(o: Obra, largura: float, fundo: float, y: float) -> void:
	for lado in [-1.0, 1.0]:
		var inclinado := Transform3D(Basis(Vector3.BACK, -lado * deg_to_rad(45.0)), Vector3(lado * largura * 0.29, y + largura * 0.27, 0))
		o.solido(inclinado, Vector3(largura * 0.86, 0.3, fundo + 1.4))


func _casa(onde: Vector2, giro: float, largura: int, fundo: int, nome: String) -> Node3D:
	var o := Obra.new(chao(onde.x, onde.y), giro)
	var andares := 2 if largura > 4 else 1
	_paredes(o, largura, fundo, andares, "UnevenBrick", "Door_4_Flat")
	_telhado(o, largura, fundo, andares * 3.0)
	o.peca("vila/Prop_Chimney", Obra.t(largura * 0.24, andares * 3.0 + 0.4, -fundo * 0.25))
	o.peca("objetos/Bench", Obra.t(-largura / 2.0 + 1.2, 0, fundo / 2.0 + 0.6))
	o.peca("objetos/Barrel", Obra.t(largura / 2.0 + 0.6, 0, fundo / 2.0 - 0.6))
	o.peca("objetos/Bucket_Wooden_1", Obra.t(largura / 2.0 + 0.7, 0, fundo / 2.0 + 0.3))
	o.peca("vila/Prop_Vine6", Obra.t(-largura / 2.0 - 0.14, 1.6, 0.0, -90))
	for i in 5: # lenha empilhada
		for k in 5 - i:
			var x := -largura / 2.0 - 0.7
			var z := -fundo / 2.0 + 0.8 + (k + i * 0.5) * 0.34
			o.vara(Vector3(x - 0.5, 0.17 + i * 0.29, z), Vector3(x + 0.4, 0.17 + i * 0.29, z), 0.16, 0.16, "madeira")
	return o.fechar(nome)


func _celeiro(onde: Vector2, giro: float) -> Node3D:
	var o := Obra.new(chao(onde.x, onde.y), giro)
	var l := 8.0
	var f := 12.0
	# Tábuas verticais sobre base de pedra.
	o.caixa(Obra.t(0, 0.35, 0), Vector3(l + 0.3, 0.9, f + 0.3), "pedra")
	for lado in 4:
		var vao := l if lado % 2 == 0 else f
		var longe := (f if lado % 2 == 0 else l) / 2.0
		var giro_lado := Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO)
		var n := int(vao / 0.4)
		for i in n:
			var x := -vao / 2.0 + (i + 0.5) * vao / n
			var topo := 4.2
			if lado % 2 == 0:
				topo += (l / 2.0 - absf(x)) * 1.05
			if lado == 0 and absf(x) < 1.7:
				continue
			o.caixa(giro_lado * Obra.t(x, 0.5 + topo / 2.0, longe + _rng.randf_range(-0.02, 0.03)), Vector3(vao / n - 0.02, topo, 0.09), "madeira")
		for y in [1.2, 3.0, 4.6]:
			if lado != 0 or y > 4.0:
				o.caixa(giro_lado * Obra.t(0, y, longe + 0.09), Vector3(vao, 0.2, 0.08), "madeira_escura")
	# Porta dupla em X, com vão de cima aberto e viga de carga.
	for s: float in [-1.0, 1.0]:
		var folha := Obra.t(s * 0.86, 1.95, f / 2.0 + 0.04)
		o.caixa(folha, Vector3(1.66, 3.3, 0.1), "madeira_clara")
		for y in [-1.5, 0.0, 1.5]:
			o.caixa(folha * Obra.t(0, y, 0.08), Vector3(1.66, 0.18, 0.07), "madeira_escura")
		for giro_x in [42.0, -42.0]:
			o.caixa(folha * Transform3D(Basis(Vector3.BACK, deg_to_rad(giro_x)), Vector3(0, -0.75, 0.08)), Vector3(2.0, 0.15, 0.06), "madeira_escura")
			o.caixa(folha * Transform3D(Basis(Vector3.BACK, deg_to_rad(giro_x)), Vector3(0, 0.75, 0.08)), Vector3(2.0, 0.15, 0.06), "madeira_escura")
	o.caixa(Obra.t(0, 4.7, f / 2.0 + 0.02), Vector3(3.4, 2.0, 0.1), "madeira")
	o.caixa(Obra.t(0, 6.6, f / 2.0 + 0.08), Vector3(1.4, 1.4, 0.06), "madeira_escura")
	o.vara(Vector3(0, 7.9, f / 2.0 - 0.5), Vector3(0, 7.9, f / 2.0 + 1.6), 0.1, 0.1, "madeira_escura")
	o.peca("objetos/Rope_1", Obra.t(0, 7.7, f / 2.0 + 1.4))
	o.peca("vila/Roof_RoundTiles_8x12", Obra.t(0, 4.6, 0))
	_aguas(o, l, f, 4.6)
	o.solido(Obra.t(0, 2.6, 0), Vector3(l + 0.3, 5.2, f + 0.3))
	for i in 5:
		_fardo(o, Vector3(l / 2.0 + 1.3, 0.62 if i < 3 else 1.75, -3.6 + i * 1.75 - (0.0 if i < 3 else 4.4)), 90.0)
	o.peca("vila/Prop_Wagon", Obra.t(-l / 2.0 - 2.0, 0, 2.0, 12))
	o.solido(Obra.t(-l / 2.0 - 2.0, 0.6, 1.2, 12), Vector3(1.8, 1.2, 2.6))
	return o.fechar("Celeiro")


func _fardo(o: Obra, onde: Vector3, giro: float) -> void:
	var g := Basis(Vector3.UP, deg_to_rad(giro)) * Vector3(0.65, 0, 0)
	o.vara(onde - g, onde + g, 0.62, 0.62, "palha", true)
	for s in [-0.4, 0.4]:
		o.vara(onde + g * s - g * 0.05, onde + g * s + g * 0.05, 0.635, 0.635, "madeira_escura")


func _moinho(onde: Vector2, giro: float) -> Node3D:
	var o := Obra.new(chao(onde.x, onde.y), giro)
	# Torre de pedra que afina, em oito lados.
	for i in 5:
		o.vara(Vector3(0, i * 1.9 - 0.3, 0), Vector3(0, (i + 1) * 1.9 - 0.3, 0), 3.0 - i * 0.24, 3.0 - (i + 1) * 0.24, "pedra")
	for y in [3.4, 7.2]:
		o.vara(Vector3(0, y, 0), Vector3(0, y + 0.24, 0), 2.75 - y * 0.06, 2.75 - y * 0.06, "madeira_escura")
	o.vara(Vector3(0, 9.2, 0), Vector3(0, 9.6, 0), 2.35, 2.35, "madeira_escura")
	o.peca("vila/Roof_Tower_RoundTiles", Obra.t(0, 9.7, 0, 0, 0.92))
	o.peca("vila/DoorFrame_Round_WoodDark", Obra.t(0, 0, 2.78))
	o.peca("vila/Door_1_Round", Obra.t(-0.5, 0, 2.78))
	for a in [90.0, 180.0, 270.0]:
		o.peca("vila/Window_Thin_Round1", Obra.t(0, 3.4, 0, a) * Obra.t(0, 0, 2.28))
	o.vara(Vector3(0, 8.4, 1.4), Vector3(0, 8.6, 3.3), 0.2, 0.2, "madeira_escura")
	o.solido(Obra.t(0, 4.6, 0), Vector3(4.6, 9.2, 4.6))
	o.solido(Obra.t(0, 4.6, 0, 45), Vector3(4.6, 9.2, 4.6))
	o.peca("objetos/Bag", Obra.t(1.6, 0, 3.2, 20))
	o.peca("objetos/Bag", Obra.t(2.1, 0, 2.9, 80))
	o.peca("objetos/Crate_Wooden", Obra.t(-2.2, 0.05, 2.9, 15))
	var raiz := o.fechar("Moinho")
	# Pás à parte: Floresta as faz girar.
	var pas := Obra.new()
	for i in 4:
		var g := Transform3D(Basis(Vector3.BACK, i * PI / 2.0), Vector3.ZERO)
		pas.malha(BoxMesh.new(), g * Transform3D(Basis.from_scale(Vector3(0.16, 5.6, 0.12)), Vector3(0, 2.8, 0)), Obra.material("madeira_escura"))
		for k in 6:
			pas.malha(BoxMesh.new(), g * Transform3D(Basis.from_scale(Vector3(1.5, 0.07, 0.06)), Vector3(0.7, 1.2 + k * 0.85, 0)), Obra.material("madeira"))
		pas.malha(BoxMesh.new(), g * Transform3D(Basis.from_scale(Vector3(0.07, 4.4, 0.06)), Vector3(1.42, 3.35, 0)), Obra.material("madeira"))
		pas.malha(BoxMesh.new(), g * Transform3D(Basis.from_scale(Vector3(1.3, 4.2, 0.02)), Vector3(0.75, 3.35, -0.05)), Obra.material("lona"))
	var no := pas.fechar("Pas")
	no.transform = o.origem * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-6.0)), Vector3(0, 8.6, 3.35))
	raiz.add_child(no)
	return raiz


func _cerca(o: Obra, pontos: Array) -> void:
	for i in pontos.size() - 1:
		var a: Vector2 = pontos[i]
		var b: Vector2 = pontos[i + 1]
		var n := maxi(roundi(a.distance_to(b) / 2.0), 1)
		for k in n:
			var p := chao(a.lerp(b, float(k) / n).x, a.lerp(b, float(k) / n).y)
			var q := chao(a.lerp(b, float(k + 1) / n).x, a.lerp(b, float(k + 1) / n).y)
			var eixo := q - p
			var base := Basis(eixo.normalized(), Vector3.UP, eixo.normalized().cross(Vector3.UP).normalized())
			base.x *= eixo.length() / 2.0
			o.peca("vila/Prop_WoodenFence_%s" % ["Single", "Extension1", "Extension2"][(k + i) % 3], Transform3D(base, (p + q) / 2.0))
			o.solido(Transform3D(base, (p + q) / 2.0 + Vector3.UP * 0.45), Vector3(2.0, 0.9, 0.15))


func _cercas() -> Node3D:
	var o := Obra.new()
	_cerca(o, [Vector2(16, 91), Vector2(48, 91), Vector2(48, 119)])
	_cerca(o, [Vector2(16, 97), Vector2(16, 119), Vector2(38, 119)])
	_cerca(o, [Vector2(13, 66), Vector2(13, 51), Vector2(29, 51), Vector2(29, 61)])
	_cerca(o, [Vector2(-39, 99), Vector2(-13, 99), Vector2(-13, 73), Vector2(-30, 73)])
	_cerca(o, [Vector2(-6, 45), Vector2(-6, 58), Vector2(-21, 58)])
	# Beira da estrada, dos dois lados, com falhas.
	_cerca(o, [Vector2(4, 46), Vector2(5, 56), Vector2(10, 68)])
	_cerca(o, [Vector2(-1, 88), Vector2(-3, 100), Vector2(-8, 112)])
	# Curral ao lado do celeiro.
	_cerca(o, [Vector2(62, 80), Vector2(74, 80), Vector2(74, 98), Vector2(62, 98)])
	return o.fechar("Cercas", 150.0)


func _tralhas_da_fazenda() -> Node3D:
	var o := Obra.new()
	for p in [Vector2(12, 100), Vector2(12, 103), Vector2(50, 104), Vector2(-11, 80), Vector2(-11, 90), Vector2(66, 90), Vector2(69, 84)]:
		_fardo(o, chao(p.x, p.y) + Vector3.UP * 0.58, _rng.randf_range(0, 180))
	for p in [Vector2(28.6, 63), Vector2(30, 63.6), Vector2(-22, 48)]:
		o.peca("objetos/FarmCrate_Carrot", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(p.x, p.y)))
	for p in [Vector2(55, 130), Vector2(62, 136)]:
		o.peca("objetos/FarmCrate_Apple", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(p.x, p.y)))
	# Placas de madeira nas encruzilhadas.
	for lugar in [[Vector2(10.5, 76), 20.0], [Vector2(3.4, 60), -70.0]]:
		_placa(o, lugar[0], lugar[1])
	return o.fechar("Tralhas", 110.0)


func _placa(o: Obra, onde: Vector2, giro: float) -> void:
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(giro)), chao(onde.x, onde.y))
	o.vara(base * Vector3(0, -0.2, 0), base * Vector3(0, 2.3, 0), 0.09, 0.07, "madeira_escura", true)
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		o.caixa(base * Transform3D(Basis(Vector3.UP, s * 0.35), Vector3(s * 0.35, 1.95 - i * 0.42, 0.06)), Vector3(1.05, 0.3, 0.06), "madeira_clara")


func _espantalho(onde: Vector2) -> Node3D:
	var o := Obra.new(chao(onde.x, onde.y), _rng.randf_range(150, 210))
	o.vara(Vector3(0, -0.2, 0), Vector3(0, 2.3, 0), 0.06, 0.05, "madeira_escura", true)
	o.vara(Vector3(-0.95, 1.62, 0), Vector3(0.95, 1.7, 0), 0.045, 0.04, "madeira_escura")
	# Camisa rasgada, mãos de palha, cabeça de saco e chapéu.
	o.vara(Vector3(0, 0.95, 0), Vector3(0, 1.72, 0), 0.34, 0.2, "vermelho")
	for s: float in [-1.0, 1.0]:
		o.vara(Vector3(s * 0.15, 1.64, 0), Vector3(s * 0.72, 1.62, 0), 0.14, 0.12, "vermelho")
		for k in 5:
			o.vara(Vector3(s * 0.72, 1.64, 0), Vector3(s * (1.0 + 0.04 * k), 1.45 + 0.09 * k, _rng.randf_range(-0.12, 0.12)), 0.025, 0.008, "palha")
	for k in 9:
		var a := TAU * k / 9.0
		o.vara(Vector3(cos(a) * 0.24, 1.0, sin(a) * 0.24), Vector3(cos(a) * 0.4, 0.62, sin(a) * 0.4), 0.03, 0.008, "palha")
	var cabeca := SphereMesh.new()
	cabeca.radius = 0.2
	cabeca.height = 0.44
	o.malha(cabeca, Obra.t(0, 1.95, 0), Obra.material("lona"))
	for s: float in [-1.0, 1.0]:
		o.caixa(Obra.t(s * 0.07, 2.0, 0.185), Vector3(0.05, 0.06, 0.03), "couro_escuro")
	o.caixa(Obra.t(0, 1.88, 0.185), Vector3(0.14, 0.025, 0.03), "couro_escuro")
	o.vara(Vector3(0, 2.09, 0), Vector3(0.02, 2.13, 0), 0.42, 0.4, "palha")
	o.vara(Vector3(0.02, 2.12, 0), Vector3(0.08, 2.5, -0.05), 0.2, 0.06, "palha")
	return o.fechar("Espantalho", 110.0)


func _ponte() -> Node3D:
	var o := Obra.new(Vector3(-3, 0, 129), 0.0)
	var meio := 7.0
	var arco := func(z: float) -> float: return 0.12 + 0.75 * (1.0 - pow(z / meio, 2.0))
	var ponta_a := chao(-3, 129 - meio).y
	var ponta_b := chao(-3, 129 + meio).y
	var piso := func(z: float) -> float: return arco.call(z) + lerpf(ponta_a, ponta_b, (z + meio) / (meio * 2.0))
	var n := 36
	for i in n:
		var z := -meio + (i + 0.5) * meio * 2.0 / n
		o.caixa(Obra.t(_rng.randf_range(-0.05, 0.05), piso.call(z), z, _rng.randf_range(-1.2, 1.2)), Vector3(3.7, 0.12, meio * 2.0 / n - 0.03), "madeira_clara")
	var trechos := 7
	for i in trechos:
		var za := -meio + i * meio * 2.0 / trechos
		var zb := za + meio * 2.0 / trechos
		var a := Vector3(0, piso.call(za) + 0.06, za)
		var b := Vector3(0, piso.call(zb) + 0.06, zb)
		var giro := Basis(Vector3.RIGHT, -atan2(b.y - a.y, zb - za))
		o.solido(Transform3D(giro, (a + b) / 2.0 - Vector3.UP * 0.2), Vector3(3.7, 0.4, a.distance_to(b) + 0.06))
		for s in [-1.75, 1.75]:
			o.vara(Vector3(s, a.y - 1.2 if i > 1 and i < 6 else a.y - 0.4, za), Vector3(s, a.y + 1.05, za), 0.11, 0.09, "madeira_escura")
			for h in [0.55, 0.98]:
				o.vara(a + Vector3(s, h, 0), b + Vector3(s, h, 0), 0.06, 0.06, "madeira")
			o.vara(a + Vector3(s * 0.8, -0.3, 0), b + Vector3(s * 0.8, -0.3, 0), 0.16, 0.16, "madeira_escura")
			o.solido(Transform3D(giro, (a + b) / 2.0 + Vector3(s, 0.5, 0)), Vector3(0.18, 1.1, a.distance_to(b)))
	for s in [-1.75, 1.75]:
		o.vara(Vector3(s, piso.call(meio) - 0.4, meio), Vector3(s, piso.call(meio) + 1.05, meio), 0.11, 0.09, "madeira_escura")
	# Rampa de tábuas em cada ponta: sem ela a cabeceira é um degrau que prende quem chega andando.
	for s: float in [-1.0, 1.0]:
		var alto := Vector3(0, piso.call(s * meio) + 0.06, s * meio)
		var baixo := Vector3(0, chao(-3, 129 + s * (meio + 1.6)).y - 0.06, s * (meio + 1.6))
		var ao_longo: Vector3 = (baixo - alto).normalized() * s
		var rampa := Transform3D(Basis(Vector3.RIGHT, Vector3.RIGHT.cross(-ao_longo), ao_longo), (alto + baixo) / 2.0)
		o.caixa(rampa * Obra.t(0, -0.1, 0), Vector3(3.5, 0.2, alto.distance_to(baixo) + 0.05), "madeira_clara", true)
	return o.fechar("Ponte", 170.0)


func _pier() -> Node3D:
	var o := Obra.new(Vector3(-46.0, Relevo.NIVEL_LAGO + 0.75, 97.0), 0.0)
	for i in 26:
		o.caixa(Obra.t(1.6 - i * 0.34, 0, 0, 90 + _rng.randf_range(-2, 2)), Vector3(2.0, 0.09, 0.3), "madeira_clara")
	for x in [1.0, -1.8, -4.6, -7.0]:
		for z in [-0.95, 0.95]:
			o.vara(Vector3(x, -3.2, z), Vector3(x, 0.5, z), 0.12, 0.1, "madeira_escura")
	o.solido(Obra.t(-2.7, -0.2, 0), Vector3(9.0, 0.5, 2.0))
	# Barco: casco de tábuas.
	var barco := Obra.t(-5.4, -0.75, 2.3, 8)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var y := 0.08 + k * 0.2
			var abre := 0.36 + k * 0.13
			o.vara(barco * Vector3(-1.1, y, s * abre), barco * Vector3(1.0, y, s * abre), 0.07, 0.07, "madeira")
			o.vara(barco * Vector3(1.0, y, s * abre), barco * Vector3(2.0, y + 0.12, 0), 0.07, 0.06, "madeira")
			o.vara(barco * Vector3(-1.1, y, s * abre), barco * Vector3(-1.5, y, 0), 0.07, 0.06, "madeira")
	o.caixa(barco * Obra.t(0, 0.05, 0), Vector3(2.3, 0.06, 0.7), "madeira_escura")
	o.caixa(barco * Obra.t(-0.4, 0.4, 0), Vector3(0.3, 0.06, 1.0), "madeira_clara")
	o.peca("objetos/Barrel", Obra.t(0.9, 0.05, 0.6))
	o.peca("objetos/Bucket_Wooden_1", Obra.t(-5.6, 0.05, -0.5))
	o.peca("objetos/Rope_1", Obra.t(-3.0, 0.08, 0.6))
	return o.fechar("Pier", 130.0)


# --- Posto da guarda ---

func _tenda(o: Obra, base: Transform3D, largura: float, fundo: float, alto: float, cor: String, forro: String) -> void:
	var l := largura / 2.0
	var f := fundo / 2.0
	var ponto := func(x: float, y: float, z: float) -> Vector3: return base * Vector3(x, y, z)
	for s: float in [-1.0, 1.0]:
		# Lona com barriga: duas faixas por lado.
		o.pano(ponto.call(0, alto, -f), ponto.call(0, alto, f), ponto.call(s * l * 0.6, alto * 0.42, f * 1.03), ponto.call(s * l * 0.6, alto * 0.42, -f * 1.03), cor)
		o.pano(ponto.call(s * l * 0.6, alto * 0.42, -f * 1.03), ponto.call(s * l * 0.6, alto * 0.42, f * 1.03), ponto.call(s * l, 0.02, f * 1.08), ponto.call(s * l, 0.02, -f * 1.08), forro)
		o.pano(ponto.call(0, alto, f), ponto.call(s * l * 0.22, alto * 0.2, f * 1.12), ponto.call(s * l * 0.8, 0.02, f * 1.1), ponto.call(s * l * 0.6, alto * 0.42, f), forro)
	o.pano(ponto.call(0, alto, -f), ponto.call(-l * 0.6, alto * 0.42, -f), ponto.call(l * 0.6, alto * 0.42, -f), ponto.call(0, alto, -f), cor)
	o.pano(ponto.call(-l * 0.6, alto * 0.42, -f), ponto.call(-l, 0.02, -f), ponto.call(l, 0.02, -f), ponto.call(l * 0.6, alto * 0.42, -f), cor)
	for z in [-f - 0.05, f + 0.05]:
		for s: float in [-1.0, 1.0]:
			o.vara(ponto.call(s * l * 1.02, -0.1, z * 1.05), ponto.call(-s * 0.16, alto + 0.35, z), 0.06, 0.045, "madeira_escura")
	o.vara(ponto.call(0, alto + 0.02, -f - 0.4), ponto.call(0, alto + 0.02, f + 0.4), 0.05, 0.05, "madeira_escura")
	o.solido(base * Obra.t(0, alto * 0.35, -fundo * 0.08), Vector3(largura * 0.85, alto * 0.7, fundo * 0.8))


func _fogueira(o: Obra, onde: Vector3, escala: float) -> void:
	for i in 9:
		var a := TAU * i / 9.0
		o.caixa(Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), a * 3.0), onde + Vector3(cos(a), 0.06, sin(a)) * 0.72 * escala), Vector3(0.34, 0.26, 0.28) * escala, "pedra")
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		o.vara(onde + Vector3(cos(a) * 0.55, 0.05, sin(a) * 0.55) * escala, onde + Vector3(-cos(a) * 0.08, 0.6, -sin(a) * 0.08) * escala, 0.08 * escala, 0.06 * escala, "madeira_escura")
	o.caixa(Transform3D(Basis.IDENTITY, onde + Vector3.UP * 0.05), Vector3(0.7, 0.1, 0.7) * escala, "brasa")
	o.fogo(onde, escala)


func _tocha(o: Obra, onde: Vector3, alto := 2.2) -> void:
	o.vara(onde + Vector3.DOWN * 0.3, onde + Vector3.UP * alto, 0.07, 0.06, "madeira_escura")
	o.vara(onde + Vector3.UP * (alto - 0.05), onde + Vector3.UP * (alto + 0.25), 0.09, 0.16, "ferro")
	o.fogo(onde + Vector3.UP * (alto + 0.12), 0.45)


func _espetos(o: Obra, a: Vector3, b: Vector3, alto := 1.5, para := Vector3.BACK) -> void:
	var n := maxi(int(a.distance_to(b) / 0.55), 2)
	o.vara(a + Vector3.UP * alto * 0.42, b + Vector3.UP * alto * 0.42, 0.1, 0.1, "madeira_escura")
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		var s := 1.0 if i % 2 == 0 else -0.55
		var topo := p + Vector3.UP * alto * _rng.randf_range(0.9, 1.15) + para * alto * 0.55 * s
		var pe := p - para * alto * 0.5 * s - Vector3.UP * 0.1
		o.vara(pe, pe.lerp(topo, 0.8), 0.085, 0.075, "madeira")
		o.vara(pe.lerp(topo, 0.8), topo, 0.075, 0.004, "madeira_clara")
	var eixo := b - a
	var base := Basis(eixo.normalized(), Vector3.UP, eixo.normalized().cross(Vector3.UP).normalized())
	o.solido(Transform3D(base, (a + b) / 2.0 + Vector3.UP * alto * 0.6), Vector3(eixo.length() + 0.3, alto * 1.4, 0.9))


func _palicada(o: Obra, a: Vector2, b: Vector2, alto := 3.0) -> void:
	var n := int(a.distance_to(b) / 0.36)
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		var p := chao(q.x, q.y)
		var h := alto * _rng.randf_range(0.92, 1.08)
		o.vara(p + Vector3.DOWN * 0.4, p + Vector3.UP * h, 0.19, 0.17, "madeira")
		o.vara(p + Vector3.UP * h, p + Vector3.UP * (h + 0.42), 0.17, 0.01, "madeira_clara")
	var meio := a.lerp(b, 0.5)
	var eixo := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	var base := Basis(eixo, Vector3.UP, eixo.cross(Vector3.UP))
	for h in [0.9, 2.2]:
		o.vara(chao(a.x, a.y) + Vector3.UP * h + base.z * 0.22, chao(b.x, b.y) + Vector3.UP * h + base.z * 0.22, 0.09, 0.09, "madeira_escura")
	o.solido(Transform3D(base, chao(meio.x, meio.y) + Vector3.UP * 1.6), Vector3(a.distance_to(b) + 0.3, 4.4, 0.5))


func _torre(o: Obra, base: Transform3D) -> void:
	for andar in 2:
		for lado in 4:
			for i in 2:
				var parede := base * Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO) * Obra.t(-1.0 + i * 2.0, andar * 3.0, 2.0)
				if andar == 0 and lado == 0 and i == 0:
					o.peca("vila/Wall_UnevenBrick_Door_Flat", parede)
					o.peca("vila/DoorFrame_Flat_WoodDark", parede)
					o.peca("vila/Door_8_Flat", parede * Obra.t(-0.5, 0, 0))
				elif andar == 1 and i == lado % 2:
					o.peca("vila/Wall_UnevenBrick_Window_Thin_Round", parede)
					o.peca("vila/Window_Thin_Round1", parede)
				else:
					o.peca("vila/Wall_UnevenBrick_Straight", parede)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				o.peca("vila/Corner_Exterior_Wood", base * Obra.t(sx * 2.0, andar * 3.0, sz * 2.0))
	# Mirante de madeira em balanço, com guarda-corpo e telhado.
	o.caixa(base * Obra.t(0, 6.1, 0), Vector3(5.6, 0.24, 5.6), "madeira")
	for lado in 4:
		var g := base * Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO)
		for i in 7:
			o.caixa(g * Obra.t(-2.4 + i * 0.8, 6.7, 2.68), Vector3(0.7, 1.0, 0.09), "madeira")
		o.caixa(g * Obra.t(0, 7.25, 2.7), Vector3(5.6, 0.14, 0.2), "madeira_escura")
		o.vara(g * Vector3(2.6, 6.1, 2.6), g * Vector3(2.6, 9.3, 2.6), 0.13, 0.12, "madeira_escura")
		o.vara(g * Vector3(-1.4, 4.6, 2.05), g * Vector3(-1.4, 6.0, 2.7), 0.1, 0.1, "madeira_escura")
		o.vara(g * Vector3(1.4, 4.6, 2.05), g * Vector3(1.4, 6.0, 2.7), 0.1, 0.1, "madeira_escura")
	o.peca("vila/Roof_Tower_RoundTiles", base * Obra.t(0, 9.5, 0, 0, 1.12))
	o.solido(base * Obra.t(0, 3.0, 0), Vector3(4.3, 6.4, 4.3))
	for h in [4.4]:
		o.peca("objetos/Banner_2_Cloth", base * Obra.t(1.0, h, 2.2, 0, 1.3))
	_tocha_de_parede(o, base * Obra.t(-0.1, 2.3, 2.12))


func _tocha_de_parede(o: Obra, base: Transform3D) -> void:
	o.peca("objetos/Torch_Metal", base)
	o.fogo(base * Vector3(0, 0.45, 0.33), 0.35)


func _posto() -> Node3D:
	var o := Obra.new()
	var g := func(x: float, z: float, giro := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, deg_to_rad(giro)), chao(x, z))
	_torre(o, g.call(10.5, 153, -90))
	_tenda(o, g.call(-10, 147, 70), 3.4, 4.2, 2.5, "lona_azul", "lona")
	_tenda(o, g.call(-10.5, 153.5, 100), 3.4, 4.2, 2.5, "lona_azul", "lona")
	_fogueira(o, chao(-5, 150), 1.0)
	for giro in [0.0, 120.0, 240.0]:
		var lugar: Transform3D = g.call(-5, 150)
		o.vara(lugar * (Basis(Vector3.UP, deg_to_rad(giro)) * Vector3(-0.8, 0.2, 1.9)), lugar * (Basis(Vector3.UP, deg_to_rad(giro)) * Vector3(0.8, 0.2, 1.9)), 0.22, 0.2, "madeira", true)
	o.peca("objetos/WeaponStand", g.call(6.2, 156, 180))
	o.peca("objetos/WeaponStand", g.call(-6.4, 156.2, 180))
	o.peca("objetos/Crate_Wooden", g.call(6.6, 149, 10))
	o.peca("objetos/Crate_Wooden", g.call(7.6, 148.2, 40))
	o.peca("objetos/Barrel", g.call(6.4, 147.7))
	o.peca("objetos/Barrel_Apples", g.call(-7.6, 144.6))
	o.solido((g.call(7.0, 148.4) as Transform3D) * Obra.t(0, 0.5, 0), Vector3(2.0, 1.0, 2.0))
	o.peca("objetos/Table_Large", g.call(5.6, 143.8, 90))
	o.peca("objetos/Bench", g.call(4.7, 143.8, 90))
	o.peca("objetos/Dummy", g.call(-13.5, 142.5, 60))
	o.peca("objetos/Dummy", g.call(-11.8, 141.0, 40))
	for lado in [-1.0, 1.0]:
		_tocha(o, chao(lado * 4.2, 159.2), 2.6)
		# Portal de toras com escudo e estandarte.
		var pe := chao(lado * 3.6, 160.6)
		o.vara(pe + Vector3.DOWN * 0.4, pe + Vector3.UP * 5.2, 0.24, 0.2, "madeira", true)
		o.peca("objetos/Banner_2_Cloth", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 1.25), chao(lado * 2.3, 160.6) + Vector3.UP * 4.75))
		o.peca("objetos/Banner_2_Cloth", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.25), chao(lado * 2.3, 160.75) + Vector3.UP * 4.75))
	var viga := chao(0, 160.6).y + 4.85
	o.vara(Vector3(-4.6, viga, 160.6), Vector3(4.6, viga, 160.6), 0.2, 0.2, "madeira")
	o.peca("objetos/Shield_Wooden", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 1.8), Vector3(0, viga, 160.35)))
	_palicada(o, Vector2(-4.4, 160.6), Vector2(-17, 160.2))
	_palicada(o, Vector2(4.4, 160.6), Vector2(17, 160.2))
	return o.fechar("Posto")


func _barricadas_da_floresta() -> Node3D:
	var o := Obra.new()
	for par in [[-20, -27, 162], [-30, -37, 161], [-41, -48, 163], [20, 27, 161.5], [30, 36, 161]]:
		_espetos(o, chao(par[0], par[2]), chao(par[1], par[2] + _rng.randf_range(-1, 1)), 1.6)
	return o.fechar("Barricadas", 140.0)


# --- Floresta ---

func _hera(o: Obra, base: Transform3D) -> void:
	o.peca("vila/Prop_Vine%d" % [1, 2, 4, 5, 6][_rng.randi() % 5], base * Obra.t(_rng.randf_range(-0.3, 0.3), _rng.randf_range(1.6, 2.3), 0.12))


func _coluna(o: Obra, onde: Vector3, alto: float, inclina := 0.0) -> void:
	var topo := onde + Vector3(inclina * alto, alto, 0)
	o.caixa(Transform3D(Basis.IDENTITY, onde + Vector3.UP * 0.12), Vector3(1.0, 0.4, 1.0), "pedra")
	o.vara(onde + Vector3.DOWN * 0.3, topo, 0.38, 0.34, "pedra", true)
	if alto > 3.2:
		o.caixa(Transform3D(Basis.IDENTITY, topo), Vector3(0.95, 0.34, 0.95), "pedra")


func _ruina() -> Node3D:
	var o := Obra.new(chao(-39, 240), 12.0)
	# Capela sem teto, de 10 por 14 m, com a frente virada para a trilha (+Z local fica para trás).
	var afunda := [0.0, 0.0, 0.9, 1.9, 1.4, 0.3]
	for lado in 4:
		var n := 5 if lado % 2 == 0 else 7
		var longe := 7.0 if lado % 2 == 0 else 5.0
		for i in n:
			var some: float = afunda[(i * 7 + lado * 3) % afunda.size()]
			if (lado == 2 and i == 2) or (lado == 1 and i in [3, 4]) or (lado == 0 and i == 3):
				continue # porta e rombos; o do lado, de 4 m, é por onde a navegação entra
			var base := Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO) * Obra.t(-n + 1.0 + i * 2.0, -some, longe)
			base = base * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.03, 0.03)), Vector3.ZERO)
			var janela := i % 2 == 1
			o.peca("vila/Wall_UnevenBrick_%s" % ("Window_Wide_Round" if janela else "Straight"), base)
			o.peca("vila/Wall_UnevenBrick_%s" % ("Window_Wide_Round" if janela else "Straight"), base * Obra.t(0, 0, -0.22, 180))
			o.solido(base * Obra.t(0, 1.55, -0.1), Vector3(2.0, 3.1, 0.55))
			if _rng.randf() < 0.75:
				_hera(o, base)
			if _rng.randf() < 0.5:
				_hera(o, base * Obra.t(0, 0, -0.22, 180))
	# Segundo andar que sobrou no fundo.
	for i in [1, 2]:
		var alto := Obra.t(-4.0 + i * 2.0, 3.0, 7.0)
		o.peca("vila/Wall_UnevenBrick_Window_Wide_Round", alto)
		o.peca("vila/Wall_UnevenBrick_Window_Wide_Round", alto * Obra.t(0, 0, -0.22, 180))
		_hera(o, alto)
	for x in 5:
		for z in 7:
			if _rng.randf() < 0.78:
				o.peca("vila/Floor_UnevenBrick", Transform3D(Basis(Vector3(_rng.randf_range(-0.02, 0.02), 1, _rng.randf_range(-0.02, 0.02)).normalized(), 0), Vector3(-4 + x * 2, 0.05, -6 + z * 2)))
	_coluna(o, Vector3(-2.6, 0, -3.5), 3.6)
	_coluna(o, Vector3(2.6, 0, -3.5), 1.7)
	_coluna(o, Vector3(-2.6, 0, 1.0), 2.3, 0.06)
	_coluna(o, Vector3(2.6, 0, 1.0), 3.6)
	o.vara(Vector3(3.4, 0.36, -6.0), Vector3(0.6, 0.36, -4.6), 0.36, 0.36, "pedra", true) # coluna caída
	# Altar.
	o.caixa(Obra.t(0, 0.25, 4.9), Vector3(3.4, 0.5, 2.2), "pedra", true)
	o.caixa(Obra.t(0, 0.95, 5.2), Vector3(2.0, 0.9, 0.9), "pedra", true)
	for i in 46:
		var p := Vector3(_rng.randf_range(-7, 7), 0.12, _rng.randf_range(-9, 8))
		o.peca("vila/Prop_Brick%d" % (1 + i % 4), Transform3D(Basis(Vector3(_rng.randf(), 1, _rng.randf()).normalized(), _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.0, 2.2)), p))
	_fogueira(o, Vector3(0, 0.05, -1.4), 0.8)
	o.peca("objetos/Cauldron", Obra.t(1.7, 0.05, 2.6))
	return o.fechar("Ruina")


## Pilares antigos soltos na mata: marcam as trilhas e contam que ali já houve gente.
func _marcos() -> Node3D:
	var o := Obra.new()
	for m in [[Vector2(9.5, 199), 2.6, 0.12], [Vector2(-1.5, 204.5), 1.3, 0.0], [Vector2(12, 334), 3.4, -0.08], [Vector2(11, 341), 1.5, 0.05], [Vector2(-42, 268), 2.4, 0.15], [Vector2(15.5, 292), 2.0, -0.1]]:
		_coluna(o, chao(m[0].x, m[0].y), m[1], m[2])
	# Círculo de pedras em pé em volta da área de Lycaon, fora do alcance do corpo dele. A casa que
	# falta é a da trilha que entra.
	for i in 9:
		var a := TAU * i / 9.0
		var p := Relevo.LYCAON + Vector2(cos(a), sin(a)) * 39.0
		var alto := _rng.randf_range(2.2, 4.2)
		var base := Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, _rng.randf_range(-0.14, 0.14)), chao(p.x, p.y) + Vector3.UP * (alto / 2.0 - 0.4))
		if i != 8:
			o.caixa(base, Vector3(0.8, alto, 1.5), "pedra", true)
	# Tronco sobre o riacho, ao lado do vau da trilha principal.
	var a := chao(14.5, 247)
	var b := chao(12.0, 259)
	o.vara(a + Vector3.UP * 0.35, b + Vector3.UP * 0.35, 0.5, 0.42, "madeira", true)
	return o.fechar("Marcos")


func _caveira(o: Obra, base: Transform3D, escala := 1.0) -> void:
	var e := func(x: float, y: float, z: float) -> Vector3: return base * (Vector3(x, y, z) * escala)
	var cranio := SphereMesh.new()
	cranio.radius = 0.2 * escala
	cranio.height = 0.36 * escala
	cranio.radial_segments = 10
	cranio.rings = 6
	o.malha(cranio, base * Obra.t(0, 0.1 * escala, 0), Obra.material("osso"))
	o.vara(e.call(0, 0.02, 0.08), e.call(0, -0.12, 0.3), 0.13 * escala, 0.08 * escala, "osso")
	for s: float in [-1.0, 1.0]:
		o.caixa(base * Obra.t(s * 0.08 * escala, 0.08 * escala, 0.165 * escala), Vector3(0.07, 0.08, 0.06) * escala, "couro_escuro")
		o.vara(e.call(s * 0.14, 0.18, 0), e.call(s * 0.42, 0.28, 0), 0.06 * escala, 0.045 * escala, "osso")
		o.vara(e.call(s * 0.42, 0.28, 0), e.call(s * 0.5, 0.58, 0.06), 0.045 * escala, 0.005, "osso")


func _totem(o: Obra, onde: Vector3, giro: float, alto := 3.4) -> void:
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(giro)), onde)
	o.vara(base * Vector3(0, -0.4, 0), base * Vector3(0, alto, 0), 0.2, 0.14, "madeira_escura", true)
	_caveira(o, base * Obra.t(0, alto + 0.05, 0.05), 1.5)
	o.vara(base * Vector3(-0.8, alto * 0.72, 0), base * Vector3(0.8, alto * 0.76, 0), 0.07, 0.06, "madeira_escura")
	for s: float in [-1.0, 1.0]:
		var topo := base * Vector3(s * 0.62, alto * 0.74, 0)
		o.pano(topo + base.basis.x * -0.18, topo + base.basis.x * 0.18, topo + base.basis.x * 0.1 + Vector3.DOWN * 1.1, topo + base.basis.x * -0.14 + Vector3.DOWN * 0.85, "vermelho")
	o.peca("objetos/Shield_Wooden", base * Obra.t(0, alto * 0.5, 0.18, 0, 1.3))
	_caveira(o, base * Obra.t(0.1, alto * 0.25, 0.2), 0.8)


func _estandarte(o: Obra, onde: Vector3, giro: float, alto := 5.0) -> void:
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(giro)), onde)
	o.vara(base * Vector3(0, -0.4, 0), base * Vector3(0, alto, 0), 0.12, 0.08, "madeira_escura", true)
	o.vara(base * Vector3(-0.9, alto - 0.35, 0.1), base * Vector3(0.9, alto - 0.35, 0.1), 0.06, 0.06, "madeira_escura")
	var y := alto - 0.4
	o.pano(base * Vector3(-0.8, y, 0.12), base * Vector3(0.8, y, 0.12), base * Vector3(0.7, y - 1.6, 0.2), base * Vector3(-0.74, y - 1.6, 0.2), "vermelho")
	# Barra rasgada em pontas.
	for i in 4:
		var x := -0.74 + i * 0.36
		o.pano(base * Vector3(x, y - 1.6, 0.2), base * Vector3(x + 0.36, y - 1.6, 0.2), base * Vector3(x + 0.2, y - 1.95 - 0.35 * _rng.randf(), 0.16), base * Vector3(x + 0.12, y - 2.0, 0.16), "vermelho")
	_caveira(o, base * Obra.t(0, y - 0.75, 0.16), 1.1)
	_caveira(o, base * Obra.t(0, alto + 0.05, 0), 0.9)


func _barraca_goblin(o: Obra, base: Transform3D, raio: float, alto: float) -> void:
	# Cone de couro remendado sobre estacas que passam do topo.
	var n := 9
	var topo := base * Vector3(0, alto, 0)
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var pa := base * Vector3(sin(a) * raio, -0.1, cos(a) * raio)
		var pb := base * Vector3(sin(b) * raio, -0.1, cos(b) * raio)
		o.vara(pa, pa.lerp(topo, 1.14), 0.07, 0.04, "madeira_escura")
		if i == 0:
			o.pano(topo, topo, pa.lerp(topo, 0.62), pb.lerp(topo, 0.62), "couro")
			continue # entrada
		var meio_a := pa.lerp(topo, 0.45) - Vector3.UP * 0.12
		var meio_b := pb.lerp(topo, 0.45) - Vector3.UP * 0.12
		o.pano(topo, topo, meio_b, meio_a, "couro" if i % 2 == 0 else "couro_escuro")
		o.pano(meio_a, meio_b, pb, pa, "couro_escuro" if i % 3 == 0 else "couro")
	o.solido(base * Obra.t(0, alto * 0.35, -raio * 0.12), Vector3(raio * 1.35, alto * 0.7, raio * 1.35))


func _acampamento() -> Node3D:
	var o := Obra.new()
	var centro := Vector2(36, 302)
	_fogueira(o, chao(centro.x, centro.y), 1.7)
	# Porco... ou coisa pior, no espeto.
	var fogo := chao(centro.x, centro.y)
	for s: float in [-1.0, 1.0]:
		o.vara(fogo + Vector3(s * 1.7, -0.2, 0), fogo + Vector3(s * 1.6, 1.7, 0), 0.08, 0.06, "madeira_escura", true)
	o.vara(fogo + Vector3(-1.9, 1.6, 0), fogo + Vector3(1.9, 1.6, 0), 0.05, 0.05, "ferro")
	o.vara(fogo + Vector3(-0.6, 1.58, 0), fogo + Vector3(0.6, 1.58, 0), 0.3, 0.24, "couro")
	for i in 6:
		var a := TAU * i / 6.0 + 0.1
		if i == 3:
			continue # entrada, virada para a trilha
		var p := centro + Vector2(cos(a), sin(a)) * 11.5
		_barraca_goblin(o, Transform3D(Basis(Vector3.UP, atan2(centro.x - p.x, centro.y - p.y)), chao(p.x, p.y)), _rng.randf_range(2.0, 2.7), _rng.randf_range(3.0, 4.0))
	for lado in [-1.0, 1.0]:
		var p := chao(22.5, 294 + lado * 3.4 + 0.5)
		_totem(o, p, -90.0, 3.6)
		_tocha(o, chao(24.5, 294 + lado * 3.0), 2.4)
	_espetos(o, chao(21.5, 301), chao(23.5, 309), 1.8, Vector3.LEFT)
	_espetos(o, chao(24.5, 312), chao(31, 317), 1.8, Vector3(-0.6, 0, 0.8))
	_espetos(o, chao(27, 287), chao(34, 284.5), 1.8, Vector3.FORWARD)
	_estandarte(o, chao(42, 309), -140.0, 6.0)
	_estandarte(o, chao(30.5, 309.5), 150.0, 5.4)
	for item in [["objetos/Barrel", 43.5, 296.5], ["objetos/Crate_Wooden", 44.6, 297.4], ["objetos/Crate_Wooden", 36.6, 291.2], ["objetos/Barrel_Apples", 38.0, 290.8], ["objetos/WeaponStand", 41.0, 305.8], ["objetos/Cage_Small", 31.3, 307.2], ["objetos/Bag", 42.6, 297.2], ["objetos/Pouch_Large", 40, 298]]:
		o.peca(item[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(item[1], item[2])))
	for i in 14:
		var a := _rng.randf() * TAU
		var p := centro + Vector2(cos(a), sin(a)) * _rng.randf_range(3, 9)
		_osso_solto(o, chao(p.x, p.y))
	return o.fechar("Acampamento")


func _osso_solto(o: Obra, onde: Vector3) -> void:
	var g := Basis(Vector3.UP, _rng.randf() * TAU) * Vector3(_rng.randf_range(0.15, 0.32), 0, 0)
	o.vara(onde - g + Vector3.UP * 0.06, onde + g + Vector3.UP * 0.05, 0.035, 0.035, "osso")
	for s: float in [-1.0, 1.0]:
		o.vara(onde + g * s * 0.95 + Vector3.UP * 0.02, onde + g * s * 1.1 + Vector3.UP * 0.1, 0.06, 0.05, "osso")


## Onde a trilha estreita entre pedras: barricada de carga roubada.
func _emboscada() -> Node3D:
	var o := Obra.new()
	_espetos(o, chao(5.0, 219.5), chao(8.6, 221.5), 1.5, Vector3(0, 0, -1))
	_espetos(o, chao(14.4, 222.5), chao(18, 220.5), 1.5, Vector3(0, 0, -1))
	_totem(o, chao(6.8, 215.5), 190.0, 2.8)
	for item in [["objetos/Crate_Wooden", 15.8, 218.4], ["objetos/Barrel", 16.9, 217.6], ["vila/Prop_Crate", 14.9, 216.8], ["objetos/Bag", 5.6, 217.3]]:
		o.peca(item[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(item[1], item[2])))
	o.solido(Transform3D(Basis.IDENTITY, chao(16, 217.7) + Vector3.UP * 0.5), Vector3(2.4, 1.0, 1.8))
	# Rodas e tábuas em volta da carroça perdida.
	for i in 12:
		var p := chao(-9 + _rng.randf_range(-3.5, 3.5), 316 + _rng.randf_range(-3, 3))
		o.caixa(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.1), p + Vector3.UP * 0.06), Vector3(_rng.randf_range(0.6, 1.4), 0.05, 0.16), "madeira_clara")
	for item in [["objetos/Crate_Wooden", -11.6, 318.4], ["objetos/Barrel", -6.2, 318.6], ["objetos/Vase_Rubble_Medium", -7, 314], ["objetos/FarmCrate_Apple", -11.8, 314.6]]:
		o.peca(item[0], Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), chao(item[1], item[2])))
	return o.fechar("Emboscada", 140.0)


func _mirante() -> Node3D:
	var centro := chao(Relevo.MIRANTE.x, Relevo.MIRANTE.y)
	var o := Obra.new(centro, 0.0)
	# Vigia de pedra em ruína: a base (1,6 m) só se alcança pulando.
	o.caixa(Obra.t(1.6, 0.8, 0), Vector3(3.2, 1.6, 3.2), "pedra", true)
	o.caixa(Obra.t(1.6, 1.62, 0), Vector3(3.5, 0.18, 3.5), "pedra")
	for i in 3:
		var lado := Obra.t(1.6, 1.6, 0, 90.0 * i) * Obra.t(0.7 * (i - 1), -[0.6, 0.0, 1.4][i], 1.55)
		o.peca("vila/Wall_UnevenBrick_Straight", lado)
		o.peca("vila/Wall_UnevenBrick_Straight", lado * Obra.t(0, 0, -0.2, 180))
		_hera(o, lado)
	for i in 16:
		o.peca("vila/Prop_Brick%d" % (1 + i % 4), Transform3D(Basis(Vector3(_rng.randf(), 1, _rng.randf()).normalized(), _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.2, 2.4)), Vector3(_rng.randf_range(-2.5, 5), 0.1, _rng.randf_range(-3.5, 3.5))))
	return o.fechar("Mirante")


# --- Clareira do rei ---

func _passagem() -> Node3D:
	var o := Obra.new()
	for lado in [-1.0, 1.0]:
		_totem(o, chao(lado * 5.6, 389), 180.0, 4.6)
		_tocha(o, chao(lado * 4.6, 392), 2.8)
		_espetos(o, chao(lado * 5.2, 396), chao(lado * 7.6, 398), 2.0, Vector3.FORWARD)
	return o.fechar("Passagem")


func _arena() -> Node3D:
	var o := Obra.new()
	var c := Relevo.ARENA
	# Doze mastros em volta: estandarte e tocha se revezam, com espetos entre eles.
	for i in 14:
		var a := TAU * (i + 0.5) / 14.0 - PI / 2.0
		var d := Vector2(cos(a), sin(a))
		var p := c + d * 30.5
		var giro := rad_to_deg(atan2(-d.x, -d.y))
		if absf(p.x) < 7.5:
			continue
		if i % 2 == 0:
			_estandarte(o, chao(p.x, p.y), giro, 6.2)
		else:
			_tocha(o, chao(p.x, p.y), 3.2)
			_espetos(o, chao((c + d.rotated(0.09) * 32.5).x, (c + d.rotated(0.09) * 32.5).y), chao((c + d.rotated(-0.09) * 32.5).x, (c + d.rotated(-0.09) * 32.5).y), 2.2, Vector3(-d.x, 0, -d.y))
	for i in 60:
		var a := _rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * _rng.randf_range(12, 31)
		_osso_solto(o, chao(p.x, p.y))
	for i in 6: # costelas de alguma coisa enorme
		for s: float in [-1.0, 1.0]:
			var pe := chao(-21 + s * 1.5, 446 + i * 1.3) + Vector3.DOWN * 0.2
			var tam := 2.6 - absf(i - 2.5) * 0.4
			o.vara(pe, pe + Vector3(s * 0.5, tam * 0.6, 0), 0.13, 0.11, "osso", true)
			o.vara(pe + Vector3(s * 0.5, tam * 0.6, 0), pe + Vector3(-s * 0.6, tam, 0.1), 0.11, 0.03, "osso")
	return o.fechar("Arena")


## A saída para Alvorada: um portal antigo no fim do desfiladeiro, com raízes por cima e o túnel atrás.
## Tem sorteio próprio, senão mudaria as peças feitas antes.
func _desfiladeiro() -> Node3D:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 5
	var o := _boca_de_tunel(chao(Relevo.BOCA.x, Relevo.BOCA.y), -90.0, sorte, {"sol": Color(1.0, 0.80, 0.50), "mata": Color(0.26, 0.30, 0.10)})
	var raiz := o.fechar("Desfiladeiro")
	raiz.add_child(_estrada_velha(sorte))
	return raiz


## Portal de pedra abraçado por raízes e um túnel em curva atrás, com a claridade da outra região no fim. É igual
## dos dois lados da serra. +Z local olha para quem chega. `outro_lado`: cores de `Claridade`; sem nada, as de Firstia.
func _boca_de_tunel(onde: Vector3, giro: float, sorte: RandomNumberGenerator, outro_lado := {}) -> Obra:
	var o := Obra.new(onde, giro)
	# Umbrais de blocos gastos e a verga partida, com as duas metades escoradas uma na outra.
	for lado: float in [-1.0, 1.0]:
		for i in 5:
			var gira := Basis(Vector3.UP, sorte.randf_range(-0.09, 0.09))
			var fundo := 1.7 - i * 0.07
			o.caixa(Transform3D(gira, Vector3(lado * (3.25 - i * 0.05), i * 1.02 + 0.3, sorte.randf_range(-0.08, 0.08))), Vector3(1.6 - i * 0.05, 1.0, fundo), "pedra", true)
		o.caixa(Transform3D(Basis(Vector3.BACK, -lado * 0.13), Vector3(lado * 2.0, 5.55, 0)), Vector3(4.3, 0.95, 1.5), "pedra", true)
		o.caixa(Obra.t(lado * 3.25, 0.0, 0.1), Vector3(2.1, 0.7, 2.2), "pedra", true)
	o.caixa(Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 5.95, 0.1)), Vector3(1.0, 1.0, 1.6), "pedra")
	# O túnel anda 4 m; dali em diante ele se estreita e dobra, e parece mais fundo do que é.
	for lado: float in [-1.0, 1.0]:
		o.solido(Obra.t(lado * 4.0, 2.5, -5.0), Vector3(1.6, 7.0, 9.0))
	o.caixa(Obra.t(0, 6.3, -5.0), Vector3(9.6, 1.2, 9.0), "pedra", true)
	o.solido(Obra.t(0, 2.5, -8.0), Vector3(6.6, 7.0, 0.3))
	_abobada(o, sorte)
	var saida := _pe(o, TUNEL[-1][1], TUNEL[-1][0])
	o.cena("res://mundo/claridade.tscn", Transform3D(Basis.IDENTITY, saida), outro_lado)
	# Samambaias e pedras na saída, recortadas contra a luz.
	for p: Array in [["Fern_1", -1.25, 0.25, 0.62], ["Fern_1", 1.2, 0.4, 0.5], ["Plant_1", 0.75, 0.15, 0.6], ["Rock_Medium_2", 1.5, 0.9, 0.35], ["Rock_Medium_1", -1.6, 1.2, 0.3]]:
		var pe := _pe(o, saida.x + p[1], saida.z + p[2])
		o.peca("natureza/" + p[0], Obra.t(pe.x, pe.y, pe.z, sorte.randf() * 360.0, p[3]))
	# Rocha em volta do portal, até emendar nos dois lados do paredão.
	for p: Array in [
		[-5.5, 0.0, -0.9, 1.5], [5.6, 0.0, -0.8, 1.6], [-5.6, 2.6, -1.3, 1.5], [5.7, 2.8, -1.2, 1.4], [-5.4, 5.0, -1.6, 1.6], [5.5, 5.2, -1.6, 1.6],
		[-3.0, 6.6, -2.2, 1.4], [0.2, 7.0, -2.6, 1.6], [3.2, 6.7, -2.2, 1.5], [-4.6, 8.6, -4.0, 2.0], [0.6, 9.2, -4.6, 2.2], [5.0, 8.8, -4.2, 2.0],
		[-3.9, 0.0, 2.3, 0.6], [4.0, 0.0, 2.8, 0.7], [-3.6, 0.0, 5.6, 0.4],
	]:
		var base := Basis(Vector3.UP, sorte.randf() * TAU).scaled(Vector3(p[3], p[3] * 1.15, p[3]))
		o.peca("natureza/Rock_Medium_%d" % sorte.randi_range(1, 3), Transform3D(base, Vector3(p[0], p[1] - 0.3, p[2])))
		if p[1] < 1.0:
			o.solido(Obra.t(p[0], 1.0, p[2]), Vector3(p[3] * 1.6, 3.0, p[3] * 1.6))
	# Raízes que saem da rocha do alto, correm coladas na pedra e entram no chão. Altura negativa: conta do chão.
	for r: Array in [
		[0.40, Vector3(-1.5, 7.9, -1.6), Vector3(-2.0, 6.7, 0.2), Vector3(-2.7, 5.5, 0.86), Vector3(-3.5, 4.2, 0.90), Vector3(-3.0, 2.7, 0.92), Vector3(-3.5, 1.2, 1.0), Vector3(-3.7, -0.1, 1.9), Vector3(-3.3, -0.6, 3.5)],
		[0.27, Vector3(-3.9, 7.6, -1.4), Vector3(-3.7, 6.2, 0.2), Vector3(-3.9, 5.0, 0.80), Vector3(-3.2, 3.5, 1.02), Vector3(-3.8, 2.0, 0.95), Vector3(-3.1, 0.9, 1.15), Vector3(-2.9, -0.06, 1.75), Vector3(-2.2, -0.4, 2.9)],
		[0.17, Vector3(-0.8, 7.2, -1.2), Vector3(-1.3, 6.2, 0.70), Vector3(-2.0, 5.2, 0.78), Vector3(-2.45, 4.3, 0.62), Vector3(-2.38, 2.9, 0.40), Vector3(-2.42, 1.4, 0.55), Vector3(-2.15, -0.05, 1.25), Vector3(-1.5, -0.3, 2.0)],
		[0.42, Vector3(1.9, 8.0, -1.7), Vector3(1.9, 6.8, 0.1), Vector3(2.9, 5.5, 0.86), Vector3(3.6, 4.0, 0.90), Vector3(3.2, 2.5, 0.92), Vector3(3.7, 1.1, 1.02), Vector3(3.6, -0.1, 1.9), Vector3(3.2, -0.6, 3.6)],
		[0.25, Vector3(4.2, 7.5, -1.4), Vector3(4.0, 6.2, 0.2), Vector3(3.6, 5.0, 0.84), Vector3(2.9, 3.7, 0.92), Vector3(3.1, 2.1, 0.96), Vector3(2.7, 0.9, 1.1), Vector3(2.5, -0.06, 1.7), Vector3(1.8, -0.4, 2.7)],
		# Esta atravessa a verga inteira e desce pelo outro umbral: é ela que segura as duas metades.
		[0.23, Vector3(3.0, 7.3, -1.2), Vector3(1.9, 6.3, 0.62), Vector3(0.7, 5.85, 0.95), Vector3(-0.7, 5.75, 0.92), Vector3(-1.9, 5.35, 0.84), Vector3(-2.75, 4.4, 0.90), Vector3(-2.65, 2.4, 0.90), Vector3(-2.95, 0.9, 1.2), Vector3(-3.2, -0.06, 1.9), Vector3(-3.0, -0.3, 2.7)],
	]:
		_raiz(o, r.slice(1), r[0], sorte)
	for p: Array in [[-3.3, 3.9, 0.80], [2.5, 3.6, 0.72], [3.7, 2.6, 0.80], [-1.2, 3.7, 0.72]]:
		o.peca("vila/Prop_Vine%d" % [1, 2, 4, 5, 6][sorte.randi() % 5], Obra.t(p[0], p[1], p[2]))
	for lado: float in [-1.0, 1.0]:
		_tocha(o, Vector3(lado * 2.75, -0.2, 1.7), 2.5)
	return o


## Seções do túnel, da boca à saída: z, centro em x, meia largura, altura, claridade da pedra.
const TUNEL := [
	[-0.55, 0.0, 2.7, 5.25, 0.62], [-1.6, 0.0, 3.15, 5.35, 0.50], [-2.8, 0.05, 3.2, 5.0, 0.38], [-4.0, 0.2, 3.0, 4.6, 0.30],
	[-5.0, 0.5, 2.7, 4.1, 0.28], [-5.9, 0.9, 2.35, 3.6, 0.32], [-6.7, 1.3, 2.1, 3.3, 0.42], [-7.4, 1.65, 1.95, 3.1, 0.55], [-7.75, 1.85, 1.85, 3.0, 0.60],
]


## Ponto do chão embaixo de (x, z) da obra, nas coordenadas dela.
func _pe(o: Obra, x: float, z: float) -> Vector3:
	var fora := o.origem * Vector3(x, 0, z)
	return Vector3(x, chao(fora.x, fora.z).y - o.origem.origin.y, z)


## A casca do túnel, vista por dentro: rocha quebrada em facetas e o piso gasto por cima do terreno.
func _abobada(o: Obra, sorte: RandomNumberGenerator) -> void:
	const ARCO := 13
	const PISO := 8
	var aneis := []
	for s: Array in TUNEL:
		var anel := []
		var base := maxf(_pe(o, s[1], s[0]).y, 0.0) # o piso sobe ou desce com o terreno, e o teto vai com ele
		for i in ARCO:
			var a := PI * i / (ARCO - 1)
			var bruto := sorte.randf_range(-0.06, 0.24) * (0.5 if s[2] < 2.0 else 1.0)
			var x: float = s[1] + signf(cos(a)) * pow(absf(cos(a)), 0.72) * (s[2] - bruto)
			var pe := _pe(o, x, s[0])
			anel.append([Vector3(x, pe.y - 0.1 if i in [0, ARCO - 1] else base + pow(sin(a), 0.8) * (s[3] - bruto), s[0] + sorte.randf_range(-0.12, 0.12)), s[4] * sorte.randf_range(0.85, 1.1)])
		for i in range(1, PISO): # da esquerda para a direita, fechando o anel
			var p := _pe(o, lerpf(s[1] - s[2], s[1] + s[2], float(i) / PISO), s[0])
			anel.append([p + Vector3.UP * (0.07 + 0.16 * pow(absf(i * 2.0 / PISO - 1.0), 2.0) + sorte.randf() * 0.03), s[4] * sorte.randf_range(0.95, 1.25)])
		aneis.append(anel)
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	m.set_smooth_group(-1)
	var n: int = aneis[0].size()
	for j in aneis.size() - 1:
		for i in n:
			var quatro := [aneis[j][i], aneis[j][(i + 1) % n], aneis[j + 1][(i + 1) % n], aneis[j + 1][i]]
			for k in [0, 2, 1, 0, 3, 2]:
				m.set_color(Color(quatro[k][1], quatro[k][1], quatro[k][1]))
				m.set_uv(Vector2.ZERO)
				m.add_vertex(quatro[k][0])
	m.generate_normals()
	m.index()
	o.malha(m.commit(), Transform3D.IDENTITY, Obra.material("pedra_funda"))


func _estrada_velha(sorte: RandomNumberGenerator) -> Node3D:
	# Marcos da estrada velha: na entrada do atalho, na boca do desfiladeiro e no meio dele.
	var estrada := Obra.new()
	for m: Array in [[27.5, 350.2, 1.5, 0.10], [29.0, 360.2, 2.3, -0.06], [47.5, 357.2, 1.3, 0.16], [60.5, 355.4, 2.7, 0.05], [61.5, 345.2, 1.9, -0.12]]:
		_coluna(estrada, chao(m[0], m[1]), m[2], m[3])
	# Lajes que sobraram do calçamento.
	for i in 60:
		var p := Vector2(sorte.randf_range(-1.0, 1.0) * 1.9, 0)
		var x := 66.0 + i * 0.28
		p += Vector2(x, 352.0).lerp(Vector2(x, 356.0), smoothstep(62.0, 76.0, x))
		p = Vector2(p.x, p.y + sorte.randf_range(-1.7, 1.7))
		var laje := Transform3D(Basis(Vector3.UP, sorte.randf() * TAU) * Basis(Vector3.RIGHT, sorte.randf_range(-0.05, 0.05)), chao(p.x, p.y) + Vector3.UP * 0.01)
		estrada.caixa(laje, Vector3(sorte.randf_range(0.5, 1.0), 0.1, sorte.randf_range(0.4, 0.8)), "pedra")
	return estrada.fechar("EstradaVelha")


## Raiz que passa pelos pontos, grossa no alto e fina na ponta, com nós, casca ao comprido e musgo em cima.
## Ponto de altura negativa fica a essa distância do chão.
func _raiz(o: Obra, pontos: Array, grossa: float, sorte: RandomNumberGenerator) -> void:
	const LADOS := 9
	var curva := Curve3D.new()
	curva.bake_interval = 0.1
	var fixos: Array[Vector3] = []
	for p: Vector3 in pontos:
		fixos.append(_pe(o, p.x, p.z) + Vector3.UP * p.y if p.y < 0.0 else p)
	for i in fixos.size():
		var braco := (fixos[mini(i + 1, fixos.size() - 1)] - fixos[maxi(i - 1, 0)]) / 6.0
		curva.add_point(fixos[i], -braco, braco)
	var total := curva.get_baked_length()
	var n := ceili(total / 0.16)
	var fase := sorte.randf() * TAU
	var m := SurfaceTool.new()
	m.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lado := Vector3.RIGHT
	for i in n + 1:
		var t := float(i) / n
		var c := curva.sample_baked(t * total)
		var rumo := (curva.sample_baked(minf(t * total + 0.08, total)) - curva.sample_baked(maxf(t * total - 0.08, 0.0))).normalized()
		lado = (lado - rumo * lado.dot(rumo)).normalized() # o anterior, endireitado: a casca não torce nas dobras
		var outro := rumo.cross(lado)
		var raio := grossa * (1.0 - 0.72 * pow(t, 1.3)) * (1.0 + 0.10 * sin(t * total * 2.1 + fase) + 0.07 * sin(t * total * 5.3 + fase * 2.0))
		for k in LADOS + 1:
			var a := TAU * k / LADOS
			var para := lado * cos(a) + outro * sin(a)
			var gomo := 1.0 + 0.13 * sin(a * 3.0 + t * total * 0.8 + fase)
			var musgo := smoothstep(0.35, 0.85, para.y + 0.35 * sin(t * total * 3.0 + a + fase)) * (1.0 - t * 0.5)
			m.set_color(Color(0.78, 0.66, 0.54).lerp(Color(0.50, 0.74, 0.28), musgo * 0.85))
			m.set_uv(Vector2(float(k) / LADOS * 1.0, t * total * 0.45))
			m.set_normal(para)
			m.add_vertex(c + para * raio * gomo)
	for i in n:
		for k in LADOS:
			var b := i * (LADOS + 1) + k
			for indice in [b, b + LADOS + 1, b + 1, b + 1, b + LADOS + 1, b + LADOS + 2]:
				m.add_index(indice)
	m.generate_tangents()
	o.malha(m.commit(), Transform3D.IDENTITY, Obra.material("raiz"))
