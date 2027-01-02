class_name Aparencia
extends RefCounted

const SHADER := preload("res://mundo/aparencia/desenho.gdshader")

## Aplica o shader de "desenho animado" (faixas de luz + contorno escuro) a uma malha, uma vez por
## superfície (`set_surface_override_material`) — nunca por `material_override` sozinho, que
## cobriria a malha inteira com o material de uma só superfície (ver code review do ciclo 0: rosto
## preto, roupa em tom de pele, porque só a superfície 0 era lida). Preserva de cada superfície a
## textura, a cor (`albedo_color`, usada como tingimento — é o que sobra quando a malha não tem
## textura, como a espada e as orelhas) e a transparência (recorte por alfa, com as duas faces
## visíveis quando o material original já era `cull_disabled` — cabelo e cílios do VRoid).
## `textura`, se informada, substitui a textura de albedo de todas as superfícies da malha (pele
## recolorida do goblin, malha própria de uma só superfície opaca).
## Se a malha já tinha um `material_override` direto (ex.: a espada, montada por código sem
## material nenhum na malha em si — ver `jogador.gd:_equipar_espada`), ele é lido como a superfície
## quando esta não tiver material próprio, e depois removido: esta função passa a ser a única dona
## da aparência da malha.
static func aplicar(malha: MeshInstance3D, textura: Texture2D = null) -> void:
	if malha == null or malha.mesh == null or malha.mesh.get_surface_count() == 0:
		return
	var override_anterior := malha.material_override
	malha.material_override = null
	for indice in malha.mesh.get_surface_count():
		var original: Material = malha.mesh.surface_get_material(indice)
		if original == null:
			original = override_anterior
		var cor := Color.WHITE
		var albedo := textura
		var transparente := false
		var dois_lados := false
		if original is BaseMaterial3D:
			var base := original as BaseMaterial3D
			cor = base.albedo_color
			if albedo == null:
				albedo = base.albedo_texture
			transparente = base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			dois_lados = base.cull_mode == BaseMaterial3D.CULL_DISABLED
		elif albedo == null and original is ShaderMaterial:
			var valor: Variant = (original as ShaderMaterial).get_shader_parameter("textura_albedo")
			if valor is Texture2D:
				albedo = valor
		var principal := ShaderMaterial.new()
		principal.shader = SHADER
		principal.set_shader_parameter("textura_albedo", albedo)
		principal.set_shader_parameter("cor_albedo", cor)
		principal.set_shader_parameter("recorta_alpha", transparente)
		principal.set_shader_parameter("dois_lados", dois_lados)
		var contorno := ShaderMaterial.new()
		contorno.shader = SHADER
		contorno.set_shader_parameter("modo_contorno", true)
		contorno.set_shader_parameter("textura_albedo", albedo)
		contorno.set_shader_parameter("cor_albedo", cor)
		contorno.set_shader_parameter("recorta_alpha", transparente)
		contorno.set_shader_parameter("dois_lados", dois_lados)
		principal.next_pass = contorno
		malha.set_surface_override_material(indice, principal)


## Tira de cena um modelo que passou por `aplicar`. Solto antes do primeiro quadro, como na criação quando o
## jogador troca de cartão, o Godot ainda procura o material que se foi com a malha ("material" is null).
static func descartar(modelo: Node) -> void:
	for malha: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false) + ([modelo] if modelo is MeshInstance3D else []):
		malha.mesh = null
	modelo.queue_free()
