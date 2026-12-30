class_name Aparencia
extends RefCounted

const SHADER := preload("res://mundo/aparencia/desenho.gdshader")

## Aplica o shader de "desenho animado" (faixas de luz + contorno escuro) a uma malha, montando
## a passada principal e, encadeada por `next_pass`, a passada de contorno.
## `textura`, se informada, substitui a textura de albedo original (usado pela pele recolorida do
## goblin); senão reaproveita a textura do material atual da malha.
static func aplicar(malha: MeshInstance3D, textura: Texture2D = null) -> void:
	if malha == null or malha.mesh == null or malha.mesh.get_surface_count() == 0:
		return
	var albedo := textura
	if albedo == null:
		var original := malha.mesh.surface_get_material(0)
		if original is BaseMaterial3D:
			albedo = (original as BaseMaterial3D).albedo_texture
		elif original is ShaderMaterial:
			var valor: Variant = (original as ShaderMaterial).get_shader_parameter("textura_albedo")
			if valor is Texture2D:
				albedo = valor
	var principal := ShaderMaterial.new()
	principal.shader = SHADER
	principal.set_shader_parameter("textura_albedo", albedo)
	var contorno := ShaderMaterial.new()
	contorno.shader = SHADER
	contorno.set_shader_parameter("modo_contorno", true)
	principal.next_pass = contorno
	malha.material_override = principal
