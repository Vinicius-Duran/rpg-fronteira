class_name Secondil
extends Cidade

## A vila de caçadores no fim da Floresta da Alvorada: paliçada com passadiço e torres, três patamares
## seguros por arrimos de toras, casas de madeira e as ruas de terra, que são do terreno da região.
## O que existe e onde fica está em dados/secondil.json.

const DADOS := "res://dados/secondil.json"
const ALTURA_PALICADA := 5.4
const ALTURA_PASSADICO := 3.3
const MEIO_PORTAO := 3.2
## Acima das estacas só o corpo do herói bate: dos telhados daria para saltar para fora.
const ALTURA_BARREIRA := 24.0

var _sorte := RandomNumberGenerator.new()


func _ready() -> void:
	_abrir(DADOS)
	# Os móveis e barracas são os de Firstia; aqui só se escreve o que é próprio da vila.
	dados["conjuntos"].merge(JSON.parse_string(FileAccess.get_file_as_string(Firstia.DADOS))["conjuntos"])
	_sorte.seed = 2
	var madeira := Pecas.new()
	_montar_palicada(madeira)
	_montar_portao(madeira)
	for torre: Array in dados["torres"]:
		_montar_torre(madeira, Vector2(torre[0], torre[1]), torre[2], torre[3])
	for linha: Array in dados["arrimos"]:
		_arrimo(madeira, Vector2(linha[0], linha[1]), Vector2(linha[2], linha[3]))
	for faixa: Array in dados["assoalhos"]:
		_assoalho(madeira, faixa)
	for cerca: Array in dados["cercas"]:
		_cerca(madeira, Vector2(cerca[0], cerca[1]), Vector2(cerca[2], cerca[3]))
	madeira.montar(self, 0.0, true, ["/"])
	_montar_predios()
	_montar_ruas()
	_marcar_gente()
	_atualizar_noite()


## Chão da região, com as coordenadas da vila (a cena fica na origem).
static func chao(p: Vector2) -> float:
	return Mundo.altura_em(p.x, p.y)


## O que se pisa ali: "madeira" nos prédios abertos e nos assoalhos, "terra" no resto.
func superficie_em(ponto: Vector3) -> String:
	for ficha: Dictionary in dados["predios"]:
		if ficha.get("aberto", false):
			var dentro := Construtor.lugar(ficha).affine_inverse() * ponto
			if absf(dentro.x) < ficha["larg"] / 2.0 and absf(dentro.z) < ficha["comp"] / 2.0:
				return "madeira"
	for faixa: Array in dados["assoalhos"]:
		if Rect2(faixa[0], faixa[1], faixa[2] - faixa[0], faixa[3] - faixa[1]).has_point(Vector2(ponto.x, ponto.z)):
			return "madeira"
	return "terra"


## Quem fica na rua ([x, z, giro]) e quem passeia (circuito fechado de [x, z]); `Moradores` lê as marcas.
func _marcar_gente() -> void:
	for id: String in dados["postos"]:
		var posto := Marker3D.new()
		posto.name = id
		posto.position = _alto(Vector2(dados["postos"][id][0], dados["postos"][id][1]), 0.0)
		posto.position.y = chao(Vector2(posto.position.x, posto.position.z))
		posto.rotation_degrees.y = dados["postos"][id][2]
		$Postos.add_child(posto)
	for id: String in dados["rotas"]:
		var pontos: Array = dados["rotas"][id]
		var circuito := Path3D.new()
		circuito.name = id
		circuito.curve = Curve3D.new()
		for i in pontos.size():
			var de := Vector2(pontos[i][0], pontos[i][1])
			var ate := Vector2(pontos[(i + 1) % pontos.size()][0], pontos[(i + 1) % pontos.size()][1])
			var passos := ceili(de.distance_to(ate) / 2.0) # curtos, para seguir a ladeira
			for k in passos:
				var p := de.lerp(ate, float(k) / passos)
				circuito.curve.add_point(_alto(p, chao(p)))
		circuito.curve.add_point(circuito.curve.get_point_position(0))
		$Rotas.add_child(circuito)


# --- Paliçada ---

func _montar_palicada(pecas: Pecas) -> void:
	var pontos: Array = dados["palicada"]
	for i in pontos.size() - 1:
		_lance(pecas, Vector2(pontos[i][0], pontos[i][1]), Vector2(pontos[i + 1][0], pontos[i + 1][1]))


## Estacas de `de` a `ate`, com o lado de dentro à direita de quem anda nesse sentido.
func _lance(pecas: Pecas, de: Vector2, ate: Vector2) -> void:
	var comprido := de.distance_to(ate)
	var rumo := (ate - de) / comprido
	var dentro := Vector2(-rumo.y, rumo.x)
	var quantas := roundi(comprido / 0.44)
	for i in quantas:
		var p := de.lerp(ate, (i + 0.5) / quantas) + dentro * _sorte.randf_range(-0.06, 0.06)
		var grossa := _sorte.randf_range(0.46, 0.58)
		var alta := ALTURA_PALICADA + _sorte.randf_range(-0.35, 0.45) + 0.8
		var inclina := Basis.from_euler(Vector3(_sorte.randf_range(-0.025, 0.025), _sorte.randf() * TAU, _sorte.randf_range(-0.025, 0.025)))
		pecas.por("tora/estaca", Transform3D(inclina * Basis.from_scale(Vector3(grossa, alta, grossa)), Vector3(p.x, chao(p) - 0.8, p.y)))
	# Travessas dos dois lados, passadiço por dentro e a parede que segura o herói, em lances curtos que seguem o chão.
	var lances := ceili(comprido / 4.0)
	for i in lances:
		var a := de.lerp(ate, float(i) / lances)
		var b := de.lerp(ate, float(i + 1) / lances)
		var ya := chao(a)
		var yb := chao(b)
		for par: Array in [[0.9, 0.3], [3.0, 0.3], [4.3, 0.3], [1.1, -0.3], [4.0, -0.3]]:
			_viga(pecas, _alto(a + dentro * par[1], ya + par[0]), _alto(b + dentro * par[1], yb + par[0]), 0.2)
		var y := minf(ya, yb)
		var giro := Basis(Vector3(rumo.x, 0.0, rumo.y), Vector3.UP, Vector3(-rumo.y, 0.0, rumo.x))
		var meio := (a + b) / 2.0
		var lado := meio + dentro * 1.25
		var estrado := Transform3D(giro, _alto(lado, (ya + yb) / 2.0 + ALTURA_PASSADICO))
		pecas.por("caixa/lenha", estrado * Transform3D(Basis.from_scale(Vector3(a.distance_to(b), 0.1, 1.5)), Vector3.ZERO))
		var esteio := a + dentro * 1.9
		_viga(pecas, _alto(esteio, chao(esteio) - 0.3), _alto(esteio, ya + ALTURA_PASSADICO), 0.22)
		_viga(pecas, _alto(esteio, ya + ALTURA_PASSADICO - 1.1), _alto(a + dentro * 0.4, ya + ALTURA_PASSADICO - 0.1), 0.14)
		_barreira(Transform3D(giro, _alto(meio, y)), a.distance_to(b))


static func _alto(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _viga(pecas: Pecas, a: Vector3, b: Vector3, grossura: float, material := "lenha") -> void:
	var eixo := (b - a).normalized()
	var x := eixo.cross(Vector3.FORWARD if absf(eixo.z) < 0.9 else Vector3.RIGHT).normalized()
	pecas.por("cilindro/" + material, Transform3D(Basis(x * grossura, eixo * a.distance_to(b), x.cross(eixo) * grossura), (a + b) / 2.0))


func _barreira(base: Transform3D, comprimento: float, de := -1.0) -> void:
	for faixa in [[de, ALTURA_PALICADA, 1 | Mundo.CAMADA_MURO_INVISIVEL], [ALTURA_PALICADA, ALTURA_BARREIRA, Mundo.CAMADA_MURO_INVISIVEL]]:
		var corpo := StaticBody3D.new()
		corpo.collision_layer = faixa[2]
		var colisao := CollisionShape3D.new()
		var forma := BoxShape3D.new()
		forma.size = Vector3(comprimento + 0.3, faixa[1] - faixa[0], 0.8)
		colisao.shape = forma
		corpo.add_child(colisao)
		corpo.transform = base * Transform3D(Basis.IDENTITY, Vector3(0.0, (faixa[0] + faixa[1]) / 2.0, 0.0))
		corpo.add_to_group("muralha")
		add_child(corpo)


## Portal de troncos com o crânio de um javali gigante, folhas abertas e, na cerca de trás, o portão fechado.
func _montar_portao(pecas: Pecas) -> void:
	var z: float = dados["palicada"][0][1]
	var y := chao(Vector2(0, z))
	var base := Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, y, z))
	for lado: float in [-1.0, 1.0]:
		for par: Array in [[3.75, 0.0, 9.0, 0.85], [4.5, 0.25, 7.6, 0.7], [4.45, -0.45, 6.8, 0.6]]:
			pecas.por("tora/estaca", base * Transform3D(Basis.from_scale(Vector3(par[3], par[2] + 1.0, par[3])), Vector3(lado * par[0], -1.0, par[1])))
			_solido(CylinderShape3D.new(), Vector3(par[3], 6.0, par[3]), base * Transform3D(Basis.IDENTITY, Vector3(lado * par[0], 3.0, par[1])))
		# Folha aberta para dentro: estacas presas por duas travessas.
		var folha := base * Transform3D(Basis(Vector3.UP, lado * -1.35), Vector3(lado * 3.3, 0.0, -0.3))
		for i in 7:
			pecas.por("tora/estaca", folha * Transform3D(Basis.from_scale(Vector3(0.4, 4.3 + 0.25 * sin(i * 2.0), 0.4)), Vector3(lado * -(0.25 + i * 0.4), 0.12, 0.0)))
		for alto: float in [0.9, 3.3]:
			_viga(pecas, folha * Vector3(0.0, alto, 0.2), folha * Vector3(lado * -2.9, alto, 0.2), 0.16)
		_solido(BoxShape3D.new(), Vector3(2.8, 4.4, 0.4), folha * Transform3D(Basis.IDENTITY, Vector3(lado * -1.45, 2.2, 0.0)))
		for alto: float in [5.3, 6.1]:
			_viga(pecas, base * Vector3(-5.2, alto + 0.12 * lado, 0.5 * lado), base * Vector3(5.2, alto - 0.12 * lado, 0.5 * lado), 0.34)
		_viga(pecas, base * Vector3(lado * 3.7, 3.9, 0.3), base * Vector3(lado * 2.2, 5.3, 0.3), 0.2)
	_por(["@cranio_gigante", 0, 6.3, 0.75, 0, 1.5], base, pecas)
	_placa(dados["nome"], base * Transform3D(Basis.from_scale(Vector3.ONE * 2.0), Vector3(0.0, 4.9, 0.85)), pecas)
	_barreira(base, 11.0, 5.0)
	var fundos: Array = dados["portao_fechado"]
	var meio := Vector2(fundos[0], fundos[1])
	var atras := Transform3D(Basis(Vector3.UP, deg_to_rad(fundos[2])), _alto(meio, chao(meio)))
	for lado: float in [-1.0, 1.0]:
		pecas.por("tora/estaca", atras * Transform3D(Basis.from_scale(Vector3(0.8, 8.6, 0.8)), Vector3(lado * 2.7, -0.8, 0.5)))
	for alto: float in [1.1, 2.6, 4.1]:
		_viga(pecas, atras * Vector3(-3.1, alto, 0.95), atras * Vector3(3.1, alto, 0.95), 0.32)
	_viga(pecas, atras * Vector3(-3.3, 6.2, 0.5), atras * Vector3(3.3, 6.2, 0.5), 0.4)
	_por(["@trofeu_cranio", 0, 6.4, 0.75, 0, 1.6], atras, pecas)


func _montar_torre(pecas: Pecas, p: Vector2, giro: float, alto: int) -> void:
	var base := Transform3D(Basis(Vector3.UP, deg_to_rad(giro)), _alto(p, chao(p)))
	pecas.por("tora/torre_%d" % alto, base)
	pecas.por("tora/telhado_2x2_110_5a4a38", base * Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 1.25)), Vector3(0.0, alto + 2.5, 0.0)))
	_solido(BoxShape3D.new(), Vector3(3.8, alto + 1.0, 3.8), base * Transform3D(Basis.IDENTITY, Vector3(0.0, (alto + 1.0) / 2.0, 0.0)))
	_por(["objetos/Banner_2_Cloth", 0, alto - 0.3, -1.95, 180, 1.5], base, pecas)
	_por(["@lanterna", 0, alto + 1.0, 1.3], base, pecas)


# --- Patamares ---

## Toras em pé que seguram o barranco entre dois patamares, com a colisão delas.
func _arrimo(pecas: Pecas, de: Vector2, ate: Vector2) -> void:
	var comprido := de.distance_to(ate)
	var rumo := (ate - de) / comprido
	var lado := Vector2(-rumo.y, rumo.x)
	var quantas := roundi(comprido / 0.4)
	for i in quantas:
		var p := de.lerp(ate, (i + 0.5) / quantas)
		var perto := [chao(p), chao(p + lado * 1.6), chao(p - lado * 1.6)]
		var baixo: float = perto.min() - 0.5
		var topo: float = perto.max() + _sorte.randf_range(0.0, 0.22)
		if topo - baixo < 0.9:
			continue
		var grossa := _sorte.randf_range(0.42, 0.52)
		pecas.por("tora/estaca", Transform3D(Basis(Vector3.UP, _sorte.randf() * TAU) * Basis.from_scale(Vector3(grossa, topo - baixo, grossa)), _alto(p, baixo)))
		_solido(BoxShape3D.new(), Vector3(0.42, topo - baixo - 0.1, 0.42), Transform3D(Basis.IDENTITY, _alto(p, (topo + baixo) / 2.0)))


## Estrado de tábuas: x e z de um canto e do outro, e a altura; sem ela segue o chão.
func _assoalho(pecas: Pecas, faixa: Array) -> void:
	var tamanho := Vector2(faixa[2] - faixa[0], faixa[3] - faixa[1])
	var fiado := roundi(tamanho.x / 2.0)
	var fundo := roundi(tamanho.y / 2.0)
	for i in fiado:
		for j in fundo:
			var p := Vector2(faixa[0] + (i + 0.5) * tamanho.x / fiado, faixa[1] + (j + 0.5) * tamanho.y / fundo)
			var y: float = faixa[4] if faixa.size() > 4 else chao(p) + 0.09
			pecas.por("tora/assoalho", Transform3D(Basis(Vector3.UP, PI * (i % 2)) * Basis.from_scale(Vector3(tamanho.x / fiado / 2.0, 1.0, tamanho.y / fundo / 2.0)), _alto(p, y)))
	if faixa.size() > 4:
		var meio := Vector2(faixa[0], faixa[1]) + tamanho / 2.0
		_solido(BoxShape3D.new(), Vector3(tamanho.x, 0.3, tamanho.y), Transform3D(Basis.IDENTITY, _alto(meio, faixa[4] - 0.15)))


func _cerca(pecas: Pecas, de: Vector2, ate: Vector2) -> void:
	var quantas := maxi(1, roundi(de.distance_to(ate) / 2.0))
	var rumo := (ate - de).normalized()
	for i in quantas:
		var p := de.lerp(ate, (i + 0.5) / quantas)
		var onde := Transform3D(Basis(Vector3.UP, -rumo.angle()) * Basis.from_scale(Vector3(de.distance_to(ate) / quantas / 2.0, 1.0, 1.0)), _alto(p, chao(p) + 0.02))
		pecas.por("tora/guarda", onde)
		_solido(BoxShape3D.new(), Vector3(de.distance_to(ate) / quantas, 1.2, 0.2), onde * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)))


## Objetos da rua: a altura é contada a partir do chão da região.
func _montar_ruas() -> void:
	var pecas := Pecas.new()
	for item: Array in dados["objetos"]:
		_por(item, Transform3D(Basis.IDENTITY, Vector3(0.0, chao(Vector2(item[1], item[3])), 0.0)), pecas)
		if item[0] == "tora/costela": # só o pé barra: a caixa da peça inteira fecharia a rua por baixo do arco
			var pe := Transform3D(Basis(Vector3.UP, deg_to_rad(item[4])), _alto(Vector2(item[1], item[3]), chao(Vector2(item[1], item[3]))))
			_solido(CylinderShape3D.new(), Vector3(0.68, 3.4, 0.68), pe * Transform3D(Basis(Vector3.BACK, -atan2(1.5, 2.54)), Vector3(0.75, 0.86, 0.0)))
	for varal: Array in dados["varais"]:
		_varal(Vector3(varal[0], varal[1], varal[2]), Vector3(varal[3], varal[4], varal[5]))
	for calha: Array in dados["calhas"]:
		_calha(pecas, calha)
	pecas.montar(self, 0.0, true, ["/"])


## Bica de madeira sobre cavaletes, ponto a ponto (x, altura absoluta, z), com a água correndo nela.
func _calha(pecas: Pecas, pontos: Array) -> void:
	for i in pontos.size() - 1:
		var a := Vector3(pontos[i][0], pontos[i][1], pontos[i][2])
		var b := Vector3(pontos[i + 1][0], pontos[i + 1][1], pontos[i + 1][2])
		var eixo := (b - a).normalized()
		var x := Vector3.UP.cross(eixo).normalized()
		var base := Transform3D(Basis(x, eixo.cross(x), eixo), (a + b) / 2.0)
		var comprido := a.distance_to(b) + 0.2
		pecas.por("caixa/lenha", base * Transform3D(Basis.from_scale(Vector3(0.7, 0.08, comprido)), Vector3.ZERO))
		for lado: float in [-1.0, 1.0]:
			pecas.por("caixa/lenha", base * Transform3D(Basis.from_scale(Vector3(0.08, 0.4, comprido)), Vector3(lado * 0.35, 0.16, 0.0)))
		pecas.por("caixa/agua", base * Transform3D(Basis.from_scale(Vector3(0.62, 0.04, comprido)), Vector3(0.0, 0.22, 0.0)))
		var chao_a := chao(Vector2(a.x, a.z))
		for lado: float in [-1.0, 1.0]:
			_viga(pecas, Vector3(a.x, chao_a - 0.3, a.z) + x * lado * 0.95, a + x * lado * 0.3 - Vector3.UP * 0.05, 0.16)
		_viga(pecas, a - x * 0.6 - Vector3.UP * 0.12, a + x * 0.6 - Vector3.UP * 0.12, 0.16)
