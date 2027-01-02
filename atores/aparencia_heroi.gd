class_name AparenciaHeroi
extends RefCounted
## Veste um modelo do herói com a aparência criada pelo jogador. O que `aparencia` não diz fica como o
## modelo veio: é assim que aparece o herói das partidas antigas. Pode ser chamada de novo no mesmo
## modelo; a criação de personagem faz isso a cada escolha.

const PASTA := "res://modelos/personagens/aparencia/"
const MORADORES := "res://modelos/moradores/"
const OSSO_CABECA := "J_Bip_C_Head"
## Pedaço do nome do material -> [chave da aparência, textura clara para tingir, quanto da cor fica].
## Sem textura, a cor multiplica a original.
const PARTES := {
	"_Hair_": ["cabelo", "cabelo", 1.0],
	"FaceBrow": ["cabelo", "", 1.0],
	"EyeIris": ["olhos", "iris", 1.5],
	"_SKIN": ["pele", "", 1.0],
	"Tops": ["roupa", "blusa", 1.0],
	"Bottoms": ["roupa", "calca", 0.42],
	"Shoes": ["roupa", "sapato", 0.3],
}


static func altura(personagem: Dictionary) -> float:
	var faixa: Array = Personagem.DADOS.aparencia.altura
	return clampf(float(personagem.get("aparencia", {}).get("altura", 1.0)), faixa[0], faixa[1])


static func vestir(modelo: Node3D, personagem: Dictionary) -> void:
	var a: Dictionary = personagem.get("aparencia", {})
	var esqueleto: Skeleton3D = modelo.find_child("Skeleton3D", true, false)
	# No esqueleto, e não no modelo: o giro do corpo refaz a base do modelo e apagaria a escala.
	esqueleto.scale = Vector3.ONE * altura(personagem)
	var cabeca: BoneAttachment3D = esqueleto.get_node_or_null("Cabeca")
	if cabeca == null:
		cabeca = BoneAttachment3D.new()
		cabeca.name = "Cabeca"
		cabeca.bone_name = OSSO_CABECA
		esqueleto.add_child(cabeca)
	for antigo in cabeca.get_children():
		cabeca.remove_child(antigo)
		antigo.queue_free()
	var penteado := MORADORES + "cabelo_%s.glb" % a.get("penteado", "")
	var troca_cabelo := ResourceLoader.exists(penteado)
	for malha: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", false, false):
		_pintar(malha, a)
		if "_Hair_" in _material(malha, 0):
			malha.visible = not troca_cabelo
	if troca_cabelo:
		cabeca.add_child(_penteado(penteado, a))
	var mascara := PASTA + "mascara_%s.glb" % a.get("mascara", "")
	if ResourceLoader.exists(mascara):
		var peca: Node3D = load(mascara).instantiate()
		for malha: MeshInstance3D in peca.find_children("*", "MeshInstance3D", true, false):
			Aparencia.aplicar(malha)
		cabeca.add_child(peca)


static func _material(malha: MeshInstance3D, i: int) -> String:
	var material := malha.mesh.surface_get_material(i)
	return material.resource_name if material else ""


static func _pintar(malha: MeshInstance3D, a: Dictionary) -> void:
	Aparencia.aplicar(malha)
	for i in malha.mesh.get_surface_count():
		var nome := _material(malha, i)
		for parte: String in PARTES:
			var regra: Array = PARTES[parte]
			if parte in nome and a.has(regra[0]):
				_tingir(malha, i, Color(String(a[regra[0]])), regra[1], regra[2])


static func _tingir(malha: MeshInstance3D, i: int, cor: Color, textura: String, forca: float) -> void:
	if cor == Color.WHITE and textura != "cabelo":
		return # branco é a roupa e a pele de origem
	var material: ShaderMaterial = malha.get_surface_override_material(i)
	material.set_shader_parameter("cor_albedo", Color(cor.r * forca, cor.g * forca, cor.b * forca))
	if textura != "":
		var clara: Texture2D = load(PASTA + textura + ".png")
		material.set_shader_parameter("textura_albedo", clara)
		if material.next_pass:
			material.next_pass.set_shader_parameter("textura_albedo", clara)


## Os penteados são os dos moradores: cada peça traz a própria textura cinza.
static func _penteado(caminho: String, a: Dictionary) -> Node3D:
	var cabelo: Node3D = load(caminho).instantiate()
	var origem := caminho.get_file().trim_prefix("cabelo_").trim_suffix(".glb")
	for malha: MeshInstance3D in cabelo.find_children("*", "MeshInstance3D", true, false):
		if malha.name == "enfeite":
			malha.visible = false
			continue
		Aparencia.aplicar(malha, load(MORADORES + "%s_%s.png" % [malha.name, origem]))
		for i in malha.get_surface_override_material_count():
			malha.get_surface_override_material(i).set_shader_parameter("cor_albedo", Color(String(a.get("cabelo", "#2b2320"))))
	return cabelo
