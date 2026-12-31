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

func test_monstro_da_trilha_percebe_jogador_sozinho() -> bool:
	# Grupo._ready() guarda _jogador uma vez só (get_first_node_in_group); com Firstia/Floresta
	# antes de Jogador na árvore de mundo.tscn, isso rodava antes do jogador existir, e todo monstro
	# nascia com _jogador nulo — perseguia sozinho só se alguém chamasse perseguir() na mão (como
	# este teste fazia antes). Aqui ninguém toca em "estado": o goblin precisa perceber e perseguir
	# por conta própria, e causar dano de verdade.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var grupo := mundo.get_node("Floresta/GrupoTrilha")
	var goblin: Monstro = null
	for filho in grupo.get_children():
		if filho is Monstro:
			goblin = filho
			break
	jogador.global_position = goblin.global_position + Vector3(5.0, 0.0, 0.0) # dentro de PERCEPCAO (12 m)
	var vida_antes := jogador.vida
	await _avancar(6.0)
	var perseguiu := goblin.estado in ["perseguindo", "preparando", "atacando"]
	var causou_dano := jogador.vida < vida_antes
	await _destruir(mundo)
	return perseguiu and causou_dano

func test_grupos_da_floresta_tem_jogador_valido() -> bool:
	# Mesma causa do teste acima: confirma que _jogador aponta pro jogador de verdade (não nulo,
	# não outra instância) em todo grupo que nasce dentro de Floresta, não só na trilha.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var ok := true
	for caminho in ["Floresta/GrupoCoelhos", "Floresta/GrupoGoblinsFundo", "Floresta/GrupoBrutosFundo"]:
		var grupo := mundo.get_node(caminho)
		var achou_algum := false
		for filho in grupo.get_children():
			if filho is Monstro:
				achou_algum = true
				if filho._jogador != jogador:
					ok = false
		if not achou_algum:
			ok = false
	await _destruir(mundo)
	return ok

func test_queda_volta_ao_chao() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	await _arvore().physics_frame # garante _ultima_posicao_segura já capturada no chão
	var segura: Vector3 = jogador.global_position
	var vida_antes := jogador.vida
	jogador.global_position.y = -25.0
	jogador.velocity = Vector3.ZERO
	await _arvore().physics_frame
	await _arvore().physics_frame
	var voltou := jogador.global_position.y > -1.0 and jogador.global_position.distance_to(segura) < 1.0
	# "Sem perder vida" do critério original não era verificado de fato — hoje nada causa dano de
	# queda, mas o teste não falharia se alguém adicionasse.
	var sem_perder_vida := jogador.vida == vida_antes
	await _destruir(mundo)
	return voltou and sem_perder_vida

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

func _evento_interagir() -> InputEventAction:
	var evento := InputEventAction.new()
	evento.action = "interagir"
	evento.pressed = true
	return evento

func test_bau_marca_interagir_como_tratado() -> bool:
	# Sem set_input_as_handled, o "E" de interagir podia vazar pra outros nós depois de abrir o baú.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var bau: Bau = mundo.get_node("Floresta/BauTrilha")
	bau._dentro = true
	bau._unhandled_input(_evento_interagir())
	var tratado := bau.get_viewport().is_input_handled()
	var abriu := bau.aberto
	await _destruir(mundo)
	return abriu and tratado

func test_bau_trilha_e_rocha_alcancaveis_andando() -> bool:
	# Os recuos da muralha (SEGMENTOS_INVISIVEIS) precisam abrir caminho de verdade até estes dois, em
	# vez de só encostá-los na trilha. Anda de verdade e interage pela ação "interagir"
	# (bau._unhandled_input), não chamando abrir() direto.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var bau: Bau = mundo.get_node("Floresta/BauTrilha")
	jogador.global_position = Vector3(0.0, 0.0, 90.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("direita")
	await _avancar(4.0)
	Input.action_release("direita")
	bau._unhandled_input(_evento_interagir())
	var bau_ok := bau.aberto
	var rocha: Node3D = mundo.get_node("Floresta/RochaAlcancavel")
	jogador.global_position = Vector3(0.0, 0.0, 110.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("esquerda")
	await _avancar(4.0)
	Input.action_release("esquerda")
	var rocha_ok := jogador.global_position.distance_to(rocha.global_position) < 3.0
	await _destruir(mundo)
	return bau_ok and rocha_ok

func test_bau_escondido_alcancavel_andando() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var bau: Bau = mundo.get_node("Floresta/BauEscondido")
	jogador.global_position = Vector3(0.0, 0.0, 200.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("esquerda")
	await _avancar(5.0)
	Input.action_release("esquerda")
	bau._unhandled_input(_evento_interagir())
	var ok := bau.aberto
	await _destruir(mundo)
	return ok

func test_bau_vista_exige_pulo_real() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var bau: Bau = mundo.get_node("Floresta/BauVista")
	# Controle negativo: sem pular, a PlataformaVista (topo em y=1.6) barra a passagem — o herói
	# nunca sobe nem abre o baú.
	jogador.global_position = Vector3(10.0, 0.0, 260.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("direita")
	await _avancar(4.0)
	Input.action_release("direita")
	var nao_chegou_sem_pular := not bau.aberto and jogador.global_position.y < 1.0
	# Com pulo real: VELOCIDADE_PULO=9 e GRAVIDADE=20 (jogador.gd) sobem o herói a 1,6 m entre
	# 0,24 s e 0,66 s de arco; pular a 4 m da plataforma (x=14, borda em x=15,5) cai nessa janela
	# e pular() não cancela o movimento horizontal (_mover roda igual durante o salto).
	jogador.global_position = Vector3(10.0, 0.0, 260.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("direita")
	await _avancar(4.0 / Jogador.VELOCIDADE_ANDAR)
	jogador.pular()
	await _avancar(1.5)
	Input.action_release("direita")
	bau._unhandled_input(_evento_interagir())
	var chegou_com_pulo := bau.aberto
	await _destruir(mundo)
	return nao_chegou_sem_pular and chegou_com_pulo

func test_predios_bloqueiam_o_heroi() -> bool:
	# Firstia só instanciava os gltf sem corpo de colisão: o herói atravessava prédio, poço e
	# carroça. Empurra contra o Market (14,0,20) e a Carroca (10,0,235).
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = Vector3(8.0, 0.0, 20.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("direita")
	await _avancar(3.0)
	Input.action_release("direita")
	var market_ok := jogador.global_position.x < 11.0 # Market: centro x=14, meia-largura 3,6
	jogador.global_position = Vector3(10.0, 0.0, 232.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("tras")
	await _avancar(3.0)
	Input.action_release("tras")
	var carroca_ok := jogador.global_position.z < 234.5 # Carroca: centro z=235, meio-comprimento 0,9
	await _destruir(mundo)
	return market_ok and carroca_ok

func test_telhado_homeA_alcancavel_pulando() -> bool:
	# O telhado do Blacksmith era um anexo solto no ar (sem conexão com o prédio) e a caixa de apoio
	# não tinha nada embaixo — ambos flutuavam de verdade, não só "pareciam" flutuar. Substituídos
	# pelo telhado de HomeA, com colisão tirada da própria malha (Mundo._construir_telhado_homeA,
	# create_trimesh_shape) em vez de uma caixa inventada: os pés encostam na telha visível. Dois
	# degraus reais (DegrauHomeA1/2, cada subida <= 1,6 m) levam até a beirada leste, de onde um
	# segundo pulo já pousa na malha do telhado (medido entre 44,4° e 47,7° — ver jogador.gd,
	# floor_max_angle).
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var firstia: Node3D = mundo.get_node("Firstia")
	var degrau1: Node3D = firstia.get_node("DegrauHomeA1")
	var degrau2: Node3D = firstia.get_node("DegrauHomeA2")
	var space_state := jogador.get_world_3d().direct_space_state

	# Cada degrau precisa estar genuinamente apoiado (chão ou a caixa de baixo), não flutuando: raio
	# para baixo a partir de perto da base de cada um.
	var apoiada := func(caixa: Node3D) -> bool:
		var meia_altura: float = (caixa.get_node("CollisionShape3D").shape as BoxShape3D).size.y / 2.0
		var base := caixa.global_position + Vector3(0, -meia_altura + 0.05, 0)
		var r := space_state.intersect_ray(PhysicsRayQueryParameters3D.create(base, base + Vector3(0, -0.3, 0)))
		return not r.is_empty()
	var degraus_apoiados: bool = apoiada.call(degrau1) and apoiada.call(degrau2)

	# Chão -> topo dos dois degraus empilhados (mesma pegada em x/z: um pulo só já limpa os dois).
	jogador.global_position = Vector3(-9.5, 0.0, -8.0)
	jogador.velocity = Vector3.ZERO
	Input.action_press("esquerda")
	await _avancar(2.0 / Jogador.VELOCIDADE_ANDAR)
	jogador.pular()
	await _avancar(0.6)
	Input.action_release("esquerda")
	await _avancar(0.4)
	var subiu_nos_degraus := jogador.global_position.y > 1.2

	# Degraus -> telhado de verdade (a malha, não uma caixa): mesma técnica, pulo curto.
	jogador.velocity.x = 0.0
	jogador.velocity.z = 0.0
	Input.action_press("esquerda")
	await _avancar(0.1)
	jogador.pular()
	await _avancar(0.6)
	Input.action_release("esquerda")
	await _avancar(0.4)
	var chegou_ao_telhado := jogador.global_position.y > 1.6 and jogador.is_on_floor()

	# Parado 1 s: sem escorregar nem tremer (floor_max_angle cobre a inclinação real medida).
	var pos_antes := jogador.global_position
	await _avancar(1.0)
	var ficou_parado := jogador.global_position.distance_to(pos_antes) < 0.05 and jogador.is_on_floor()

	# Raio para baixo a partir dos pés: tem superfície de verdade logo abaixo, e é o telhado (o
	# StaticBody3D criado por _construir_telhado_homeA), não o chão plano do mundo.
	var raio_pes := space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		jogador.global_position + Vector3(0, 0.2, 0), jogador.global_position + Vector3(0, -1.0, 0)))
	var pes_na_telha: bool = not raio_pes.is_empty() and raio_pes["collider"].name == "TelhadoHomeA"

	# Desce andando sem ficar preso.
	Input.action_press("direita")
	await _avancar(3.0)
	Input.action_release("direita")
	var desceu_sem_ficar_preso := jogador.global_position.y < 0.6

	await _destruir(mundo)
	return (degraus_apoiados and subiu_nos_degraus and chegou_ao_telhado and ficou_parado
		and pes_na_telha and desceu_sem_ficar_preso)

func test_camera_ignora_muro_invisivel() -> bool:
	# A câmera (SpringArm3D) testava a mesma camada 1 dos muros sem equivalente visual
	# (SEGMENTOS_INVISIVEIS) e encostava num obstáculo que não existe visualmente, andando colado a
	# ele. Camada 2 (Mundo.CAMADA_MURO_INVISIVEL) tira esses muros do alcance padrão da câmera sem
	# tirar do jogador/monstro (collision_mask alargado em jogador.gd/monstro.gd) — diferente dos
	# trechos que coincidem com a muralha de pedra (ver test_camera_encosta_na_muralha_da_cidade).
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = Vector3(34.5, 0.0, 325.0) # colado no muro leste da clareira (x=35)
	jogador.velocity = Vector3.ZERO
	var pivot := jogador.find_child("CameraPivot", true, false) as Node3D
	pivot.rotation.y = deg_to_rad(90.0) # braço da câmera aponta pro leste (+X), na direção do muro
	await _avancar(0.3)
	var braco := jogador.find_child("SpringArm3D", true, false) as SpringArm3D
	var camera_livre := is_equal_approx(braco.get_hit_length(), braco.spring_length)
	# Controle: o corpo do jogador continua travado pelo muro — não atravessou pra fora da clareira.
	var jogador_travado := jogador.global_position.x < 35.0
	await _destruir(mundo)
	return camera_livre and jogador_travado

func test_camera_encosta_na_muralha_da_cidade() -> bool:
	# A muralha de pedra tem malha visível (_construir_muralha) mas o corpo sólido vem só do colisor
	# "invisível" por trás dela (_muro_invisivel); sem camada 1 nos cinco trechos que coincidem com
	# ela (Mundo.SEGMENTOS_MURALHA_VISIVEL), a câmera atravessava a pedra visível, ao contrário de
	# qualquer outra parede sólida do jogo.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var pivot := jogador.find_child("CameraPivot", true, false) as Node3D
	var braco := jogador.find_child("SpringArm3D", true, false) as SpringArm3D

	# Muro leste (x=32), por dentro da cidade: a câmera precisa encurtar.
	jogador.global_position = Vector3(31.5, 0.0, 10.0)
	jogador.velocity = Vector3.ZERO
	pivot.rotation.y = deg_to_rad(90.0) # braço pro leste (+X), na direção do muro
	await _avancar(0.3)
	var encosta_por_dentro := braco.get_hit_length() < braco.spring_length

	# Ala direita do portão (z=40), por fora: de pé na floresta, de costas pra muralha.
	jogador.global_position = Vector3(15.0, 0.0, 40.7)
	jogador.velocity = Vector3.ZERO
	pivot.rotation.y = deg_to_rad(180.0) # braço pro -Z, de volta pra dentro de Firstia
	await _avancar(0.3)
	var encosta_de_fora := braco.get_hit_length() < braco.spring_length

	# Vão do portão (x entre -3 e 3, LARGURA_PORTAO): nenhum colisor ali de propósito — a câmera não
	# pode travar no ar sobre o vão.
	jogador.global_position = Vector3(0.0, 0.0, 39.5)
	jogador.velocity = Vector3.ZERO
	pivot.rotation.y = 0.0 # braço pro +Z, atravessando o vão até a floresta
	await _avancar(0.3)
	var vao_do_portao_livre := is_equal_approx(braco.get_hit_length(), braco.spring_length)

	await _destruir(mundo)
	return encosta_por_dentro and encosta_de_fora and vao_do_portao_livre

func test_muralha_sem_vao_nas_transicoes() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	# As duas transições de largura (borda→fundo em z=160, x -8→-13; fundo→clareira em z=300,
	# x -13→-35) viram "L" de trechos retos para não deixar vão na diagonal. Empurra contra a
	# muralha bem no meio de cada transição e confere que ela segura perto da largura estreita,
	# em vez de deixar escorregar para fora dela.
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
	# user://espaco_*.json real — Jogo.nova(ESPACO_MAXIMO) como último recurso apagaria um save de
	# verdade no próximo Jogo.salvar().
	var mundo: Mundo = Mundo.new()
	var novo_jogo := mundo._espaco_para_comecar([]) == Jogo.ESPACO_MINIMO
	var pula_ilegivel := mundo._espaco_para_comecar([1]) == 2
	# "Todos ilegíveis": os três têm algum arquivo (principal ou .bak) mas nenhum carregou — nenhum
	# espaço é seguro, toca sem salvar.
	var sem_salvamento := mundo._espaco_para_comecar([1, 2, 3]) == 0
	mundo.free()
	return novo_jogo and pula_ilegivel and sem_salvamento

func test_carrega_primeiro_disponivel_pula_ilegivel_e_para_no_bom() -> bool:
	# A versão antiga só tentava o espaço 1, e só se o arquivo principal dele existisse —
	# ignorando o .bak (Salvamento.carregar já cobre) e os espaços 2/3. Callable injetado em vez de
	# Jogo.carregar: cobre "só .bak" (carregar(1) simplesmente devolve
	# true, do jeito que Jogo.carregar/Salvamento.carregar já fariam de verdade) e "1 ilegível com 2
	# bom" sem tocar em nenhum user://espaco_*.json real.
	var mundo: Mundo = Mundo.new()
	var tentativas: Array[int] = []
	var carregar_1_ilegivel_2_bom := func(espaco: int) -> bool:
		tentativas.append(espaco)
		return espaco == 2
	var carregou := mundo._carregar_primeiro_disponivel(carregar_1_ilegivel_2_bom)
	var parou_no_2 := tentativas == [1, 2] # nunca tenta o 3 depois de achar o 2
	tentativas.clear()
	var so_bak := func(espaco: int) -> bool:
		tentativas.append(espaco)
		return espaco == 1 # "só .bak": carregar(1) já devolve true (Salvamento.carregar cobre)
	var carregou_so_bak := mundo._carregar_primeiro_disponivel(so_bak)
	var parou_no_1 := tentativas == [1]
	tentativas.clear()
	var todos_ilegiveis := func(_espaco: int) -> bool:
		tentativas.append(_espaco)
		return false
	var nenhum_carregou := not mundo._carregar_primeiro_disponivel(todos_ilegiveis)
	var tentou_os_tres := tentativas == [1, 2, 3]
	mundo.free()
	return carregou and parou_no_2 and carregou_so_bak and parou_no_1 and nenhum_carregou and tentou_os_tres

func test_relogio_avanca_jogando_de_verdade() -> bool:
	# Só o _physics_process de Mundo avança o relógio agora, e só quando current_scene == self
	# (mesma guarda do F4 e da decisão de espaço) — por isso o teste
	# precisa tornar o mundo a cena de verdade em vez de chamar relogio.avancar() direto.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var ceu := mundo.get_node("Ceu")
	Jogo.partida.relogio.segundos = Relogio.INICIO_NOITE - Ceu.TRANSICAO + 1.0 # zona sensível do fade
	Jogo.partida.relogio.dia = 1
	var segundos_antes: float = Jogo.partida.relogio.segundos
	var fator_antes: float = ceu._fator_noite(segundos_antes)
	var cena_anterior := _arvore().current_scene
	_arvore().current_scene = mundo
	await _avancar(2.0)
	_arvore().current_scene = cena_anterior
	var segundos_depois: float = Jogo.partida.relogio.segundos
	var fator_depois: float = ceu._fator_noite(segundos_depois)
	var tempo_passou := segundos_depois > segundos_antes + 1.5 # ~2 s de physics_frame, não um epsilon
	var fator_mudou := fator_depois > fator_antes
	await _destruir(mundo)
	return tempo_passou and fator_mudou

func test_relogio_nao_avanca_fora_da_cena_de_verdade() -> bool:
	# Controle negativo do teste acima: duas instâncias de Mundo em teste (nenhuma current_scene) —
	# nenhuma deveria avançar o relógio da mesma Partida compartilhada.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var antes := Jogo.partida.relogio.segundos
	await _avancar(1.0)
	var nao_avancou := Jogo.partida.relogio.segundos == antes
	await _destruir(mundo)
	return nao_avancou

func test_derrota_volta_a_pousada() -> bool:
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var hud: HUD = mundo.get_node("HUD")
	Jogo.partida.inventario.ouro = 100
	jogador.receber_golpe(9999, jogador)
	var ouro_ok := Jogo.partida.inventario.ouro == 90
	var vida_ok := jogador.vida == jogador.vida_maxima
	var pousada: Vector3 = mundo.get_node("Firstia/PontoPousada").global_position
	var posicao_ok := jogador.global_position.distance_to(pousada) < 0.5
	# Com o HUD vinculado, a barra de vida precisa voltar a cheia depois da derrota
	# (curar_completamente já emite vida_mudou — só faltava alguém escutando).
	await _arvore().process_frame
	var barra_cheia_ok := hud._barra_vida.value == hud._barra_vida.max_value
	await _destruir(mundo)
	return ouro_ok and vida_ok and posicao_ok and barra_cheia_ok

func test_hud_vinculado_ao_jogador_no_mundo() -> bool:
	# HUD.vincular() só era chamado em arena.gd — no mundo o HUD ficava com _jogador nulo pra
	# sempre (hud.gd:111-113), a barra de vida sempre cheia e o
	# clarão de dano nunca disparava, por mais que o jogador apanhasse de verdade.
	var cena := await _preparar_mundo()
	var mundo: Node3D = cena["mundo"]
	var jogador: Jogador = cena["jogador"]
	var hud: HUD = mundo.get_node("HUD")
	await _arvore().process_frame # HUD._process lê jogador.vida/folego/energia a cada quadro
	var cheia_antes := hud._barra_vida.value == hud._barra_vida.max_value
	jogador.receber_golpe(20, jogador)
	await _arvore().process_frame
	var barra_caiu := hud._barra_vida.value == float(jogador.vida) and hud._barra_vida.value < hud._barra_vida.max_value
	var flash_disparou := hud._tween_dano != null
	await _destruir(mundo)
	return cheia_antes and barra_caiu and flash_disparou
