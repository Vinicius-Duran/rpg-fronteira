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

# Guarda de regressão (code review do ciclo 1, achado 3): um monstro que acabou de desistir (mais de DESISTENCIA m da própria origem) e ainda tinha o jogador
# perto voltava a perseguir no quadro seguinte, caía de novo em "desistiu" por não ter se movido, e
# oscilava "parado"/"perseguindo" a cada quadro sem nunca se mover de fato. A primeira correção
# (um corte que simplesmente não fazia nada além de DESISTENCIA) trocou a oscilação por uma
# estátua — o monstro nunca mais se movia nem reconsiderava o jogador. O certo é andar de volta à
# origem (estado "voltando") e só então voltar a notar o jogador, sem oscilar no caminho.

func test_monstro_volta_a_origem_em_vez_de_virar_estatua() -> bool:
	var cena := await _preparar()
	var goblin: Monstro = cena["goblin"]
	var jogador: Jogador = cena["jogador"]
	# Diagonal oposta da arena (~22,6 m, > DESISTENCIA) em vez de "25 m reto para fora do mapa": a
	# malha de navegação só cobre a arena (±9,5), e um monstro nunca está de verdade fora dela.
	goblin._origem = Vector3(-8.0, 0.0, -8.0)
	goblin.global_position = Vector3(8.0, 0.0, 8.0)
	# Perto, não colado: as duas CharacterBody3D exatamente no mesmo ponto geram sobreposição total,
	# e o motor de física resolve isso empurrando uma delas para cima sem fim a cada quadro.
	jogador.global_position = goblin.global_position + Vector3(1.0, 0.0, 0.0)
	goblin.estado = "parado"
	# Espera em loop em vez de contar quadros fixos: quantos ticks de física cabem entre dois
	# "await physics_frame" varia de execução para execução (às vezes mais de um), e contar um
	# número fixo de quadros é frágil — já travou o teste tanto de menos quanto de mais.
	var entrou_voltando := false
	for i in 10:
		await _arvore().physics_frame
		if goblin.estado == "voltando":
			entrou_voltando = true
			break
	var distancia_inicial := goblin.global_position.distance_to(goblin._origem)
	await _avancar(1.0) # a 4,2 m/s (velocidade do goblin), anda uns 4 m nesse 1 s
	var andou_de_volta := goblin.global_position.distance_to(goblin._origem) < distancia_inicial - 2.0
	var nao_oscilou := goblin.estado == "voltando" # ainda longe: não pode ter virado "perseguindo"
	# Chegada: pula direto para perto da origem (em vez de esperar o resto da volta) e confirma que
	# só aí o goblin volta a notar o jogador, que segue perto dele. "voltando" só leva a "parado", e
	# só "parado" leva a "perseguindo" de novo — ver "perseguindo" aqui já garante que passou por lá.
	goblin.global_position = goblin._origem + Vector3(0.0, 0.0, Monstro.DISTANCIA_CHEGADA * 0.5)
	jogador.global_position = goblin.global_position + Vector3(1.0, 0.0, 0.0)
	var notou_jogador_de_volta := false
	for i in 10:
		await _arvore().physics_frame
		if goblin.estado == "perseguindo":
			notou_jogador_de_volta = true
			break
	var resultado := entrou_voltando and andou_de_volta and nao_oscilou and notou_jogador_de_volta
	await _destruir(cena["arena"])
	return resultado

func test_monstro_dorme_longe_e_acorda_sem_perseguir_direto() -> bool:
	# Code review do ciclo 1 (item 9): monstro parado e sem o jogador perto suspende a animação
	# (DISTANCIA_SONO, monstro.gd::_processar_parado) em vez de recalcular o esqueleto à toa.
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.estado = "parado"
	var base := goblin.global_position
	jogador.global_position = base + Vector3(Monstro.DISTANCIA_SONO + 5.0, 0.0, 0.0)
	await _avancar(Monstro.TEMPO_ATE_DORMIR + 0.3)
	var dormiu := not goblin._anim.active and goblin.estado == "parado"
	jogador.global_position = base + Vector3(18.0, 0.0, 0.0) # acorda (< 25 m), mas ainda fora da percepção (12 m)
	await _avancar(0.1)
	var acordou_sem_perseguir := goblin._anim.active and goblin.estado == "parado"
	jogador.global_position = base + Vector3(10.0, 0.0, 0.0) # dentro da percepção agora
	await _avancar(0.1)
	var passou_a_perseguir := goblin.estado == "perseguindo"
	# O sono só existe dentro de _processar_parado; "voltando" tem seu próprio ramo no match de
	# _physics_process e nunca passa por ali, então o retorno à origem não pode travar mesmo com o
	# jogador longe o bastante para dormir.
	goblin.estado = "voltando"
	# Deslocamento pequeno e dentro da malha de navegação da arena (±9,5 m, ver comentário em
	# test_monstro_volta_a_origem_em_vez_de_virar_estatua): um alvo fora dela deixaria o
	# NavigationAgent3D sem caminho, e o teste mediria a malha, não o sono.
	goblin._origem = goblin.global_position + Vector3(-3.0, 0.0, 0.0)
	jogador.global_position = goblin.global_position + Vector3(Monstro.DISTANCIA_SONO + 5.0, 0.0, 0.0)
	var distancia_antes := goblin.global_position.distance_to(goblin._origem)
	await _avancar(0.5)
	var voltando_anda := goblin.global_position.distance_to(goblin._origem) < distancia_antes - 0.5
	var resultado := dormiu and acordou_sem_perseguir and passou_a_perseguir and voltando_anda
	await _destruir(cena["arena"])
	return resultado

func _dormiu_na_pose_de_idle(goblin: Monstro) -> bool:
	return not goblin._anim.active and goblin._anim.current_animation == "Idle" \
		and goblin._anim.current_animation_position >= Monstro.TEMPO_ATE_DORMIR

func test_quem_volta_a_origem_so_dorme_em_idle() -> bool:
	# Chegava correndo, virava "parado" e congelava no meio da passada, à vista até 80 m.
	var cena := await _preparar()
	var goblin: Monstro = cena["goblin"]
	cena["jogador"].global_position = goblin.global_position + Vector3(Monstro.DISTANCIA_SONO + 15.0, 0.0, 0.0)
	goblin._origem = goblin.global_position + Vector3(-3.0, 0.0, 0.0)
	goblin.estado = "voltando"
	await _avancar(0.2)
	var correu := goblin._anim.current_animation == "Running_A"
	var acordado_ao_chegar := false
	for i in 300:
		await _arvore().physics_frame
		if goblin.estado == "parado":
			acordado_ao_chegar = goblin._anim.active
			break
	await _avancar(Monstro.TEMPO_ATE_DORMIR + 0.3)
	var ok := correu and acordado_ao_chegar and _dormiu_na_pose_de_idle(goblin)
	await _destruir(cena["arena"])
	return ok

func test_quem_nasce_longe_so_dorme_depois_da_primeira_pose() -> bool:
	var cena := await _preparar()
	cena["goblin"].free()
	cena["jogador"].set_physics_process(false)
	cena["jogador"].global_position = Vector3(0.0, 0.0, Monstro.DISTANCIA_SONO + 15.0)
	var goblin: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(goblin)
	var esqueleto: Skeleton3D = goblin._visual.find_child("Skeleton3D", true, false)
	var osso := esqueleto.find_bone("upperarm.l")
	var de_fabrica := esqueleto.get_bone_rest(osso).basis.get_rotation_quaternion()
	await _avancar(Monstro.TEMPO_ATE_DORMIR + 0.5)
	var saiu_da_pose_de_fabrica := esqueleto.get_bone_pose_rotation(osso).angle_to(de_fabrica) > 0.1
	var ok := _dormiu_na_pose_de_idle(goblin) and saiu_da_pose_de_fabrica
	goblin.free()
	await _destruir(cena["arena"])
	return ok

func test_golpe_de_longe_acorda_a_animacao() -> bool:
	# Dormindo, o esqueleto inteiro para junto com a animação; morto por uma habilidade a mais de 25 m,
	# o goblin tem de cair em vez de continuar de pé.
	var cena := await _preparar()
	var goblin: Monstro = cena["goblin"]
	goblin.estado = "parado"
	cena["jogador"].global_position = goblin.global_position + Vector3(Monstro.DISTANCIA_SONO + 5.0, 0.0, 0.0)
	await _avancar(Monstro.TEMPO_ATE_DORMIR + 0.3)
	var esqueleto := goblin._visual.find_child("Skeleton3D", true, false)
	var dormiu := not goblin._anim.active and not esqueleto.can_process()
	goblin.receber_golpe(goblin.vida, cena["jogador"], true)
	await _avancar(0.1)
	var caiu := goblin._anim.active and esqueleto.can_process() and goblin._anim.current_animation == "Death_A"
	await _destruir(cena["arena"])
	return dormiu and caiu

func test_bruto_nao_e_interrompido() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	cena["goblin"].free() # solto, ele às vezes acertava o herói e cancelava o golpe antes do impacto
	var bruto: Monstro = (load("res://atores/bruto.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(bruto)
	bruto.global_position = jogador.global_position + Vector3(0.0, 0.0, -2.0)
	await _arvore().process_frame
	bruto.estado = "atacando" # simula estar no meio do ataque, igual a quando está preparando/atacando de verdade
	bruto._tempo_estado = 0.0
	var vida_antes := bruto.vida
	jogador.alvo = bruto
	jogador.atacar("pesado") # pesado = interrompe=true (ver jogador.gd:_tentar_acertar)
	for i in 60: # até o golpe acertar; 1 s é folga de sobra
		await _arvore().physics_frame
		if bruto.vida < vida_antes:
			break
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
	var alguem_atacou := false # code review ciclo 1, achado 4: sem isto, o teste passava mesmo que ninguém jamais atacasse
	for i in ceili(3.0 * Engine.physics_ticks_per_second):
		await _arvore().physics_frame
		var ocupados := 0
		for g in goblins:
			if g.estado in ["preparando", "atacando"]:
				ocupados += 1
			if g.estado == "atacando":
				alguem_atacou = true
		if ocupados > 2:
			nunca_passou_de_dois = false
	var resultado := nunca_passou_de_dois and alguem_atacou
	for g in goblins:
		g.queue_free()
	await _destruir(cena["arena"])
	return resultado

# Code review ciclo 1, achado 4: quem não tinha vaga ficava parado em Idle na borda do próprio
# alcance — amontoando quem chegasse do mesmo lado em vez de cercar. Os 4 nascem colados no mesmo
# ângulo (+X) de propósito.
func test_quatro_do_mesmo_lado_se_espalham_e_todos_atacam() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	# O goblin padrão da arena nasce em (1,5; 0; 5) — bem no caminho reto de quem se aproxima pelo
	# mesmo eixo X usado abaixo. Paralisar só congela o estado dele, não o colisor: sem removê-lo,
	# ele bloqueia fisicamente os 4 goblins do teste antes de chegarem perto do jogador.
	cena["goblin"].queue_free()
	await _arvore().process_frame
	var goblins: Array[Monstro] = []
	for i in 4:
		var goblin: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
		_arvore().root.add_child(goblin)
		goblin.global_position = jogador.global_position + Vector3(3.0 + i * 0.5, 0.0, 0.0)
		goblins.append(goblin)
	await _arvore().process_frame
	jogador.vida = 9999 # 8 s com até 2 atacando ao mesmo tempo passariam da vida normal
	var ja_atacou := {}
	for i in ceili(8.0 * Engine.physics_ticks_per_second):
		await _arvore().physics_frame
		for g in goblins:
			if g.estado == "atacando":
				ja_atacou[g] = true
	var todos_atacaram := ja_atacou.size() == 4
	var sem_sobreposicao := true # "ângulos diferentes, sem empilhar": nenhum par termina colado
	for a in goblins:
		for b in goblins:
			if a != b and a.global_position.distance_to(b.global_position) < 1.0:
				sem_sobreposicao = false
	var resultado := todos_atacaram and sem_sobreposicao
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
	# > 40 m (DISTANCIA_REAPARECER) mas < 80 m (jogador.gd::DISTANCIA_MAXIMA_VISAO, Tarefa 10): a
	# câmera ainda precisa "ver" este ponto para o teste isolar a condição de visão.
	grupo.position = Vector3(0.0, 0.0, -42.0)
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

# Code review ciclo 1, achado 5: _venceu_uma_vez travava o registro do feito (e o sinal "vencido")
# depois da primeira vitória — uma missão que peça mais de uma "venceu_grupo" nunca completaria.
func test_grupo_registra_feito_a_cada_vitoria_apos_reaparecer() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador._pivot.rotation = Vector3.ZERO # fora do frustum, como em test_grupo_reaparece_longe
	var grupo := Grupo.new()
	grupo.ids = ["goblin"]
	grupo.nome_grupo = "trilha"
	grupo.position = Vector3(0.0, 0.0, 1000.0)
	_arvore().root.add_child(grupo)
	await _arvore().process_frame
	for monstro in grupo._vivos.duplicate():
		monstro.receber_golpe(9999, jogador, false)
	var contagem_apos_primeira := Jogo.partida.feitos.contar("venceu_grupo", "trilha")
	grupo._tempo_desde_morte = 200.0 # pula os 180 s de espera do reaparecimento
	await _arvore().process_frame
	var reapareceu := grupo._vivos.size() == 1
	for monstro in grupo._vivos.duplicate():
		monstro.receber_golpe(9999, jogador, false)
	var contagem_apos_segunda := Jogo.partida.feitos.contar("venceu_grupo", "trilha")
	var resultado := reapareceu and contagem_apos_primeira == 1 and contagem_apos_segunda == 2
	grupo.queue_free()
	await _destruir(cena["arena"])
	return resultado

# Code review ciclo 1, achado 7: _pode_reaparecer() só conferia a posição do próprio Grupo (onde
# ele nasceu), não a de cada membro — um corpo que perseguiu o jogador para longe da formação antes
# de morrer podia ficar bem na frente dele, e mesmo assim o grupo "reaparecia" (removendo esse
# corpo à vista) só porque o centro da formação estava longe e fora da câmera.
func test_grupo_nao_reaparece_se_membro_longe_do_centro_estiver_na_vista() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador._pivot.rotation = Vector3.ZERO # câmera olha para o -Z do mundo
	var grupo := Grupo.new()
	grupo.ids = ["goblin", "goblin"]
	grupo.nome_grupo = "teste_membro_afastado"
	grupo.position = Vector3(0.0, 0.0, 1000.0) # centro do Grupo: longe e fora do frustum
	_arvore().root.add_child(grupo)
	await _arvore().process_frame
	var membros := grupo._vivos.duplicate()
	membros[0].global_position = jogador.global_position + Vector3(0.0, 0.0, -2.0) # na frente da câmera
	for monstro in membros:
		monstro.receber_golpe(9999, jogador, false)
	grupo._tempo_desde_morte = 200.0
	await _arvore().process_frame
	var resultado := grupo._vivos.size() == 0 and grupo._tempo_desde_morte >= 180.0
	grupo.queue_free()
	await _destruir(cena["arena"])
	return resultado

# "Saltar deve ser uma defesa que funciona" — o pulo do herói sobe 2 m; o bote do coelho pousa à
# altura do chão, então um herói ainda no ar quando o coelho pousa deve escapar ileso. Testado a
# partir do alcance real de uso (3 m), não de 1 m (code review ciclo 1, achado 6d) — e o pouso
# agora é decidido por contato real com o chão, não por um tempo fixo (achado 6c), então a janela
# de voo usada aqui é a real (~0,51 s sob a gravidade do projeto), não os 0,3 s antigos.

func test_coelho_salto_erra_se_heroi_pular() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	cena["goblin"].paralisar(99.0) # isola o dano do coelho do goblin padrão da arena (perto demais para ignorar)
	var coelho: Coelho = (load("res://atores/coelho.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(coelho)
	coelho.global_position = jogador.global_position + Vector3(0.0, 0.0, -3.0) # alcance real do bote
	await _arvore().process_frame
	coelho.estado = "perseguindo"
	# Dois quadros de assentamento (mesma folga usada no teste do goblin que volta à origem): o 1º
	# só roda a transição forçada acima; o 2º é quando "já dentro do alcance, entra em preparando"
	# fica visível para este coroutine.
	await _arvore().physics_frame
	await _arvore().physics_frame
	var entrou_preparando := coelho.estado == "preparando"
	await _avancar(0.52) # cobre a preparação inteira (0,5 s, com folga para o acúmulo de ponto flutuante): o bote decola agora
	jogador.pular()
	var vida_antes := jogador.vida
	await _avancar(0.8) # cobre o voo real (~0,51 s) com folga, até o pouso
	var resultado := entrou_preparando and jogador.vida == vida_antes
	coelho.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_coelho_morde_heroi_parado_a_3m() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	cena["goblin"].paralisar(99.0)
	var coelho: Coelho = (load("res://atores/coelho.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(coelho)
	coelho.global_position = jogador.global_position + Vector3(0.0, 0.0, -3.0) # alcance real do bote
	await _arvore().process_frame
	coelho.estado = "perseguindo"
	var vida_antes := jogador.vida
	await _avancar(1.2) # preparação (0,5 s) + voo real (~0,51 s), com folga
	var resultado := jogador.vida < vida_antes
	coelho.queue_free()
	await _destruir(cena["arena"])
	return resultado

# Code review ciclo 1, achado 6d: a direção e a velocidade do bote são decididas uma única vez, ao
# saltar — ele não persegue no ar. Um passo para o lado durante o voo (mirado antes do passo) tem
# que escapar, mesmo que o bote continuasse voando na direção antiga.
func test_coelho_salto_erra_se_heroi_sair_de_lado() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	cena["goblin"].paralisar(99.0)
	var coelho: Coelho = (load("res://atores/coelho.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(coelho)
	coelho.global_position = jogador.global_position + Vector3(0.0, 0.0, -3.0)
	await _arvore().process_frame
	coelho.estado = "perseguindo"
	await _arvore().physics_frame
	await _avancar(0.52) # cobre a preparação inteira: o bote decola, mirado na posição atual do jogador
	await _avancar(0.2) # meio do voo real (~0,51 s)
	jogador.global_position += Vector3(2.5, 0.0, 0.0) # passo para o lado, fora da mira já travada
	var vida_antes := jogador.vida
	await _avancar(0.6) # cobre o resto do voo e o pouso
	var resultado := jogador.vida == vida_antes
	coelho.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_grupo_nao_reaparece_se_a_formacao_estiver_na_vista() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador._pivot.rotation = Vector3.ZERO # câmera olha para o -Z do mundo
	var grupo := Grupo.new()
	grupo.ids = ["goblin"]
	grupo.nome_grupo = "teste_formacao"
	# Mesma faixa (> 40 m e < 50 m) da nota acima, por igual razão.
	grupo.position = Vector3(0.0, 0.0, -42.0)
	_arvore().root.add_child(grupo)
	await _arvore().process_frame
	var goblin: Monstro = grupo._vivos[0]
	goblin.receber_golpe(9999, jogador, false)
	goblin.global_position = Vector3(0.0, 0.0, 1000.0) # corpo longe e atrás da câmera
	var resultado := not grupo._pode_reaparecer()
	grupo.position = Vector3(0.0, 0.0, 1000.0)
	goblin.global_position = Vector3(0.0, 0.0, 1000.0)
	resultado = resultado and grupo._pode_reaparecer()
	grupo.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_coelho_morto_no_ar_cai_no_chao_de_qualquer_altura() -> bool:
	var cena := await _preparar()
	var plataforma := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(4.0, 1.0, 4.0)
	plataforma.add_child(forma)
	plataforma.position = Vector3(-6.0, 2.5, -6.0) # topo em y = 3
	cena["arena"].add_child(plataforma)
	var coelho: Coelho = (load("res://atores/coelho.tscn") as PackedScene).instantiate()
	coelho.position = Vector3(-6.0, 4.0, -6.0)
	cena["arena"].add_child(coelho)
	await _arvore().physics_frame
	await _arvore().physics_frame
	coelho._corpo.scale = Vector3(1.2, 0.65, 1.2)
	coelho.estado = "preparando"
	coelho.receber_golpe(9999, cena["jogador"], false)
	var resultado := absf(coelho.global_position.y - 3.0) < 0.05 and coelho._corpo.scale == Vector3.ONE
	await _destruir(cena["arena"])
	return resultado

# Code review do ciclo 0: com o jogador parado na origem, o bruto corria no lugar sem nunca lutar.
func test_bruto_voltando_luta_com_quem_esta_na_origem() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	cena["goblin"].queue_free()
	var bruto: Monstro = (load("res://atores/bruto.tscn") as PackedScene).instantiate()
	bruto.position = jogador.global_position + Vector3(0.0, 0.0, -5.0)
	cena["arena"].add_child(bruto)
	bruto._origem = jogador.global_position
	bruto.estado = "voltando"
	var vida_antes := jogador.vida
	for i in 360:
		await _arvore().physics_frame
		if jogador.vida < vida_antes:
			break
	var resultado := jogador.vida < vida_antes
	await _destruir(cena["arena"])
	return resultado

func test_bruto_golpeado_na_volta_revida() -> bool:
	var cena := await _preparar()
	var bruto: Monstro = (load("res://atores/bruto.tscn") as PackedScene).instantiate()
	bruto.position = Vector3(8.0, 0.0, 0.0)
	cena["arena"].add_child(bruto)
	bruto._origem = Vector3(-8.0, 0.0, 0.0) # a 16 m: dentro do território dele
	bruto.estado = "voltando"
	bruto.receber_golpe(1, cena["jogador"], false)
	var resultado := bruto.estado == "perseguindo"
	await _destruir(cena["arena"])
	return resultado

# Quem dorme no chão pula o tique inteiro (Monstro._dormindo): nada pode ficar pendurado no ar,
# insensível a um empurrão ou surdo ao herói por causa disso.
func test_monstro_dormindo_ainda_cai_e_empurrado_se_move_e_percebe() -> bool:
	var cena := await _preparar()
	var goblin: Monstro = cena["goblin"]
	var jogador: Jogador = cena["jogador"]
	jogador.set_physics_process(false)
	jogador.global_position = Vector3(0.0, 0.0, Monstro.DISTANCIA_SONO + 15.0)
	goblin.global_position = Vector3(0.0, 3.0, 0.0)
	goblin.estado = "parado"
	await _avancar(0.2)
	var caindo := goblin.global_position.y
	await _avancar(1.5)
	var pousou := caindo > 0.5 and caindo < 3.0 and absf(goblin.global_position.y) < 0.1 and goblin._dormindo()
	goblin.velocity.x = 1.0 # um tique simulado de quem está parado zeraria isto
	await _avancar(0.1)
	var pulou_a_fisica := goblin.velocity.x == 1.0
	goblin.erguer(2.0)
	await _avancar(0.3)
	var subiu := goblin.global_position.y > 1.0
	await _avancar(1.5)
	var voltou_ao_chao := absf(goblin.global_position.y) < 0.1 and goblin._dormindo()
	var antes := goblin.global_position
	goblin.empurrar(Vector3(6.0, 0.0, 0.0))
	await _avancar(1.0)
	var andou := goblin.global_position.x - antes.x > 0.3
	jogador.global_position = goblin.global_position + Vector3(0.0, 0.0, Monstro.PERCEPCAO - 2.0)
	await _avancar(0.1)
	var percebeu := goblin.estado == "perseguindo"
	await _destruir(cena["arena"])
	return pousou and pulou_a_fisica and subiu and voltou_ao_chao and andou and percebeu

# Oito acordando juntos calculavam oito rotas no mesmo tique (mais de 8 ms na mata).
func test_monstros_que_acordam_juntos_calculam_uma_rota_por_tique() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	jogador.set_physics_process(false)
	jogador.global_position = Vector3(1.0, 0.0, 0.0)
	var monstros: Array[Monstro] = [cena["goblin"]]
	for i in 7:
		monstros.append(load("res://atores/monstro.tscn").instantiate())
		cena["arena"].add_child(monstros[-1])
	for i in 8:
		monstros[i].global_position = Vector3(sin(TAU * i / 8.0), 0.0, cos(TAU * i / 8.0)) * 8.0
		monstros[i]._origem = monstros[i].global_position
		monstros[i].estado = "parado"
		monstros[i]._vez_na_fila = 1 # reserva perdida (paralisado antes de usá-la) não fura a fila
	var inicio := Engine.get_physics_frames()
	var rotas := {} # tique -> quem calculou rota nele
	for i in 60:
		await _arvore().physics_frame
		for monstro in monstros:
			if monstro._quadro_da_rota > 0: # tique da última rota + 15
				rotas.get_or_add(monstro._quadro_da_rota - 15, {})[monstro] = true
	var uma_por_tique: bool = rotas.values().all(func(quem: Dictionary) -> bool: return quem.size() == 1)
	var atendidos := {}
	for tique: int in rotas:
		if tique - inicio <= 10:
			atendidos.merge(rotas[tique])
	var andaram := monstros.all(func(m: Monstro) -> bool: return m.global_position.distance_to(m._origem) > 0.5)
	await _destruir(cena["arena"])
	return uma_por_tique and atendidos.size() == 8 and andaram
