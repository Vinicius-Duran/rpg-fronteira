extends RefCounted
## A cidade. Nada aqui toca em user://espaco_*.json (ver test_mundo.gd).

# test_secondil.gd reaproveita daqui o que vale para qualquer cidade.
var cena_da_regiao := "res://mundo/mundo.tscn"
var cidade := "Firstia"
var arquivo := Firstia.DADOS
var pousada := "Firstia/PontoPousada"
var na_rua := 10
var separacao := 1.2
var passantes := 6
var longe := Vector3(0.0, 0.0, 60.0)

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load(cena_da_regiao).instantiate()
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
	return JSON.parse_string(FileAccess.get_file_as_string(arquivo))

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

## Áreas de um prédio no chão da cidade: ele e os anexos, com o andar que avança se `avancos`.
func _areas(ficha: Dictionary, avancos: bool, pai := Transform3D.IDENTITY) -> Array[Rect2]:
	var onde := pai * Construtor.lugar(ficha)
	var planta := Construtor.medidas(ficha, 0)
	if avancos and ficha["andares"] > 1:
		planta = planta.max(Construtor.medidas(ficha, 1))
	var caixa := onde * AABB(Vector3(-planta.x / 2.0, 0.0, -planta.y / 2.0), Vector3(planta.x, 1.0, planta.y))
	var areas: Array[Rect2] = [Rect2(caixa.position.x, caixa.position.z, caixa.size.x, caixa.size.z).grow(-0.01)]
	for anexo: Dictionary in ficha.get("anexos", []):
		areas.append_array(_areas(anexo, avancos, onde))
	return areas

func test_predios_nao_se_atravessam() -> bool:
	# Anexos, andares que avançam e torres da muralha contam; só o anexo encosta no próprio prédio.
	var dados := _dados()
	var cidade := Rect2(Firstia.MIN, Firstia.MAX - Firstia.MIN)
	var todos: Array = dados["predios"] + dados["torres"]
	var tudo := true
	for i in todos.size():
		for area in _areas(todos[i], true):
			if i < dados["predios"].size() and not cidade.encloses(area):
				print("    %s sai da cidade" % todos[i]["nome"])
				tudo = false
			for j in i:
				for outra in _areas(todos[j], true):
					if area.intersects(outra):
						print("    %s atravessa %s em %s" % [todos[i]["nome"], todos[j]["nome"], area.intersection(outra)])
						tudo = false
	return tudo

func test_objetos_da_rua_nao_ficam_dentro_de_predio() -> bool:
	var cena := await _preparar_mundo()
	var dados := _dados()
	var tudo := true
	for forma: CollisionShape3D in cena["mundo"].get_node("Firstia/Objetos").get_children():
		var tamanho: Vector3 = forma.shape.size if forma.shape is BoxShape3D else Vector3(forma.shape.radius * 2.0, forma.shape.height, forma.shape.radius * 2.0)
		var caixa := forma.global_transform * AABB(-tamanho / 2.0, tamanho)
		if caixa.position.y > 2.0:
			continue
		var area := Rect2(caixa.position.x, caixa.position.z, caixa.size.x, caixa.size.z).grow(-minf(0.1, minf(caixa.size.x, caixa.size.z) * 0.4))
		for ficha: Dictionary in dados["predios"] + dados["torres"]:
			for predio in _areas(ficha, false):
				if area.intersects(predio):
					print("    objeto em %s dentro de %s" % [forma.global_position, ficha["nome"]])
					tudo = false
	await _destruir(cena["mundo"])
	return tudo

func test_camera_nao_atravessa_parede_nem_teto_das_lojas() -> bool:
	# [loja, posições do herói em coordenadas do prédio]. Gira a câmera toda em cada ponto e confere
	# que ela fica do lado de dentro das paredes, abaixo do forro e do mesmo lado do mezanino.
	var visitas := {
		"Taberna": [Vector3(0.6, 0.0, 1.0), Vector3(-1.75, 0.0, -3.5), Vector3(-3.4, 0.0, -1.2), Vector3(0.1, 3.0, -3.7), Vector3(3.2, 3.0, -3.0)],
		"Armaria": [Vector3(0.0, 0.0, 0.0), Vector3(1.8, 0.0, 2.0), Vector3(0.0, 0.0, -3.4), Vector3(-2.2, 0.0, -1.0)],
	}
	var cena := await _preparar_mundo()
	cena["mundo"].get_node("Moradores").free() # a taverneira trabalha em um dos pontos visitados
	var jogador: Jogador = cena["jogador"]
	var braco := jogador.find_child("SpringArm3D", true, false) as SpringArm3D
	var camera := braco.get_node("Camera3D") as Camera3D
	var pivo := jogador.find_child("CameraPivot", true, false) as Node3D
	var tudo := true
	for ficha: Dictionary in _dados()["predios"]:
		for ponto: Vector3 in visitas.get(ficha["nome"], []):
			var loja := Construtor.lugar(ficha)
			var topo: float = ficha["andares"] * Construtor.ANDAR
			jogador.teletransportar(loja * ponto)
			jogador.velocity = Vector3.ZERO
			for inclinacao: float in [-55.0, -25.0, 0.0, 25.0]:
				for giro in range(0, 360, 30):
					pivo.rotation = Vector3(deg_to_rad(inclinacao), deg_to_rad(giro), 0.0)
					await _arvore().physics_frame
					await _arvore().physics_frame
					var onde := loja.affine_inverse() * camera.global_position
					var forro: float = topo + (ficha["larg"] / 2.0 - absf(onde.x)) * Construtor.INCLINACAO - Construtor.FOLGA_FORRO
					var fora: bool = absf(onde.x) > ficha["larg"] / 2.0 - 0.2 or absf(onde.z) > ficha["comp"] / 2.0 - 0.2
					var no_mezanino: bool = ficha["nome"] == "Taberna" and onde.z < -2.2
					var trocou_de_piso: bool = no_mezanino and (onde.y > 2.8 if ponto.y < 1.0 else onde.y < 3.05)
					if fora or onde.y > forro - 0.05 or onde.y < 0.05 or trocou_de_piso:
						print("    %s, herói %s, giro %d, inclinação %d: câmera em %s" % [ficha["nome"], ponto, giro, inclinacao, onde])
						tudo = false
	await _destruir(cena["mundo"])
	return tudo

func test_postos_livres_e_separados() -> bool:
	var cena := await _preparar_mundo()
	var firstia: Node3D = cena["mundo"].get_node(cidade)
	var espaco: PhysicsDirectSpaceState3D = firstia.get_world_3d().direct_space_state
	var corpo := CapsuleShape3D.new()
	corpo.radius = 0.35
	corpo.height = 1.75
	var pontos: Array = firstia.get_node("Postos").get_children()
	var dentro := 0
	for ficha: Dictionary in _dados()["predios"]:
		dentro += ficha.get("gente", {}).size()
	var tudo := pontos.size() == na_rua + dentro
	pontos.append(cena["mundo"].get_node(pousada))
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
			if toque["collider"].name == "MoveisBaixos" and Morador.todos().get(str(ponto.name), {}).get("espera") == "sentado":
				continue # está sentado no banco ou na cadeira
			print("    %s dentro de %s" % [ponto.name, toque["collider"].name])
			tudo = false
		for outro: Node3D in pontos:
			if outro != ponto and outro.global_position.distance_to(ponto.global_position) < separacao:
				print("    %s encostado em %s" % [ponto.name, outro.name])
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
	var firstia: Node3D = cena["mundo"].get_node(cidade)
	cena["jogador"].global_position = longe
	await _avancar(0.1)
	var folga := CylinderShape3D.new()
	folga.radius = 0.6
	folga.height = 1.6
	var busca := PhysicsShapeQueryParameters3D.new()
	busca.shape = folga
	busca.collision_mask = 3
	var rotas: Array = firstia.get_node("Rotas").get_children()
	var tudo := rotas.size() == passantes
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
