extends RefCounted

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

func _avancar(segundos: float) -> void:
	var delta := 1.0 / Engine.physics_ticks_per_second
	var quadros := ceili(segundos / delta)
	for i in quadros:
		await _arvore().physics_frame

func _frente_real_por_ossos(monstro: Monstro) -> Vector3:
	var skel: Skeleton3D = monstro._visual.find_child("Skeleton3D", true, false)
	var pe_e := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("foot.l")).origin
	var pe_d := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("foot.r")).origin
	var dedo_e := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("toes.l")).origin
	var dedo_d := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("toes.r")).origin
	var frente := (dedo_e + dedo_d) * 0.5 - (pe_e + pe_d) * 0.5
	frente.y = 0.0
	return frente.normalized()

# Guarda de regressão (achado do autor, 30/12/2026): um monstro que acabou de desistir (mais de
# DESISTENCIA m da própria origem) e ainda tinha o jogador perto voltava a perseguir no quadro
# seguinte, caía de novo em "desistiu" por não ter se movido, e oscilava "parado"/"perseguindo" a
# cada quadro sem nunca se mover de fato.

func test_monstro_nao_oscila_a_20m() -> bool:
	var cena := await _preparar()
	var goblin: Monstro = cena["goblin"]
	goblin._origem = goblin.global_position - Vector3(0.0, 0.0, 25.0) # > 20 m da posição atual
	goblin.estado = "perseguindo"
	# O primeiro "await physics_frame" aqui pode só alcançar um quadro já em andamento desde antes
	# desta atribuição (observado na depuração: o primeiro ainda lia o estado antigo) — este quadro
	# de assentamento garante que os cinco a seguir já partem da transição "perseguindo" -> "parado"
	# causada pela própria atribuição acima, e não de um resquício do quadro anterior.
	await _arvore().physics_frame
	var voltou_a_perseguir := false
	for i in 5:
		await _arvore().physics_frame
		if goblin.estado == "perseguindo":
			voltou_a_perseguir = true
	var resultado := goblin.estado == "parado" and not voltou_a_perseguir
	await _destruir(cena["arena"])
	return resultado

func test_bruto_nao_e_interrompido() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var bruto: Monstro = (load("res://atores/bruto.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(bruto)
	bruto.global_position = jogador.global_position + Vector3(0.0, 0.0, -2.0)
	await _arvore().process_frame
	bruto.estado = "atacando" # simula estar no meio do ataque, igual a quando está preparando/atacando de verdade
	bruto._tempo_estado = 0.0
	var vida_antes := bruto.vida
	jogador.alvo = bruto
	jogador.atacar("pesado") # pesado = interrompe=true (ver jogador.gd:_tentar_acertar)
	await _avancar(0.42) # dentro da janela de acerto do pesado (0,38 a 0,47 s)
	var mostrou_impacto := bruto._tempo_congelado > 0.0 or bruto._tempo_flash > 0.0
	await _avancar(1.0) # bem além do congelamento, mas antes do intervalo (2,2 s) acabar
	var resultado := mostrou_impacto and bruto.estado == "atacando" and bruto.vida < vida_antes
	bruto.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_bruto_vira_para_jogador_ao_perseguir() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var bruto: Monstro = (load("res://atores/bruto.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(bruto)
	bruto.global_position = jogador.global_position + Vector3(2.5, 0.0, 1.0)
	await _arvore().process_frame
	await _avancar(0.3) # percebe (12 m) e persegue
	var direcao_para_jogador := (jogador.global_position - bruto.global_position).normalized()
	var resultado := _frente_real_por_ossos(bruto).dot(direcao_para_jogador) > 0.9
	bruto.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_so_dois_atacam_juntos() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblins: Array[Monstro] = []
	for angulo_graus in [0.0, 90.0, 180.0, 270.0]:
		var goblin: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
		_arvore().root.add_child(goblin)
		var angulo := deg_to_rad(angulo_graus)
		goblin.global_position = jogador.global_position + Vector3(sin(angulo), 0.0, cos(angulo)) * 1.5
		goblins.append(goblin)
	await _arvore().process_frame
	var nunca_passou_de_dois := true
	for i in ceili(3.0 * Engine.physics_ticks_per_second):
		await _arvore().physics_frame
		var ocupados := 0
		for g in goblins:
			if g.estado in ["preparando", "atacando"]:
				ocupados += 1
		if ocupados > 2:
			nunca_passou_de_dois = false
	var resultado := nunca_passou_de_dois
	for g in goblins:
		g.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_grupo_reaparece_longe() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador._pivot.rotation = Vector3.ZERO # câmera olha para o -Z do mundo (postura conhecida)
	var grupo := Grupo.new()
	grupo.ids = ["goblin", "goblin"]
	grupo.nome_grupo = "teste_longe"
	grupo.position = Vector3(0.0, 0.0, 1000.0) # bem longe e atrás da câmera: fora do frustum
	_arvore().root.add_child(grupo)
	await _arvore().process_frame
	for monstro in grupo._vivos.duplicate():
		monstro.receber_golpe(9999, jogador, false)
	grupo._tempo_desde_morte = 200.0 # relógio acelerado: pula direto para além dos 180 s
	await _arvore().process_frame
	var resultado := grupo._vivos.size() == 2 and grupo._tempo_desde_morte < 0.0
	grupo.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_grupo_nao_reaparece_na_vista() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador._pivot.rotation = Vector3.ZERO
	var grupo := Grupo.new()
	grupo.ids = ["goblin", "goblin"]
	grupo.nome_grupo = "teste_vista"
	grupo.position = Vector3(0.0, 0.0, -1000.0) # bem longe (> 40 m), mas na frente da câmera
	_arvore().root.add_child(grupo)
	await _arvore().process_frame
	for monstro in grupo._vivos.duplicate():
		monstro.receber_golpe(9999, jogador, false)
	grupo._tempo_desde_morte = 200.0
	await _arvore().process_frame
	var resultado := grupo._vivos.size() == 0 and grupo._tempo_desde_morte >= 180.0
	grupo.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_grupo_da_trilha_registra_feito() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var grupo := Grupo.new()
	grupo.ids = ["goblin"]
	grupo.nome_grupo = "trilha"
	grupo.position = Vector3(0.0, 0.0, 1000.0)
	_arvore().root.add_child(grupo)
	await _arvore().process_frame
	var contagem_antes := Jogo.partida.feitos.contar("venceu_grupo", "trilha")
	var nomes_recebidos: Array[String] = []
	grupo.vencido.connect(func(nome: String): nomes_recebidos.append(nome))
	for monstro in grupo._vivos.duplicate():
		monstro.receber_golpe(9999, jogador, false)
	var contagem_depois := Jogo.partida.feitos.contar("venceu_grupo", "trilha")
	var resultado := contagem_depois == contagem_antes + 1 and nomes_recebidos == ["trilha"]
	grupo.queue_free()
	await _destruir(cena["arena"])
	return resultado

# "Saltar deve ser uma defesa que funciona" (achado do autor, 30/12/2026) — o pulo do herói sobe
# 2 m; o bote do coelho pousa à altura do chão, então um herói ainda no ar quando o coelho pousa
# deve escapar ileso.

func test_coelho_salto_erra_se_heroi_pular() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	cena["goblin"].paralisar(99.0) # isola o dano do coelho do goblin padrão da arena (perto demais para ignorar)
	var coelho: Coelho = (load("res://atores/coelho.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(coelho)
	coelho.global_position = jogador.global_position + Vector3(0.0, 0.0, -1.0)
	await _arvore().process_frame
	coelho.estado = "perseguindo"
	await _avancar(0.1) # dentro do alcance (3 m): entra em "preparando"
	var entrou_preparando := coelho.estado == "preparando"
	await _avancar(0.25) # total 0,35 s desde o início da preparação (de 0,5 s)
	jogador.pular()
	var vida_antes := jogador.vida
	await _avancar(0.5) # cobre o resto da preparação (0,5 s) + o voo (0,3 s) do bote
	var resultado := entrou_preparando and jogador.vida == vida_antes
	coelho.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_coelho_morde_heroi_no_chao() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var coelho: Coelho = (load("res://atores/coelho.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(coelho)
	coelho.global_position = jogador.global_position + Vector3(0.0, 0.0, -1.0)
	await _arvore().process_frame
	coelho.estado = "perseguindo"
	var vida_antes := jogador.vida
	await _avancar(0.9) # preparação (0,5 s) + voo (0,3 s), com folga
	var resultado := jogador.vida < vida_antes
	coelho.queue_free()
	await _destruir(cena["arena"])
	return resultado
