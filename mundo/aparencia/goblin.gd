class_name AparenciaGoblin
extends RefCounted
## Transforma os personagens do KayKit em goblins: cabeça calva, orelhas longas, nariz adunco,
## presas, olhos acesos, roupas de trapo e corpo curvado. Cores e medidas em dados/monstros.json,
## chave "aparencia".

const CENA_CABECA := preload("res://modelos/personagens/Barbarian.glb")
const TEXTURA_CABECA := "res://modelos/personagens/Barbarian_barbarian_texture.png"
const COLUNAS_PALETA := 8
const LINHAS_PALETA := 4
# Célula da paleta da cabeça com os pelos (barba e sobrancelhas).
const CELULA_PELOS := Vector2i(1, 0)
# Pelos abaixo desta altura são barba; acima, sobrancelha.
const ALTURA_BARBA := 1.66

static var _texturas: Dictionary = {}
static var _cabecas: Dictionary = {}

## Devolve os nós úteis para quem anima depois: "cabeca" (anexo do osso) e "olhos" (material).
static func montar(visual: Node3D, aparencia: Dictionary, semente: int) -> Dictionary:
	var esqueleto := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var peles: Array = aparencia["peles"]
	var pele := Color.html(peles[semente % peles.size()])
	var roupas: Array = aparencia["roupas"]
	var roupa: Dictionary = roupas[(semente / peles.size()) % roupas.size()]
	var textura := _pintar(aparencia["textura"], roupa, aparencia["celulas_pele"], pele)
	var textura_cabeca := _pintar(TEXTURA_CABECA, {"1,0": aparencia["pelos"]}, ["0,0"], pele)
	for malha: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if malha.name in aparencia["ocultas"]:
			malha.visible = false
		elif malha.name.ends_with("_Head"):
			malha.mesh = _cabeca_calva(bool(aparencia.get("barba", false)))
			Aparencia.aplicar(malha, textura_cabeca)
		else:
			Aparencia.aplicar(malha, textura)
	var cabeca := BoneAttachment3D.new()
	cabeca.bone_name = "head"
	esqueleto.add_child(cabeca)
	var olhos := _montar_rosto(cabeca, aparencia, pele, semente)
	for osso in aparencia.get("proporcoes", {}):
		esqueleto.set_bone_pose_scale(esqueleto.find_bone(osso), Vector3.ONE * float(aparencia["proporcoes"][osso]))
	var postura := Postura.new()
	for osso in aparencia.get("postura", {}):
		postura.giros[osso] = Vector3(float(aparencia["postura"][osso]), 0.0, 0.0)
	esqueleto.add_child(postura)
	return {"cabeca": cabeca, "olhos": olhos, "postura": postura, "esqueleto": esqueleto, "textura": textura}

static func peca(pai: Node3D, malha: Mesh, cor: Color, posicao := Vector3.ZERO, giro := Vector3.ZERO) -> MeshInstance3D:
	var no := MeshInstance3D.new()
	no.mesh = malha
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	no.material_override = material
	no.position = posicao
	no.rotation_degrees = giro
	pai.add_child(no)
	Aparencia.aplicar(no)
	return no

static func luminoso(cor: Color, forca: float = 2.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = cor * forca
	material.albedo_color.a = 1.0
	return material

static func _montar_rosto(cabeca: Node3D, aparencia: Dictionary, pele: Color, semente: int) -> StandardMaterial3D:
	var orelha: float = aparencia["orelha"]
	var nariz: float = aparencia["nariz"]
	var presa: float = aparencia["presa"]
	for lado in [-1.0, 1.0]:
		var pontos := []
		var raios := []
		for i in 7:
			var t := i / 6.0
			pontos.append(Vector3(lado * (0.42 + orelha * t), 0.30 + orelha * (0.42 * t - 0.30 * t * t), -0.02 - 0.30 * orelha * t * t))
			raios.append(Vector2(0.15 * pow(sin(PI * (0.22 + 0.78 * t)), 0.8), 0.045 * (1.0 - t)))
		peca(cabeca, Malhas.tubo(pontos, raios, Vector3.UP), pele.lightened(0.04))
		# Miolo da orelha, mais escuro e um dedo à frente.
		var miolo := []
		for i in 7:
			miolo.append(Vector2(raios[i].x * 0.55, raios[i].y * 0.6))
		var frente := pontos.map(func(p: Vector3) -> Vector3: return p + Vector3(0.0, 0.0, 0.028))
		peca(cabeca, Malhas.tubo(frente, miolo, Vector3.UP), pele.darkened(0.45).lerp(Color(0.5, 0.15, 0.15), 0.35))
		if presa > 0.0:
			peca(cabeca, Malhas.tubo([Vector3(lado * 0.17, 0.05, 0.44), Vector3(lado * 0.19, 0.05 + presa * 0.5, 0.50), Vector3(lado * 0.17, 0.05 + presa, 0.50)],
				[Vector2(0.035, 0.035), Vector2(0.026, 0.026), Vector2.ZERO], Vector3.RIGHT, 6), Color(0.93, 0.88, 0.72))
	peca(cabeca, Malhas.tubo([Vector3(0.0, 0.36, 0.44), Vector3(0.0, 0.30, 0.50 + nariz * 0.55), Vector3(0.0, 0.22, 0.50 + nariz), Vector3(0.0, 0.13, 0.47 + nariz * 0.85)],
		[Vector2(0.05, 0.05), Vector2(0.075, 0.065), Vector2(0.06, 0.055), Vector2.ZERO], Vector3.RIGHT), pele.darkened(0.08))
	# Queixo e boca: sem a barba, a malha original fica aberta embaixo do nariz.
	if not bool(aparencia.get("barba", false)):
		var queixo := SphereMesh.new()
		queixo.radius = 0.40
		queixo.height = 0.46
		queixo.radial_segments = 16
		queixo.rings = 8
		peca(cabeca, queixo, pele, Vector3(0.0, 0.11, 0.09))
		peca(cabeca, Malhas.tubo([Vector3(-0.2, 0.10, 0.40), Vector3(0.0, 0.05, 0.482), Vector3(0.2, 0.10, 0.40)],
			[Vector2.ZERO, Vector2(0.03, 0.02), Vector2.ZERO], Vector3.UP, 6), Color(0.16, 0.04, 0.05))
	# Enfeites que separam um goblin do outro: coque, brinco ou nada.
	if aparencia.has("enfeites"):
		match semente % 4:
			1:
				peca(cabeca, Malhas.tubo([Vector3(0.0, 0.88, -0.1), Vector3(0.0, 1.12, -0.14), Vector3(0.0, 1.2, -0.38), Vector3(0.0, 0.98, -0.55)],
					[Vector2(0.09, 0.09), Vector2(0.07, 0.07), Vector2(0.11, 0.10), Vector2.ZERO], Vector3.RIGHT), Color.html(aparencia["pelos"]))
			2:
				var argola := TorusMesh.new()
				argola.inner_radius = 0.045
				argola.outer_radius = 0.07
				argola.rings = 12
				argola.ring_segments = 6
				peca(cabeca, argola, Color(0.9, 0.65, 0.2), Vector3(0.74, 0.27, -0.04), Vector3(90.0, 0.0, 0.0))
			3:
				for i in 5:
					var t := i / 4.0
					var base := Vector3(0.0, 0.93 - 0.55 * t * t, 0.12 - 0.62 * t)
					peca(cabeca, Malhas.tubo([base, base + Vector3(0.0, 0.10, -0.05), base + Vector3(0.0, 0.2 - 0.08 * t, -0.14)],
						[Vector2(0.06, 0.045), Vector2(0.045, 0.03), Vector2.ZERO], Vector3.BACK, 6), Color.html(aparencia["pelos"]))
	var olhos := luminoso(Color.html(aparencia["olhos"]), 1.4)
	for lado in [-1.0, 1.0]:
		var olho := MeshInstance3D.new()
		var globo := SphereMesh.new()
		globo.radius = 0.062
		globo.height = 0.095
		globo.radial_segments = 12
		globo.rings = 6
		olho.mesh = globo
		olho.material_override = olhos
		olho.position = Vector3(lado * 0.2, 0.355, 0.425)
		olho.rotation_degrees = Vector3(0.0, lado * 24.0, lado * 14.0) # caídos para o nariz: olhar mau
		cabeca.add_child(olho)
		var pupila := MeshInstance3D.new()
		var fenda := SphereMesh.new()
		fenda.radius = 0.018
		fenda.height = 0.07
		fenda.radial_segments = 6
		fenda.rings = 4
		pupila.mesh = fenda
		pupila.material_override = luminoso(Color(0.03, 0.02, 0.02), 1.0)
		pupila.position = Vector3(0.0, 0.0, 0.052)
		olho.add_child(pupila)
	return olhos

## Cópia da paleta com as células pedidas em outra cor. As células são degradês verticais: basta
## repintar linha a linha. Uma textura por combinação, dividida entre todos os monstros iguais.
static func _pintar(caminho: String, cores: Dictionary, celulas_pele: Array, pele: Color) -> Texture2D:
	var chave := "%s%s%s%s" % [caminho, cores, celulas_pele, pele]
	if _texturas.has(chave):
		return _texturas[chave]
	# get_image() do recurso importado, e não o PNG: só o importado existe no jogo exportado.
	var imagem := (load(caminho) as Texture2D).get_image()
	if imagem.is_compressed():
		imagem.decompress()
	imagem.clear_mipmaps()
	var largura := imagem.get_width() / COLUNAS_PALETA
	var altura := imagem.get_height() / LINHAS_PALETA
	var todas := cores.duplicate()
	for celula in celulas_pele:
		todas[celula] = pele.to_html(false)
	for celula: String in todas:
		var partes := celula.split(",")
		var origem := Vector2i(int(partes[0]) * largura, int(partes[1]) * altura)
		var cor := Color.html(todas[celula])
		for y in altura:
			imagem.fill_rect(Rect2i(origem.x, origem.y + y, largura, 1), cor.lightened(0.12).lerp(cor.darkened(0.42), float(y) / altura))
	imagem.generate_mipmaps()
	var textura := ImageTexture.create_from_image(imagem)
	_texturas[chave] = textura
	return textura

## A cabeça do bárbaro sem o gorro é calva; sem as faces da barba, serve a qualquer goblin.
static func _cabeca_calva(com_barba: bool) -> Mesh:
	if _cabecas.has(com_barba):
		return _cabecas[com_barba]
	var modelo := CENA_CABECA.instantiate()
	var original := (modelo.find_child("Barbarian_Head", true, false) as MeshInstance3D).mesh
	var malha := original
	if not com_barba:
		var dados := original.surface_get_arrays(0)
		var indices := PackedInt32Array()
		for i in range(0, dados[Mesh.ARRAY_INDEX].size(), 3):
			var vertice: int = dados[Mesh.ARRAY_INDEX][i]
			var uv: Vector2 = dados[Mesh.ARRAY_TEX_UV][vertice]
			var celula := Vector2i(int(uv.x * COLUNAS_PALETA), int(uv.y * LINHAS_PALETA))
			if celula == CELULA_PELOS and dados[Mesh.ARRAY_VERTEX][vertice].y < ALTURA_BARBA:
				continue
			for j in 3:
				indices.append(dados[Mesh.ARRAY_INDEX][i + j])
		dados[Mesh.ARRAY_INDEX] = indices
		malha = ArrayMesh.new()
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dados)
	modelo.free()
	_cabecas[com_barba] = malha
	return malha
