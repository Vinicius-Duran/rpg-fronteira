class_name Construtor
extends RefCounted

## Monta um prédio com as peças de `modelos/vila` a partir de uma ficha de `dados/firstia.json`.
## Grade do kit: parede de 2 m de largura por 3 m de altura, face externa em +Z. O prédio tem a
## frente em +Z e a cumeeira do telhado ao longo de Z.
##
## Ficha: nome, x, z, giro (graus), larg e comp (múltiplos de 2), andares e, se quiser fugir do
## padrão: titulo (placa), material por andar, avanco [x, z] (quanto o andar de cima é maior que o
## térreo), frente/direita/fundo/esquerda (uma sequência de letras por andar, ver VAOS), base (altura
## do embasamento, com escada), telhado (telha, torre, plano), achatar (altura do telhado), sacada,
## chamine, lucarnas, trepadeira, aberto (tem interior), alto (o salão vai até o telhado; sem ele o
## térreo tem forro e os outros andares são maciços), vitrine (vidro transparente: da rua se vê o
## interior), piso, anexos (outras fichas, em coordenadas do prédio) e as cores telha, reboco e madeira.
## y é a altura do chão. O material "tora" é a parede de toras de Secondil (ver toras.gd), na cor `tora`;
## com telhado "tabuinha", o telhado e as empenas também são de madeira.

const MODULO := 2.0
const ANDAR := 3.0
const ESPESSURA := 0.26
const VAO_PORTA := 1.2
const ALTURA_PORTA := 2.4
## Subida do telhado por metro, do beiral à cumeeira (medida nas peças).
const INCLINACAO := 1.26
## Quanto o forro fica abaixo das telhas.
const FOLGA_FORRO := 0.4

## p porta, j janela larga, f janela fina, l parede lisa, d parede com escora, g treliça, . vão livre
const VAOS := "pjfldga."
const LADOS := ["frente", "direita", "fundo", "esquerda"]

## Recebe piso e forro de quem tem interior; nulo usa as mesmas peças da fachada.
var dentro: Pecas
var _pecas: Pecas
var _raiz: Node3D
var _corpo: StaticBody3D
var _sorte := RandomNumberGenerator.new()


## `raiz` recebe corpo de colisão, portas e placa; `pecas` recebe as malhas.
func _init(raiz: Node3D, pecas: Pecas) -> void:
	_raiz = raiz
	_pecas = pecas


func erguer(ficha: Dictionary, pai := Transform3D.IDENTITY) -> StaticBody3D:
	var base := pai * lugar(ficha)
	_sorte.seed = hash(str(ficha.get("nome", "")) + str(ficha["x"]) + str(ficha["z"]))
	_corpo = StaticBody3D.new()
	_corpo.name = str(ficha.get("nome", "anexo")).to_pascal_case()
	_raiz.add_child(_corpo)
	var corpo := _corpo
	var alto: float = ficha.get("base", 0.0)
	if alto > 0.0:
		_embasamento(ficha, base, alto)
	var pe := base * Transform3D(Basis.IDENTITY, Vector3(0.0, alto, 0.0))
	var andares: int = ficha["andares"]
	for andar in andares:
		_andar(ficha, pe, andar)
	_telhado(ficha, pe * Transform3D(Basis.IDENTITY, Vector3(0.0, andares * ANDAR, 0.0)))
	_enfeites(ficha, pe)
	if ficha.get("aberto", false):
		_piso(ficha, pe)
		if andares_abertos(ficha) < andares:
			_teto(ficha, pe)
	for anexo: Dictionary in ficha.get("anexos", []):
		var completo := anexo.duplicate()
		for herdado in ["telha", "reboco", "madeira"]:
			if ficha.has(herdado) and not completo.has(herdado):
				completo[herdado] = ficha[herdado]
		erguer(completo, base)
	return corpo


static func lugar(ficha: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(ficha.get("giro", 0.0))), Vector3(ficha["x"], ficha.get("y", 0.0), ficha["z"]))


## Largura e comprimento do andar: os de cima podem avançar sobre a rua.
static func medidas(ficha: Dictionary, andar: int) -> Vector2:
	var planta := Vector2(ficha["larg"], ficha["comp"])
	if andar > 0:
		var avanco: Array = ficha.get("avanco", [0, 0])
		planta += Vector2(avanco[0], avanco[1])
	return planta


## Quantos andares, de baixo para cima, são ocos.
static func andares_abertos(ficha: Dictionary) -> int:
	if not ficha.get("aberto", false):
		return 0
	return ficha["andares"] if ficha.get("alto", false) else 1


## Altura do ponto mais alto, sem chaminé.
static func altura(ficha: Dictionary) -> float:
	var topo: float = ficha.get("base", 0.0) + ficha["andares"] * ANDAR
	match ficha.get("telhado", "telha"):
		"telha", "tabuinha":
			topo += medidas(ficha, ficha["andares"] - 1).x / 2.0 * INCLINACAO * ficha.get("achatar", 1.0)
		"torre":
			topo += 5.0
		_:
			topo += 0.9
	return topo


func _cores(ficha: Dictionary, andar := 0) -> Dictionary:
	var cores := {"madeira": ficha.get("madeira", "a08a7a"), "telha": ficha.get("telha", "a8452c")}
	cores["reboco"] = ficha.get("reboco", "e8dcc4")
	cores["tora"] = _cor_da_tora(ficha)
	if not ficha.get("vitrine", false):
		cores["vidro"] = "aceso"
	if andar > 0:
		cores["tijolo"] = "reboco"
	return cores


# --- Paredes ---

func _andar(ficha: Dictionary, pe: Transform3D, andar: int) -> void:
	var planta := medidas(ficha, andar)
	var material := _material(ficha, andar)
	var cores := _cores(ficha, andar)
	var oco := andar < andares_abertos(ficha)
	for lado in 4:
		var largura := planta.x if lado % 2 == 0 else planta.y
		var fundo := (planta.y if lado % 2 == 0 else planta.x) / 2.0
		var giro := Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3(0.0, andar * ANDAR, 0.0))
		var desenho := _desenho(ficha, lado, andar, int(largura / MODULO))
		for i in desenho.length():
			var onde := pe * giro * Transform3D(Basis.IDENTITY, Vector3(-largura / 2.0 + 1.0 + i * MODULO, 0.0, fundo))
			_vao(desenho[i], material, andar, onde, cores, ficha)
		if oco:
			_colisao_parede(desenho, largura, pe * giro * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, fundo)))
		_quina(material, pe * giro * Transform3D(Basis.IDENTITY, Vector3(largura / 2.0, 0.0, fundo)), cores)
	if not oco:
		_caixa_solida(pe * Transform3D(Basis.IDENTITY, Vector3(0.0, (andar + 0.5) * ANDAR, 0.0)), Vector3(planta.x, ANDAR, planta.y))
	var antes := medidas(ficha, andar - 1)
	if andar > 0 and planta != antes:
		_forro_do_avanco(pe * Transform3D(Basis.IDENTITY, Vector3(0.0, andar * ANDAR, 0.0)), antes, planta, cores, oco)


func _material(ficha: Dictionary, andar: int) -> String:
	var lista: Array = ficha.get("material", ["pedra", "reboco"])
	return lista[mini(andar, lista.size() - 1)]


## Letras de um lado. Sem ficha, sorteia: porta no meio da frente, janelas, e poucos vãos no fundo.
func _desenho(ficha: Dictionary, lado: int, andar: int, modulos: int) -> String:
	var dado: Variant = ficha.get(LADOS[lado])
	if dado is Array and andar < dado.size():
		assert(str(dado[andar]).length() == modulos, "%s: %s tem %d módulos" % [ficha.get("nome"), LADOS[lado], modulos])
		return dado[andar]
	var letras := ""
	for i in modulos:
		var numero := _sorte.randf()
		if lado == 0:
			letras += "j" if numero < 0.75 else "f"
		elif lado == 2:
			letras += "f" if numero < 0.3 else "l"
		else:
			letras += "j" if numero < 0.35 else ("f" if numero < 0.55 else ("d" if numero < 0.75 else "l"))
	if lado == 0 and andar == 0:
		letras[ficha.get("porta", modulos / 2)] = "p"
	return letras


func _vao(letra: String, material: String, andar: int, onde: Transform3D, cores: Dictionary, ficha: Dictionary) -> void:
	assert(letra in VAOS)
	if letra == ".":
		return
	if letra == "a":
		_pecas.por("vila/Wall_Arch", onde, cores)
		return
	if material == "tora":
		_vao_de_tora(letra, andar, onde, cores, ficha)
		return
	var pedra := material == "pedra"
	var tipo := "vila/Wall_UnevenBrick_" if pedra else "vila/Wall_Plaster_"
	match letra:
		"p":
			var redonda := pedra or _sorte.randf() < 0.5
			var forma := "Round" if redonda else "Flat"
			_pecas.por(tipo + "Door_" + forma, onde, cores)
			_pecas.por("vila/DoorFrame_%s_%s" % [forma, "Brick" if pedra and andar == 0 else "WoodDark"], onde, cores)
			_porta(ficha, onde, forma, andar, cores)
		"j":
			var reta := not pedra and (andar > 0 or _sorte.randf() < 0.5)
			var forma := "Flat" if reta else "Round"
			var parede := "Window_Wide_" + forma
			if reta and andar > 0:
				parede += "2"
			_pecas.por(tipo + parede, onde, cores)
			_pecas.por("vila/Window_Wide_%s1" % forma, onde, cores)
			if _sorte.randf() < 0.55:
				_pecas.por("vila/WindowShutters_Wide_%s_Open" % forma, onde, cores)
			elif _sorte.randf() < 0.35:
				_pecas.por("vila/Window_Roof_Wide", onde, cores)
		"f":
			_pecas.por(tipo + "Window_Thin_Round", onde, cores)
			_pecas.por("vila/Window_Thin_Round1", onde, cores)
		"g":
			_pecas.por("vila/Wall_Plaster_WoodGrid", onde, cores)
		"d":
			_pecas.por(tipo + ("Straight" if pedra else ("Straight_L" if _sorte.randf() < 0.5 else "Straight_R")), onde, cores)
		_:
			_pecas.por(tipo + ("Straight" if pedra or andar > 0 else "Straight_Base"), onde, cores)


func _vao_de_tora(letra: String, andar: int, onde: Transform3D, cores: Dictionary, ficha: Dictionary) -> void:
	var tipo: String = {"p": "porta", "j": "janela", "f": "fresta"}.get(letra, "parede")
	_pecas.por("tora/%s_%s" % [tipo, _cor_da_tora(ficha)], onde)
	match tipo:
		"porta":
			_pecas.por("vila/DoorFrame_Flat_WoodDark", onde, cores)
			_porta(ficha, onde, "Flat", andar, cores)
		"janela":
			_pecas.por("vila/Window_Wide_Flat1", onde, cores)
			if _sorte.randf() < 0.7:
				_pecas.por("vila/WindowShutters_Wide_Flat_Open", onde, cores)
		"fresta":
			_pecas.por("vila/Window_Thin_Flat1", onde, cores)


static func _cor_da_tora(ficha: Dictionary) -> String:
	return ficha.get("tora", "8a6844")


func _porta(ficha: Dictionary, onde: Transform3D, forma: String, andar: int, cores: Dictionary) -> void:
	var peca := "vila/Door_%s_%s" % [[1, 2, 4, 8][_sorte.randi() % 4] if not ficha.get("vitrine", false) else 4, forma]
	var dobradica := onde * Transform3D(Basis.IDENTITY, Vector3(-0.51, 0.0, -0.1))
	if ficha.get("aberto", false) and andar == 0:
		var porta := Porta.new()
		porta.peca = peca
		porta.cores = cores
		porta.transform = dobradica
		_raiz.add_child(porta)
	else:
		_pecas.por(peca, dobradica, cores)


func _quina(material: String, onde: Transform3D, cores: Dictionary) -> void:
	if material == "tora":
		_pecas.por("tora/quina_" + cores["tora"], onde)
	elif material == "pedra":
		# A peça de pedra vem para a quina (+X, -Z); esta é a (+X, +Z).
		_pecas.por("vila/Corner_Exterior_Brick", onde * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO), cores)
	else:
		_pecas.por("vila/Corner_Exterior_Wood", onde, cores)


## Tábuas por baixo do andar que avança, com a viga na borda e escoras até a parede do térreo.
func _forro_do_avanco(nivel: Transform3D, embaixo: Vector2, em_cima: Vector2, cores: Dictionary, oco: bool) -> void:
	if not oco:
		for x in int(em_cima.x / MODULO):
			for z in int(em_cima.y / MODULO):
				_pecas.por("vila/Floor_WoodDark", nivel * Transform3D(Basis.IDENTITY,
					Vector3(-em_cima.x / 2.0 + 1.0 + x * MODULO, 0.0, -em_cima.y / 2.0 + 1.0 + z * MODULO)), cores)
	for lado in 4:
		var largura := em_cima.x if lado % 2 == 0 else em_cima.y
		var fundo := (em_cima.y if lado % 2 == 0 else em_cima.x) / 2.0
		var recuo := fundo - (embaixo.y if lado % 2 == 0 else embaixo.x) / 2.0
		var giro := Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO)
		for i in int(largura / MODULO):
			_pecas.por("vila/Wall_BottomCover", nivel * giro * Transform3D(Basis.IDENTITY,
				Vector3(-largura / 2.0 + 1.0 + i * MODULO, 0.0, fundo)), cores)
		if recuo <= 0.0:
			continue
		if oco: # salão alto: tábuas só na beirada que avança, para o vão ficar livre
			for i in int(largura / MODULO):
				_pecas.por("vila/Floor_WoodDark", nivel * giro * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, recuo / MODULO)),
					Vector3(-largura / 2.0 + 1.0 + i * MODULO, 0.0, fundo - recuo / 2.0)), cores)
			_caixa_solida(nivel * giro * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.05, fundo - recuo / 2.0)), Vector3(largura, 0.2, recuo))
		var embaixo_largura := embaixo.x if lado % 2 == 0 else embaixo.y
		for i in int(embaixo_largura / MODULO) + 1:
			var x := clampf(-embaixo_largura / 2.0 + i * MODULO, -embaixo_largura / 2.0 + 0.12, embaixo_largura / 2.0 - 0.12)
			_pecas.por("vila/Prop_Support", nivel * giro * Transform3D(Basis.from_scale(Vector3(1.2, 0.75, recuo * 0.5)),
				Vector3(x, -0.02 - 2.92 * 0.75, fundo - recuo)), cores)


# --- Telhado ---

func _telhado(ficha: Dictionary, topo: Transform3D) -> void:
	var planta := medidas(ficha, ficha["andares"] - 1)
	var cores := _cores(ficha)
	match ficha.get("telhado", "telha"):
		"torre":
			_pecas.por("vila/Roof_Tower_RoundTiles", topo * Transform3D(Basis.from_scale(Vector3(planta.x / 4.0, 1.0, planta.y / 4.0)), Vector3.ZERO), cores)
			_caixa_solida(topo * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, 0.0)), Vector3(planta.x * 0.6, 4.0, planta.y * 0.6))
		"plano":
			_ameias(topo, planta, cores)
		"tabuinha":
			var altura := roundi(ficha.get("achatar", 1.0) * 100.0)
			_pecas.por("tora/telhado_%dx%d_%d_%s" % [planta.x, planta.y, altura, cores["telha"]], topo)
			for lado in 2:
				_pecas.por("tora/oitao_%d_%d_%s" % [planta.x, altura, cores["tora"]], topo * Transform3D(Basis(Vector3.UP, lado * PI), Vector3.ZERO)
					* Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, planta.y / 2.0)))
			_colisao_telhado(ficha, topo, planta, INCLINACAO * altura / 100.0)
		_:
			var achatar: float = ficha.get("achatar", 1.0)
			var escala := Transform3D(Basis.from_scale(Vector3(1.0, achatar, 1.0)), Vector3.ZERO)
			_pecas.por("vila/Roof_RoundTiles_%dx%d" % [planta.x, planta.y], topo * escala, cores)
			for lado in 2:
				_pecas.por("vila/Roof_Front_Brick%d" % planta.x, topo * Transform3D(Basis(Vector3.UP, lado * PI), Vector3.ZERO)
					* Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, planta.y / 2.0)) * escala, cores)
			_colisao_telhado(ficha, topo, planta, INCLINACAO * achatar)
			if andares_abertos(ficha) == ficha["andares"] and ficha.has("lucarnas"):
				_forro(topo, planta, INCLINACAO * achatar)


## Tábuas por baixo do telhado: a moldura de trás da lucarna atravessa as telhas e apareceria solta.
func _forro(topo: Transform3D, planta: Vector2, inclinacao: float) -> void:
	var agua := Vector2(planta.x / 2.0, planta.x / 2.0 * inclinacao).length()
	var fileiras := ceili(agua / MODULO)
	for lado in 2:
		var plano := topo * Transform3D(Basis(Vector3.UP, lado * PI), Vector3.ZERO) \
			* Transform3D(Basis(Vector3.BACK, -atan(inclinacao)), Vector3(0.0, planta.x / 2.0 * inclinacao - FOLGA_FORRO, 0.0))
		for i in fileiras:
			for z in int(planta.y / MODULO):
				_pecas.por("vila/Floor_WoodDark", plano * Transform3D(Basis.from_scale(Vector3(agua / fileiras / MODULO, 1.0, 1.0)),
					Vector3((i + 0.5) * agua / fileiras, 0.0, -planta.y / 2.0 + 1.0 + z * MODULO)))


func _ameias(topo: Transform3D, planta: Vector2, cores: Dictionary) -> void:
	_caixa_solida(topo, Vector3(planta.x, 0.3, planta.y))
	_pecas.por("caixa/rustica", topo * Transform3D(Basis.from_scale(Vector3(planta.x + 0.3, 0.3, planta.y + 0.3)), Vector3(0.0, 0.05, 0.0)), cores)
	for lado in 4:
		var largura := planta.x if lado % 2 == 0 else planta.y
		var fundo := (planta.y if lado % 2 == 0 else planta.x) / 2.0
		for i in int(largura) + 1:
			if i % 2 == 0:
				_pecas.por("caixa/pedra", topo * Transform3D(Basis(Vector3.UP, lado * PI / 2.0), Vector3.ZERO)
					* Transform3D(Basis.from_scale(Vector3(0.8, 0.9, 0.4)), Vector3(-largura / 2.0 + i, 0.6, fundo)), cores)


## Fechado: um prisma. Aberto: duas águas e dois oitões, para a câmera caber embaixo do telhado.
func _colisao_telhado(ficha: Dictionary, topo: Transform3D, planta: Vector2, inclinacao: float) -> void:
	var meia := planta.x / 2.0 + 0.9
	var beiral := planta.y / 2.0 + 0.8
	# As telhas ficam meio metro acima do forro.
	var cume := planta.x / 2.0 * inclinacao + 0.55 * inclinacao
	var beira := cume - meia * inclinacao
	if andares_abertos(ficha) < ficha["andares"]:
		_convexa(topo, [Vector3(-meia, beira, -beiral), Vector3(meia, beira, -beiral), Vector3(0.0, cume, -beiral),
			Vector3(-meia, beira, beiral), Vector3(meia, beira, beiral), Vector3(0.0, cume, beiral)])
		return
	# Grossa o bastante para a câmera parar antes do forro.
	var grossura := 0.7
	for lado: float in [-1.0, 1.0]:
		var agua := []
		for z: float in [-beiral, beiral]:
			for desce: float in [0.0, -grossura]:
				agua.append(Vector3(0.0, cume + desce, z))
				agua.append(Vector3(lado * meia, beira + desce, z))
		_convexa(topo, agua)
		var oitao := []
		for z: float in [0.0, ESPESSURA]:
			oitao.append(Vector3(-planta.x / 2.0, 0.0, lado * (planta.y / 2.0 - z)))
			oitao.append(Vector3(planta.x / 2.0, 0.0, lado * (planta.y / 2.0 - z)))
			oitao.append(Vector3(0.0, planta.x / 2.0 * inclinacao, lado * (planta.y / 2.0 - z)))
		_convexa(topo, oitao)


# --- Colisão ---

func _colisao_parede(desenho: String, largura: float, onde: Transform3D) -> void:
	for i in desenho.length():
		var x := -largura / 2.0 + 1.0 + i * MODULO
		match desenho[i]:
			".":
				pass
			"a":
				# Os pilares do arco param o herói, mas a câmera passa: finos assim, só a fariam pular.
				var pilares := StaticBody3D.new()
				pilares.collision_layer = Mundo.CAMADA_MURO_INVISIVEL
				_raiz.add_child(pilares)
				for lado: float in [-1.0, 1.0]:
					_caixa_solida(onde * Transform3D(Basis.IDENTITY, Vector3(x + lado * 0.9, ANDAR / 2.0, -0.08)), Vector3(0.2, ANDAR, ESPESSURA), pilares)
			"p":
				var lateral := (MODULO - VAO_PORTA) / 2.0
				for lado: float in [-1.0, 1.0]:
					_caixa_solida(onde * Transform3D(Basis.IDENTITY, Vector3(x + lado * (1.0 - lateral / 2.0), ANDAR / 2.0, -0.08)),
						Vector3(lateral, ANDAR, ESPESSURA))
				_caixa_solida(onde * Transform3D(Basis.IDENTITY, Vector3(x, (ANDAR + ALTURA_PORTA) / 2.0, -0.08)),
					Vector3(VAO_PORTA, ANDAR - ALTURA_PORTA, ESPESSURA))
			_:
				_caixa_solida(onde * Transform3D(Basis.IDENTITY, Vector3(x, ANDAR / 2.0, -0.08)), Vector3(MODULO, ANDAR, ESPESSURA))


func _caixa_solida(onde: Transform3D, tamanho: Vector3, corpo := _corpo) -> void:
	var forma := BoxShape3D.new()
	forma.size = tamanho
	_juntar_forma(forma, onde, corpo)


func _convexa(onde: Transform3D, pontos: Array) -> void:
	var forma := ConvexPolygonShape3D.new()
	forma.points = PackedVector3Array(pontos)
	_juntar_forma(forma, onde)


func _juntar_forma(forma: Shape3D, onde: Transform3D, corpo := _corpo) -> void:
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.transform = onde
	corpo.add_child(colisao)


# --- Base, piso e enfeites ---

## Alicerce de pedra com escada até a porta da frente.
func _embasamento(ficha: Dictionary, base: Transform3D, alto: float) -> void:
	var planta := Vector2(ficha["larg"], ficha["comp"])
	_pecas.por("caixa/pedra", base * Transform3D(Basis.from_scale(Vector3(planta.x + 0.3, alto, planta.y + 0.3)), Vector3(0.0, alto / 2.0, 0.0)))
	_caixa_solida(base * Transform3D(Basis.IDENTITY, Vector3(0.0, alto / 2.0, 0.0)), Vector3(planta.x + 0.3, alto, planta.y + 0.3))
	var x := x_da_porta(ficha)
	# A escada do kit sobe 1 m em 2 m, na direção de -Z.
	var z := planta.y / 2.0 + 1.1
	_pecas.por("vila/Stairs_Exterior_Straight", base * Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(1.0, alto, 1.0)), Vector3(x, 0.0, z)))
	_convexa(base, [Vector3(x - 1.0, alto, z - 1.0), Vector3(x + 1.0, alto, z - 1.0), Vector3(x - 1.0, 0.0, z - 1.0),
		Vector3(x + 1.0, 0.0, z - 1.0), Vector3(x - 1.0, 0.0, z + 1.1), Vector3(x + 1.0, 0.0, z + 1.1)])


func _piso(ficha: Dictionary, pe: Transform3D, peca := "", altura := 0.02) -> void:
	if peca == "":
		peca = "vila/Floor_" + str(ficha.get("piso", "WoodDark"))
	var destino := dentro if dentro else _pecas
	for x in int(ficha["larg"] / MODULO):
		for z in int(ficha["comp"] / MODULO):
			destino.por(peca, pe * Transform3D(Basis.IDENTITY,
				Vector3(-ficha["larg"] / 2.0 + 1.0 + x * MODULO, altura, -ficha["comp"] / 2.0 + 1.0 + z * MODULO)))


## Forro do térreo: tábuas e vigas de parede a parede.
func _teto(ficha: Dictionary, pe: Transform3D) -> void:
	_piso(ficha, pe, "vila/Floor_WoodDark", ANDAR - 0.06)
	var destino := dentro if dentro else _pecas
	for i in range(1, int(ficha["comp"] / MODULO)):
		# A viga é a quina de madeira deitada: 3 m de peça esticados até a largura da sala.
		destino.por("vila/Corner_Exterior_Wood", pe * Transform3D(Basis(Vector3.BACK, -PI / 2.0) * Basis.from_scale(Vector3(1.1, ficha["larg"] / ANDAR, 1.1)),
			Vector3(-ficha["larg"] / 2.0, ANDAR - 0.14, -ficha["comp"] / 2.0 + i * MODULO)), _cores(ficha))


func _enfeites(ficha: Dictionary, pe: Transform3D) -> void:
	var cores := _cores(ficha)
	var andares: int = ficha["andares"]
	var planta := medidas(ficha, andares - 1)
	var topo := andares * ANDAR
	var achatar: float = ficha.get("achatar", 1.0)
	if ficha.get("chamine", false):
		var x := planta.x * 0.27
		var y := topo + (planta.x / 2.0 - x) * INCLINACAO * achatar - 0.35
		_pecas.por("vila/Prop_Chimney", pe * Transform3D(Basis.IDENTITY, Vector3(-x, y, -planta.y * 0.22)), cores)
	for i: int in ficha.get("lucarnas", 0):
		# Alterna as duas águas; a peça sai do telhado para +X.
		var lado := i % 2
		var z := (floorf(i / 2.0) - (ceilf(ficha["lucarnas"] / 2.0) - 1.0) / 2.0) * 3.4
		_pecas.por("vila/Roof_Dormer_RoundTile", pe * Transform3D(Basis(Vector3.UP, lado * PI), Vector3.ZERO)
			* Transform3D(Basis.IDENTITY, Vector3(planta.x / 2.0 - 2.0, topo + 0.55 * achatar, z)), cores)
	if ficha.has("sacada"):
		_sacada(ficha, pe, cores)
	if ficha.get("trepadeira", false):
		_trepadeira(ficha, pe, planta, topo)


## Três ramos: dois na frente, um na lateral. Na casa térrea eles desviam da porta.
func _trepadeira(ficha: Dictionary, pe: Transform3D, planta: Vector2, topo: float) -> void:
	var terrea: bool = ficha["andares"] == 1
	# Os ramos 5 e 6 têm folhas que atravessariam a parede de quem tem interior.
	var rasa: bool = terrea or ficha.get("aberto", false)
	var porta := x_da_porta(ficha)
	for i in 3:
		var x := _sorte.randf_range(-planta.x / 2.0 + 1.0, planta.x / 2.0 - 1.0)
		if terrea and absf(x - porta) < 1.6:
			x = porta + (1.6 if x > porta else -1.6)
		var onde := Transform3D(Basis.IDENTITY, Vector3(x, topo - 0.7 - i * 0.9 * float(not terrea), planta.y / 2.0 + 0.08))
		if i == 2:
			onde = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(planta.x / 2.0 + 0.08, topo - 0.8, x * 0.8))
		_pecas.por("vila/Prop_Vine%d" % [1, 1 if rasa else 6, 1 if rasa else 5][i], pe * onde)


## Posição da porta do térreo ao longo da frente.
static func x_da_porta(ficha: Dictionary) -> float:
	var modulo: int = ficha.get("porta", int(ficha["larg"] / MODULO) / 2)
	if ficha.has("frente"):
		modulo = maxi(str(ficha["frente"][0]).find("p"), 0)
	return -ficha["larg"] / 2.0 + 1.0 + modulo * MODULO


## Sacada na frente: {"andar": 1, "de": módulo inicial, "ate": módulo final}.
func _sacada(ficha: Dictionary, pe: Transform3D, cores: Dictionary) -> void:
	var dados: Dictionary = ficha["sacada"]
	var planta := medidas(ficha, dados["andar"])
	var fundo := 0.65
	var grade := "vila/Balcony_%s_Straight" % ficha.get("grade", "Cross")
	var nivel := pe * Transform3D(Basis.IDENTITY, Vector3(0.0, dados["andar"] * ANDAR, planta.y / 2.0 + fundo))
	var esmaga := Basis.from_scale(Vector3(1.0, 1.0, fundo))
	for i in range(int(dados["de"]), int(dados["ate"]) + 1):
		var x := -planta.x / 2.0 + 1.0 + i * MODULO
		_pecas.por("vila/Floor_WoodDark", nivel * Transform3D(esmaga, Vector3(x, 0.02, 0.0)), cores)
		_pecas.por(grade, nivel * Transform3D(Basis.IDENTITY, Vector3(x, 0.0, fundo - 1.0)), cores)
		for canto: float in [-0.9, 0.9]:
			_pecas.por("vila/Prop_Support", nivel * Transform3D(Basis.from_scale(Vector3(1.0, 0.7, fundo)), Vector3(x + canto, -0.02 - 2.92 * 0.7, -fundo)), cores)
	var meio := (float(dados["de"]) + float(dados["ate"])) / 2.0
	var largura := (float(dados["ate"]) - float(dados["de"]) + 1.0) * MODULO
	var centro := -planta.x / 2.0 + 1.0 + meio * MODULO
	for lado: float in [-1.0, 1.0]:
		_pecas.por(grade, nivel * Transform3D(Basis(Vector3.UP, lado * PI / 2.0) * Basis.from_scale(Vector3(fundo, 1.0, 1.0)),
			Vector3(centro + lado * (largura / 2.0 - 1.0), 0.0, 0.0)), cores)
	_caixa_solida(nivel * Transform3D(Basis.IDENTITY, Vector3(centro, -0.05, 0.0)), Vector3(largura, 0.2, fundo * 2.0))
	_caixa_solida(nivel * Transform3D(Basis.IDENTITY, Vector3(centro, 0.55, fundo)), Vector3(largura, 1.1, 0.12))
