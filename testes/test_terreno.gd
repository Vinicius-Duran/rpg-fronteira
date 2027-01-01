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
	cena["mundo"].get_node("Floresta/PontoRei/ClareiraRei").queue_free() # acordado, o rei barra o herói com o corpo
	var inicio := _no_chao(0.0, 43.0)
	var posto := _no_chao(0.0, 158.6) # pelo meio dos dois guardas, que a rota não conhece
	var caminho := _caminho(cena["mapa"], inicio, posto) + _caminho(cena["mapa"], posto, Mundo.PONTO_CLAREIRA)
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

func test_monstros_nascem_onde_da_para_andar() -> bool:
	var cena := await _preparar_mundo()
	var ok := true
	# Fora da árvore: _preparar_mundo tira os grupos do mundo.
	var floresta: Node = load("res://mundo/floresta.tscn").instantiate()
	for no in floresta.get_children():
		if not no is Grupo:
			continue
		for ponto in (no as Grupo).formacao():
			var p := _no_chao(no.position.x + ponto.x, no.position.z + ponto.z)
			var desvio := _plano(p).distance_to(_plano(NavigationServer3D.map_get_closest_point(cena["mapa"], p)))
			if desvio > 0.3:
				print("  %s nasce a %.2f m da navegação em %s" % [no.name, desvio, p])
				ok = false
	floresta.free()
	await _destruir(cena["mundo"])
	return ok

func test_telhado_do_celeiro_e_solido() -> bool:
	var cena := await _preparar_mundo()
	var espaco := (cena["jogador"] as Jogador).get_world_3d().direct_space_state
	var ok := true
	for x: float in [51.0, 52.5, 54.0, 55.5, 57.0]:
		var chao := Mundo.altura_em(54.0, 86.0)
		var raio := PhysicsRayQueryParameters3D.create(Vector3(x, chao + 20.0, 86.0), Vector3(x, chao, 86.0), 1)
		var altura: float = espaco.intersect_ray(raio).get("position", Vector3.ZERO).y - chao
		var telha := 9.0 - absf(x - 54.0) # duas águas a 45 graus
		if absf(altura - telha) > 1.0:
			print("  telhado a ", altura, " m em x ", x, ", esperado perto de ", telha)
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

## Na malha de verdade: alta demais sobre o chão, quem persegue corre parado embaixo do primeiro ponto.
func test_rei_e_reforcos_alcancam_o_jogador() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var clareira: ClareiraRei = cena["mundo"].get_node("Floresta/PontoRei/ClareiraRei")
	var ponto := clareira.global_position + Vector3(0.0, 0.05, -9.0)
	clareira._apresentado = true # sem a cena de entrada
	clareira._rei.fase = 2
	clareira._comecar()
	clareira._ao_rugir()
	var faltam: Array[Monstro] = [clareira._rei]
	faltam.append_array(clareira._reforcos)
	var ok := faltam.size() > 1
	for i in 60 * 12:
		jogador.global_position = ponto
		jogador.vida = jogador.vida_maxima
		await _arvore().physics_frame
		faltam = faltam.filter(func(monstro: Monstro) -> bool: return monstro.global_position.distance_to(ponto) > 4.0)
		if faltam.is_empty():
			break
	for monstro in faltam:
		print("  %s ficou a %.1f m do jogador" % [monstro.id, monstro.global_position.distance_to(ponto)])
		ok = false
	await _destruir(cena["mundo"])
	return ok

## Vale para toda a malha, no plano, na ladeira, na ponte e na rampa.
func test_malha_de_rotas_encosta_no_chao() -> bool:
	var cena := await _preparar_mundo()
	var espaco := (cena["jogador"] as Jogador).get_world_3d().direct_space_state
	var ok := true
	for nome in ["campos", "floresta"]:
		var altos := 0
		var vertices := (load("res://mundo/terreno/navegacao_%s.res" % nome) as NavigationMesh).get_vertices()
		for v in vertices:
			var toque := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(v + Vector3.UP * 0.2, v + Vector3.DOWN, 1))
			if toque and v.y - toque["position"].y > 0.15:
				altos += 1
		if altos > vertices.size() / 100:
			print("  %s: %d de %d vértices acima do chão" % [nome, altos, vertices.size()])
			ok = false
	await _destruir(cena["mundo"])
	return ok

