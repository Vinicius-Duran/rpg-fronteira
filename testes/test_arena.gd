extends RefCounted

# Guardas de regressão do ciclo 2 (code review do ciclo 1, achado 4 e observação do mesmo ciclo):
# perto de parede ou canto, o clamp simples da segunda leva de goblins trazia o spawn de volta
# para cima do jogador (medido a 0,40 m); e a posição só era ajustada depois de add_child, então
# Monstro._ready() gravava "_origem" em (0, 0, 0) em vez do ponto real de nascimento.
#
# Chama `arena._chamar_tres_goblins` diretamente em vez de matar o goblin inicial: a convocação
# só liga ao sinal `morreu` quando `current_scene == self` (ver arena.gd), e os testes instanciam
# a cena na mão — mesma razão pela qual os outros testes de arena nunca deixam a segunda leva
# entrar sozinha.

const DISTANCIA_MINIMA := 4.0

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar() -> Dictionary:
	var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(arena)
	await _arvore().process_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	var goblin := _arvore().get_first_node_in_group("monstros") as Monstro
	return {"jogador": jogador, "goblin": goblin, "arena": arena}

func _destruir(arena: Node) -> void:
	arena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _goblins_da_segunda_leva(goblin_inicial: Monstro) -> Array[Monstro]:
	var novos: Array[Monstro] = []
	for g in _arvore().get_nodes_in_group("monstros"):
		if g != goblin_inicial:
			novos.append(g)
	return novos

func test_segunda_leva_mantem_distancia_minima_na_parede() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var arena: Node3D = cena["arena"]
	var goblin: Monstro = cena["goblin"]
	jogador.global_position = Vector3(0.0, 0.0, -8.6) # junto a ParedeNorte, como medido no code review ciclo 1
	arena._chamar_tres_goblins(goblin)
	var novos := _goblins_da_segunda_leva(goblin)
	var resultado := novos.size() == 3
	for g in novos:
		resultado = resultado and g.global_position.distance_to(jogador.global_position) >= DISTANCIA_MINIMA
	await _destruir(arena)
	return resultado

func test_segunda_leva_mantem_distancia_minima_no_canto() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var arena: Node3D = cena["arena"]
	var goblin: Monstro = cena["goblin"]
	jogador.global_position = Vector3(-8.6, 0.0, -8.6) # canto noroeste, como medido no code review ciclo 1
	arena._chamar_tres_goblins(goblin)
	var novos := _goblins_da_segunda_leva(goblin)
	var resultado := novos.size() == 3
	for g in novos:
		resultado = resultado and g.global_position.distance_to(jogador.global_position) >= DISTANCIA_MINIMA
	await _destruir(arena)
	return resultado

func test_goblin_da_segunda_leva_tem_origem_no_ponto_de_nascimento() -> bool:
	var cena := await _preparar()
	var arena: Node3D = cena["arena"]
	var goblin: Monstro = cena["goblin"]
	arena._chamar_tres_goblins(goblin)
	var novos := _goblins_da_segunda_leva(goblin)
	var resultado := novos.size() == 3
	for g in novos:
		resultado = resultado and g._origem.is_equal_approx(g.global_position)
	await _destruir(arena)
	return resultado

# Code review do ciclo 0 da issue 10: chamar dois monstros sem sair do lugar criava os dois no
# mesmo ponto, e a física os arremessava a centenas de metros.
func test_invocar_varias_vezes_parado_nao_sobrepoe_nem_sai_da_arena() -> bool:
	var resultado := true
	for posicao in [Vector3.ZERO, Vector3(-8.6, 0.0, -8.6), Vector3(0.0, 0.0, 9.0)]:
		var cena := await _preparar()
		var arena: Node3D = cena["arena"]
		cena["jogador"].global_position = posicao
		arena._invocar_avulso(arena.CENA_BRUTO)
		arena._invocar_avulso(arena.CENA_BRUTO)
		arena._invocar_avulso(arena.CENA_COELHO)
		arena._invocar_grupo_de_teste()
		var novos := _goblins_da_segunda_leva(cena["goblin"])
		resultado = resultado and novos.size() == 7
		for a in novos:
			resultado = resultado and maxf(absf(a.global_position.x), absf(a.global_position.z)) <= 9.01
			for b in novos:
				resultado = resultado and (a == b or a.global_position.distance_to(b.global_position) >= 1.4)
		for i in 60:
			await _arvore().physics_frame
		for a in novos:
			resultado = resultado and a.global_position.y < 1.0
		await _destruir(arena)
	return resultado
