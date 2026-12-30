extends RefCounted

# Jogador avulso, sem a arena (que a partir desta tarefa já vem com 3 goblins próprios — usá-la
# aqui contaminaria "um atrás, ilesos" com monstros que o teste não controla).

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar() -> Jogador:
	var jogador: Jogador = (load("res://atores/jogador.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(jogador)
	await _arvore().process_frame
	return jogador

func _destruir(jogador: Node) -> void:
	jogador.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var quadros := ceili(segundos / delta)
	for i in quadros:
		await _arvore().physics_frame

func _nova_agua(jogador: Jogador) -> Habilidade:
	var agua: Habilidade = (load("res://habilidades/respiracao_agua.tscn") as PackedScene).instantiate()
	jogador.add_child(agua)
	return agua

func test_gasta_energia_e_entra_em_recarga() -> bool:
	var jogador := await _preparar()
	var agua := _nova_agua(jogador)
	jogador.energia.atual = 100.0
	var usou := agua.usar(jogador)
	var resultado := usou and is_equal_approx(jogador.energia.atual, 80.0) and is_equal_approx(agua.restante, 3.0)
	await _destruir(jogador)
	return resultado

func test_sem_energia_nao_usa() -> bool:
	var jogador := await _preparar()
	var agua := _nova_agua(jogador)
	jogador.energia.atual = 0.0
	var vida_antes := jogador.vida
	var usou := agua.usar(jogador)
	var resultado := not usou and is_equal_approx(jogador.energia.atual, 0.0) and agua.restante == 0.0 and jogador.estado == "livre" and jogador.vida == vida_antes
	await _destruir(jogador)
	return resultado

func test_agua_atinge_varios() -> bool:
	var jogador := await _preparar()
	var agua := _nova_agua(jogador)
	jogador.energia.atual = 100.0
	var goblins_na_frente: Array[Monstro] = []
	for i in 3:
		var g: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
		_arvore().root.add_child(g)
		g.global_position = jogador.global_position + jogador.direcao_frente() * (1.0 + i * 0.7)
		g.paralisar(99.0)
		goblins_na_frente.append(g)
	var goblin_atras: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(goblin_atras)
	goblin_atras.global_position = jogador.global_position - jogador.direcao_frente() * 1.5
	goblin_atras.paralisar(99.0)
	await _arvore().process_frame
	var vidas_antes: Array[int] = []
	for g in goblins_na_frente:
		vidas_antes.append(g.vida)
	var vida_atras_antes := goblin_atras.vida
	agua.usar(jogador)
	await _avancar(0.6)
	var resultado := vida_atras_antes == goblin_atras.vida
	for i in 3:
		resultado = resultado and goblins_na_frente[i].vida < vidas_antes[i]
	for g in goblins_na_frente:
		g.queue_free()
	goblin_atras.queue_free()
	await _destruir(jogador)
	return resultado

# Guardas de regressão do ciclo 1 (code review do ciclo 0, achado 3): a Água forçava
# `estado = "livre"` sem checar o estado atual do jogador, então morrer ou ser ferido no meio da
# sequência era desfeito pelo próprio último corte — um morto voltava a ficar "livre" e de pé.

func test_morte_durante_agua_nao_volta_a_livre() -> bool:
	var jogador := await _preparar()
	var agua := _nova_agua(jogador)
	jogador.energia.atual = 100.0
	agua.usar(jogador)
	await _avancar(0.05) # só o corte 1 (imediato) já aconteceu; faltam 2
	jogador.receber_golpe(9999, jogador) # mata o jogador no meio da sequência
	var caiu_na_hora := jogador.estado == "caido"
	await _avancar(1.0) # tempo de sobra para os cortes restantes, se não tivessem sido cancelados
	var resultado := caiu_na_hora and jogador.estado == "caido"
	await _destruir(jogador)
	return resultado

func test_ferido_durante_agua_interrompe_os_cortes() -> bool:
	var jogador := await _preparar()
	var agua := _nova_agua(jogador)
	jogador.energia.atual = 100.0
	var goblin: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(goblin)
	goblin.global_position = jogador.global_position + jogador.direcao_frente() * 1.0
	goblin.paralisar(99.0)
	await _arvore().process_frame
	agua.usar(jogador)
	await _avancar(0.05) # só o corte 1 já aconteceu
	var vida_apos_corte1 := goblin.vida
	jogador.receber_golpe(10, jogador) # fere sem matar, no meio da sequência
	await _avancar(1.0) # tempo de sobra para os cortes 2 e 3, se não tivessem sido interrompidos
	var resultado := goblin.vida == vida_apos_corte1 and jogador.estado != "usando"
	goblin.queue_free()
	await _destruir(jogador)
	return resultado
