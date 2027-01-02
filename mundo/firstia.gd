class_name Firstia
extends Node3D

## A cidade: chão, muralha com portão, prédios com interior e tudo o que enche as ruas.
## O que existe e onde fica está em dados/firstia.json; aqui fica só como cada coisa é montada.

const DADOS := "res://dados/firstia.json"
const MIN := Vector2(-48.0, -60.0)
const MAX := Vector2(48.0, 40.0)

const GROSSURA_MURO := 1.6
const ALTURA_MURO := 6.5
## Acima da pedra só o corpo do herói bate: dos telhados daria para saltar para fora da cidade.
const ALTURA_BARREIRA := 20.0
const MEIO_PORTAO := 2.6

const PIXELS_POR_METRO := 2
const ALCANCE_INTERIOR := 45.0
## Segundos para as luzes da sala chegarem à força toda, e para a deixarem.
const ACENDER := 0.8
## Móvel mais baixo que isto barra o herói, mas a câmera passa por cima.
const ALTURA_MOVEL_BAIXO := 1.35
## O mato é repartido em quadrados, para sumir de longe sem sumir todo de uma vez.
const LADO_CANTEIRO := 16.0
const ALCANCE_MATO := 48.0

const LUZES := {
	# cor, energia, alcance, só à noite
	"quente": ["ffb469", 1.6, 8.0, false],
	"vela": ["ffa64d", 0.9, 5.0, false],
	"fogo": ["ff7a2e", 2.6, 9.0, false],
	"verde": ["5dff7a", 1.8, 5.5, false],
	"rua": ["ffae5c", 2.4, 11.0, true],
	"sala": ["ffc07a", 1.5, 7.0, false],
	"salao": ["ffb469", 2.2, 11.0, false],
	"azul": ["7fb4ff", 1.4, 6.0, false],
}
const SEM_COLISAO := ["Banner", "Lantern", "Chandelier", "Shelf_", "Peg_Rack", "Vine", "Torch", "Shield", "Sword",
	"Axe", "Pickaxe", "Potion", "Candle", "Bush", "Grass", "Fern", "Flower", "Clover", "Support", "Roof", "Floor",
	"Corner", "Stair", "sino/", "HoleCover", "BookGroup", "anel/", "papel", "Peg", "Rope", "Coil"]

var dados: Dictionary
var _mapa: Image
var _corpo: StaticBody3D
## Onde _por põe luzes, partículas e colisões: a própria cidade, ou o interior que está sendo montado.
var _alvo: Node3D = self
var _baixos: StaticBody3D
var _nivel := 0.0
var _casas: Array[Dictionary] = []
var _noturnas: Array[OmniLight3D] = []
var _chamas: Array[OmniLight3D] = []
var _tempo := 0.0
var _noite := -1.0


func _ready() -> void:
	dados = JSON.parse_string(FileAccess.get_file_as_string(DADOS))
	_corpo = StaticBody3D.new()
	_corpo.name = "Objetos"
	add_child(_corpo)
	_pintar_mapa()
	_montar_chao()
	var alvenaria := Pecas.new()
	_montar_muralha(alvenaria)
	_montar_portao(alvenaria)
	alvenaria.montar(self, 0.0, true, ["/"], true)
	_montar_predios()
	_montar_ruas()
	_espalhar_mato()
	_atualizar_noite()


func _process(delta: float) -> void:
	_tempo += delta
	for i in _chamas.size():
		var chama := _chamas[i]
		if chama.is_visible_in_tree():
			chama.light_energy = chama.get_meta("energia") * chama.get_meta("brilho", 1.0) * (1.0 + 0.12 * sin(_tempo * 9.0 + i * 2.1) + 0.08 * sin(_tempo * 23.0 + i))
	_atualizar_noite()
	_mostrar_interiores(delta)


## O vidro da casa fechada é opaco: interior e moradores só são desenhados com uma porta aberta ou o herói lá dentro.
## As luzes não param na parede, então crescem e somem aos poucos em vez de piscar na rua.
func _mostrar_interiores(delta: float) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null:
		return
	var camera := get_viewport().get_camera_3d()
	var fechado := false
	for casa in _casas:
		var onde: Vector3 = casa["volta"] * jogador.global_position
		var dentro: bool = absf(onde.x) < casa["meia"].x and absf(onde.z) < casa["meia"].y
		var aberta := false
		for porta: Porta in casa["portas"]:
			aberta = aberta or porta.aberta
		var perto := dentro or aberta
		if dentro and not aberta and not casa["vazada"] and onde.y < casa["teto"] and camera: # acima do teto ele está no telhado
			var olho: Vector3 = casa["volta"] * camera.global_position
			fechado = absf(olho.x) < casa["meia"].x and absf(olho.z) < casa["meia"].y
		var brilho := move_toward(casa["brilho"], float(perto), delta / ACENDER)
		if brilho != casa["brilho"]:
			casa["brilho"] = brilho
			for luz: OmniLight3D in casa["luzes"]:
				luz.set_meta("brilho", brilho)
				luz.light_energy = luz.get_meta("energia") * brilho
		perto = perto or brilho > 0.0 # até a última luz apagar
		if casa["aceso"] != perto:
			casa["aceso"] = perto
			casa["no"].visible = perto
			for morador: Node3D in get_tree().get_nodes_in_group("dentro_" + casa["nome"]):
				morador.visible = perto
				morador.process_mode = Node.PROCESS_MODE_INHERIT if perto else Node.PROCESS_MODE_DISABLED
	# De dentro de casa fechada, com vidro opaco, nada da rua se vê. No vazio de Gojo a câmera já tem máscara própria.
	if camera and camera.cull_mask != VazioIlimitado.CAMADA:
		camera.set_cull_mask_value(Pecas.NUMERO_DA_RUA, not fechado)


# --- Noite: lampiões e janelas ---

func _atualizar_noite() -> void:
	var noite := 0.0
	if Jogo.partida != null:
		var agora: float = Jogo.partida.relogio.segundos
		noite = clampf((agora - Relogio.INICIO_NOITE + 60.0) / 60.0, 0.0, 1.0) * clampf((Relogio.DURACAO_DIA - agora) / 60.0, 0.0, 1.0)
	if noite == _noite:
		return
	_noite = noite
	Pecas.vidro_aceso().set_shader_parameter("noite", noite)
	Pecas.material_de_caixa("chama").emission_energy_multiplier = 0.4 + noite * 4.0
	for luz in _noturnas:
		luz.visible = noite > 0.01
		luz.light_energy = luz.get_meta("energia") * noite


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


# --- Prédios ---

func _montar_predios() -> void:
	var pecas := Pecas.new()
	var construtor := Construtor.new(self, pecas)
	for ficha: Dictionary in dados["predios"]:
		var vitrine: bool = ficha.get("vitrine", false)
		var dentro := Pecas.new()
		construtor.dentro = null if vitrine else dentro
		var antes := get_child_count()
		var corpo := construtor.erguer(ficha)
		corpo.add_to_group("predios")
		var base := Construtor.lugar(ficha)
		if ficha.has("titulo"):
			var recuo: Array = ficha.get("placa", [0.0, 3.1, 0.35])
			_placa(ficha["titulo"], base * Transform3D(Basis.IDENTITY, Vector3(recuo[0], recuo[1], ficha["comp"] / 2.0 + recuo[2])), pecas)
		_mobiliar(ficha, base * Transform3D(Basis.IDENTITY, Vector3(0.0, ficha.get("base", 0.0), 0.0)), dentro, vitrine)
		if not vitrine:
			_casas[-1]["portas"] = get_children().slice(antes).filter(func(no: Node) -> bool: return no is Porta)
	pecas.montar(self, 0.0, true, Pecas.FACHADA, true)


## Móveis, luzes, moradores e o que se lê ou se usa ali dentro, em coordenadas do piso do prédio.
func _mobiliar(ficha: Dictionary, base: Transform3D, pecas: Pecas, vitrine: bool) -> void:
	var nome: String = ficha["nome"]
	var interior := Node3D.new()
	interior.name = "Dentro" + nome
	_alvo = interior
	_corpo = StaticBody3D.new()
	_corpo.name = "Moveis"
	_corpo.add_to_group("moveis")
	_baixos = StaticBody3D.new()
	_baixos.name = "MoveisBaixos"
	_nivel = base.origin.y
	_baixos.collision_layer = Mundo.CAMADA_MURO_INVISIVEL
	interior.add_child(_corpo)
	interior.add_child(_baixos)
	for item: Array in ficha.get("moveis", []):
		_por(item, base, pecas)
	pecas.montar(interior, ALCANCE_INTERIOR, false, ["/"] if vitrine else []) # atrás do vidro transparente é vista da rua
	for ponto: Array in ficha.get("pontos", []):
		var marca := QuadroMissoes.new()
		marca.chave = ponto[0]
		marca.transform = base * _lugar_do(ponto)
		interior.add_child(marca)
	for id: String in ficha.get("gente", {}):
		var posto := Marker3D.new()
		posto.name = id
		posto.transform = base * _lugar_do([id] + ficha["gente"][id])
		posto.set_meta("casa", nome)
		posto.set_meta("da_rua", vitrine)
		$Postos.add_child(posto)
	add_child(interior)
	if not vitrine:
		var luzes := interior.find_children("*", "OmniLight3D", true, false)
		for luz: OmniLight3D in luzes:
			luz.light_energy = 0.0
			luz.light_cull_mask &= ~(Pecas.CAMADA_RUA | Pecas.CAMADA_FACHADA)
			luz.set_meta("brilho", 0.0)
		_casas.append({"nome": nome, "no": interior, "volta": base.affine_inverse(), "meia": Vector2(ficha["larg"], ficha["comp"]) / 2.0,
			"teto": Construtor.andares_abertos(ficha) * Construtor.ANDAR, "luzes": luzes, "brilho": 0.0, "aceso": true,
			"vazada": str(ficha.get("frente", [])).contains("g")}) # "g" é treliça sem vidro: por ela se vê a rua
	_alvo = self
	_corpo = $Objetos
	_baixos = null


func _lugar_do(item: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(item[4] if item.size() > 4 else 0.0)), Vector3(item[1], item[2], item[3]))


## Tábua com letreiro, virada para +Z.
func _placa(titulo: String, onde: Transform3D, pecas: Pecas) -> void:
	var largura := titulo.length() * 0.17 + 0.6
	pecas.por("vila/Floor_WoodDark", onde * Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(largura / 2.0, 4.0, 0.34)), Vector3.ZERO))
	var letreiro := Label3D.new()
	letreiro.text = titulo
	letreiro.font_size = 72
	letreiro.pixel_size = 0.0045
	letreiro.outline_size = 14
	letreiro.modulate = Color("ffe2a8")
	letreiro.outline_modulate = Color("2a1608")
	letreiro.shaded = false
	letreiro.visibility_range_end = 45.0
	letreiro.transform = onde * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.06))
	add_child(letreiro)


# --- Objetos: [peça, x, y, z, giro (número ou [x, y, z] em graus), escala (número ou [x, y, z])] ---

func _montar_ruas() -> void:
	var pecas := Pecas.new()
	for item: Array in dados["objetos"]:
		_por(item, Transform3D.IDENTITY, pecas)
	var quadro: Transform3D = $QuadroDeMissoes.transform
	_por(["@quadro", 0, 0, 0], quadro, pecas)
	_placa(dados["titulo_do_quadro"], quadro * Transform3D(Basis.from_scale(Vector3.ONE * 0.6), Vector3(0.0, 2.22, 0.08)), pecas)
	for varal: Array in dados["varais"]:
		_varal(Vector3(varal[0], varal[1], varal[2]), Vector3(varal[3], varal[4], varal[5]))
	pecas.montar(self, 0.0, true, ["/"], true)


## Além das peças dos kits: "@nome" (conjunto de dados.conjuntos), "caixa/material", "papel/aviso_nome",
## "cilindro/material", "anel/material", "solido" (só colisão), "luz/tipo", "fogo" e "fumaca".
func _por(item: Array, base: Transform3D, pecas: Pecas) -> void:
	var peca: String = item[0]
	var giro: Variant = item[4] if item.size() > 4 else 0.0
	var escala: Variant = item[5] if item.size() > 5 else 1.0
	var angulos := Vector3(giro[0], giro[1], giro[2]) if giro is Array else Vector3(0.0, giro, 0.0)
	var tamanho := Vector3(escala[0], escala[1], escala[2]) if escala is Array else Vector3.ONE * float(escala)
	var onde := base * Transform3D(Basis.from_euler(angulos * PI / 180.0) * Basis.from_scale(tamanho), Vector3(item[1], item[2], item[3]))
	if peca.begins_with("@"):
		for parte: Array in dados["conjuntos"][peca.substr(1)]:
			_por(parte, onde, pecas)
	elif peca == "solido":
		_solido(BoxShape3D.new(), onde.basis.get_scale(), onde)
	elif peca.begins_with("luz/"):
		_luz(peca.get_slice("/", 1), onde.origin)
	elif peca == "fogo" or peca == "fumaca":
		_particulas(peca, onde.origin, tamanho.x)
	else:
		pecas.por(peca, onde)
		_colidir(peca, onde)


func _colidir(peca: String, onde: Transform3D) -> void:
	for nome in SEM_COLISAO:
		if peca.contains(nome):
			return
	if peca.contains("Tree") or peca.contains("Pine"):
		_solido(CylinderShape3D.new(), Vector3(0.7, 4.0, 0.7), onde, Vector3(0.0, 2.0 / onde.basis.get_scale().y, 0.0))
		return
	var caixa := Pecas.caixa_envolvente(peca)
	var tamanho := caixa.size * onde.basis.get_scale()
	if tamanho.y < 0.4 or maxf(tamanho.x, tamanho.z) < 0.4:
		return
	_solido(CylinderShape3D.new() if peca.begins_with("cilindro/") else BoxShape3D.new(), tamanho, onde, caixa.get_center())


func _solido(forma: Shape3D, tamanho: Vector3, onde: Transform3D, centro := Vector3.ZERO) -> void:
	if forma is CylinderShape3D:
		forma.radius = tamanho.x / 2.0
		forma.height = tamanho.y
	else:
		forma.size = tamanho
	var colisao := CollisionShape3D.new()
	colisao.shape = forma
	colisao.transform = Transform3D(onde.basis.orthonormalized(), onde * centro)
	# De pé no térreo ou no mezanino: conta a altura a partir do piso em que o móvel está.
	var topo := fposmod((onde * centro).y - _nivel - tamanho.y / 2.0 + 0.1, Construtor.ANDAR) + tamanho.y
	(_baixos if _baixos and topo < ALTURA_MOVEL_BAIXO else _corpo).add_child(colisao)


func _luz(tipo: String, onde: Vector3) -> void:
	var receita: Array = LUZES[tipo]
	var luz := OmniLight3D.new()
	luz.light_color = Color(receita[0])
	luz.light_energy = receita[1]
	luz.omni_range = receita[2]
	luz.set_meta("energia", receita[1])
	luz.distance_fade_enabled = true
	luz.distance_fade_begin = 40.0
	luz.distance_fade_length = 15.0
	luz.position = onde
	_alvo.add_child(luz)
	if receita[3]:
		_noturnas.append(luz)
	if tipo == "fogo":
		_chamas.append(luz)


func _particulas(tipo: String, onde: Vector3, tamanho: float) -> void:
	var fogo := tipo == "fogo"
	var particulas := GPUParticles3D.new()
	particulas.amount = 22 if fogo else 14
	particulas.lifetime = 0.7 if fogo else 6.0
	particulas.preprocess = particulas.lifetime
	var processo := ParticleProcessMaterial.new()
	processo.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	processo.emission_sphere_radius = 0.22 * tamanho
	processo.direction = Vector3.UP
	processo.spread = 12.0
	processo.gravity = Vector3(0.0, 0.4, 0.0) if fogo else Vector3(0.12, 0.05, 0.05)
	processo.initial_velocity_min = 0.5 * tamanho
	processo.initial_velocity_max = 1.1 * tamanho
	processo.scale_min = 0.6
	processo.scale_max = 1.2
	var encolher := Curve.new()
	encolher.add_point(Vector2(0.0, 1.0 if fogo else 0.3))
	encolher.add_point(Vector2(1.0, 0.1 if fogo else 1.6))
	encolher.max_value = 2.0
	var curva := CurveTexture.new()
	curva.curve = encolher
	processo.scale_curve = curva
	var cores := Gradient.new()
	cores.set_color(0, Color(1.0, 0.75, 0.25, 0.9) if fogo else Color(0.75, 0.75, 0.78, 0.35))
	cores.set_color(1, Color(1.0, 0.15, 0.02, 0.0) if fogo else Color(0.8, 0.8, 0.85, 0.0))
	var rampa := GradientTexture1D.new()
	rampa.gradient = cores
	processo.color_ramp = rampa
	particulas.process_material = processo
	var borrao := GradientTexture2D.new()
	borrao.gradient = Gradient.new()
	borrao.gradient.set_color(0, Color.WHITE)
	borrao.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	borrao.fill = GradientTexture2D.FILL_RADIAL
	borrao.fill_from = Vector2(0.5, 0.5)
	borrao.fill_to = Vector2(0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if fogo else BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if fogo else BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = borrao
	var folha := QuadMesh.new()
	folha.size = Vector2.ONE * (0.45 if fogo else 1.0) * tamanho
	folha.material = material
	particulas.draw_pass_1 = folha
	particulas.position = onde
	particulas.visibility_range_end = 60.0
	particulas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_alvo.add_child(particulas)


## Corda de bandeirinhas entre dois pontos, com a barriga que uma corda faz.
func _varal(a: Vector3, b: Vector3) -> void:
	var cores := [Color("a82a2a"), Color("d9a02c"), Color("2f5a8c"), Color("e8dcc0"), Color("3c7a48")]
	var quantas := int(a.distance_to(b) / 0.55)
	var triangulo := PrismMesh.new()
	triangulo.size = Vector3(0.36, 0.5, 0.015)
	var tecido := StandardMaterial3D.new()
	tecido.vertex_color_use_as_albedo = true
	tecido.vertex_color_is_srgb = true
	triangulo.material = tecido
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = triangulo
	multi.instance_count = quantas * 2
	var barriga := a.distance_to(b) * 0.08
	var ponto := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.DOWN * barriga * 4.0 * t * (1.0 - t)
	for i in quantas:
		var de: Vector3 = ponto.call(float(i) / quantas)
		var ate: Vector3 = ponto.call(float(i + 1) / quantas)
		var eixo := (ate - de).normalized()
		var base := Basis(eixo, Vector3.UP, eixo.cross(Vector3.UP).normalized())
		# Prisma de ponta para baixo e, no lugar dele, um segundo achatado fazendo a corda.
		multi.set_instance_transform(i * 2, Transform3D(base * Basis(Vector3.BACK, PI), (de + ate) / 2.0 + Vector3.DOWN * 0.26))
		multi.set_instance_color(i * 2, cores[i % cores.size()])
		multi.set_instance_transform(i * 2 + 1, Transform3D(base * Basis.from_scale(Vector3(de.distance_to(ate) / 0.2, 0.07, 2.0)), (de + ate) / 2.0))
		multi.set_instance_color(i * 2 + 1, Color("4a3520"))
	var no := MultiMeshInstance3D.new()
	no.multimesh = multi
	no.layers = Pecas.CAMADA_RUA
	add_child(no)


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
