extends "res://ferramentas/mundo/assar.gd"
## Calcula a Floresta da Alvorada e o morro de Secondil e grava em `mundo/regioes/alvorada/`.
##   godot --path . ferramentas/alvorada/assar.tscn
## Precisa de janela, como a ferramenta de Firstia, de onde vêm o plantio e o resto do serviço.

const Vale := preload("res://ferramentas/alvorada/relevo.gd")
const PaisagemAlvorada := preload("res://ferramentas/alvorada/paisagem.gd")
const SAIDA := "res://mundo/regioes/alvorada/"
const CENA := SAIDA + "floresta_da_alvorada.tscn"

## Áreas sem árvore nem moita: x, z, raio.
const LIVRES := [
	Vector3(68, 112, 17), Vector3(-66, 104, 9), Vector3(2, 72, 11), Vector3(62, 218, 13), Vector3(0, 278, 13), Vector3(-24, 296, 6),
	Vector3(-30, 44, 7), Vector3(-4, -72, 7), Vector3(0, 166, 7), Vector3(-68, 224, 9), Vector3(30, 300, 7),
]
## Árvores colossais: espécie, x, z, escala, afunda. Cada uma é um marco que se vê de longe.
const GIGANTES := [
	["TwistedTree_1@sol", -19, 84, 2.3, 1.2], ["TwistedTree_2@sol", 24, 76, 2.1, 1.0], ["TwistedTree_4@ouro", -60, 32, 2.0, 1.0],
	["TwistedTree_2@sol", 40, 2, 2.0, 1.0], ["TwistedTree_1@ouro", -30, 262, 2.1, 1.0], ["TwistedTree_4@sol", 34, 268, 2.2, 1.0],
	["TwistedTree_1@sombra", -28, 196, 2.0, 1.0], ["TwistedTree_4@sol", 22, -66, 1.9, 1.0], ["TwistedTree_2@aurora", -84, 222, 1.9, 1.0],
]
const CLARAS := {"CommonTree_1@sol": 3, "CommonTree_2@sol": 3, "CommonTree_3@sol": 2, "CommonTree_4@sol": 2, "CommonTree_5@sol": 2, "CommonTree_2@betula": 3, "CommonTree_4@betula": 3}
const BETULAS := {"CommonTree_2@betula": 5, "CommonTree_4@betula": 5, "CommonTree_1@betula": 3, "CommonTree_2@ouro": 1.6, "CommonTree_3@sol": 2}
const DOURADAS := {"CommonTree_2@ouro": 4, "CommonTree_4@ouro": 3, "CommonTree_1@betula": 2, "CommonTree_2@aurora": 1.4, "CommonTree_5@sol": 2, "Pine_5": 1.5}
const SOMBRIAS := {"Pine_1@sombra": 3, "Pine_2@sombra": 3, "Pine_4@sombra": 3, "TwistedTree_1@sombra": 1, "TwistedTree_4@sombra": 1, "DeadTree_3": 0.5}
const PINHAL := {"Pine_1": 3, "Pine_2": 3, "Pine_3": 2, "Pine_5": 3, "CommonTree_2@betula": 1, "DeadTree_1": 0.6}

var _vale: Vale
var _vila: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/secondil.json"))


func _ready() -> void:
	var inicio := Time.get_ticks_msec()
	_rng.seed = 2701
	_mancha.seed = 14
	_mancha.frequency = 0.035
	_ocupados = LIVRES.duplicate()
	for g in GIGANTES:
		_ocupados.append(Vector3(g[1], g[2], 6.5))
	if ResourceLoader.exists(CENA):
		_reservar_grupos()
	_vale = Vale.new()
	_relevo = _vale
	_vale.calcular()
	var imagem := Image.create_from_data(Mundo.COLUNAS_TERRENO, Mundo.LINHAS_TERRENO, false, Image.FORMAT_RF, _vale.alturas.to_byte_array())
	ResourceSaver.save(imagem, SAIDA + "alturas.res")
	Mundo.terreno_de_firstia().alturas = _vale.alturas # sem região aberta, é por ele que `altura_em` responde
	print("relevo ", Time.get_ticks_msec() - inicio, " ms")
	_raiz = Node3D.new()
	_raiz.name = "Cenario"
	add_child(_raiz)
	_terreno(Rect2(), func(k: int, _p: Vector2) -> bool: return _vale.d_limite[k] < 14.0)
	_agua()
	for obra in PaisagemAlvorada.new(_vale.alturas).tudo():
		_raiz.add_child(obra)
	_vegetacao()
	_raios()
	print("cenario ", Time.get_ticks_msec() - inicio, " ms")
	if not "sem_navegacao" in OS.get_cmdline_user_args():
		await get_tree().physics_frame
		await get_tree().physics_frame
		_navegacao()
		print("navegacao ", Time.get_ticks_msec() - inicio, " ms")
	_adotar(_raiz)
	var cena := PackedScene.new()
	cena.pack(_raiz)
	print("gravou: ", error_string(ResourceSaver.save(cena, SAIDA + "cenario.scn", ResourceSaver.FLAG_COMPRESS)))
	get_tree().quit()


func _reservar_grupos() -> void:
	var floresta: Node = load(CENA).instantiate()
	for no in floresta.find_children("*", "", true, false):
		if no is Grupo:
			for ponto in (no as Grupo).formacao():
				_ocupados.append(Vector3(no.position.x + ponto.x, no.position.z + ponto.z, 2.5))
	floresta.free()


func _ocupado(p: Vector2, folga := 0.0) -> bool:
	return _ocupados.any(func(o: Vector3) -> bool: return p.distance_to(Vector2(o.x, o.y)) < o.z + folga)


func _tapa_lycaon(_especie: String, _origem: Vector3) -> bool:
	return false


static func _malha_de(especie: String) -> Mesh:
	return Floresta._malha_vestida(especie)


# --- Chão e água ---

func _cor(k: int, p: Vector2) -> Color:
	# Chão de mata só nos trechos fechados; no resto manda o capim claro.
	var sombra := smoothstep(44.0, 24.0, p.distance_to(Vector2(-18, 190))) + smoothstep(34.0, 18.0, p.distance_to(Vector2(-66, 104)))
	var mata := 0.20 + maxf(0.0, _mancha.get_noise_2dv(p)) * 0.5 + clampf(sombra, 0.0, 1.0) * 0.5
	mata = lerpf(0.16, mata, smoothstep(-4.0, 10.0, _vale.d_cidade[k]))
	# Dentro da cidade o barro das ruas avança sobre o capim.
	var caminho := _vale.d_caminho[k] - 1.6 * (1.0 - smoothstep(-3.0, 1.0, _vale.d_cidade[k]))
	return Color(caminho / 16.0, _vale.d_agua[k] / 16.0, mata, 1.0).clamp()


func _agua() -> void:
	var nomes := ["Corrego", "CorregoBaixo"]
	var leitos := _vale.corregos()
	for i in 2:
		var pontos := []
		for k in leitos[i][0].size():
			var p: Vector2 = leitos[i][0][k]
			if _vale.limite(p) < 9.0:
				pontos.append(Vector3(p.x, leitos[i][1][k], p.y))
		_fita(nomes[i], pontos, 4.4, _material_agua(0.9, 0.0))
	# Cascata: desce o paredão até o poço, em dois lances.
	var alto := Vale.POCO + Vector2(-26, 8)
	var fina := []
	for i in 31:
		var p := alto.lerp(Vale.POCO + Vector2(-4, 1), i / 30.0)
		fina.append(Vector3(p.x, maxf(Mundo.altura_em(p.x, p.y) + 0.4, 7.9), p.y))
	_fita("Cachoeira", fina, 2.6, _material_agua(4.0, 1.0))
	_disco("Poco", Vale.POCO, Vector2(10, 10), 7.9)
	_disco("Lagoa", Vale.LAGOA, Vale.RAIO_LAGOA + Vector2(5, 5), Vale.NIVEL_LAGOA)


func _disco(nome: String, centro: Vector2, raio: Vector2, nivel: float) -> void:
	_fita(nome, [Vector3(centro.x, nivel, centro.y - raio.y), Vector3(centro.x, nivel, centro.y + raio.y)], raio.x, _material_agua(0.12, 0.0))


## Feixes de sol inclinados, nas clareiras e ao longo da trilha: duas lâminas cruzadas cada um.
func _raios() -> void:
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 77
	var pontos: Array[Vector2] = []
	for i in 4000:
		var p := Vector2(sorte.randf_range(-100, 100), sorte.randf_range(-84, 345))
		var caminho := _ler(_vale.d_caminho, p)
		if pontos.size() < 110 and _ler(_vale.d_limite, p) < -4.0 and caminho > 2.5 and caminho < 16.0 and pontos.all(func(o: Vector2) -> bool: return o.distance_to(p) > 9.0):
			pontos.append(p)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for lamina in 2:
		var x := Vector3.RIGHT.rotated(Vector3.UP, lamina * PI / 2.0) * 0.5
		for v in [[-1, 0], [1, 0], [-1, 1], [-1, 1], [1, 0], [1, 1]]:
			s.set_uv(Vector2(v[0] * 0.5 + 0.5, v[1]))
			s.add_vertex(x * v[0] + Vector3.UP * v[1])
	var malha := s.commit()
	var m := ShaderMaterial.new()
	m.shader = load(SAIDA + "raio.gdshader")
	m.set_shader_parameter("ruido", load(DESTINO + "ruido.png"))
	malha.surface_set_material(0, m)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = malha
	multi.instance_count = pontos.size()
	var inclina := Basis(Vector3(0.45, 0, -1.0).normalized(), 0.5)
	for i in pontos.size():
		var larga := sorte.randf_range(1.6, 4.6)
		multi.set_instance_transform(i, Transform3D(inclina * Basis(Vector3.UP, sorte.randf() * TAU) * Basis.from_scale(Vector3(larga, sorte.randf_range(13, 19), larga)),
			Vector3(pontos[i].x, Mundo.altura_em(pontos[i].x, pontos[i].y) - 0.8, pontos[i].y)))
	var no := MultiMeshInstance3D.new()
	no.name = "Raios"
	no.multimesh = multi
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz.add_child(no)


# --- Plantas ---

func _perto_de(p: Vector2, x: float, z: float, dentro: float, fora: float) -> float:
	return 1.0 - smoothstep(dentro, fora, p.distance_to(Vector2(x, z)))


func _vegetacao() -> void:
	_troncos = StaticBody3D.new()
	_troncos.name = "Troncos"
	_raiz.add_child(_troncos)
	for copa in PaisagemAlvorada.COPA_OCA:
		_plantar(copa[0], _em_pe(Vector2(copa[1], copa[2]), copa[3], copa[4]), 400.0)
	var tudo := Rect2(-130, -126, 260, 630)
	for g in GIGANTES:
		var t := _em_pe(Vector2(g[1], g[2]), g[3], g[4])
		_plantar(g[0], t, 400.0)
		_colidir_tronco(g[0], t)
	_varrer(tudo, 6.2, _arvore)
	_varrer(tudo, 9.0, _pedra)
	_varrer(Rect2(-112, -100, 224, 475), 3.0, _moita)
	_varrer(Rect2(-112, -124, 224, 600), 1.0, _capim)
	_troncos_caidos()
	_gravar_lotes()


func _arvore(p: Vector2) -> void:
	var limite := _ler(_vale.d_limite, p)
	var caminho := _ler(_vale.d_caminho, p)
	var cidade := _ler(_vale.d_cidade, p)
	if limite > 46.0 or cidade < 3.0 or caminho < 3.6 or _ler(_vale.d_agua, p) < 4.6:
		return
	var mancha := _mancha.get_noise_2dv(p)
	var sombra := _perto_de(p, -18, 190, 26, 42)
	var campina := _perto_de(p, -40, -30, 30, 44)
	var chance := 0.0
	if limite > 3.0:
		chance = 0.5
	else:
		chance = (0.62 if mancha > -0.10 else 0.12) * smoothstep(3.6, 8.0, caminho)
		chance = lerpf(chance, 0.05, campina)
		chance = lerpf(chance, 0.9 * smoothstep(3.0, 5.0, caminho), sombra)
		# Derrubada pelos lenhadores: nada tapa a paliçada de quem chega.
		chance *= smoothstep(44.0, 62.0, cidade) if p.y < 400.0 else 1.0
	if _rng.randf() > chance or _ocupado(p) or _inclinacao(p) > 1.1:
		return
	var grupo := CLARAS
	if _rng.randf() < sombra:
		grupo = SOMBRIAS
	elif p.y > 232.0 and p.y < 340.0 and _rng.randf() < 0.75:
		grupo = DOURADAS
	elif p.distance_to(Vector2(62, 218)) < 42.0 or p.y > 340.0 or (limite > 10.0 and _rng.randf() < 0.45):
		grupo = PINHAL
	elif mancha > 0.12 or p.y < -40.0:
		grupo = BETULAS
	var especie := _sortear(grupo)
	var escala := _rng.randf_range(1.35, 2.3)
	var estica := _rng.randf_range(1.0, 1.25)
	if especie.begins_with("Pine"):
		escala = _rng.randf_range(1.6, 2.7)
	elif especie.begins_with("Twisted") or especie.begins_with("Dead"):
		escala = _rng.randf_range(0.75, 1.15)
	elif especie.ends_with("betula"): # fina e alta
		escala = _rng.randf_range(1.0, 1.5)
		estica = _rng.randf_range(1.3, 1.6)
	var t := _em_pe(p, escala, 0.15 + _inclinacao(p) * 0.3, estica)
	_plantar(especie, t, 40.0)
	if limite < 3.0:
		_colidir_tronco(especie, t)


func _pedra(p: Vector2) -> void:
	var limite := _ler(_vale.d_limite, p)
	if limite > 14.0 or _ler(_vale.d_caminho, p) < 4.5 or _ler(_vale.d_cidade, p) < 9.0 or _ocupado(p, 1.0):
		return
	var no_paredao := limite > -2.5
	# Nada de pedra pendurada na beira: o chão em volta dela tem de ser firme.
	for volta in 6:
		if _inclinacao(p + Vector2.from_angle(volta * TAU / 6.0) * 3.0) > 0.9:
			return
	if p.y > 318.0 and limite < 0.0: # nada entre quem chega e o portão
		return
	var toca := _perto_de(p, 62, 218, 14, 30)
	if _rng.randf() > maxf(0.7 if no_paredao else 0.13, toca * 0.7):
		return
	var especie := "Rock_Medium_%d" % _rng.randi_range(1, 3)
	var escala := _rng.randf_range(2.0, 4.2) if no_paredao else _rng.randf_range(0.7, 2.6)
	if _ler(_vale.d_caminho, p) < 2.5 + escala * 2.0: # a maior tem 4 m de raio
		return
	var t := _em_pe(p, escala, escala * (0.12 + minf(_inclinacao(p), 1.6) * 0.65), _rng.randf_range(0.8, 1.3))
	_plantar(especie, t, 40.0)
	if limite < 6.0:
		_colidir_pedra(especie, t)


const TAMANHOS := {"Bush_Common": 1.0, "Bush_Common_Flowers": 1.0, "Flower_3_Group": 0.42, "Flower_4_Group": 0.40, "Clover_1": 0.32,
	"Fern_1": 0.24, "Plant_1_Big": 0.36, "Plant_1": 0.7, "Plant_7_Big": 1.1, "Mushroom_Common": 1.0}


func _moita(p: Vector2) -> void:
	var limite := _ler(_vale.d_limite, p)
	if limite > 14.0 or _ler(_vale.d_caminho, p) < 2.9 or _ler(_vale.d_agua, p) < 3.4 or _ler(_vale.d_cidade, p) < 10.0 or _ocupado(p, -2.5) or _inclinacao(p) > (1.2 if limite < 0.0 else 2.2):
		return
	var mancha := _mancha.get_noise_2dv(p * 2.3)
	var campina := _perto_de(p, -40, -30, 30, 44)
	var sombra := maxf(_perto_de(p, -18, 190, 26, 42), _perto_de(p, -66, 104, 18, 30))
	if _rng.randf() > lerpf(0.30 if mancha < 0.0 else 0.68, 0.62, campina):
		return
	var claro := {"Bush_Common@sol": 2.0, "Bush_Common_Flowers@sol": 2.0, "Flower_3_Group": 3.2, "Flower_4_Group": 3.2, "Clover_1": 1.0, "Fern_1": 1.6, "Plant_1_Big": 0.9}
	var flores := {"Flower_3_Group": 5.0, "Flower_4_Group": 5.0, "Clover_1": 2.0, "Bush_Common_Flowers@sol": 0.8}
	var escuro := {"Fern_1": 5.0, "Mushroom_Common": 3.0, "Plant_7_Big": 2.0, "Bush_Common@sombra": 1.2}
	var especie := _sortear(escuro if _rng.randf() < sombra else (flores if _rng.randf() < campina else claro))
	var escala: float = TAMANHOS[especie.get_slice("@", 0)]
	for i in (_rng.randi_range(2, 5) if escala < 0.45 or especie.begins_with("Mush") else 1):
		var q := p + Vector2.from_angle(_rng.randf() * TAU) * 0.45 * i
		_plantar(especie, _em_pe(q, escala * _rng.randf_range(0.7, 1.35), 0.04), 30.0)


func _capim(p: Vector2) -> void:
	var cidade := _ler(_vale.d_cidade, p)
	if _ler(_vale.d_limite, p) > 12.0 or _ler(_vale.d_caminho, p) < 2.0 + _rng.randf() * 0.8 + (1.6 if cidade < 0.0 else 0.0) or _ler(_vale.d_agua, p) < 3.5 or _inclinacao(p) > 0.9:
		return
	var mancha := _mancha.get_noise_2dv(p * 1.7)
	var chance := 0.80 * smoothstep(-0.6, -0.1, mancha)
	chance *= 1.0 - 0.6 * _perto_de(p, -18, 190, 26, 42)
	if cidade < 2.0:
		if _coberto(p):
			return
		chance = 0.34
	for o: Vector3 in LIVRES:
		if p.distance_to(Vector2(o.x, o.y)) < o.z * 0.6:
			chance *= 0.35
	if _rng.randf() > chance:
		return
	if _rng.randf() < 0.06:
		_plantar("Grass_Wispy_Tall@sol", _em_pe(p, _rng.randf_range(0.6, 1.0), 0.03), 24.0)
	else:
		_plantar("Grass_Common_Short@sol", _em_pe(p, _rng.randf_range(0.9, 1.5), 0.03, _rng.randf_range(0.34, 0.6)), 24.0)


## Debaixo de casa ou de assoalho da vila.
func _coberto(p: Vector2) -> bool:
	for ficha: Dictionary in _vila["predios"]:
		var q := (p - Vector2(ficha["x"], ficha["z"])).rotated(deg_to_rad(ficha["giro"]))
		if absf(q.x) < ficha["larg"] / 2.0 + 0.5 and absf(q.y) < ficha["comp"] / 2.0 + 0.5:
			return true
	return _vila["assoalhos"].any(func(f: Array) -> bool: return Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]).has_point(p))


func _troncos_caidos() -> void:
	for c in [[38, 30, 20, 1], [-46, 66, 130, 3], [26, 110, 75, 5], [-24, 222, 40, 1], [36, 246, 160, 3], [-22, -74, 100, 5], [26, 322, 30, 3]]:
		var p := Vector2(c[0], c[1])
		var giro := Basis(Vector3.UP, deg_to_rad(c[2]))
		var chao := Vector3(p.x, Mundo.altura_em(p.x, p.y) + 0.45, p.y)
		var longe := chao + giro.x * 8.0
		var eixo := (Vector3(longe.x, Mundo.altura_em(longe.x, longe.z) + 0.55, longe.z) - chao).normalized()
		var b := Basis(eixo.cross(Vector3.UP).normalized(), eixo, Vector3.ZERO)
		b.z = b.x.cross(b.y)
		_plantar("DeadTree_%d" % c[3], Transform3D(b.scaled(Vector3.ONE * 0.95), chao), 40.0)
		var forma := CollisionShape3D.new()
		forma.shape = CylinderShape3D.new()
		forma.shape.radius = 0.4
		forma.shape.height = 7.0
		forma.transform = Transform3D(b, chao + eixo * 3.5)
		_troncos.add_child(forma, true)


func _navegacao() -> void:
	var fonte := NavigationMeshSourceGeometryData3D.new()
	var malha := _modelo_de_navegacao()
	NavigationServer3D.parse_source_geometry_data(malha, fonte, _raiz)
	malha.filter_baking_aabb = AABB(Vector3(-110, -6, -118), Vector3(220, 44, 490))
	NavigationServer3D.bake_from_source_geometry_data(malha, fonte)
	_apoiar_no_chao(malha)
	print("navegacao: ", malha.get_polygon_count(), " poligonos")
	ResourceSaver.save(malha, SAIDA + "navegacao.res", ResourceSaver.FLAG_COMPRESS)
