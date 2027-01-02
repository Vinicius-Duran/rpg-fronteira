extends SceneTree
## Veste manequins de madeira com roupas dos moradores e guarda cada um como malha parada em modelos/cidade/traje_*.scn.
## Uso (com janela, que sem ela o motor não posa a malha): godot --path . -s ferramentas/gerar_manequins.gd   Os nomes são usados em dados/firstia.json como "traje/<nome>".

## Nome -> o que mudar na ficha do morador que serve de modelo.
const TRAJES := {
	"dama": ["sacerdotisa", {}], "nobre": ["recepcionista", {}], "tunica": ["alquimista", {}], "camponesa": ["camponesa", {}],
	"avental": ["taverneira", {}], "colete": ["banqueiro", {}], "guarda": ["guarda_folga", {}],
}
const COR_DA_MADEIRA := Color("c9a273")


func _initialize() -> void:
	await process_frame
	var tipo: GDScript = load("res://atores/morador.gd")
	for nome: String in TRAJES:
		var morador: Node3D = tipo.criar(TRAJES[nome][0])
		morador.dados = morador.dados.merged(TRAJES[nome][1], true)
		morador.dados.erase("cabelo")
		morador.dados.acessorios = morador.dados.get("acessorios", []).filter(func(a: Dictionary) -> bool: return a.osso != "J_Bip_C_Head")
		root.add_child(morador)
		await process_frame
		morador._anim.play("parado")
		morador._anim.seek(0.0, true)
		morador._anim.active = false
		await process_frame
		await process_frame
		var cena := Node3D.new()
		for malha: MeshInstance3D in morador.find_children("*", "MeshInstance3D", true, false):
			if not malha.visible or malha.name == "rosto":
				continue
			var pronta := MeshInstance3D.new()
			pronta.mesh = malha.bake_mesh_from_current_skeleton_pose() if malha.skin else malha.mesh.duplicate()
			pronta.transform = morador.global_transform.affine_inverse() * malha.global_transform
			for i in pronta.mesh.get_surface_count():
				var material := malha.get_surface_override_material(i).duplicate() as ShaderMaterial
				if malha.name == "pele":
					material.set_shader_parameter("textura_albedo", null)
					material.set_shader_parameter("cor_albedo", COR_DA_MADEIRA)
				pronta.mesh.surface_set_material(i, material)
			pronta.name = malha.name
			cena.add_child(pronta)
			pronta.owner = cena
		var pacote := PackedScene.new()
		pacote.pack(cena)
		print(nome, " ", error_string(ResourceSaver.save(pacote, "res://modelos/cidade/traje_%s.scn" % nome, ResourceSaver.FLAG_COMPRESS)))
		morador.queue_free()
		cena.free()
	quit()
