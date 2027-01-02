class_name AparenciaGoblin
extends RefCounted
## Peças soltas e materiais acesos das criaturas e dos chefes. Os corpos vêm prontos de modelos/criaturas.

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
