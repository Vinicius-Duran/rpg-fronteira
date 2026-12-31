extends RefCounted
## Anda de verdade pelo lado de fora: trilhas, baús, limites do mapa e altura do chão. O tempo corre
## acelerado (mesmo passo de física, mais passos por segundo real) para caber em menos de um minuto.

const ACELERACAO := 8

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	# Aqui só interessa o terreno: sem monstro para matar o herói no caminho.
	for no in mundo.get_node("Floresta").get_children():
		if no is Grupo:
			no.queue_free()
	var mapa := jogador.get_world_3d().get_navigation_map()
	for i in 300:
		await _arvore().physics_frame
		if NavigationServer3D.map_get_closest_point(mapa, Mundo.PONTO_CLAREIRA).distance_to(Mundo.PONTO_CLAREIRA) < 2.0:
			break
	Engine.time_scale = ACELERACAO
	Engine.physics_ticks_per_second = 60 * ACELERACAO
	Engine.max_physics_steps_per_frame = 8 * ACELERACAO
	return {"mundo": mundo, "jogador": jogador, "mapa": mapa}

func _destruir(no: Node) -> void:
	for acao in ["frente", "correr"]:
		Input.action_release(acao)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _no_chao(x: float, z: float) -> Vector3:
	return Vector3(x, Mundo.altura_em(x, z) + 0.05, z)

func _plano(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

func _virar(jogador: Jogador, alvo: Vector3) -> void:
	var d := alvo - jogador.global_position
	jogador._pivot.rotation.y = atan2(-d.x, -d.z)

## Leva o herói, correndo, por todos os pontos. Devolve "" ou o motivo de não ter chegado.
func _percorrer(jogador: Jogador, pontos: PackedVector3Array, folga: float) -> String:
	Input.action_press("frente")
	Input.action_press("correr")
	var motivo := ""
	for k in pontos.size():
		var perto := folga if k == pontos.size() - 1 else 0.7
		var limite := 3.0 + _plano(jogador.global_position).distance_to(_plano(pontos[k])) / 2.0
		var passado := 0.0
		while _plano(jogador.global_position).distance_to(_plano(pontos[k])) > perto:
			_virar(jogador, pontos[k])
			await _arvore().physics_frame
			passado += 1.0 / 60.0
			if passado > limite:
				motivo = "preso em %s, indo para %s" % [jogador.global_position, pontos[k]]
				break
			if jogador.global_position.y < Mundo.altura_em(jogador.global_position.x, jogador.global_position.z) - 0.6:
				motivo = "afundou em %s" % jogador.global_position
				break
		if motivo != "":
			print("  ", motivo)
			break
	Input.action_release("frente")
	Input.action_release("correr")
	return motivo

func _caminho(mapa: RID, de: Vector3, ate: Vector3) -> PackedVector3Array:
	var busca := NavigationPathQueryParameters3D.new()
	busca.map = mapa
	busca.start_position = de
	busca.target_position = ate
	busca.navigation_layers = Floresta.NAVEGACAO_CAMPOS | Floresta.NAVEGACAO_FLORESTA
	busca.path_search_max_polygons = 0 # o padrão corta a rota do mapa inteiro pela metade
	var resposta := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(busca, resposta)
	return resposta.path

func test_heroi_vai_a_pe_do_portao_a_clareira() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var inicio := _no_chao(0.0, 43.0)
	var caminho := _caminho(cena["mapa"], inicio, Mundo.PONTO_CLAREIRA)
	var chega := caminho.size() > 2 and caminho[-1].distance_to(Mundo.PONTO_CLAREIRA) < 2.0
	jogador.global_position = inicio
	jogador.velocity = Vector3.ZERO
	var motivo := await _percorrer(jogador, caminho, 2.0)
	await _destruir(cena["mundo"])
	return chega and motivo == ""

func test_heroi_atravessa_a_mata_pelos_lados() -> bool:
	# Volta por fora da trilha principal: fazenda, lago, ruína, mata do oeste, área de Lycaon e acampamento.
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var paradas := [_no_chao(22, 80), _no_chao(-30, 104), _no_chao(-33, 230), _no_chao(-46, 270), _no_chao(-27, 350), _no_chao(27, 293), _no_chao(50, 340)]
	jogador.global_position = paradas[0]
	jogador.velocity = Vector3.ZERO
	var ok := true
	for i in range(1, paradas.size()):
		var caminho := _caminho(cena["mapa"], jogador.global_position, paradas[i])
		if caminho.is_empty() or _plano(caminho[-1]).distance_to(_plano(paradas[i])) > 2.5:
			print("  sem caminho até ", paradas[i])
			ok = false
			break
		if await _percorrer(jogador, caminho, 1.5) != "":
			ok = false
			break
	await _destruir(cena["mundo"])
	return ok

func _interagir(bau: Bau) -> void:
	var evento := InputEventAction.new()
	evento.action = "interagir"
	evento.pressed = true
	bau._unhandled_input(evento)

func test_baus_do_chao_alcancaveis_andando() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var ok := true
	var quantos := 0
	for bau: Bau in _arvore().get_nodes_in_group("baus"):
		if bau.id == "vista": # exige pulo: teste próprio
			continue
		quantos += 1
		# Parte do portão no papel e anda os últimos 15 m de verdade.
		var frente := bau.global_position + bau.global_basis.z * 1.3
		var caminho := _caminho(cena["mapa"], _no_chao(0.0, 43.0), frente)
		var k := caminho.size() - 1
		while k > 0 and caminho[k].distance_to(bau.global_position) < 15.0:
			k -= 1
		jogador.global_position = caminho[k] + Vector3.UP * 0.2
		jogador.velocity = Vector3.ZERO
		await _percorrer(jogador, caminho.slice(k + 1), 0.3)
		for i in 4:
			await _arvore().physics_frame
		_interagir(bau)
		if not bau.aberto:
			print("  não alcançou o baú ", bau.id, " (parou em ", jogador.global_position, ")")
			ok = false
	await _destruir(cena["mundo"])
	return ok and quantos >= 3

func test_bau_vista_exige_pulo_real() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var bau: Bau = cena["mundo"].get_node("Floresta/BauVista")
	var resultado := []
	for pula in [false, true]:
		jogador.global_position = _no_chao(33.0, 212.0)
		jogador.velocity = Vector3.ZERO
		_virar(jogador, bau.global_position)
		Input.action_press("frente")
		for i in 120:
			await _arvore().physics_frame
			if pula and jogador.is_on_floor() and jogador.global_position.x > 34.9:
				pula = false
				jogador.pular()
		Input.action_release("frente")
		_interagir(bau)
		resultado.append(bau.aberto)
	await _destruir(cena["mundo"])
	return resultado == [false, true]

func test_limite_do_mapa_segura_quem_corre_e_pula() -> bool:
	# Empurra para fora, correndo e pulando, em volta do mapa todo. Ninguém escala o penhasco, sai
	# pela água nem cai: no fim, há chão navegável a poucos metros.
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var ok := true
	for caso in [
		[60, 62, 90], [70, 90, 70], [66, 128, 90], [-60, 60, -90], [-44, 97, -90], [-55, 150, -90],
		[52, 190, 90], [-50, 200, -90], [54, 262, 90], [-55, 250, -90], [52, 310, 90], [-54, 330, -90],
		[48, 385, 60], [-45, 388, -60], [5, 398, 90], [-5, 398, -90], [25, 437, 90], [-25, 437, -90], [12, 462, 20], [-12, 462, -20],
	]:
		var inicio := NavigationServer3D.map_get_closest_point(cena["mapa"], _no_chao(caso[0], caso[1]))
		jogador.global_position = inicio + Vector3.UP * 0.2
		jogador.velocity = Vector3.ZERO
		jogador._pivot.rotation.y = deg_to_rad(180.0 + caso[2])
		Input.action_press("frente")
		Input.action_press("correr")
		for i in 60 * 6:
			await _arvore().physics_frame
			if jogador.is_on_floor() and i % 20 == 0:
				jogador.pular()
		Input.action_release("frente")
		Input.action_release("correr")
		for i in 60:
			await _arvore().physics_frame
		var p := jogador.global_position
		var perto := NavigationServer3D.map_get_closest_point(cena["mapa"], p)
		if p.distance_to(perto) > 5.0 or p.y < -3.0:
			print("  escapou em ", p, " saindo de ", inicio)
			ok = false
	await _destruir(cena["mundo"])
	return ok

func test_carroca_bloqueia_o_heroi() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var carroca: Node3D = cena["mundo"].get_node("Floresta/Carroca")
	jogador.global_position = _no_chao(carroca.global_position.x + 5.0, carroca.global_position.z)
	jogador.velocity = Vector3.ZERO
	_virar(jogador, carroca.global_position)
	Input.action_press("frente")
	for i in 180:
		await _arvore().physics_frame
	Input.action_release("frente")
	var falta := jogador.global_position.x - carroca.global_position.x
	await _destruir(cena["mundo"])
	return falta > 0.0 and falta < 3.0

func test_chao_plano_onde_ha_chefe() -> bool:
	var ok := Mundo.altura_em(0.0, 0.0) == 0.0 and Mundo.altura_em(40.0, -50.0) == 0.0
	for a in 24:
		var d := Vector2.from_angle(TAU * a / 24.0)
		ok = ok and absf(Mundo.altura_em(-27.0 + d.x * 25.0, 350.0 + d.y * 25.0)) < 0.05
		ok = ok and absf(Mundo.altura_em(d.x * 25.0, 437.0 + d.y * 25.0)) < 0.05
	return ok

func test_area_de_lycaon_sem_obstaculo() -> bool:
	var cena := await _preparar_mundo()
	var centro: Vector3 = cena["mundo"].get_node("Floresta/PontoLycaon").global_position
	var espaco: PhysicsDirectSpaceState3D = cena["jogador"].get_world_3d().direct_space_state
	var ok := true
	for a in 48:
		var d := Vector3(cos(TAU * a / 48.0), 0.0, sin(TAU * a / 48.0))
		var raio := PhysicsRayQueryParameters3D.create(centro + Vector3.UP, centro + d * 25.0 + Vector3.UP)
		ok = ok and espaco.intersect_ray(raio).is_empty()
	await _destruir(cena["mundo"])
	return ok

func test_camera_ignora_muro_da_agua_funda() -> bool:
	# O muro da água funda (camada 2) não tem visual: segura o corpo, mas não encosta na câmera.
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = _no_chao(-76.0, 129.0)
	jogador.velocity = Vector3.ZERO
	jogador._pivot.rotation = Vector3(0.0, 0.0, 0.0) # "frente" é -Z: para dentro do lago
	Input.action_press("frente")
	for i in 120:
		await _arvore().physics_frame
	Input.action_release("frente")
	var travado := jogador.global_position.z > 126.5
	jogador._pivot.rotation.y = PI # o braço passa para o lado da água
	for i in 30:
		await _arvore().physics_frame
	var braco := jogador.find_child("SpringArm3D", true, false) as SpringArm3D
	var livre := is_equal_approx(braco.get_hit_length(), braco.spring_length)
	await _destruir(cena["mundo"])
	return travado and livre
