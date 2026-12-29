extends RefCounted

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar() -> Jogador:
	var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(arena)
	await _arvore().process_frame
	return _arvore().get_first_node_in_group("jogador") as Jogador

func _destruir(jogador: Node) -> void:
	var arena := jogador.get_parent()
	arena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var quadros := ceili(segundos / delta)
	for i in quadros:
		await _arvore().physics_frame

func test_esquiva_gasta_folego() -> bool:
	var jogador := await _preparar()
	var ok := jogador.esquivar(Vector3.FORWARD)
	var resultado := ok and jogador.folego.atual == 75.0 and jogador.estado == "esquivando"
	await _destruir(jogador)
	return resultado

func test_quinta_esquiva_falha() -> bool:
	var jogador := await _preparar()
	jogador.folego.atual = 0.0
	var ok := jogador.esquivar(Vector3.FORWARD)
	var resultado := not ok and jogador.estado == "livre"
	await _destruir(jogador)
	return resultado

func test_invulneravel_na_esquiva() -> bool:
	var jogador := await _preparar()
	var vida_inicial: int = jogador.vida
	jogador.esquivar(Vector3.FORWARD)
	await _avancar(0.1)
	jogador.receber_golpe(10, null)
	var sem_dano := jogador.vida == vida_inicial
	await _avancar(0.25)
	jogador.receber_golpe(10, null)
	var com_dano := jogador.vida == vida_inicial - 10
	await _destruir(jogador)
	return sem_dano and com_dano

func test_cair_uma_vez() -> bool:
	var jogador := await _preparar()
	var contagem: Array[int] = [0]
	jogador.caiu.connect(func(): contagem[0] += 1)
	jogador.receber_golpe(9999, null)
	jogador.receber_golpe(9999, null)
	var resultado := contagem[0] == 1 and jogador.vida == 0
	await _destruir(jogador)
	return resultado

func test_visual_vira_na_direcao_do_movimento() -> bool:
	var jogador := await _preparar()
	Input.action_press("frente")
	await _avancar(0.1)
	Input.action_release("frente")
	var vira_para_frente := jogador._visual.basis.z.dot(Vector3.FORWARD) > 0.99
	await _destruir(jogador)
	return vira_para_frente

func test_velocidade_horizontal_constante_com_camera_inclinada() -> bool:
	var jogador := await _preparar()
	jogador._pivot.rotation.x = Jogador.INCLINACAO_MAXIMA
	Input.action_press("frente")
	await _avancar(0.1)
	var andando := is_equal_approx(Vector2(jogador.velocity.x, jogador.velocity.z).length(), Jogador.VELOCIDADE_ANDAR)
	Input.action_press("correr")
	await _avancar(0.1)
	var correndo := is_equal_approx(Vector2(jogador.velocity.x, jogador.velocity.z).length(), Jogador.VELOCIDADE_CORRER)
	Input.action_release("frente")
	Input.action_release("correr")
	await _destruir(jogador)
	return andando and correndo
