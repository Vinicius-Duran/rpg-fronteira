extends RefCounted
## Junta peças de kit e formas simples numa única malha por construção, com a colisão à parte.
## Só `assar.gd` usa.

static var _pecas := {} # caminho -> [[malha, transform], ...]
static var _materiais := {} # nome -> Material (um só por nome, senão cada peça grava o seu)

var origem := Transform3D.IDENTITY
var _superficies := {} # Material -> SurfaceTool
var _solidos: Array = [] # [forma, transform]
var _luzes: Array = [] # [transform, escala]
var _cenas: Array[Node3D] = [] # prontas, já no lugar


func _init(posicao := Vector3.ZERO, giro := 0.0) -> void:
	origem = Transform3D(Basis(Vector3.UP, deg_to_rad(giro)), posicao)


static func t(x: float, y: float, z: float, giro := 0.0, escala := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(giro)).scaled(Vector3.ONE * escala), Vector3(x, y, z))


static func material(nome: String) -> Material:
	if _materiais.has(nome):
		return _materiais[nome]
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	var textura := ""
	match nome:
		"madeira": textura = "res://modelos/natureza/Bark_NormalTree.png"; m.albedo_color = Color(1.0, 0.95, 0.85); m.uv1_scale = Vector3.ONE * 0.5
		"madeira_clara": textura = "res://modelos/natureza/Bark_NormalTree.png"; m.albedo_color = Color(1.35, 1.25, 1.0); m.uv1_scale = Vector3.ONE * 0.5
		"madeira_escura": textura = "res://modelos/natureza/Bark_DeadTree.png"; m.albedo_color = Color(1.5, 1.3, 1.1); m.uv1_scale = Vector3.ONE * 0.5
		"pedra": textura = "res://mundo/terreno/rocha.png"; m.uv1_scale = Vector3.ONE * 0.3
		"palha": textura = "res://mundo/terreno/palha.png"; m.uv1_scale = Vector3.ONE * 0.6
		"couro": m.albedo_color = Color(0.42, 0.29, 0.18)
		"couro_escuro": m.albedo_color = Color(0.27, 0.19, 0.13)
		"lona": m.albedo_color = Color(0.86, 0.82, 0.70)
		"lona_azul": m.albedo_color = Color(0.20, 0.33, 0.56)
		"osso": m.albedo_color = Color(0.88, 0.84, 0.72)
		"vermelho": m.albedo_color = Color(0.62, 0.10, 0.08)
		"pedra_funda": textura = "res://mundo/terreno/rocha.png"; m.uv1_scale = Vector3.ONE * 0.3; m.vertex_color_use_as_albedo = true
		"raiz":
			m.albedo_texture = load("res://modelos/natureza/Bark_DeadTree.png")
			m.normal_enabled = true
			m.normal_texture = load("res://modelos/natureza/Bark_DeadTree_Normal.png")
			m.vertex_color_use_as_albedo = true
		"ferro": m.albedo_color = Color(0.32, 0.33, 0.36); m.metallic = 0.6; m.roughness = 0.5
		"brasa": m.albedo_color = Color(1.0, 0.45, 0.1); m.emission_enabled = true; m.emission = Color(1.0, 0.35, 0.05); m.emission_energy_multiplier = 2.0
	if textura != "":
		m.albedo_texture = load(textura)
		m.uv1_triplanar = true
	if nome.begins_with("couro") or nome.begins_with("lona") or nome == "vermelho":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materiais[nome] = m
	return m


func malha(mesh: Mesh, transformacao: Transform3D, mat: Material = null) -> void:
	for i in mesh.get_surface_count():
		var este := mat
		if este == null:
			este = mesh.surface_get_material(i)
			var nome: String = este.resource_name
			if nome != "":
				if not _materiais.has(nome):
					_materiais[nome] = este
				este = _materiais[nome]
		if not _superficies.has(este):
			_superficies[este] = SurfaceTool.new()
			_superficies[este].begin(Mesh.PRIMITIVE_TRIANGLES)
		_superficies[este].append_from(mesh, i, origem * transformacao)


## Peça de kit pelo nome, ex.: "vila/Wall_Arch".
func peca(nome: String, transformacao: Transform3D) -> void:
	if not _pecas.has(nome):
		var no: Node = load("res://modelos/%s.gltf" % nome).instantiate()
		var achadas := []
		_colher(no, Transform3D.IDENTITY, achadas)
		_pecas[nome] = achadas
		no.free()
	for par in _pecas[nome]:
		malha(par[0], transformacao * par[1])


static func _colher(no: Node, acumulado: Transform3D, saida: Array) -> void:
	var aqui := acumulado
	if no is Node3D:
		aqui = acumulado * (no as Node3D).transform
	if no is MeshInstance3D:
		saida.append([no.mesh, aqui])
	for filho in no.get_children():
		_colher(filho, aqui, saida)


func caixa(transformacao: Transform3D, tamanho: Vector3, mat: String, e_solida := false) -> void:
	var m := BoxMesh.new()
	m.size = tamanho
	malha(m, transformacao, material(mat))
	if e_solida:
		solido(transformacao, tamanho)


## Tronco, viga, chifre ou espeto entre dois pontos.
func vara(a: Vector3, b: Vector3, raio_a: float, raio_b: float, mat: String, e_solida := false) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = raio_a
	m.top_radius = raio_b
	m.height = a.distance_to(b)
	m.radial_segments = 8
	m.rings = 0
	var eixo := (b - a).normalized()
	var lado := eixo.cross(Vector3.FORWARD if absf(eixo.z) < 0.9 else Vector3.RIGHT).normalized()
	var trans := Transform3D(Basis(lado, eixo, lado.cross(eixo)), (a + b) / 2.0)
	malha(m, trans, material(mat))
	if e_solida:
		var forma := CylinderShape3D.new()
		forma.radius = maxf(raio_a, raio_b)
		forma.height = m.height
		_solidos.append([forma, origem * trans])


## Quadrilátero de pano (dois triângulos), com barriga opcional na borda de baixo.
func pano(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: String) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cantos := [a, b, c, d]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in ([0, 2, 3] if a.is_equal_approx(b) else [0, 1, 2, 0, 2, 3]): # triângulo sem área dá normal inválida
		s.set_uv(uvs[i])
		s.add_vertex(cantos[i])
	s.generate_normals()
	s.index() # sem índice, o pano some ao ser juntado com cilindros e caixas
	s.generate_tangents()
	malha(s.commit(), Transform3D.IDENTITY, material(mat))


func solido(transformacao: Transform3D, tamanho: Vector3) -> void:
	var forma := BoxShape3D.new()
	forma.size = tamanho
	_solidos.append([forma, origem * transformacao])


func fogo(posicao: Vector3, escala: float) -> void:
	_luzes.append([origem * posicao, escala])


## Cena pronta, com o que ela tiver de exportado.
func cena(caminho: String, transformacao: Transform3D, valores := {}) -> void:
	var no: Node3D = load(caminho).instantiate()
	no.transform = origem * transformacao
	for nome: String in valores:
		no.set(nome, valores[nome])
	_cenas.append(no)


## Monta os nós. `alcance` é a distância em que a construção some.
func fechar(nome: String, alcance := 0.0) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = nome
	if not _superficies.is_empty():
		var mesh := ArrayMesh.new()
		for mat in _superficies:
			_superficies[mat].index()
			_superficies[mat].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
		var com_lod := ImporterMesh.from_mesh(mesh)
		com_lod.generate_lods(60.0, 25.0, [])
		var instancia := MeshInstance3D.new()
		instancia.name = "Malha"
		instancia.mesh = com_lod.get_mesh()
		instancia.visibility_range_end = alcance
		raiz.add_child(instancia)
	if not _solidos.is_empty():
		var corpo := StaticBody3D.new()
		corpo.name = "Colisao"
		raiz.add_child(corpo)
		for par in _solidos:
			var forma := CollisionShape3D.new()
			forma.shape = par[0]
			forma.transform = par[1]
			corpo.add_child(forma, true)
	for luz in _luzes:
		var chama: Node3D = load("res://mundo/fogo.tscn").instantiate()
		chama.position = luz[0]
		chama.escala = luz[1]
		raiz.add_child(chama, true)
	for no in _cenas:
		raiz.add_child(no, true)
	return raiz
