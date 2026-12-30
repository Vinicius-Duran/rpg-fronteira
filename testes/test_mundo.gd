extends RefCounted
## Cobre o essencial do mundo contínuo (Tarefa 10). Nenhum destes testes toca em
## user://espaco_*.json: a decisão real de espaço (Mundo._decidir_espaco_inicial) só roda quando
## get_tree().current_scene == self, o que nunca acontece aqui (ver mundo/arena.gd, mesma guarda,
## e testes/rodar.gd, que nunca chama change_scene_to_file) — por isso é verificada jogando de
## verdade (ver IMPLEMENTACAO.md, "Verificação"), não neste arquivo.

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	# A malha de navegação (5 polígonos) sincroniza com o NavigationServer de forma assíncrona;
	# um único physics_frame bastava para o quadro único da arena, mas é curto demais aqui quando
	# a suíte inteira já está rodando há um tempo (achado do coordenador, 30/12/2026).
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

func test_local_de_identifica_regioes() -> bool:
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	var firstia_ok := mundo.local_de(Vector3(0.0, 0.0, 0.0)) == "firstia"
	var borda_ok := mundo.local_de(Vector3(0.0, 0.0, 80.0)) == "borda"
	var fundo_ok := mundo.local_de(Vector3(0.0, 0.0, 200.0)) == "fundo"
	var clareira_ok := mundo.local_de(Mundo.PONTO_CLAREIRA) == "clareira"
	mundo.free()
	return firstia_ok and borda_ok and fundo_ok and clareira_ok

func test_caminho_ate_a_clareira() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var mapa := jogador.get_world_3d().get_navigation_map()
	var caminho := NavigationServer3D.map_get_path(mapa, Mundo.PONTO_PORTAO, Mundo.PONTO_CLAREIRA, true)
	var comprimento := 0.0
	for i in range(1, caminho.size()):
		comprimento += caminho[i - 1].distance_to(caminho[i])
	# ~300 m de linha reta (spec, "O mundo"): a malha de verdade não é uma reta perfeita (duas
	# transições mais largas), então a faixa é generosa, só para pegar um polígono mal ligado.
	var caminho_ok := caminho.size() >= 2 and comprimento > 200.0 and comprimento < 400.0
	# Caminhada real logo depois do portão (antes de qualquer Grupo) — pega piso ou colisor que
	# travasse o herói de cara, em vez de só checar que o caminho existe no papel.
	jogador.global_position = Vector3(0.0, 0.0, 42.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("tras") # pivô da câmera começa em 0°: "tras" é quem anda em +Z aqui
	await _avancar(3.0)
	Input.action_release("tras")
	var andou := jogador.global_position.z > 50.0
	await _destruir(mundo)
	return caminho_ok and andou

func test_monstro_nao_entra_na_cidade() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var grupo := mundo.get_node("Floresta/GrupoTrilha")
	var goblin: Monstro = null
	for filho in grupo.get_children():
		if filho is Monstro:
			goblin = filho
			break
	jogador.global_position = Vector3(0.0, 0.0, 0.0) # bem dentro de Firstia
	goblin.global_position = Vector3(0.0, 0.0, 60.0)
	goblin.estado = "perseguindo"
	await _avancar(8.0)
	var nunca_entrou: bool = mundo.local_de(goblin.global_position) != "firstia"
	await _destruir(mundo)
	return nunca_entrou

func test_queda_volta_ao_chao() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	await _arvore().physics_frame # garante _ultima_posicao_segura já capturada no chão
	var segura: Vector3 = jogador.global_position
	jogador.global_position.y = -25.0
	jogador.velocity = Vector3.ZERO
	await _arvore().physics_frame
	await _arvore().physics_frame
	var voltou := jogador.global_position.y > -1.0 and jogador.global_position.distance_to(segura) < 1.0
	await _destruir(mundo)
	return voltou

func test_bau_abre_uma_vez() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var bau: Bau = mundo.get_node("Floresta/BauTrilha")
	var ouro_antes: int = Jogo.partida.inventario.ouro
	bau.abrir()
	var abriu_e_pagou := bau.aberto and Jogo.partida.inventario.ouro == ouro_antes + bau.ouro
	bau.abrir() # segunda vez na mesma sessão: não paga de novo
	var nao_pagou_de_novo := Jogo.partida.inventario.ouro == ouro_antes + bau.ouro
	# Salva e recarrega (sem tocar em espaco_*.json real — ver Partida.exportar/importar) e
	# confirma que um baú novo com o mesmo id nasce aberto e não paga de novo.
	var dados := Jogo.partida.exportar()
	var partida2 := Partida.new(
		JSON.parse_string(FileAccess.get_file_as_string(Jogo.CAMINHO_HABILIDADES)),
		JSON.parse_string(FileAccess.get_file_as_string(Jogo.CAMINHO_MISSOES))
	)
	partida2.importar(dados)
	Jogo.partida = partida2
	var ouro_apos_carregar: int = Jogo.partida.inventario.ouro
	var bau2: Bau = load("res://mundo/bau.tscn").instantiate()
	bau2.id = "trilha"
	mundo.add_child(bau2)
	await _arvore().process_frame
	var nasceu_aberto := bau2.aberto
	bau2.abrir()
	var nao_pagou_apos_carregar := Jogo.partida.inventario.ouro == ouro_apos_carregar
	await _destruir(mundo)
	return abriu_e_pagou and nao_pagou_de_novo and nasceu_aberto and nao_pagou_apos_carregar

func test_muralha_sem_vao_nas_transicoes() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	# As duas transições de largura (borda→fundo em z=160, x -8→-13; fundo→clareira em z=300,
	# x -13→-35) viraram "L" de trechos retos para não deixar vão na diagonal (achado do
	# coordenador, 30/12/2026). Empurra contra a muralha bem no meio de cada transição e confere
	# que ela segura perto da largura estreita, em vez de deixar escorregar para fora dela.
	var ok := true
	jogador.global_position = Vector3(-5.0, 0.2, 157.5)
	jogador.velocity = Vector3.ZERO
	Input.action_press("esquerda")
	await _avancar(3.0)
	Input.action_release("esquerda")
	if jogador.global_position.x < -10.0:
		ok = false
	jogador.global_position = Vector3(-10.0, 0.2, 297.5)
	jogador.velocity = Vector3.ZERO
	Input.action_press("esquerda")
	await _avancar(3.0)
	Input.action_release("esquerda")
	if jogador.global_position.x < -20.0:
		ok = false
	await _destruir(mundo)
	return ok

func test_espaco_para_comecar_nunca_sobrescreve() -> bool:
	# Puro (Mundo._espaco_para_comecar), sem tocar em disco: cobre a decisão sem risco a nenhum
	# user://espaco_*.json real (achado do coordenador, 30/12/2026 — Jogo.nova(ESPACO_MAXIMO)
	# como último recurso apagaria um save de verdade no próximo Jogo.salvar()).
	var mundo: Mundo = Mundo.new()
	var novo_jogo := mundo._espaco_para_comecar(false, [1, 2, 3]) == Jogo.ESPACO_MINIMO
	var carrega_direto := mundo._espaco_para_comecar(true, [2, 3]) == 2
	var sem_salvamento := mundo._espaco_para_comecar(true, []) == 0
	mundo.free()
	return novo_jogo and carrega_direto and sem_salvamento

func test_derrota_volta_a_pousada() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	Jogo.partida.inventario.ouro = 100
	jogador.receber_golpe(9999, jogador)
	var ouro_ok := Jogo.partida.inventario.ouro == 90
	var vida_ok := jogador.vida == jogador.vida_maxima
	var pousada: Vector3 = mundo.get_node("Firstia/PontoPousada").global_position
	var posicao_ok := jogador.global_position.distance_to(pousada) < 0.5
	await _destruir(mundo)
	return ouro_ok and vida_ok and posicao_ok
