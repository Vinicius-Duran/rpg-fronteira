extends RefCounted
## A malha de rotas da Floresta da Alvorada, com as mesmas provas de test_rotas.gd.

func _rotas() -> RefCounted:
	var t: RefCounted = load("res://testes/test_rotas.gd").new()
	t.cena_da_regiao = "res://mundo/regioes/alvorada.tscn"
	t.fundo = Vector3(0.0, 12.0, 360.0)
	t.malhas = ["res://mundo/regioes/alvorada/navegacao.res"]
	return t


func test_malha_de_rotas_encosta_no_chao() -> bool:
	return await _rotas().test_malha_de_rotas_encosta_no_chao()


func test_malha_de_rotas_sem_aresta_disputada() -> bool:
	return await _rotas().test_malha_de_rotas_sem_aresta_disputada()


func test_monstros_atravessam_os_piores_trechos() -> bool:
	return await _rotas().test_monstros_atravessam_os_piores_trechos()


## Cada monstro da região, posto a correr atrás do herói a partir de onde nasce, chega nele.
func test_cada_grupo_persegue_ate_o_heroi() -> bool:
	var t := _rotas()
	Jogo.partida = null
	var regiao: Node3D = load(t.cena_da_regiao).instantiate()
	var arvore := Engine.get_main_loop() as SceneTree
	arvore.root.add_child(regiao)
	await arvore.process_frame
	var jogador := arvore.get_first_node_in_group("jogador") as Jogador
	jogador.invulneravel = true
	var mapa := jogador.get_world_3d().get_navigation_map()
	for i in 300:
		await arvore.physics_frame
		if NavigationServer3D.map_get_closest_point(mapa, t.fundo).distance_to(t.fundo) < 2.0:
			break
	Engine.time_scale = 8
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	var ok := true
	var quantos := 0
	for grupo in regiao.get_node("Floresta").get_children():
		if not grupo is Grupo:
			continue
		quantos += 1
		# A 7 m do grupo, no ponto andável que der a rota mais direta.
		var alvo := Vector3.INF
		for i in 12:
			var p: Vector3 = grupo.global_position + Vector3(0, 0, 7).rotated(Vector3.UP, TAU * i / 12.0)
			p = NavigationServer3D.map_get_closest_point(mapa, t._no_chao(p.x, p.z))
			var rota := NavigationServer3D.map_get_path(mapa, grupo.global_position, p, true)
			if p.distance_to(grupo.global_position) > 5.0 and not rota.is_empty() and rota[-1].distance_to(p) < 0.5:
				alvo = p
				break
		if alvo == Vector3.INF:
			print("  ", grupo.nome_grupo, ": nenhum lugar andável em volta")
			ok = false
			continue
		jogador.teletransportar(alvo + Vector3.UP * 0.1)
		await arvore.physics_frame
		var faltam: Array = grupo._vivos.duplicate()
		for monstro: Monstro in faltam:
			monstro.acordar()
		for i in 60 * 14:
			jogador.global_position = alvo + Vector3.UP * 0.05
			jogador.vida = jogador.vida_maxima
			await arvore.physics_frame
			faltam = faltam.filter(func(m: Monstro) -> bool: return m.global_position.distance_to(alvo) > 5.0)
			if faltam.is_empty():
				break
		for monstro: Monstro in faltam:
			print("  %s: %s ficou a %.1f m do herói, %s, em %s" % [grupo.nome_grupo, monstro.id, monstro.global_position.distance_to(alvo), monstro.estado, monstro.global_position])
			ok = false
	await t._destruir(regiao)
	return ok and quantos == 17
