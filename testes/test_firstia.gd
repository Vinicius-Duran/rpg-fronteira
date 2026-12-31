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
