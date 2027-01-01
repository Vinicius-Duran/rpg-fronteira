@tool
extends EditorScenePostImport
## Junta as superfícies de mesmo material de cada malha importada. O cabelo do VRoid vem em 114
## mechas soltas, e cada uma era desenhada à parte na imagem, no contorno e em cada mapa de sombra.

func _post_import(cena: Node) -> Object:
	for no: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		var malha := no.mesh as ArrayMesh
		if malha == null or malha.get_blend_shape_count() > 0: # SurfaceTool perderia as expressões do rosto
			continue
		var por_material := {}
		for i in malha.get_surface_count():
			var material := malha.surface_get_material(i)
			if not por_material.has(material):
				por_material[material] = SurfaceTool.new()
			(por_material[material] as SurfaceTool).append_from(malha, i, Transform3D())
		if por_material.size() == malha.get_surface_count():
			continue
		var junta := ArrayMesh.new()
		for material: Material in por_material:
			(por_material[material] as SurfaceTool).commit(junta)
			junta.surface_set_material(junta.get_surface_count() - 1, material)
		var com_lod := ImporterMesh.from_mesh(junta)
		com_lod.generate_lods(60.0, 25.0, [])
		no.mesh = com_lod.get_mesh()
	return cena
