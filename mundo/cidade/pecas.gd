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
## Contorno do sino, da boca ao alto: [raio, altura], com 1 m de boca.
const SINO: Array[Vector2] = [Vector2(0.40, 0.0), Vector2(0.50, 0.0), Vector2(0.505, 0.03), Vector2(0.47, 0.09), Vector2(0.43, 0.15), Vector2(0.435, 0.17), Vector2(0.41, 0.19),
	Vector2(0.37, 0.30), Vector2(0.325, 0.45), Vector2(0.295, 0.60), Vector2(0.305, 0.62), Vector2(0.285, 0.64), Vector2(0.275, 0.74), Vector2(0.24, 0.82), Vector2(0.15, 0.87), Vector2(0.0, 0.88)]

## Superfícies lisas que brilham: brasa da forja, líquido do caldeirão, água da fonte, chama de lampião.
const BRILHOS := {"brasa": ["ff5a14", 3.0], "caldo": ["4dff6a", 1.6], "agua": ["2f7088", 0.08], "chama": ["ffb050", 2.5]}

## Superfícies lisas e foscas: pano, pão, barro, lenha. O que o kit não tem é montado com elas.
const LISAS := {"pano_vermelho": "8a2a2c", "pano_azul": "2c4a7c", "pano_verde": "3f6b4a", "pano_creme": "e6d9bc", "pano_ocre": "c08a34",
	"pano_roxo": "5c3a68", "pao": "b9742f", "pao_claro": "d9a45a", "farinha": "f1ead9", "barro": "a9603c", "barro_cru": "8b7565",
	"couro": "6e4226", "ferro": "4d4a48", "ouro": "e0ac3c", "lenha": "6b4a30", "peixe": "8fa3ad", "papel_velho": "dcc596", "bronze": "b98436"}
## Trama, veio e manchas que multiplicam a cor das superfícies lisas (ver ferramentas/gerar_tecidos.py).
const GRAOS := {"pano": "grao_pano", "couro": "grao_couro", "lenha": "grao_madeira", "bronze": "grao_couro", "barro": "grao_couro", "pao": "grao_couro"}

## Ficam rentes à parede ou são miúdas: a sombra delas não se vê e custava metade do tempo de sombra.
const SEM_SOMBRA := ["Window_", "Shutters", "DoorFrame", "Door_", "Corner_", "Vine", "BottomCover", "Border", "Floor_",
	"Potion", "Bottle", "Mug", "Plate", "Lantern", "chama", "papel", "agua", "Sword", "Axe", "FarmCrate"]

## Camada de quem só existe na rua: as luzes das salas, que não param na parede, não a alcançam.
const NUMERO_DA_RUA := 18
const CAMADA_RUA := 1 << (NUMERO_DA_RUA - 1)
## Fachada que faz sombra (sacada, cobertura de janela): a luz das salas também não a alcança, mas ela nunca sai do
## desenho, porque a câmera que deixa de ver uma camada perde também a sombra do sol que ela joga no piso.
const CAMADA_FACHADA := 1 << 19
## Peças de fachada que não se veem de dentro. Parede, porta e telhado têm os dois lados e ficam na camada comum.
const FACHADA := ["Shutters", "Prop_Support", "Vine", "Balcony", "Stairs_Exterior", "Window_Roof", "BottomCover", "Chimney"]

## Até quantos triângulos uma superfície é fundida com as outras. As maiores precisam das reduções para longe.
const MAIOR_FUNDIDA := 1000

# Compartilhados por todas as instâncias de Firstia: carregar e pintar cada peça uma vez só.
static var _malhas := {}
static var _materiais := {}
static var _iguais := {}
static var _brancos := {}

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


## `da_rua`: trechos dos nomes das peças que só existem na rua ("/" são todas).
## `fundir`: as peças leves viram malhas únicas, uma por material. É o que tira da
## CPU centenas de desenhos por quadro; só serve para o que nunca sai do lugar.
func montar(pai: Node3D, alcance := 0.0, sombra := true, da_rua: Array = [], fundir := false) -> void:
	var fundidas := {} # [material, tem tangente, projeta sombra, camada] -> SurfaceTool
	for chave: String in _lotes:
		var lote: Dictionary = _lotes[chave]
		var projeta: bool = sombra and not SEM_SOMBRA.any(func(nome: String) -> bool: return lote["peca"].contains(nome))
		var camada: int = CAMADA_RUA if da_rua.any(func(nome: String) -> bool: return lote["peca"].contains(nome)) else 1
		if camada == CAMADA_RUA and projeta and da_rua == FACHADA:
			camada = CAMADA_FACHADA
		for par in malhas(lote["peca"], lote["cores"]):
			var lugares: Array = lote["onde"].map(func(onde: Transform3D) -> Transform3D: return onde * par[1])
			for malha: Mesh in _fundir(par[0], lugares, projeta, camada, fundidas) if fundir else [par[0]]:
				var multi := MultiMesh.new()
				multi.transform_format = MultiMesh.TRANSFORM_3D
				multi.mesh = malha
				multi.instance_count = lugares.size()
				for i in lugares.size():
					multi.set_instance_transform(i, lugares[i])
				var no := MultiMeshInstance3D.new()
				no.multimesh = multi
				_acrescentar(pai, no, alcance, projeta, camada)
	for chave: Array in fundidas:
		var no := MeshInstance3D.new()
		no.mesh = (fundidas[chave] as SurfaceTool).commit()
		no.mesh.surface_set_material(0, chave[0])
		_acrescentar(pai, no, alcance, chave[2], chave[3])
	_lotes.clear()


static func _acrescentar(pai: Node3D, no: GeometryInstance3D, alcance: float, projeta: bool, camada: int) -> void:
	no.visibility_range_end = alcance
	if not projeta:
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	no.layers = camada
	pai.add_child(no)


## Passa as superfícies leves para `fundidas` e devolve as malhas do que sobrou, a desenhar em MultiMesh.
static func _fundir(malha: Mesh, lugares: Array, projeta: bool, camada: int, fundidas: Dictionary) -> Array[Mesh]:
	var restos: Array[Mesh] = []
	for i in malha.get_surface_count():
		var material := malha.surface_get_material(i)
		var partes := malha.surface_get_arrays(i)
		var triangulos: int = (partes[Mesh.ARRAY_INDEX] if partes[Mesh.ARRAY_INDEX] else partes[Mesh.ARRAY_VERTEX]).size() / 3
		if triangulos > MAIOR_FUNDIDA or not _pode_fundir(material):
			restos.append(_avulsa(partes, material))
			continue
		var tinta := Color.WHITE
		if material is BaseMaterial3D and not material.vertex_color_use_as_albedo and not material.emission_enabled: # a chama muda à noite
			tinta = material.albedo_color
			partes[Mesh.ARRAY_COLOR] = null
			material = _sem_cor(material)
		if partes[Mesh.ARRAY_COLOR] == null:
			var cores := PackedColorArray()
			cores.resize(partes[Mesh.ARRAY_VERTEX].size())
			cores.fill(tinta)
			partes[Mesh.ARRAY_COLOR] = cores
		for sem_uso in range(Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX):
			partes[sem_uso] = null
		var avulsa := _avulsa(partes, null)
		material = _igual(material)
		var chave := [material, partes[Mesh.ARRAY_TANGENT] != null, projeta, camada]
		if not fundidas.has(chave):
			fundidas[chave] = SurfaceTool.new()
			fundidas[chave].begin(Mesh.PRIMITIVE_TRIANGLES)
		for onde: Transform3D in lugares:
			fundidas[chave].append_from(avulsa, 0, onde)
	# Nada fundido: a malha inteira ainda tem as reduções do importador.
	return [malha] if restos.size() == malha.get_surface_count() else restos


static func _avulsa(partes: Array, material: Material) -> ArrayMesh:
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes)
	malha.surface_set_material(0, material)
	return malha


## Fundida, a peça perde a posição própria: fica de fora quem a usa no desenho (vidro das casas, grão dos tecidos).
static func _pode_fundir(material: Material) -> bool:
	if material is ShaderMaterial:
		return material.shader == TELHA
	return material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA and (not material.uv1_triplanar or material.uv1_world_triplanar)


## O mesmo material branco, com a cor vindo do vértice: casas de cores diferentes cabem no mesmo desenho.
static func _sem_cor(material: BaseMaterial3D) -> BaseMaterial3D:
	if not _brancos.has(material):
		var branco: BaseMaterial3D = material.duplicate()
		branco.albedo_color = Color.WHITE
		branco.vertex_color_use_as_albedo = true
		branco.vertex_color_is_srgb = true
		_brancos[material] = branco
	return _brancos[material]


## Cada arquivo de peça traz a sua cópia dos mesmos materiais do kit: devolve a primeira igual.
static func _igual(material: Material) -> Material:
	if not _iguais.has(material):
		var valores := [material.get_class()]
		for ficha in material.get_property_list():
			if ficha["usage"] & PROPERTY_USAGE_STORAGE and not ficha["name"] in ["resource_path", "resource_name", "resource_scene_unique_id", "metadata/extras"]:
				valores.append(material.get(ficha["name"]))
		_iguais[material] = _iguais.get_or_add(valores, material)
	return _iguais[material]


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
		if forma is PrimitiveMesh:
			forma.material = material_de_caixa(peca.get_file())
		else:
			forma.surface_set_material(0, material_de_caixa(peca.get_file()))
		lista.append([forma, Transform3D.IDENTITY])
	else:
		var caminho := "res://modelos/%s.gltf" % peca
		if peca.begins_with("traje/"): # roupa no manequim, ver ferramentas/gerar_manequins.gd
			caminho = "res://modelos/cidade/%s.scn" % peca.replace("/", "_")
		var cena: Node = (load(caminho) as PackedScene).instantiate()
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
static func _forma_simples(nome: String) -> Mesh:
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
		"sino":
			return _torneado(SINO)
		"anel":
			var anel := TorusMesh.new()
			anel.inner_radius = 0.43
			anel.outer_radius = 0.5
			anel.rings = 32
			anel.ring_segments = 8
			return anel
	return null


## Superfície de revolução em volta de Y.
static func _torneado(perfil: Array[Vector2], lados := 40) -> ArrayMesh:
	var malha := SurfaceTool.new()
	malha.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in perfil.size():
		for j in lados + 1:
			malha.set_uv(Vector2(float(j) / lados, perfil[i].y))
			malha.add_vertex(Vector3(perfil[i].x, perfil[i].y, 0.0).rotated(Vector3.UP, TAU * j / lados))
	for i in perfil.size() - 1:
		for j in lados:
			var a := i * (lados + 1) + j
			for k: int in [a, a + lados + 1, a + 1, a + 1, a + lados + 1, a + lados + 2]:
				malha.add_index(k)
	malha.generate_normals()
	return malha.commit()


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
			m.roughness = 0.35 if nome in ["ouro", "peixe", "bronze"] else 0.95
			m.metallic = {"ouro": 0.7, "bronze": 0.45}.get(nome, 0.0)
			if GRAOS.has(nome.get_slice("_", 0)):
				m.albedo_texture = load("res://modelos/cidade/%s.png" % GRAOS[nome.get_slice("_", 0)])
				m.uv1_triplanar = true
		elif nome == "palha":
			m.albedo_texture = load("res://mundo/terreno/palha.png")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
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
