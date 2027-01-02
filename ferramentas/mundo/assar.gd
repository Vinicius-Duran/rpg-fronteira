extends Node
## Calcula o mundo de fora e grava em `mundo/terreno/`: alturas, cenário (terreno, água, construções,
## plantas e colisão) e as malhas de navegação. Rode de novo sempre que mudar algo nesta pasta:
##   godot --path . ferramentas/mundo/assar.tscn
## Precisa de janela (sem --headless): o servidor sem vídeo não guarda as plantas.

const Relevo := preload("res://ferramentas/mundo/relevo.gd")
const Obra := preload("res://ferramentas/mundo/obra.gd")
const Paisagem := preload("res://ferramentas/mundo/paisagem.gd")
const DESTINO := "res://mundo/terreno/"
const LADO_PEDACO := Vector2i(25, 32) # em casas da grade
const RAIO_LIVRE_LYCAON := 43.0 # nem copa de árvore entra nos 38 m que o corpo dele alcança

## Áreas sem árvore nem moita: x, z, raio.
const OCUPADO := [
	Vector3(36, 70, 9), Vector3(54, 86, 13), Vector3(63, 111, 9), Vector3(-32, 56, 8), Vector3(0, 151, 18),
	Vector3(-39, 240, 11), Vector3(36, 302, 16), Vector3(37, 212, 7), Vector3(-9, 316, 6), Vector3(12, 218, 8),
	Vector3(-46, 97, 10), Vector3(0, 160, 9), Vector3(-14, 189, 3), Vector3(60, 326, 5), Vector3(22, 352, 7),
]

var _ocupados: Array = OCUPADO.duplicate()
var _relevo: Relevo
var _rng := RandomNumberGenerator.new()
var _mancha := FastNoiseLite.new()
var _raiz: Node3D
var _troncos: StaticBody3D
var _medidas := {}
var _formas_tronco := {}
var _cascas := {}
var _lotes := {} # "especie/x/z" -> Array[Transform3D]


func _ready() -> void:
	var inicio := Time.get_ticks_msec()
	_rng.seed = 2121
	_mancha.seed = 9
	_mancha.frequency = 0.035
	_reservar_grupos()
	_relevo = Relevo.new()
	_relevo.calcular()
	var imagem := Image.create_from_data(Mundo.COLUNAS_TERRENO, Mundo.LINHAS_TERRENO, false, Image.FORMAT_RF, _relevo.alturas.to_byte_array())
	ResourceSaver.save(imagem, Mundo.CAMINHO_ALTURAS)
	Mundo.terreno_de_firstia().alturas = _relevo.alturas
	print("relevo ", Time.get_ticks_msec() - inicio, " ms")
	_raiz = Node3D.new()
	_raiz.name = "Cenario"
	add_child(_raiz)
	_terreno()
	_agua()
	for obra in Paisagem.new(_relevo.alturas).tudo():
		_raiz.add_child(obra)
	_vegetacao()
	print("cenario ", Time.get_ticks_msec() - inicio, " ms")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_navegacao()
	print("navegacao ", Time.get_ticks_msec() - inicio, " ms")
	_adotar(_raiz)
	var cena := PackedScene.new()
	cena.pack(_raiz)
	print("gravou: ", error_string(ResourceSaver.save(cena, DESTINO + "cenario.scn", ResourceSaver.FLAG_COMPRESS)))
	get_tree().quit()


func _adotar(no: Node) -> void:
	for filho in no.get_children():
		filho.owner = _raiz
		if filho.scene_file_path == "":
			_adotar(filho)


# --- Chão e água ---

func _cor(k: int, p: Vector2) -> Color:
	var lavoura := 16.0
	for l in Paisagem.LAVOURAS:
		var r: Rect2 = l[0]
		lavoura = minf(lavoura, Relevo._caixa(p, r.get_center(), r.size / 2.0, 0.5))
	var mata := smoothstep(156.0, 182.0, p.y + _mancha.get_noise_2dv(p) * 10.0) * 0.55 + smoothstep(230.0, 310.0, p.y) * 0.45
	mata *= smoothstep(20.0, 34.0, p.distance_to(Relevo.LYCAON)) * 0.6 + 0.4
	mata = lerpf(0.42, mata, smoothstep(24.0, 40.0, p.distance_to(Relevo.ARENA)))
	# A arena é chão batido de luta, com grama só na borda.
	var batido := maxf(0.0, p.distance_to(Relevo.ARENA + Vector2(0, 2)) - 19.0) * 0.55 + maxf(0.0, _mancha.get_noise_2dv(p * 2.6)) * 5.5
	return Color(minf(minf(_relevo.d_caminho[k], _relevo.d_desfiladeiro[k]), batido) / 16.0, _relevo.d_agua[k] / 16.0, mata, 0.5 + clampf(lavoura, -16, 16) / 32.0).clamp()


## `colide(k, p)` diz se o ponto da grade fica ao alcance de quem anda; só esses pedaços ganham corpo.
func _terreno(cidade := Relevo.CIDADE.grow(0.01), colide := func(k: int, p: Vector2) -> bool: return _relevo.d_limite[k] < 16.0 and p.y > 30.0) -> void:
	var material := ShaderMaterial.new()
	material.shader = load(DESTINO + "terreno.gdshader")
	for nome in ["grama", "terra", "mata", "rocha", "ruido"]:
		material.set_shader_parameter(nome, load(DESTINO + nome + ".png"))
	var alturas := _relevo.alturas
	var colunas := Mundo.COLUNAS_TERRENO
	for pz in (Mundo.LINHAS_TERRENO - 1) / LADO_PEDACO.y:
		for px in (colunas - 1) / LADO_PEDACO.x:
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			var perto := false
			for j in LADO_PEDACO.y + 1:
				for i in LADO_PEDACO.x + 1:
					var gi: int = px * LADO_PEDACO.x + i
					var gj: int = pz * LADO_PEDACO.y + j
					var k := gj * colunas + gi
					var p := Mundo.INICIO_TERRENO + Vector2(gi, gj) * Mundo.PASSO_TERRENO
					var dx: float = alturas[gj * colunas + mini(gi + 1, colunas - 1)] - alturas[gj * colunas + maxi(gi - 1, 0)]
					var dz: float = alturas[mini(gj + 1, Mundo.LINHAS_TERRENO - 1) * colunas + gi] - alturas[maxi(gj - 1, 0) * colunas + gi]
					s.set_normal(Vector3(-dx, 2.0 * Mundo.PASSO_TERRENO, -dz).normalized())
					s.set_color(_cor(k, p))
					s.add_vertex(Vector3(p.x, alturas[k], p.y))
					perto = perto or colide.call(k, p)
			var quantos := 0
			for j in LADO_PEDACO.y:
				for i in LADO_PEDACO.x:
					var canto := Mundo.INICIO_TERRENO + Vector2(px * LADO_PEDACO.x + i, pz * LADO_PEDACO.y + j) * Mundo.PASSO_TERRENO
					if cidade.encloses(Rect2(canto, Vector2.ONE * Mundo.PASSO_TERRENO)):
						continue
					var a := j * (LADO_PEDACO.x + 1) + i
					for indice in [a, a + 1, a + LADO_PEDACO.x + 1, a + 1, a + LADO_PEDACO.x + 2, a + LADO_PEDACO.x + 1]:
						s.add_index(indice)
					quantos += 1
			if quantos == 0:
				continue
			var malha := s.commit()
			malha.surface_set_material(0, material)
			var no := MeshInstance3D.new()
			no.name = "Chao_%d_%d" % [px, pz]
			no.mesh = malha
			_raiz.add_child(no)
			if perto:
				var corpo := StaticBody3D.new()
				corpo.name = "Corpo"
				var forma := CollisionShape3D.new()
				forma.name = "Forma"
				forma.shape = malha.create_trimesh_shape()
				corpo.add_child(forma)
				no.add_child(corpo)


func _material_agua(correnteza: float, cascata: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DESTINO + "agua.gdshader")
	m.set_shader_parameter("ruido", load(DESTINO + "ruido.png"))
	m.set_shader_parameter("correnteza", correnteza)
	m.set_shader_parameter("cascata", cascata)
	return m


func _fita(nome: String, pontos: Array, meia: float, material: Material) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var andado := 0.0
	for i in pontos.size():
		var direcao: Vector3 = pontos[mini(i + 1, pontos.size() - 1)] - pontos[maxi(i - 1, 0)]
		var lado := direcao.normalized().cross(Vector3.UP).normalized() * meia
		if i > 0:
			andado += pontos[i].distance_to(pontos[i - 1])
		for x in [-1.0, 1.0]:
			s.set_normal(lado.cross(direcao).normalized())
			s.set_uv(Vector2(x * meia, andado))
			s.add_vertex(pontos[i] + lado * x)
		if i > 0:
			var a := i * 2
			for indice in [a - 2, a - 1, a, a - 1, a + 1, a]:
				s.add_index(indice)
	var no := MeshInstance3D.new()
	no.name = nome
	no.mesh = s.commit()
	no.mesh.surface_set_material(0, material)
	no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz.add_child(no)


func _agua() -> void:
	var par := _relevo.riacho()
	var queda := []
	var leito := []
	for i in par[0].size():
		var p: Vector2 = par[0][i]
		var chao := Mundo.altura_em(p.x, p.y)
		if leito.is_empty() and chao > par[1][i]:
			queda.append(Vector3(p.x, chao + 0.35, p.y))
		else:
			if leito.is_empty():
				queda.append(Vector3(p.x, par[1][i], p.y))
			leito.append(Vector3(p.x, par[1][i], p.y))
	_fita("Riacho", leito, 4.4, _material_agua(0.9, 0.0))
	# A queda precisa de mais pontos para acompanhar o paredão.
	var fina := []
	for i in queda.size() - 1:
		for k in 6:
			var q: Vector3 = queda[i].lerp(queda[i + 1], k / 6.0)
			q.y = maxf(Mundo.altura_em(q.x, q.z) + 0.35, par[1][0] - 0.1)
			fina.append(q)
	fina.append(queda[-1])
	_fita("Cachoeira", fina, 1.9, _material_agua(4.0, 1.0))
	var c := Relevo.LAGO
	var meio := Relevo.RAIO_LAGO + Vector2(9, 9)
	_fita("Lago", [Vector3(c.x, Relevo.NIVEL_LAGO, c.y - meio.y), Vector3(c.x, Relevo.NIVEL_LAGO, c.y + meio.y)], meio.x, _material_agua(0.12, 0.0))
	# A água funda é o limite: muro só para o corpo, onde ela passa da cintura.
	var antes := Vector2.ZERO
	for i in 49:
		var a := TAU * i / 48.0
		var raio := Relevo.RAIO_LAGO - Vector2(4.6, 4.6)
		if absf(sin(a) * raio.y + 1.0) < 3.4 and cos(a) > 0.0:
			raio.x -= 3.0 # contorna a ponta do píer
		var p := c + Vector2(cos(a), sin(a)) * raio
		if i > 0:
			var corpo := StaticBody3D.new()
			corpo.name = "MargemFunda%d" % i
			corpo.collision_layer = Mundo.CAMADA_MURO_INVISIVEL
			var forma := CollisionShape3D.new()
			forma.name = "Forma"
			forma.shape = BoxShape3D.new()
			forma.shape.size = Vector3(0.5, 9.0, p.distance_to(antes) + 0.4)
			corpo.add_child(forma)
			corpo.position = Vector3((p.x + antes.x) / 2.0, 0.0, (p.y + antes.y) / 2.0)
			corpo.rotation.y = atan2(p.x - antes.x, p.y - antes.y)
			_raiz.add_child(corpo)
		antes = p


# --- Plantas e pedras ---

func _ler(campo: PackedFloat32Array, p: Vector2) -> float:
	return Mundo.ler_grade(campo, p.x, p.y)


## Medida no chão de antes de nivelar a área de Lycaon: com o novo, o sorteio mudaria a floresta inteira.
func _inclinacao(p: Vector2) -> float:
	var grade := _relevo.alturas_do_sorteio
	var h := Mundo.ler_grade(grade, p.x, p.y)
	return maxf(absf(Mundo.ler_grade(grade, p.x + 1.0, p.y) - h), absf(Mundo.ler_grade(grade, p.x, p.y + 1.0) - h))


## Onde cada monstro nasce não pode haver tronco nem pedra.
func _reservar_grupos() -> void:
	var floresta: Node = load("res://mundo/floresta.tscn").instantiate()
	for no in floresta.get_children():
		if no is Grupo:
			for ponto in (no as Grupo).formacao():
				_ocupados.append(Vector3(no.position.x + ponto.x, no.position.z + ponto.z, 2.5))
	floresta.free()


func _ocupado(p: Vector2, folga := 0.0) -> bool:
	for o: Vector3 in _ocupados:
		if p.distance_to(Vector2(o.x, o.y)) < o.z + folga:
			return true
	for l in Paisagem.LAVOURAS:
		if (l[0] as Rect2).grow(1.5 + folga).has_point(p):
			return true
	return false


## Lycaon é grande demais para a mata encostar na área dele. O corte vem depois do sorteio: recusar o
## ponto antes mudaria de lugar todas as árvores sorteadas em seguida.
func _tapa(especie: String, origem: Vector3) -> bool:
	var p := Vector2(origem.x, origem.z)
	# Tirar depois do sorteio, e não antes, deixa o resto da mata como estava.
	var vao := _ler(_relevo.d_desfiladeiro, p)
	var livre := 2.0 if "Grass" in especie else 3.2 # no mato rasteiro; tronco e pedra pedem mais
	if ["Tree", "Pine", "Rock_", "Laetiporus"].any(func(parte): return parte in especie):
		livre = 4.6
		# No paredão aberto, o que nascia na beira ficaria pendurado.
		if _ler(_relevo.d_limite, p) > 0.0:
			livre = 9.0
	if vao < livre:
		return true
	# A folga é maior para as pedras, que são largas, e no paredão que recuou: ali ficariam penduradas na rampa.
	if p.distance_to(Relevo.LYCAON) > RAIO_LIVRE_LYCAON + 4.0 * float("Rock_" in especie or _ler(_relevo.d_limite, p) > 0.0):
		return false
	return ["Tree", "Pine", "Rock_", "Bush", "Laetiporus"].any(func(parte): return parte in especie)


func _plantar(especie: String, transformacao: Transform3D, lado: float) -> void:
	if _tapa(especie, transformacao.origin):
		return
	var chave := "%s/%d/%d" % [especie, floori(transformacao.origin.x / lado), floori(transformacao.origin.z / lado)]
	if not _lotes.has(chave):
		_lotes[chave] = []
	_lotes[chave].append(transformacao)


func _em_pe(p: Vector2, escala: float, afunda := 0.0, estica := 1.0) -> Transform3D:
	var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(escala, escala * estica, escala))
	return Transform3D(b, Vector3(p.x, Mundo.altura_em(p.x, p.y) - afunda, p.y))


func _sortear(pesos: Dictionary) -> String:
	var total := 0.0
	for nome in pesos:
		total += pesos[nome]
	var r := _rng.randf() * total
	for nome in pesos:
		r -= pesos[nome]
		if r <= 0.0:
			return nome
	return pesos.keys()[-1]


## Passa por uma grade tremida de `celula` metros e chama `f(ponto)` em cada casa.
func _varrer(area: Rect2, celula: float, f: Callable) -> void:
	for j in int(area.size.y / celula):
		for i in int(area.size.x / celula):
			f.call(area.position + (Vector2(i, j) + Vector2(_rng.randf_range(0.08, 0.92), _rng.randf_range(0.08, 0.92))) * celula)


static func _malha_de(especie: String) -> Mesh:
	var no: Node = load("res://modelos/natureza/%s.gltf" % especie).instantiate()
	var achada: Mesh = Mundo.primeira_malha(no)[0]
	no.free()
	return achada


## Centro e raio do tronco na altura do peito, medidos na casca do modelo.
func _medir(especie: String) -> Vector3:
	if not _medidas.has(especie):
		var pontos: PackedVector3Array = _malha_de(especie).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var soma := Vector2.ZERO
		var lista := PackedVector2Array()
		for v in pontos:
			if v.y > 0.4 and v.y < 1.6:
				lista.append(Vector2(v.x, v.z))
				soma += Vector2(v.x, v.z)
		var centro := soma / maxi(lista.size(), 1)
		var raio := 0.0
		for v in lista:
			raio += v.distance_to(centro)
		_medidas[especie] = Vector3(centro.x, centro.y, maxf(raio / maxi(lista.size(), 1), 0.15))
	return _medidas[especie]


func _colidir_tronco(especie: String, trans: Transform3D) -> void:
	if _tapa(especie, trans.origin):
		return
	var m := _medir(especie)
	var raio := snappedf(m.z * trans.basis.x.length() * 1.05, 0.1)
	if not _formas_tronco.has(raio):
		_formas_tronco[raio] = CylinderShape3D.new()
		_formas_tronco[raio].radius = raio
		_formas_tronco[raio].height = 6.0
	var forma := CollisionShape3D.new()
	forma.shape = _formas_tronco[raio]
	forma.position = trans * Vector3(m.x, 0, m.y) + Vector3.UP * 2.6
	_troncos.add_child(forma, true)


func _colidir_pedra(especie: String, trans: Transform3D) -> void:
	if _tapa(especie, trans.origin):
		return
	if not _cascas.has(especie):
		# Só os vértices mais salientes em 42 direções: o casco da malha inteira falha e pesa.
		var vertices := _malha_de(especie).get_faces()
		var salientes := {}
		for i in 42:
			var y := 1.0 - 2.0 * (i + 0.5) / 42.0
			var a := i * 2.39996
			var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			var melhor := vertices[0]
			for v in vertices:
				if v.dot(d) > melhor.dot(d):
					melhor = v
			salientes[melhor] = true
		_cascas[especie] = salientes.keys()
	var forma := CollisionShape3D.new()
	var pontos := PackedVector3Array()
	for v in _cascas[especie]:
		pontos.append(trans.basis * v)
	var casco := ConvexPolygonShape3D.new()
	casco.points = pontos
	forma.shape = casco
	forma.position = trans.origin
	_troncos.add_child(forma, true)


const ARVORES_CLARAS := {"CommonTree_1": 3, "CommonTree_2": 3, "CommonTree_3": 3, "CommonTree_4": 3, "CommonTree_5": 3, "Pine_1": 1, "Pine_5": 1.5}
const ARVORES_ESCURAS := {"Pine_1": 2, "Pine_2": 2, "Pine_3": 1.5, "Pine_4": 3, "Pine_5": 2, "TwistedTree_1": 1.3, "TwistedTree_2": 1.3, "TwistedTree_4": 1.3, "DeadTree_1": 0.7, "DeadTree_3": 0.7, "DeadTree_5": 0.6, "CommonTree_3": 1.5, "CommonTree_4": 1.5}


func _vegetacao() -> void:
	_troncos = StaticBody3D.new()
	_troncos.name = "Troncos"
	_raiz.add_child(_troncos)
	var tudo := Rect2(-120, -110, 240, 610)
	_varrer(tudo, 5.4, _arvore)
	_varrer(tudo, 9.0, _pedra)
	_varrer(Rect2(-70, 44, 150, 430), 3.0, _moita)
	_varrer(Rect2(-80, 41, 162, 432), 1.0, _capim)
	_pomar()
	_lavouras()
	_troncos_caidos()
	_gravar_lotes()


func _gravar_lotes() -> void:
	var pasta := Node3D.new()
	pasta.name = "Vegetacao"
	_raiz.add_child(pasta)
	var total := 0
	for chave in _lotes:
		var lote: Array = _lotes[chave]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.instance_count = lote.size()
		var dados := PackedFloat32Array()
		var centro: Vector3 = lote[0].origin # origem no lote: a distância de sumir se mede daqui
		for tr: Transform3D in lote:
			var b := tr.basis
			var o := tr.origin - centro
			dados.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z])
		multi.buffer = dados
		var no := MultiMeshInstance3D.new()
		no.multimesh = multi
		no.position = centro
		no.set_meta("especie", chave.get_slice("/", 0))
		pasta.add_child(no, true)
		total += lote.size()
	print("plantas: ", total, " em ", _lotes.size(), " lotes; colisões: ", _troncos.get_child_count())


func _arvore(p: Vector2) -> void:
	var limite := _ler(_relevo.d_limite, p)
	var caminho := _ler(_relevo.d_caminho, p)
	var agua := _ler(_relevo.d_agua, p)
	var mancha := _mancha.get_noise_2dv(p)
	var chance := 0.0
	if p.y < 40.0:
		var d := Relevo._caixa(p, Relevo.CIDADE.get_center(), Relevo.CIDADE.size / 2.0, 0.0)
		chance = 0.4 if d > 13.0 and d < 75.0 else 0.0
	elif limite > 48.0 or (p.y < 62.0 and absf(p.x) < 46.0): # nada tapa a muralha de quem volta
		return
	elif limite > 2.0:
		chance = 0.12 if limite < 8.0 else 0.66
	elif p.y < 158.0:
		chance = 0.55 if limite > -9.0 or mancha > 0.36 else 0.02
	else:
		chance = 0.80 if mancha > -0.25 else 0.16
		chance *= smoothstep(3.4, 7.5, caminho)
		var lycaon := p.distance_to(Relevo.LYCAON)
		if lycaon < 30.5:
			return
		if lycaon < 42.0:
			chance = maxf(chance, 0.92 * smoothstep(3.0, 4.5, caminho))
	if p.distance_to(Relevo.ARENA) < 37.0 or agua < 4.4 or caminho < 3.4 or _rng.randf() > chance or _ocupado(p) or _inclinacao(p) > 1.1:
		return
	var fundo := smoothstep(225.0, 300.0, p.y + mancha * 30.0)
	var especie := _sortear(ARVORES_ESCURAS if _rng.randf() < fundo else ARVORES_CLARAS)
	var escala := _rng.randf_range(1.2, 2.0)
	if especie.begins_with("Pine"):
		escala = _rng.randf_range(1.4, 2.4)
	elif especie.begins_with("Twisted") or especie.begins_with("Dead"):
		escala = _rng.randf_range(0.75, 1.15)
	var t := _em_pe(p, escala, 0.15 + _inclinacao(p) * 0.3, _rng.randf_range(0.92, 1.15))
	_plantar(especie, t, 40.0)
	if limite < 3.0 and p.y > 40.0:
		_colidir_tronco(especie, t)
	if fundo > 0.2 and limite < 0.0 and _rng.randf() < 0.18:
		var g := Basis(Vector3.UP, _rng.randf() * TAU)
		var m := _medir(especie)
		_plantar("Mushroom_Laetiporus", Transform3D(g.scaled(Vector3.ONE * 0.55), t * Vector3(m.x, 0, m.y) + g.z * m.z * escala * 0.9 + Vector3.UP * _rng.randf_range(0.6, 1.8)), 24.0)


func _pedra(p: Vector2) -> void:
	var limite := _ler(_relevo.d_limite, p)
	if p.y < 44.0 or limite > 14.0 or _ler(_relevo.d_caminho, p) < 4.5 or _ocupado(p, 1.0) or p.distance_to(Relevo.LYCAON) < 26.0:
		return
	if p.distance_to(Relevo.ARENA) < 48.0: # na beira do paredão a pedra ficaria pendurada sobre o trono
		return
	var no_paredao := limite > -2.5
	if maxf(_inclinacao(p), _inclinacao(p - Vector2.ONE)) > 0.9:
		return # no meio do paredão a pedra pareceria colada
	var chance := 0.75 if no_paredao else (0.05 if p.y < 158.0 else 0.17)
	if _rng.randf() > chance:
		return
	var especie := "Rock_Medium_%d" % _rng.randi_range(1, 3)
	var escala := _rng.randf_range(2.0, 4.2) if no_paredao else _rng.randf_range(0.7, 2.6)
	var t := _em_pe(p, escala, escala * (0.12 + minf(_inclinacao(p), 1.6) * 0.65), _rng.randf_range(0.8, 1.3))
	_plantar(especie, t, 40.0)
	if limite < 6.0:
		_colidir_pedra(especie, t)


func _moita(p: Vector2) -> void:
	var limite := _ler(_relevo.d_limite, p)
	var caminho := _ler(_relevo.d_caminho, p)
	if limite > 5.0 or caminho < 2.9 or _ler(_relevo.d_agua, p) < 3.6 or _ocupado(p, -1.5) or p.distance_to(Relevo.LYCAON) < 25.5 or p.distance_to(Relevo.ARENA) < 32.0 or _inclinacao(p) > 1.2:
		return
	var mancha := _mancha.get_noise_2dv(p * 2.3)
	var mata := smoothstep(158.0, 175.0, p.y)
	if _rng.randf() > lerpf(0.10 if mancha < 0.2 else 0.5, 0.40 if mancha < 0.0 else 0.78, mata):
		return
	var fundo := smoothstep(230.0, 300.0, p.y)
	var claro := {"Bush_Common": 2.0, "Bush_Common_Flowers": 1.6, "Flower_3_Group": 2.4, "Flower_4_Group": 2.4, "Clover_1": 1.0, "Fern_1": 2.0 * mata, "Plant_1_Big": 1.4 * mata, "Plant_1": 1.0}
	var escuro := {"Bush_Common": 1.6, "Fern_1": 4.0, "Plant_1_Big": 2.0, "Plant_7_Big": 1.6, "Mushroom_Common": 2.6, "Clover_1": 1.0}
	var especie := _sortear(escuro if _rng.randf() < fundo else claro)
	var escala: float = {
		"Bush_Common": 1.0, "Bush_Common_Flowers": 1.0, "Flower_3_Group": 0.42, "Flower_4_Group": 0.40, "Clover_1": 0.32,
		"Fern_1": 0.24, "Plant_1_Big": 0.36, "Plant_1": 0.7, "Plant_7_Big": 1.1, "Mushroom_Common": 1.0,
	}[especie]
	for i in (_rng.randi_range(2, 5) if escala < 0.45 or especie.begins_with("Mush") else 1):
		var q := p + Vector2.from_angle(_rng.randf() * TAU) * 0.9 * i * 0.5
		_plantar(especie, _em_pe(q, escala * _rng.randf_range(0.7, 1.35), 0.04), 30.0)


func _capim(p: Vector2) -> void:
	var limite := _ler(_relevo.d_limite, p)
	if limite > 7.0 or _ler(_relevo.d_caminho, p) < 2.0 + _rng.randf() * 0.8 or _ler(_relevo.d_agua, p) < 3.7 or _inclinacao(p) > 0.8:
		return
	for l in Paisagem.LAVOURAS:
		if (l[0] as Rect2).grow(0.3).has_point(p):
			return
	var mancha := _mancha.get_noise_2dv(p * 1.7)
	var chance := 0.92 if p.y < 160.0 else lerpf(0.75, 0.42, smoothstep(200.0, 300.0, p.y)) * smoothstep(-0.55, 0.0, mancha)
	if p.distance_to(Relevo.LYCAON) < 27.0:
		chance = 0.7
	if p.distance_to(Relevo.ARENA) < 34.0:
		chance = 0.16 * smoothstep(8.0, 26.0, p.distance_to(Relevo.ARENA))
	for o in OCUPADO:
		if p.distance_to(Vector2(o.x, o.y)) < o.z * 0.6:
			chance *= 0.35
	if _rng.randf() > chance:
		return
	if _rng.randf() < 0.05:
		_plantar("Grass_Wispy_Tall", _em_pe(p, _rng.randf_range(0.6, 1.0), 0.03), 24.0)
	else:
		_plantar("Grass_Common_Short", _em_pe(p, _rng.randf_range(0.9, 1.5), 0.03, _rng.randf_range(0.34, 0.56)), 24.0)


func _pomar() -> void:
	for i in 4:
		for j in 5:
			var p := Vector2(52 + i * 6.5, 124 + j * 6.0) + Vector2(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.4, 0.4))
			if _ler(_relevo.d_limite, p) > -3.0:
				continue
			var t := _em_pe(p, _rng.randf_range(0.7, 0.85), 0.1)
			_plantar("CommonTree_5", t, 40.0)
			_colidir_tronco("CommonTree_5", t)


func _lavouras() -> void:
	for l in Paisagem.LAVOURAS:
		var r: Rect2 = l[0]
		var trigo: bool = l[1] == "trigo"
		var linha := r.position.y + 0.6
		while linha < r.end.y:
			var x := r.position.x + 0.5
			while x < r.end.x:
				var p := Vector2(x + _rng.randf_range(-0.12, 0.12), linha + _rng.randf_range(-0.08, 0.08))
				if _ler(_relevo.d_caminho, p) > 2.4 and p.distance_to(Vector2(30, 104)) > 0.8 and p.distance_to(Vector2(-27, 85)) > 0.8:
					if trigo:
						_plantar("Grass_Common_Tall", _em_pe(p, _rng.randf_range(0.9, 1.15), 0.05, _rng.randf_range(0.52, 0.68)), 12.0)
					else:
						_plantar("Plant_1", _em_pe(p, _rng.randf_range(0.42, 0.6), 0.03), 20.0)
				x += 0.62 if trigo else 0.85
			linha += 1.1


func _troncos_caidos() -> void:
	# x, z, giro, espécie. Atravessados onde a mata abre, nunca na trilha.
	for c in [[-24, 196, 30, 1], [24, 190, 110, 5], [-52, 214, 70, 3], [48, 264, 15, 1], [-14, 284, 80, 3], [-54, 304, 140, 5], [50, 338, 60, 1], [40, 366, 100, 3], [-10, 376, 20, 1], [22, 268, 165, 1]]:
		var p := Vector2(c[0], c[1])
		var especie := "DeadTree_%d" % c[3]
		var giro := Basis(Vector3.UP, deg_to_rad(c[2]))
		var chao := Vector3(p.x, Mundo.altura_em(p.x, p.y) + 0.45, p.y)
		var longe := chao + giro.x * 8.0
		var ponta := Vector3(longe.x, Mundo.altura_em(longe.x, longe.z) + 0.55, longe.z)
		var eixo := (ponta - chao).normalized()
		var b := Basis(eixo.cross(Vector3.UP).normalized(), eixo, Vector3.ZERO)
		b.z = b.x.cross(b.y)
		_plantar(especie, Transform3D(b.scaled(Vector3.ONE * 0.95), chao), 40.0)
		if not _tapa(especie, chao):
			var forma := CollisionShape3D.new()
			forma.shape = CylinderShape3D.new()
			forma.shape.radius = 0.4
			forma.shape.height = 7.0
			forma.transform = Transform3D(b, chao + eixo * 3.5)
			_troncos.add_child(forma, true)
		for i in 5:
			var q := p + Vector2(giro.x.x, giro.x.z) * _rng.randf_range(0.5, 6.0) + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
			_plantar("Mushroom_Common", _em_pe(q, _rng.randf_range(0.6, 1.4)), 30.0)


# --- Navegação: uma malha para os campos e outra da floresta em diante ---

## A malha sai de 0,25 a 0,5 m acima do chão, e quem está embaixo de um ponto da rota nunca o alcança:
## corre parado. Cada vértice desce até o que houver embaixo dele: terreno, ponte ou rampa.
func _apoiar_no_chao(malha: NavigationMesh) -> void:
	var espaco := get_viewport().world_3d.direct_space_state
	var vertices := malha.get_vertices()
	for i in vertices.size():
		var toque := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(vertices[i] + Vector3.UP * 0.3, vertices[i] + Vector3.DOWN, 1))
		vertices[i].y = toque["position"].y if toque else vertices[i].y - 0.4
	malha.set_vertices(vertices)


func _modelo_de_navegacao() -> NavigationMesh:
	var modelo := NavigationMesh.new()
	modelo.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	modelo.geometry_collision_mask = 1
	modelo.agent_radius = 1.0 # o bruto tem 0,63 m e corta as curvas da rota: com 0,75 ele enganchava em tronco
	modelo.agent_height = 2.0
	modelo.agent_max_climb = 0.25 # o herói não sobe degrau maior sem pular
	modelo.agent_max_slope = 42.0
	modelo.border_size = 2.0
	# Cada busca de rota custa em proporção aos polígonos: fora ilha de até 6 m (24 células de 0,25 m),
	# topo de pedra aonde ninguém chega andando.
	modelo.region_min_size = 24.0
	return modelo


func _navegacao() -> void:
	var fonte := NavigationMeshSourceGeometryData3D.new()
	var modelo := _modelo_de_navegacao()
	# A carroça não é do cenário gravado, mas barra o caminho: entra só para a malha dar a volta nela.
	var floresta: Node = load("res://mundo/floresta.tscn").instantiate()
	var carroca: Node3D = floresta.get_node("Carroca")
	floresta.remove_child(carroca)
	floresta.free()
	carroca.position.y = Mundo.altura_em(carroca.position.x, carroca.position.z)
	_raiz.add_child(carroca)
	NavigationServer3D.parse_source_geometry_data(modelo, fonte, _raiz)
	_raiz.remove_child(carroca)
	carroca.free()
	for parte in [["campos", 40.0, 160.0], ["floresta", 160.0, 474.0]]:
		var malha: NavigationMesh = modelo.duplicate()
		malha.filter_baking_aabb = AABB(Vector3(-108, -6, parte[1]), Vector3(192, 24, parte[2] - parte[1])).grow(2.0)
		NavigationServer3D.bake_from_source_geometry_data(malha, fonte)
		_apoiar_no_chao(malha)
		print("navegacao ", parte[0], ": ", malha.get_polygon_count(), " poligonos")
		ResourceSaver.save(malha, DESTINO + "navegacao_%s.res" % parte[0], ResourceSaver.FLAG_COMPRESS)
