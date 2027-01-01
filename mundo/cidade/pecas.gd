class_name Pecas
extends RefCounted

## Junta as peças modulares dos kits em MultiMesh: a cidade tem milhares de peças e só umas cem
## diferentes, então cada peça (em cada cor) vira um único desenho. Uso: `por` quantas vezes for
## preciso, `montar` uma vez no fim.

const COR_ALVO := {
	"MI_RoundTiles": "telha", "MI_Plaster": "reboco", "MI_WoodTrim": "madeira",
	"MI_WoodTrim_Wear": "madeira", "MI_WindowGlass": "vidro", "MI_Brick": "tijolo", "MI_Banner": "pano",
}
const TELHA := preload("res://mundo/cidade/telha.gdshader")
const TEXTURAS_CAIXA := {"pedra": "T_Brick", "rustica": "T_UnevenBrick", "tijolo": "T_RedBrick"}

## Superfícies lisas que brilham: brasa da forja, líquido do caldeirão, água da fonte, chama de lampião.
const BRILHOS := {"brasa": ["ff5a14", 3.0], "caldo": ["4dff6a", 1.6], "agua": ["2f7088", 0.08], "chama": ["ffb050", 2.5]}

## Superfícies lisas e foscas: pano, pão, barro, lenha. O que o kit não tem é montado com elas.
const LISAS := {"pano_vermelho": "8a2a2c", "pano_azul": "2c4a7c", "pano_verde": "3f6b4a", "pano_creme": "e6d9bc", "pano_ocre": "c08a34",
	"pano_roxo": "5c3a68", "pao": "b9742f", "pao_claro": "d9a45a", "farinha": "f1ead9", "barro": "a9603c", "barro_cru": "8b7565",
	"couro": "6e4226", "ferro": "4a4c54", "ouro": "e0ac3c", "lenha": "6b4a30", "peixe": "8fa3ad", "papel_velho": "dcc596"}

## Ficam rentes à parede ou são miúdas: a sombra delas não se vê e custava metade do tempo de sombra.
const SEM_SOMBRA := ["Window_", "Shutters", "DoorFrame", "Door_", "Corner_", "Vine", "BottomCover", "Border", "Floor_",
	"Potion", "Bottle", "Mug", "Plate", "Lantern", "chama", "papel", "agua", "Sword", "Axe", "FarmCrate"]

# Compartilhados por todas as instâncias de Firstia: carregar e pintar cada peça uma vez só.
static var _malhas := {}
static var _materiais := {}

var _lotes := {}


## `cores`: alvo (ver COR_ALVO) -> cor em hexadecimal. "vidro": "aceso" troca o vidro transparente
## por um opaco que brilha à noite, para casa fechada não mostrar o vazio de dentro.
func por(peca: String, onde: Transform3D, cores := {}) -> void:
	var chave := peca
	for alvo in _alvos(peca):
		chave += "|" + str(cores.get(alvo, ""))
	if not _lotes.has(chave):
		_lotes[chave] = {"peca": peca, "cores": cores, "onde": []}
	_lotes[chave]["onde"].append(onde)


func montar(pai: Node3D, alcance := 0.0, sombra := true) -> void:
	for chave: String in _lotes:
		var lote: Dictionary = _lotes[chave]
		var lugares: Array = lote["onde"]
		for par in malhas(lote["peca"], lote["cores"]):
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = par[0]
			multi.instance_count = lugares.size()
			for i in lugares.size():
				multi.set_instance_transform(i, lugares[i] * par[1])
			var no := MultiMeshInstance3D.new()
			no.multimesh = multi
			if alcance > 0.0:
				no.visibility_range_end = alcance
			if not sombra or SEM_SOMBRA.any(func(nome: String) -> bool: return lote["peca"].contains(nome)):
				no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pai.add_child(no)
	_lotes.clear()


## [[Mesh, Transform3D], ...] da peça, já com os materiais nas cores pedidas.
static func malhas(peca: String, cores := {}) -> Array:
	_carregar(peca)
	var alvos := _alvos(peca)
	var chave := peca
	for alvo in alvos:
		chave += "|" + str(cores.get(alvo, ""))
	if not _malhas.has(chave):
		var pintadas := []
		for par in _malhas[peca]:
			var malha: Mesh = par[0].duplicate()
			for i in malha.get_surface_count():
				var original := malha.surface_get_material(i)
				var alvo: String = COR_ALVO.get(original.resource_name, "")
				if str(cores.get(alvo, "")) != "":
					malha.surface_set_material(i, _pintar(original, alvo, cores[alvo]))
			pintadas.append([malha, par[1]])
		_malhas[chave] = pintadas
	return _malhas[chave]


static func caixa_envolvente(peca: String) -> AABB:
	var total := AABB()
	for par in malhas(peca):
		var uma: AABB = par[1] * par[0].get_aabb()
		total = uma if total.size == Vector3.ZERO else total.merge(uma)
	return total


static func _alvos(peca: String) -> Array:
	_carregar(peca)
	return _malhas[peca + "#alvos"]


static func _carregar(peca: String) -> void:
	if _malhas.has(peca):
		return
	var lista := []
	var forma := _forma_simples(peca.get_slice("/", 0))
	if forma:
		forma.material = material_de_caixa(peca.get_file())
		lista.append([forma, Transform3D.IDENTITY])
	else:
		var cena: Node = (load("res://modelos/%s.gltf" % peca) as PackedScene).instantiate()
		_juntar(cena, Transform3D.IDENTITY, lista)
		cena.free()
	var alvos := []
	for par in lista:
		for i in par[0].get_surface_count():
			var alvo: String = COR_ALVO.get(par[0].surface_get_material(i).resource_name, "")
			if alvo != "" and alvo not in alvos:
				alvos.append(alvo)
	_malhas[peca] = lista
	_malhas[peca + "#alvos"] = alvos


## Formas de 1 m, para alvenaria que o kit não tem. Nulo quando a peça é de um kit.
static func _forma_simples(nome: String) -> PrimitiveMesh:
	match nome:
		"caixa":
			return BoxMesh.new()
		"papel":
			return QuadMesh.new()
		"cilindro":
			var cilindro := CylinderMesh.new()
			cilindro.height = 1.0
			cilindro.radial_segments = 32
			cilindro.rings = 1
			return cilindro
		"cone":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.height = 1.0
			cone.radial_segments = 16
			cone.rings = 1
			return cone
		"bola":
			var bola := SphereMesh.new()
			bola.radial_segments = 20
			bola.rings = 10
			return bola
		"anel":
			var anel := TorusMesh.new()
			anel.inner_radius = 0.43
			anel.outer_radius = 0.5
			anel.rings = 32
			anel.ring_segments = 8
			return anel
	return null


static func _juntar(no: Node, acumulado: Transform3D, lista: Array) -> void:
	if no is Node3D:
		acumulado = acumulado * (no as Node3D).transform
	if no is MeshInstance3D:
		lista.append([(no as MeshInstance3D).mesh, acumulado])
	for filho in no.get_children():
		_juntar(filho, acumulado, lista)


## Cubo de alvenaria com a textura projetada em coordenadas do mundo: escalar não estica a pedra.
static func material_de_caixa(nome: String) -> StandardMaterial3D:
	var chave := "caixa/" + nome
	if not _materiais.has(chave):
		var m := StandardMaterial3D.new()
		if TEXTURAS_CAIXA.has(nome):
			var base: String = "res://modelos/vila/" + TEXTURAS_CAIXA[nome]
			m.albedo_texture = load(base + "_BaseColor.png")
			if nome != "tijolo":
				m.normal_enabled = true
				m.normal_texture = load(base + "_Normal.png")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.4
		elif LISAS.has(nome):
			m.albedo_color = Color(LISAS[nome])
			m.roughness = 0.35 if nome in ["ouro", "ferro", "peixe"] else 0.95
			m.metallic = 0.7 if nome in ["ouro", "ferro"] else 0.0
		elif not BRILHOS.has(nome):
			# Figura plana: papéis, tapetes, estandartes (ver ferramentas/gerar_avisos.py e gerar_tecidos.py).
			m.albedo_texture = load("res://modelos/cidade/%s.png" % nome)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if nome == "vitral":
				m.emission_enabled = true
				m.emission_texture = m.albedo_texture
				m.emission_energy_multiplier = 0.9
		else:
			m.albedo_color = Color(BRILHOS[nome][0])
			m.roughness = 0.1
			m.emission_enabled = true
			m.emission = Color(BRILHOS[nome][0])
			m.emission_energy_multiplier = BRILHOS[nome][1]
		_materiais[chave] = m
	return _materiais[chave]


## Vidro opaco das casas: por fora brilha à noite, por dentro deixa ver a claridade do dia. Com ele o
## interior só precisa existir quando o herói está à porta.
static func vidro_aceso() -> ShaderMaterial:
	if not _materiais.has("vidro"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://mundo/cidade/vidro.gdshader")
		_materiais["vidro"] = m
	return _materiais["vidro"]


static func _pintar(original: Material, alvo: String, cor: String) -> Material:
	if alvo == "vidro":
		return vidro_aceso()
	var chave := original.resource_name + "|" + cor
	if not _materiais.has(chave):
		var base := original as BaseMaterial3D
		if alvo == "telha":
			var m := ShaderMaterial.new()
			m.shader = TELHA
			m.set_shader_parameter("textura", base.albedo_texture)
			m.set_shader_parameter("relevo", base.normal_texture)
			m.set_shader_parameter("cor", Color(cor))
			_materiais[chave] = m
		else:
			var m := base.duplicate() as BaseMaterial3D
			if alvo == "tijolo" and cor == "reboco":
				# Andar de cima: a faixa de pedra do pé da parede só faz sentido no térreo.
				m.albedo_texture = load("res://modelos/vila/T_Plaster_BaseColor.png")
				m.normal_texture = load("res://modelos/vila/T_Plaster_Normal.png")
			else:
				m.albedo_color = Color(cor)
			_materiais[chave] = m
	return _materiais[chave]
