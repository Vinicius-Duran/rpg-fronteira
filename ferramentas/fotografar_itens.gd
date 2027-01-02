extends SceneTree
## Tira a foto de cada item para `interface/icones/`, a partir do modelo 3D dele. Os materiais que não
## têm modelo nos kits são montados aqui. Rodar COM janela:
## godot --path . -s ferramentas/fotografar_itens.gd

const LADO := 192


func _initialize() -> void:
	await process_frame
	var itens: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/itens.json"))
	for i in itens.espadas.size():
		await _fotografar("espada_%d" % (i + 1), load(itens.espadas[i].modelo).instantiate(), Vector3(0, 0, -45))
	for nivel: int in [1, 2, 3]:
		var par := Node3D.new()
		for lado: float in [1.0, -1.0]:
			var sabre := Forja.sabre(nivel)
			sabre.transform = Transform3D(Basis(Vector3.BACK, 0.62 * lado) * Basis.from_scale(Vector3(lado, 1.0, 1.0)), Vector3(0.22 * lado, 0.0, 0.05 * lado))
			par.add_child(sabre)
		await _fotografar("laminas_%d" % nivel, par, Vector3.ZERO)
		await _fotografar("espada_longa_%d" % nivel, Forja.montante(nivel), Vector3(0, 0, -45))
		await _fotografar("machado_%d" % nivel, Forja.machado(nivel), Vector3(0, 0, -45))
		var lanca := Forja.lanca(nivel)
		lanca.scale = Vector3(1.7, 1.0, 1.7)
		await _fotografar("lanca_%d" % nivel, lanca, Vector3(0, 0, -45))
		var cajado := Forja.cajado(nivel)
		cajado.scale = Vector3(1.9, 1.0, 1.9) # na casa pequena, a grossura de verdade some
		await _fotografar("cajado_%d" % nivel, cajado, Vector3(0, 0, -45))
		await _fotografar("punhos_%d" % nivel, Forja.manopla(nivel, 1.0), Vector3(50, 25, 45))
		var arco := Arco.new()
		arco.montar(nivel)
		var modelo: Node3D = arco.get_child(arco.get_child_count() - 1)
		arco.remove_child(modelo)
		modelo.transform = Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(1.8, 1.0, 1.8)), Vector3.ZERO)
		await _fotografar("arco_%d" % nivel, modelo, Vector3(0, 0, -45))
		arco.free()
	await _fotografar("pocao", load("res://modelos/objetos/Potion_4.gltf").instantiate(), Vector3(12, 25, 0))
	await _fotografar("ouro", load("res://modelos/objetos/Coin_Pile_2.gltf").instantiate(), Vector3(58, 20, 0))
	await _fotografar("presa_vorpal", _tubo(_arco(1.9, 1.0), func(t: float) -> float: return 0.24 * (1.0 - t) + 0.004, 14, Color(0.72, 0.66, 0.54)), Vector3(0, 0, 20))
	var barra: Array[Vector3] = [Vector3(-0.9, -0.5, 0), Vector3(-0.35, -0.35, 0), Vector3(-0.05, 0.3, 0), Vector3(0.3, 0.42, 0), Vector3(0.45, 0.0, 0), Vector3(0.9, 0.35, 0)]
	await _fotografar("ferro_torto", _tubo(barra, func(_t: float) -> float: return 0.13, 4, Color(0.42, 0.45, 0.5)), Vector3(15, 20, 0))
	await _fotografar("couro_bruto", load("res://modelos/objetos/Scroll_1.gltf").instantiate(), Vector3(20, 35, 25), Color(0.62, 0.36, 0.2))
	quit()


func _arco(abertura: float, raio: float) -> Array[Vector3]:
	var pontos: Array[Vector3] = []
	for i in 17:
		var a := abertura * i / 16.0
		pontos.append(Vector3(-cos(a), sin(a), 0.0) * raio)
	return pontos


## Tubo ao longo de `eixo`, no plano XY, com a grossura dada por `raio(t)`.
func _tubo(eixo: Array[Vector3], raio: Callable, lados: int, cor: Color) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if lados > 6 else -1)
	var aneis: Array = []
	for i in eixo.size():
		var direcao := (eixo[mini(i + 1, eixo.size() - 1)] - eixo[maxi(i - 1, 0)]).normalized()
		var lado := direcao.cross(Vector3.BACK)
		var anel: Array[Vector3] = []
		for k in lados:
			var a := TAU * k / lados + PI / 4.0
			anel.append(eixo[i] + (lado * cos(a) + Vector3.BACK * sin(a)) * float(raio.call(i / float(eixo.size() - 1))))
		aneis.append(anel)
	for i in aneis.size() - 1:
		for k in lados:
			var n := (k + 1) % lados
			for v: Vector3 in [aneis[i][k], aneis[i + 1][n], aneis[i + 1][k], aneis[i][k], aneis[i][n], aneis[i + 1][n]]:
				st.add_vertex(v)
	for ponta: int in [0, aneis.size() - 1]:
		for k in range(1, lados - 1):
			for v: Vector3 in [aneis[ponta][0], aneis[ponta][k], aneis[ponta][k + 1]]:
				st.add_vertex(v)
	st.generate_normals()
	var malha := MeshInstance3D.new()
	malha.mesh = st.commit()
	var material := StandardMaterial3D.new()
	material.albedo_color = cor
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	malha.material_override = material
	return malha


func _fotografar(nome: String, modelo: Node3D, giro: Vector3, tinta := Color.WHITE) -> void:
	var palco := SubViewport.new()
	palco.size = Vector2i(LADO, LADO)
	palco.transparent_bg = true
	palco.own_world_3d = true
	palco.msaa_3d = Viewport.MSAA_8X
	palco.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(palco)
	var eixo := Node3D.new()
	palco.add_child(eixo)
	eixo.add_child(modelo)
	eixo.rotation_degrees = giro
	var caixa := AABB()
	var primeira := true
	for malha: MeshInstance3D in palco.find_children("*", "MeshInstance3D", true, false):
		_clarear(malha, tinta)
		var c := malha.global_transform * malha.get_aabb()
		caixa = c if primeira else caixa.merge(c)
		primeira = false
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(caixa.size.x, caixa.size.y) * 1.08
	palco.add_child(camera)
	camera.position = caixa.get_center() + Vector3.BACK * 10.0
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-40, 35, 0)
	sol.light_energy = 2.0
	palco.add_child(sol)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.8, 0.85, 0.9)
	ambiente.environment.ambient_light_energy = 1.1
	palco.add_child(ambiente)
	for i in 6:
		await process_frame
	var foto := palco.get_texture().get_image()
	if nome == "pocao":
		_avermelhar(foto)
	# Sem a sobra em volta, num quadrado: todos os itens enchem a casa por igual.
	foto = foto.get_region(foto.get_used_rect())
	var lado := maxi(foto.get_width(), foto.get_height())
	var quadro := Image.create_empty(lado, lado, false, foto.get_format())
	quadro.blit_rect(foto, Rect2i(Vector2i.ZERO, foto.get_size()), (Vector2i(lado, lado) - foto.get_size()) / 2)
	quadro.save_png("res://interface/icones/%s.png" % nome)
	palco.queue_free()


## O metal do kit sai quase preto sem céu para refletir, e a cor de vértice dele está em sRGB.
func _clarear(malha: MeshInstance3D, tinta: Color) -> void:
	for s in malha.mesh.get_surface_count():
		var original := malha.mesh.surface_get_material(s) as StandardMaterial3D
		if original == null:
			continue
		var material: StandardMaterial3D = original.duplicate()
		material.metallic = 0.0
		material.metallic_texture = null
		material.roughness = 0.6
		material.vertex_color_is_srgb = false
		material.albedo_color = original.albedo_color * tinta * (1.5 if original.vertex_color_use_as_albedo else 0.7)
		malha.set_surface_override_material(s, material)


## O vidro do kit é roxo; poção de vida é vermelha.
func _avermelhar(foto: Image) -> void:
	for x in foto.get_width():
		for y in foto.get_height():
			var cor := foto.get_pixel(x, y)
			if cor.h > 0.6 and cor.h < 0.95:
				foto.set_pixel(x, y, Color.from_hsv(0.99, minf(cor.s * 1.35, 0.85), minf(cor.v * 2.2, 1.0), cor.a))
