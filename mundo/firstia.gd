class_name Firstia
extends Cidade

## A cidade: chão, muralha com portão, prédios com interior e tudo o que enche as ruas.
## O que existe e onde fica está em dados/firstia.json; prédios, móveis e luzes são montados por Cidade.

const DADOS := "res://dados/firstia.json"
const MIN := Vector2(-48.0, -60.0)
const MAX := Vector2(48.0, 40.0)

const GROSSURA_MURO := 1.6
const ALTURA_MURO := 6.5
## Acima da pedra só o corpo do herói bate: dos telhados daria para saltar para fora da cidade.
const ALTURA_BARREIRA := 20.0
const MEIO_PORTAO := 2.6

const PIXELS_POR_METRO := 2
## O mato é repartido em quadrados, para sumir de longe sem sumir todo de uma vez.
const LADO_CANTEIRO := 16.0
const ALCANCE_MATO := 48.0

var _mapa: Image


func _ready() -> void:
	_abrir(DADOS)
	_pintar_mapa()
	_montar_chao()
	var alvenaria := Pecas.new()
	_montar_muralha(alvenaria)
	_montar_portao(alvenaria)
	alvenaria.montar(self, 0.0, true, ["/"])
	_montar_predios()
	_montar_ruas()
	_espalhar_mato()
	_atualizar_noite()


# --- Chão ---

func _pintar_mapa() -> void:
	var tamanho := (MAX - MIN) * PIXELS_POR_METRO
	_mapa = Image.create(int(tamanho.x), int(tamanho.y), false, Image.FORMAT_RGB8)
	for ficha: Dictionary in dados["predios"]:
		var meia := Vector2(ficha["larg"], ficha["comp"]) / 2.0 + Vector2(0.8, 0.8)
		if int(ficha.get("giro", 0)) % 180 != 0:
			meia = Vector2(meia.y, meia.x)
		var centro := Vector2(ficha["x"], ficha["z"])
		_pintar(centro - meia, centro + meia, Color.GREEN)
	for rua: Array in dados["ruas"]:
		_pintar(Vector2(rua[1], rua[2]), Vector2(rua[3], rua[4]), Color.RED if rua[0] == "pedra" else Color.GREEN)


func _pintar(de: Vector2, ate: Vector2, cor: Color) -> void:
	_mapa.fill_rect(Rect2i(Vector2i((de - MIN) * PIXELS_POR_METRO), Vector2i((ate - de) * PIXELS_POR_METRO)), cor)


## O que se pisa ali: "pedra", "terra" (vale para a grama) ou "madeira", dentro dos prédios abertos.
func superficie_em(ponto: Vector3) -> String:
	for ficha: Dictionary in dados["predios"]:
		if ficha.get("aberto", false):
			var dentro := Construtor.lugar(ficha).affine_inverse() * ponto
			if absf(dentro.x) < ficha["larg"] / 2.0 and absf(dentro.z) < ficha["comp"] / 2.0:
				return "pedra" if ficha.get("piso", "") == "Brick" else "madeira"
	var pixel := Vector2i((Vector2(ponto.x, ponto.z) - MIN) * PIXELS_POR_METRO)
	if not Rect2i(Vector2i.ZERO, _mapa.get_size()).has_point(pixel):
		return "terra"
	return "pedra" if _mapa.get_pixelv(pixel).r > 0.5 else "terra"


func _montar_chao() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://mundo/cidade/chao.gdshader")
	material.set_shader_parameter("mapa", ImageTexture.create_from_image(_mapa))
	material.set_shader_parameter("pedra", load("res://modelos/vila/T_UnevenBrick_BaseColor.png"))
	material.set_shader_parameter("pedra_relevo", load("res://modelos/vila/T_UnevenBrick_Normal.png"))
	material.set_shader_parameter("origem", MIN)
	material.set_shader_parameter("tamanho", MAX - MIN)
	var plano := PlaneMesh.new()
	plano.size = MAX - MIN
	plano.material = material
	($Chao/MeshInstance3D as MeshInstance3D).mesh = plano
	($Chao/MeshInstance3D as MeshInstance3D).layers = Pecas.CAMADA_RUA


# --- Muralha e portão ---

func _montar_muralha(pecas: Pecas) -> void:
	var recuo := GROSSURA_MURO / 2.0
	var a := MIN + Vector2.ONE * recuo
	var b := MAX - Vector2.ONE * recuo
	# Cada trecho: início, fim e para que lado fica a rua de fora.
	_trecho(pecas, Vector2(a.x, a.y), Vector2(b.x, a.y), Vector2(0, -1))
	_trecho(pecas, Vector2(a.x, a.y), Vector2(a.x, b.y), Vector2(-1, 0))
	_trecho(pecas, Vector2(b.x, a.y), Vector2(b.x, b.y), Vector2(1, 0))
	_trecho(pecas, Vector2(a.x, b.y), Vector2(-MEIO_PORTAO, b.y), Vector2(0, 1))
	_trecho(pecas, Vector2(MEIO_PORTAO, b.y), Vector2(b.x, b.y), Vector2(0, 1))
	var construtor := Construtor.new(self, pecas)
	for torre: Dictionary in dados["torres"]:
		construtor.erguer(torre)


func _trecho(pecas: Pecas, de: Vector2, ate: Vector2, fora: Vector2) -> void:
	var comprimento := de.distance_to(ate)
	var meio := (de + ate) / 2.0
	var giro := Basis(Vector3.UP, atan2(fora.x, fora.y))
	var base := Transform3D(giro, Vector3(meio.x, 0.0, meio.y))
	var bloco := func(material: String, tamanho: Vector3, centro: Vector3) -> void:
		pecas.por("caixa/" + material, base * Transform3D(Basis.from_scale(tamanho), centro))
	bloco.call("pedra", Vector3(comprimento, ALTURA_MURO, GROSSURA_MURO), Vector3(0.0, ALTURA_MURO / 2.0, 0.0))
	bloco.call("rustica", Vector3(comprimento, 1.1, GROSSURA_MURO + 0.5), Vector3(0.0, 0.55, 0.0))
	bloco.call("rustica", Vector3(comprimento, 0.35, GROSSURA_MURO + 0.35), Vector3(0.0, ALTURA_MURO - 0.6, 0.0))
	for i in int(comprimento / 2.0):
		bloco.call("pedra", Vector3(1.1, 1.1, 0.5), Vector3(-comprimento / 2.0 + 1.0 + i * 2.0, ALTURA_MURO + 0.5, 0.55))
	for i in int(comprimento / 8.0):
		for lado: float in [-1.0, 1.0]:
			bloco.call("rustica", Vector3(1.0, ALTURA_MURO - 1.2, 0.7), Vector3(-comprimento / 2.0 + 6.0 + i * 8.0, (ALTURA_MURO - 1.2) / 2.0, lado * 1.0))
	_parede_solida(base, comprimento)


func _parede_solida(base: Transform3D, comprimento: float, de := 0.0) -> void:
	for faixa in [[de, ALTURA_MURO + 1.0, 1 | Mundo.CAMADA_MURO_INVISIVEL], [ALTURA_MURO + 1.0, ALTURA_BARREIRA, Mundo.CAMADA_MURO_INVISIVEL]]:
		var corpo := StaticBody3D.new()
		corpo.collision_layer = faixa[2]
		var colisao := CollisionShape3D.new()
		var forma := BoxShape3D.new()
		forma.size = Vector3(comprimento, faixa[1] - faixa[0], GROSSURA_MURO)
		colisao.shape = forma
		corpo.add_child(colisao)
		corpo.transform = base * Transform3D(Basis.IDENTITY, Vector3(0.0, (faixa[0] + faixa[1]) / 2.0, 0.0))
		corpo.add_to_group("muralha")
		add_child(corpo)


## Arco de pedra entre as duas torres (que estão na lista `torres`), grade erguida e folhas abertas.
func _montar_portao(pecas: Pecas) -> void:
	var base := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, MAX.y - GROSSURA_MURO / 2.0))
	var arranque := 3.4
	var largura := 3.2
	var topo := 8.4
	var contorno := PackedVector2Array([Vector2(largura, 0.0), Vector2(largura, topo), Vector2(-largura, topo), Vector2(-largura, 0.0), Vector2(-MEIO_PORTAO, 0.0)])
	for i in 17:
		var angulo := PI - i * PI / 16.0
		contorno.append(Vector2(cos(angulo) * MEIO_PORTAO, arranque + sin(angulo) * MEIO_PORTAO))
	contorno.append(Vector2(MEIO_PORTAO, 0.0))
	var arco := CSGPolygon3D.new()
	arco.polygon = contorno
	arco.depth = GROSSURA_MURO + 0.6
	arco.material = Pecas.material_de_caixa("pedra")
	arco.transform = base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, (GROSSURA_MURO + 0.6) / 2.0))
	add_child(arco)
	for lado in 2:
		pecas.por("vila/DoorFrame_Round_Brick", base * Transform3D(Basis(Vector3.UP, lado * PI) * Basis.from_scale(Vector3(4.45, 2.52, 2.0)), Vector3(0.0, 0.0, 0.95 - lado * 1.9)))
	for i in 7:
		pecas.por("caixa/pedra", base * Transform3D(Basis.from_scale(Vector3(0.6, 0.9, 0.6)), Vector3(-3.0 + i, topo + 0.4, 0.7)))
	for i in 3:
		pecas.por("vila/Prop_MetalFence_Simple", base * Transform3D(Basis(Vector3.RIGHT, PI), Vector3(-1.9 + i * 1.9, 7.3, 0.0)))
	for lado: float in [-1.0, 1.0]:
		var folha := base * Transform3D(Basis(Vector3.UP, PI / 2.0 + lado * 0.12) * Basis.from_scale(Vector3(2.5, 2.6, 2.0)), Vector3(lado * 3.0, 0.0, -1.0))
		pecas.por("vila/Door_4_Flat", folha)
		_colidir("vila/Door_4_Flat", folha) # sem isto a câmera entra nela
	_parede_solida(base, MEIO_PORTAO * 2.0, arranque + MEIO_PORTAO)


func _montar_ruas() -> void:
	var pecas := Pecas.new()
	for item: Array in dados["objetos"]:
		_por(item, Transform3D.IDENTITY, pecas)
	var quadro: Transform3D = $QuadroDeMissoes.transform
	_por(["@quadro", 0, 0, 0], quadro, pecas)
	_placa(dados["titulo_do_quadro"], quadro * Transform3D(Basis.from_scale(Vector3.ONE * 0.6), Vector3(0.0, 2.22, 0.08)), pecas)
	for varal: Array in dados["varais"]:
		_varal(Vector3(varal[0], varal[1], varal[2]), Vector3(varal[3], varal[4], varal[5]))
	pecas.montar(self, 0.0, true, ["/"])


## Mato, samambaia e flor onde o mapa do chão ficou sem rua nem prédio.
func _espalhar_mato() -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 20
	var canteiros := {}
	for i in 5200:
		var ponto := Vector2(sorte.randf_range(MIN.x + 2.2, MAX.x - 2.2), sorte.randf_range(MIN.y + 2.2, MAX.y - 2.2))
		if _mapa.get_pixelv(Vector2i((ponto - MIN) * PIXELS_POR_METRO)) != Color.BLACK:
			continue
		var peca := "natureza/Grass_Common_Tall"
		var escala := sorte.randf_range(0.18, 0.34)
		if i % 40 == 0:
			peca = "natureza/Bush_Common"
			escala = sorte.randf_range(0.5, 0.9)
		elif i % 13 == 0:
			peca = "natureza/Flower_3_Group"
			escala = sorte.randf_range(0.25, 0.4)
		elif i % 17 == 0:
			peca = "natureza/Clover_1"
			escala = 0.4
		var canteiro := Vector2i(ponto / LADO_CANTEIRO)
		if not canteiros.has(canteiro):
			canteiros[canteiro] = Pecas.new()
		canteiros[canteiro].por(peca, Transform3D(Basis(Vector3.UP, sorte.randf() * TAU) * Basis.from_scale(Vector3.ONE * escala), Vector3(ponto.x, 0.0, ponto.y)))
	for canteiro in canteiros:
		canteiros[canteiro].montar(self, ALCANCE_MATO, false, ["/"])
