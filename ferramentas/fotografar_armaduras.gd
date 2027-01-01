extends SceneTree
## Ícone de cada peça de armadura em `interface/icones/`, a partir do modelo dela. Rodar COM janela:
## godot --path . -s ferramentas/fotografar_armaduras.gd

const LADO := 384
const FINAL := 192
## Giro do modelo por lugar; do braço, só o esquerdo cabe no ícone.
const GIRO := {"cabeca": Vector3(4, 212, 0), "tronco": Vector3(6, 205, 0), "bracos": Vector3(0, 180, 42), "pernas": Vector3(6, 208, 0)}

const ALTO_DA_PERNA := 0.68 # a coxa nua de enfeite fica de fora


func _initialize() -> void:
	await process_frame
	var armadura: GDScript = load("res://atores/armadura.gd")
	for id: String in armadura.DADOS.pecas:
		await _fotografar(id, armadura.DADOS.pecas[id])
	quit()


func _fotografar(id: String, peca: Dictionary) -> void:
	var palco := SubViewport.new()
	palco.size = Vector2i(LADO, LADO)
	palco.transparent_bg = true
	palco.own_world_3d = true
	palco.msaa_3d = Viewport.MSAA_8X
	palco.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(palco)
	var eixo := Node3D.new()
	palco.add_child(eixo)
	var cena: Node3D = load("res://modelos/armaduras/%s_homem.glb" % peca.conjunto).instantiate()
	eixo.add_child(cena)
	eixo.rotation_degrees = GIRO[peca.lugar]
	var malha: MeshInstance3D
	for m: MeshInstance3D in cena.find_children("*", "MeshInstance3D", true, false):
		m.visible = m.name == peca.lugar
		if m.visible:
			malha = m
	Aparencia.aplicar(malha, load("res://modelos/armaduras/%s.png" % id))
	malha.get_surface_override_material(0).next_pass.set_shader_parameter("espessura_contorno", 0.006)
	var caixa := _caixa(malha, peca.lugar)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(caixa.size.x, caixa.size.y) * 1.08
	palco.add_child(camera)
	camera.position = caixa.get_center() + Vector3.BACK * 10.0
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-38, 32, 0)
	sol.light_energy = 0.85
	palco.add_child(sol)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.62, 0.7, 0.75)
	palco.add_child(ambiente)
	for i in 4:
		await process_frame
	var foto := palco.get_texture().get_image()
	foto.resize(FINAL, FINAL, Image.INTERPOLATE_LANCZOS)
	foto.save_png("res://interface/icones/%s.png" % id)
	palco.queue_free()


func _caixa(malha: MeshInstance3D, lugar: String) -> AABB:
	var pontos: PackedVector3Array = malha.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var caixa := AABB()
	var primeira := true
	for p in pontos:
		if (lugar == "bracos" and p.x > 0.0) or (lugar == "pernas" and p.y > ALTO_DA_PERNA):
			continue
		var q := malha.global_transform * p
		caixa = AABB(q, Vector3.ZERO) if primeira else caixa.expand(q)
		primeira = false
	return caixa
