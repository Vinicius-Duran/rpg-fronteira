class_name Floresta
extends Node3D

## Tudo o que fica fora da muralha. O cenário (terreno, água, construções, plantas e colisão) vem
## pronto de `terreno/cenario.scn`, calculado por `ferramentas/mundo/assar.gd`; aqui ele ganha
## material de planta, navegação e movimento. Grupos, baús e marcadores moram em floresta.tscn com
## y = 0: o relevo é somado na entrada, para a cena não depender de altura escrita à mão.

const CENARIO := preload("res://mundo/terreno/cenario.scn")
const SHADER_FOLHAGEM := preload("res://mundo/terreno/folhagem.gdshader")

## Camadas de navegação: goblin e bruto só usam a da floresta, então não descem aos campos.
const NAVEGACAO_FLORESTA := 1
const NAVEGACAO_CAMPOS := 2

const VOLTAS_DO_MOINHO := 0.35 # radianos por segundo

const VERDE_CLARO := [Color(0.12, 0.30, 0.10), Color(0.42, 0.66, 0.20), Color(0.62, 0.68, 0.22)]
const VERDE_PINHO := [Color(0.05, 0.17, 0.12), Color(0.16, 0.40, 0.24), Color(0.20, 0.38, 0.30)]
const VERDE_SOMBRIO := [Color(0.06, 0.15, 0.15), Color(0.20, 0.38, 0.30), Color(0.44, 0.22, 0.24)]
const VERDE_MOITA := [Color(0.10, 0.24, 0.08), Color(0.34, 0.56, 0.17), Color(0.48, 0.55, 0.17)]
const VERDE_CAPIM := [Color(0.18, 0.34, 0.10), Color(0.52, 0.72, 0.26), Color(0.70, 0.74, 0.32)]
const OURO := [Color(0.46, 0.33, 0.10), Color(0.94, 0.76, 0.32), Color(0.98, 0.84, 0.44)]
const HORTA := [Color(0.08, 0.22, 0.10), Color(0.30, 0.56, 0.24), Color(0.38, 0.60, 0.30)]

## Por espécie: cores (de baixo, de cima, variação) ou vazio para usar a textura; altura do modelo;
## vento; distância em que some (0 = 270 m, coberta pela neblina); se faz sombra.
const PLANTAS := {
	"CommonTree": {"cores": VERDE_CLARO, "altura": 8.0, "vento": 0.10, "some": 0.0, "sombra": true},
	"Pine": {"cores": VERDE_PINHO, "altura": 8.0, "vento": 0.07, "some": 0.0, "sombra": true},
	"TwistedTree": {"cores": VERDE_SOMBRIO, "altura": 16.0, "vento": 0.12, "some": 0.0, "sombra": true},
	"DeadTree": {"cores": [], "altura": 12.0, "vento": 0.0, "some": 0.0, "sombra": true},
	"Rock": {"cores": [], "altura": 2.0, "vento": 0.0, "some": 0.0, "sombra": true},
	"Bush": {"cores": VERDE_MOITA, "altura": 1.3, "vento": 0.04, "some": 95.0, "sombra": false},
	"Fern": {"cores": [], "altura": 2.4, "vento": 0.10, "some": 60.0, "sombra": false},
	"Plant_1_Big": {"cores": [], "altura": 3.7, "vento": 0.12, "some": 60.0, "sombra": false},
	"Plant_1": {"cores": HORTA, "altura": 1.0, "vento": 0.03, "some": 75.0, "sombra": false},
	"Plant_7": {"cores": [], "altura": 0.4, "vento": 0.02, "some": 45.0, "sombra": false},
	"Flower": {"cores": [], "altura": 2.0, "vento": 0.12, "some": 60.0, "sombra": false},
	"Clover": {"cores": [], "altura": 1.2, "vento": 0.05, "some": 45.0, "sombra": false},
	"Mushroom": {"cores": [], "altura": 0.5, "vento": 0.0, "some": 50.0, "sombra": false},
	"Grass_Common_Tall": {"cores": OURO, "altura": 1.8, "vento": 0.16, "some": 110.0, "sombra": false},
	"Grass": {"cores": VERDE_CAPIM, "altura": 1.3, "vento": 0.10, "some": 46.0, "sombra": false},
}

## Outras cores para a mesma espécie: "CommonTree_1@ouro" é a CommonTree_1 com folhas douradas.
## "casca" troca também a casca do tronco.
const TONS := {
	"sol": {"cores": [Color(0.24, 0.42, 0.10), Color(0.66, 0.82, 0.26), Color(0.86, 0.84, 0.34)]},
	"ouro": {"cores": [Color(0.52, 0.34, 0.08), Color(0.98, 0.78, 0.26), Color(1.0, 0.62, 0.24)], "casca": "res://mundo/regioes/alvorada/casca_betula.png"},
	"betula": {"cores": [Color(0.30, 0.46, 0.12), Color(0.74, 0.86, 0.34), Color(0.95, 0.84, 0.36)], "casca": "res://mundo/regioes/alvorada/casca_betula.png"},
	"aurora": {"cores": [Color(0.60, 0.24, 0.20), Color(1.0, 0.62, 0.46), Color(1.0, 0.78, 0.50)], "casca": "res://mundo/regioes/alvorada/casca_betula.png"},
	"sombra": {"cores": [Color(0.04, 0.12, 0.13), Color(0.12, 0.30, 0.26), Color(0.20, 0.30, 0.36)]},
}

# Erro que o importador declara para cada redução, em unidades do modelo: a escala da planta (até 2,4 nas
# árvores e 4,2 nas pedras) o multiplica. Acima de 0,1 a redução sai da casca e a mancha de sombra.
const ERRO_DO_TRONCO_NA_SOMBRA := 0.07

static var _malhas := {} # espécie -> malha já com os materiais, para não refazer a cada mundo
static var _malhas_da_sombra := {}

var _pas: Node3D


func _enter_tree() -> void:
	# O pai entra na árvore antes dos filhos: quando o Grupo cria os monstros, já está no chão.
	for filho in get_children():
		if filho.get_child_count() > 0 and filho is Node3D and filho.name == "PostosGuarda":
			for marca: Node3D in filho.get_children():
				marca.position.y += Mundo.altura_em(marca.position.x, marca.position.z)
		elif filho is Node3D:
			filho.position.y += Mundo.altura_em(filho.position.x, filho.position.z)


func _ready() -> void:
	var cenario := CENARIO.instantiate()
	add_child(cenario)
	_pas = cenario.get_node("Moinho/Pas")
	for lote: MultiMeshInstance3D in cenario.get_node("Vegetacao").get_children():
		_vestir(lote)
	# Triângulos miúdos em volta dos troncos: com a grade padrão, arestas vizinhas caem na mesma casa.
	NavigationServer3D.map_set_merge_rasterizer_cell_scale(get_world_3d().get_navigation_map(), 0.01)
	_criar_regiao("campos", NAVEGACAO_CAMPOS)
	_criar_regiao("floresta", NAVEGACAO_FLORESTA)


func _process(delta: float) -> void:
	_pas.rotate_object_local(Vector3.BACK, VOLTAS_DO_MOINHO * delta)


func _criar_regiao(nome: String, camada: int) -> void:
	var regiao := NavigationRegion3D.new()
	regiao.name = "Navegacao" + nome.capitalize()
	regiao.navigation_layers = camada
	regiao.navigation_mesh = load("res://mundo/terreno/navegacao_%s.res" % nome)
	add_child(regiao)


# --- Plantas ---

static func _ficha(especie: String) -> Dictionary:
	if "@" in especie:
		return _ficha(especie.get_slice("@", 0)).merged(TONS[especie.get_slice("@", 1)], true)
	if PLANTAS.has(especie):
		return PLANTAS[especie]
	for familia: String in PLANTAS:
		if especie.begins_with(familia):
			return PLANTAS[familia]
	return {}


static func _malha_vestida(especie: String) -> Mesh:
	if _malhas.has(especie):
		return _malhas[especie]
	var ficha := _ficha(especie)
	var modelo: Node = load("res://modelos/natureza/%s.gltf" % especie.get_slice("@", 0)).instantiate()
	var malha: Mesh = Mundo.primeira_malha(modelo)[0].duplicate()
	modelo.free()
	for i in malha.get_surface_count():
		var original := malha.surface_get_material(i) as BaseMaterial3D
		var nome := original.resource_name
		if nome.begins_with("Bark") or nome.begins_with("Rock") or nome.begins_with("Mush"):
			if ficha.has("casca") and nome.begins_with("Bark"):
				var casca := original.duplicate() as BaseMaterial3D
				casca.albedo_texture = load(ficha["casca"])
				casca.normal_enabled = false
				malha.surface_set_material(i, casca)
			continue
		var cores: Array = ficha["cores"]
		var material := ShaderMaterial.new()
		material.shader = SHADER_FOLHAGEM
		material.set_shader_parameter("recorte", original.albedo_texture)
		material.set_shader_parameter("recorta", nome != "Grass")
		material.set_shader_parameter("usa_textura", cores.is_empty() or nome == "Flowers")
		if not cores.is_empty():
			material.set_shader_parameter("cor_baixo", cores[0])
			material.set_shader_parameter("cor_alto", cores[1])
			material.set_shader_parameter("cor_outra", cores[2])
		material.set_shader_parameter("altura", ficha["altura"])
		material.set_shader_parameter("vento", ficha["vento"])
		material.set_shader_parameter("some_em", ficha["some"])
		material.set_shader_parameter("normal_para_cima", nome == "Grass")
		malha.surface_set_material(i, material)
	_malhas[especie] = malha
	return malha


## Cada árvore é desenhada de novo em cada faixa do mapa de sombra, e o tronco tem até 7 mil triângulos.
## Lá ele usa a redução que o importador já fez; a folhagem, que dá o desenho da sombra, fica igual.
static func _malha_da_sombra(especie: String) -> Mesh:
	if _malhas_da_sombra.has(especie):
		return _malhas_da_sombra[especie]
	var inteira := _malha_vestida(especie)
	var leve := ArrayMesh.new()
	for i in inteira.get_surface_count():
		var partes := inteira.surface_get_arrays(i)
		if not inteira.surface_get_material(i) is ShaderMaterial:
			var dados := RenderingServer.mesh_get_surface(inteira.get_rid(), i)
			for reducao: Dictionary in dados.get("lods", []):
				if reducao["edge_length"] > ERRO_DO_TRONCO_NA_SOMBRA:
					break
				var bytes: PackedByteArray = reducao["index_data"]
				var curto: bool = dados["vertex_count"] <= 65536
				var indices := PackedInt32Array()
				for b in range(0, bytes.size(), 2 if curto else 4):
					indices.append(bytes.decode_u16(b) if curto else bytes.decode_u32(b))
				partes[Mesh.ARRAY_INDEX] = indices
		leve.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, partes)
		leve.surface_set_material(i, inteira.surface_get_material(i))
	_malhas_da_sombra[especie] = leve
	return leve


func _vestir(lote: MultiMeshInstance3D) -> void:
	var especie: String = lote.get_meta("especie")
	var ficha := _ficha(especie)
	lote.multimesh.mesh = _malha_vestida(especie)
	# A planta encolhe sozinha no shader; o lote some um pouco depois, já invisível.
	lote.visibility_range_end = ficha["some"] + 30.0 if ficha["some"] > 0.0 else 270.0
	lote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not ficha["sombra"]:
		return
	var sombra := MultiMeshInstance3D.new()
	sombra.multimesh = lote.multimesh.duplicate()
	sombra.multimesh.mesh = _malha_da_sombra(especie)
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	lote.add_child(sombra)
