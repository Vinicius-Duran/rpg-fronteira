extends RefCounted
## A cidade. Nada aqui toca em user://espaco_*.json (ver test_mundo.gd).

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	# A malha de navegação (5 polígonos) sincroniza com o NavigationServer de forma assíncrona;
	# um único physics_frame bastava para o quadro único da arena, mas é curto demais aqui quando
	# a suíte inteira já está rodando há um tempo.
	for i in 5:
		await _arvore().physics_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	return {"mundo": mundo, "jogador": jogador}

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var quadros := ceili(segundos / delta)
	for i in quadros:
		await _arvore().physics_frame

func _olhar(jogador: Jogador, graus: float) -> void:
	(jogador.find_child("CameraPivot", true, false) as Node3D).rotation = Vector3(0.0, deg_to_rad(graus), 0.0)

func _dados() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(Firstia.DADOS))

func test_cidade_tem_predios_em_escala_humana() -> bool:
	var heroi := 1.75
	var predios: Array = _dados()["predios"]
	var alturas := {}
	var abertos := 0
	for ficha: Dictionary in predios:
		var altura := Construtor.altura(ficha)
		alturas[ficha["andares"]] = true
		abertos += int(ficha.get("aberto", false))
		if altura < heroi * 3.0 or altura > heroi * 12.0:
			return false
	for peca in ["vila/Door_4_Round", "vila/Door_4_Flat", "vila/Door_1_Round", "vila/Door_8_Flat"]:
		var porta := Pecas.caixa_envolvente(peca).size.y
		if porta < heroi * 1.15 or porta > heroi * 1.5:
			return false
	return predios.size() >= 20 and abertos >= 4 and alturas.has(1.0) and alturas.has(2.0) and alturas.has(3.0)

func test_predios_nao_se_atravessam() -> bool:
	var areas: Array[Rect2] = []
	for ficha: Dictionary in _dados()["predios"]:
		var planta := Vector2(ficha["larg"], ficha["comp"])
		if int(ficha.get("giro", 0)) % 180 != 0:
			planta = Vector2(planta.y, planta.x)
		var area := Rect2(Vector2(ficha["x"], ficha["z"]) - planta / 2.0, planta)
		if not Rect2(Firstia.MIN, Firstia.MAX - Firstia.MIN).encloses(area):
			return false
		for outra in areas:
			if area.intersects(outra):
				return false
		areas.append(area)
	return true

func test_postos_livres_e_separados() -> bool:
	var cena := await _preparar_mundo()
	var firstia: Node3D = cena["mundo"].get_node("Firstia")
	var espaco: PhysicsDirectSpaceState3D = firstia.get_world_3d().direct_space_state
	var corpo := CapsuleShape3D.new()
	corpo.radius = 0.35
	corpo.height = 1.75
	var pontos: Array = firstia.get_node("Postos").get_children()
	var tudo := pontos.size() == 10
	pontos.append(firstia.get_node("PontoPousada"))
	pontos.append(firstia.get_node("Cama"))
	for ponto: Node3D in pontos:
		var busca := PhysicsShapeQueryParameters3D.new()
		busca.shape = corpo
		busca.collision_mask = 3
		busca.exclude = [cena["jogador"].get_rid()]
		busca.transform.origin = ponto.global_position + Vector3.UP * 0.93
		for toque in espaco.intersect_shape(busca):
			if toque["collider"].is_in_group("moradores"):
				continue # cada um ocupa o próprio posto ou anda na própria rota
			print("    %s dentro de %s" % [ponto.name, toque["collider"].name])
			tudo = false
		for outro: Node3D in pontos:
			if outro != ponto and outro.global_position.distance_to(ponto.global_position) < 1.2:
				tudo = false
	await _destruir(cena["mundo"])
	return tudo

func test_muralha_sem_vao() -> bool:
	# De dentro para fora, a cada meio metro e em três alturas: só o portão deixa passar.
	var cena := await _preparar_mundo()
	var espaco: PhysicsDirectSpaceState3D = cena["mundo"].get_world_3d().direct_space_state
	var passa := func(de: Vector3, ate: Vector3) -> bool:
		return espaco.intersect_ray(PhysicsRayQueryParameters3D.create(de, ate, Mundo.CAMADA_MURO_INVISIVEL)).is_empty()
	var vaos := 0
	var portao := 0
	for altura: float in [0.3, 2.5, 7.8]:
		for i in range(-94, 95):
			var x := i * 0.5
			vaos += int(passa.call(Vector3(x, altura, -57.0), Vector3(x, altura, -61.0)))
			if absf(x) <= Firstia.MEIO_PORTAO and altura < 3.0:
				portao += int(passa.call(Vector3(x, altura, 37.0), Vector3(x, altura, 41.0)))
			else:
				vaos += int(passa.call(Vector3(x, altura, 37.0), Vector3(x, altura, 41.0)))
		for i in range(-118, 79):
			var z := i * 0.5
			vaos += int(passa.call(Vector3(-45.0, altura, z), Vector3(-49.0, altura, z)))
			vaos += int(passa.call(Vector3(45.0, altura, z), Vector3(49.0, altura, z)))
	await _destruir(cena["mundo"])
	return vaos == 0 and portao == 22

func test_camera_encosta_na_muralha_da_cidade() -> bool:
	# A muralha fica também na camada 1: sem isso a câmera atravessaria a pedra visível.
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var braco := jogador.find_child("SpringArm3D", true, false) as SpringArm3D
	var encurtou := func(onde: Vector3, graus: float) -> bool:
		jogador.global_position = onde
		jogador.velocity = Vector3.ZERO
		_olhar(jogador, graus)
		await _avancar(0.3)
		return braco.get_hit_length() < braco.spring_length - 0.01
	var por_dentro: bool = await encurtou.call(Vector3(45.5, 0.0, 22.0), 90.0)
	var por_fora: bool = await encurtou.call(Vector3(15.0, 0.0, 40.7), 180.0)
	var no_portao: bool = await encurtou.call(Vector3(0.0, 0.0, 39.5), 0.0)
	await _destruir(cena["mundo"])
	return por_dentro and por_fora and not no_portao

func test_rotas_dos_passantes_livres_e_fechadas() -> bool:
	var cena := await _preparar_mundo()
	var firstia: Node3D = cena["mundo"].get_node("Firstia")
	cena["jogador"].global_position = Vector3(0.0, 0.0, 60.0)
	await _avancar(0.1)
	var folga := CylinderShape3D.new()
	folga.radius = 0.6
	folga.height = 1.6
	var busca := PhysicsShapeQueryParameters3D.new()
	busca.shape = folga
	busca.collision_mask = 3
	var rotas: Array = firstia.get_node("Rotas").get_children()
	var tudo := rotas.size() == 6
	for rota: Path3D in rotas:
		var curva := rota.curve
		if curva.get_baked_length() < 30.0 or curva.get_point_position(0) != curva.get_point_position(curva.point_count - 1):
			tudo = false
		for i in int(curva.get_baked_length() / 0.4):
			var ponto := rota.to_global(curva.sample_baked(i * 0.4))
			busca.transform.origin = ponto + Vector3.UP
			for toque in firstia.get_world_3d().direct_space_state.intersect_shape(busca):
				if toque["collider"].is_in_group("moradores"):
					continue # cada um ocupa o próprio posto ou anda na própria rota
				print("    %s em %s toca %s" % [rota.name, ponto, toque["collider"].name])
				tudo = false
			for posto: Node3D in firstia.get_node("Postos").get_children():
				if posto.global_position.distance_to(ponto) < 1.0:
					print("    %s em %s passa por cima de %s" % [rota.name, ponto, posto.name])
					tudo = false
	await _destruir(cena["mundo"])
	return tudo
