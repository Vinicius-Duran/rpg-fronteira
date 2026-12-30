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

func test_heroi_tem_as_animacoes() -> bool:
	var lib: AnimationLibrary = load("res://modelos/animacoes/heroi.res")
	var heroi: Node3D = (load("res://modelos/personagens/heroi.glb") as PackedScene).instantiate()
	var skel: Skeleton3D = heroi.find_children("*", "Skeleton3D", true, false)[0]
	var indice_braco := skel.find_bone("J_Bip_R_UpperArm")
	var rest: Quaternion = skel.get_bone_rest(indice_braco).basis.get_rotation_quaternion()
	var nomes := ["Sword_Idle", "Walk", "Jog_Fwd", "Sprint", "Roll", "Hit_Chest", "Death01", "Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Attack"]
	for nome in nomes:
		if not lib.has_animation(nome):
			return false
		var anim := lib.get_animation(nome)
		var moveu := false
		for t in anim.get_track_count():
			if String(anim.track_get_path(t)).ends_with("R_UpperArm") and anim.get_track_count() > 0:
				var q0: Quaternion = anim.track_get_key_value(t, 0)
				if rest.angle_to(q0) > 0.1:
					moveu = true
		if not moveu:
			return false
	return true

func test_sequencia_de_tres() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0) # o teste olha só para o dano do jogador, não para o goblin revidando
	jogador.alvo = goblin
	var vida_inicial := goblin.vida
	jogador.atacar("leve")
	await _avancar(0.6) # além de "livre" do leve 1 (0,43 s) + o congelamento de impacto (0,06 s)
	var dano1 := vida_inicial - goblin.vida
	jogador.atacar("leve")
	await _avancar(0.7) # além de "livre" do leve 2 (0,53 s) + o congelamento de impacto
	var dano2 := vida_inicial - dano1 - goblin.vida
	jogador.atacar("leve")
	await _avancar(1.15) # além de "livre" do leve 3, contado do início real da animação (0,95 s) + o congelamento
	var dano3 := vida_inicial - dano1 - dano2 - goblin.vida
	var resultado := dano1 == 12 and dano2 == 12 and dano3 == 17 and goblin.vida == 14
	await _destruir(cena["arena"])
	return resultado

func test_um_acerto_por_golpe() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0) # o teste olha só para o dano do jogador, não para o goblin revidando
	jogador.alvo = goblin
	jogador.atacar("leve")
	var vida_antes := goblin.vida
	await _avancar(0.6)
	var vida_depois_do_golpe := goblin.vida
	# A janela de acerto do leve 1 dura só 0,06 s (0,22 a 0,28); se o dano fosse aplicado a cada
	# quadro dentro da janela em vez de uma vez só, a vida cairia bem mais do que um golpe.
	var resultado := (vida_antes - vida_depois_do_golpe) == Combate.dano(jogador.dano_base, jogador.nivel, 1.0)
	await _destruir(cena["arena"])
	return resultado

func test_preparacao_antes_do_dano() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	await _avancar(0.1)
	var entrou_em_preparando := goblin.estado == "preparando"
	var vida_inicial := jogador.vida
	await _avancar(0.3) # ~0,4 s desde que entrou em "preparando"
	var ainda_preparando_aos_04 := goblin.estado == "preparando" and jogador.vida == vida_inicial
	await _avancar(0.3) # bem além dos 0,5 s de preparação do goblin
	var feriu_depois := jogador.vida < vida_inicial
	var resultado := entrou_em_preparando and ainda_preparando_aos_04 and feriu_depois
	await _destruir(cena["arena"])
	return resultado

func test_esquiva_perfeita() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	jogador.energia.atual = 50.0 # longe do teto, para o bônus de +20 aparecer na leitura
	var energia_antes := jogador.energia.atual
	jogador.esquivar(Vector3.FORWARD)
	await _avancar(0.1)
	jogador.receber_golpe(10, goblin)
	# +20 da esquiva perfeita, mais a recarga natural de energia (5/s) nos ~0,1 s decorridos.
	var resultado := jogador.energia.atual >= energia_antes + 20.0 and jogador.energia.atual <= energia_antes + 21.0 and is_equal_approx(goblin.fator_velocidade, 0.3)
	await _avancar(1.1)
	resultado = resultado and is_equal_approx(goblin.fator_velocidade, 1.0)
	await _destruir(cena["arena"])
	return resultado

func test_morto_nao_ataca() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	await _avancar(0.1)
	var contagem: Array[int] = [0]
	goblin.morreu.connect(func(_m): contagem[0] += 1)
	var estava_preparando := goblin.estado == "preparando"
	var vida_jogador := jogador.vida
	goblin.receber_golpe(9999, jogador, false)
	await _avancar(1.0)
	var resultado := estava_preparando and goblin.estado == "morto" and jogador.vida == vida_jogador and contagem[0] == 1
	await _destruir(cena["arena"])
	return resultado

# Guardas de regressão do ciclo 1 (code review do ciclo 0): clarão e congelamento do goblin eram
# chamados por `has_method`, que escondia os dois métodos ausentes; e a mira travava no monstro
# mais próximo do jogador, não no mais perto do centro da tela.

func test_goblin_congela_no_impacto() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0) # isola o golpe do revide do goblin, como nos testes acima
	jogador.alvo = goblin
	jogador.atacar("leve")
	# O golpe acerta por volta de 0,233 s (dentro da janela 0,22 a 0,28); checar logo depois,
	# ainda dentro dos 0,06 s de congelamento — esperar até 0,3 s deixaria o congelamento já ter
	# expirado antes da leitura.
	await _avancar(0.25)
	var resultado := goblin._tempo_congelado > 0.0
	await _destruir(cena["arena"])
	return resultado

func test_goblin_pisca_no_impacto() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0)
	jogador.alvo = goblin
	jogador.atacar("leve")
	await _avancar(0.3)
	var resultado := goblin._tempo_flash > 0.0
	await _destruir(cena["arena"])
	return resultado

func test_travar_mira_prioriza_centro_da_tela() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin_lateral: Monstro = cena["goblin"] # a arena o posiciona 1,5 m ao lado, fora do centro
	var goblin_centro: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(goblin_centro)
	# Bem adiante, no eixo da câmera, mais longe do jogador que o goblin lateral — se a mira ainda
	# escolhesse o mais próximo do jogador, pegaria o lateral, não este.
	goblin_centro.global_position = jogador._camera.global_position - jogador._camera.global_transform.basis.z * 10.0
	await _arvore().process_frame
	jogador._travar_mira()
	var resultado := jogador.alvo == goblin_centro and goblin_lateral.global_position.distance_to(jogador.global_position) < goblin_centro.global_position.distance_to(jogador.global_position)
	goblin_centro.queue_free()
	await _destruir(cena["arena"])
	return resultado

# Guarda de regressão do ciclo 2 (code review do ciclo 1): ao desligar só a colisão na morte, o
# goblin perdia o apoio no chão e a gravidade seguia acumulando em _physics_process, afundando o
# corpo pelo piso para sempre.

func test_goblin_morto_fica_na_altura_do_chao() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	await _avancar(0.1) # garante que o goblin já assentou no chão antes de medir
	var y_morte := goblin.global_position.y
	goblin.receber_golpe(9999, jogador, false)
	await _avancar(1.0)
	var resultado := absf(goblin.global_position.y - y_morte) < 0.05
	await _destruir(cena["arena"])
	return resultado

# Guardas de regressão do ciclo 3 (code review do ciclo 2): o ramo congelado de _physics_process
# não zerava o deslocamento nem pausava a animação; o golpe acertava qualquer alvo travado mesmo
# às costas do jogador, porque _tentar_acertar só checava distância; e o golpe leve acertado não
# repunha energia.

func test_congelamento_nao_desloca_e_pausa_a_animacao() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.estado = "perseguindo"
	goblin.velocity = Vector3(4.2, 0.0, 0.0) # velocidade de perseguição real (dados/monstros.json)
	var posicao_antes := goblin.global_position
	goblin.congelar(0.1)
	jogador.congelar(0.1)
	var pausados := is_equal_approx(goblin._anim.speed_scale, 0.0) and is_equal_approx(jogador._anim.speed_scale, 0.0)
	await _avancar(0.08) # ainda dentro dos 0,1 s de congelamento
	var deslocamento := posicao_antes.distance_to(goblin.global_position)
	await _avancar(0.1) # além dos 0,1 s: já deve ter retomado
	var retomados := is_equal_approx(goblin._anim.speed_scale, 1.0) and is_equal_approx(jogador._anim.speed_scale, 1.0)
	var resultado := pausados and deslocamento < 0.01 and retomados
	await _destruir(cena["arena"])
	return resultado

func test_golpe_de_frente_sem_mira_acerta() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var alvo: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(alvo)
	# Frente real (-Z) de um jogador parado, medida pelos ossos — ver code review ciclo 2, achado
	# 1: o antigo "+Z de um jogador parado" era o lado oposto ao rosto do modelo.
	alvo.global_position = jogador.global_position + _frente_real_heroi(jogador) * 1.5
	await _arvore().process_frame
	alvo.paralisar(99.0)
	var vida_antes := alvo.vida
	jogador.atacar("leve") # jogador.alvo == null: sem mira travada
	await _avancar(0.6)
	var resultado := alvo.vida < vida_antes
	alvo.queue_free()
	await _destruir(cena["arena"])
	return resultado

# Guardas de regressão do ciclo 3 (code review do ciclo 2, achado 1): o rosto do herói e o do
# goblin ficavam no lado oposto ao que a lógica de dano e perseguição assumia — medidos pelos
# ossos reais (olhos/dedos do pé), não pela mesma conta que `no_arco_frontal`/`_no_cone` fazem,
# para não deixar passar um novo erro de sinal na própria fórmula do código.

func _frente_real_heroi(jogador: Jogador) -> Vector3:
	var skel: Skeleton3D = jogador._visual.find_child("Skeleton3D", true, false)
	var cabeca := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("J_Bip_C_Head")).origin
	var olho_e := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("J_Adj_L_FaceEye")).origin
	var olho_d := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("J_Adj_R_FaceEye")).origin
	var frente := (olho_e + olho_d) * 0.5 - cabeca
	frente.y = 0.0
	return frente.normalized()

func _frente_real_goblin(goblin: Monstro) -> Vector3:
	var skel: Skeleton3D = goblin._visual.find_child("Skeleton3D", true, false)
	var pe_e := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("foot.l")).origin
	var pe_d := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("foot.r")).origin
	var dedo_e := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("toes.l")).origin
	var dedo_d := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("toes.r")).origin
	var frente := (dedo_e + dedo_d) * 0.5 - (pe_e + pe_d) * 0.5
	frente.y = 0.0
	return frente.normalized()

func test_rosto_aponta_para_o_alvo_ao_golpear_com_mira_travada() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0)
	# Alvo fora do eixo -Z de descanso, para um sinal invertido não "acertar por acidente".
	goblin.global_position = jogador.global_position + Vector3(1.2, 0.0, -0.8)
	var vida_antes := goblin.vida
	jogador.alvo = goblin
	jogador.atacar("leve")
	await _avancar(0.1) # após a virada para o alvo em _iniciar_golpe, antes da janela de acerto
	var direcao_para_goblin := (goblin.global_position - jogador.global_position).normalized()
	var rosto_aponta := _frente_real_heroi(jogador).dot(direcao_para_goblin) > 0.9
	await _avancar(0.5)
	var acertou := goblin.vida < vida_antes
	await _destruir(cena["arena"])
	return rosto_aponta and acertou

## "Sem mira" já está coberto por `test_golpe_de_frente_sem_mira_acerta` e
## `test_golpe_as_costas_nao_acerta_sem_mira` (acima, ambos corrigidos nesta tarefa para colocar o
## alvo na frente/costas real do modelo, medida pelos ossos, em vez do antigo "+Z"/"-Z" presumido).

func test_goblin_vira_o_rosto_para_o_jogador_ao_perseguir_e_atacar() -> bool:
	var cena := await _preparar() # goblin original, 1,5 m do jogador (dentro do alcance de ataque)
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	await _avancar(0.1) # já perseguiu e entrou em "preparando" (ver test_preparacao_antes_do_dano)
	var direcao_para_jogador := (jogador.global_position - goblin.global_position).normalized()
	var rosto_preparando := _frente_real_goblin(goblin).dot(direcao_para_jogador) > 0.9
	await _avancar(0.6) # além dos 0,5 s de preparação: entra em "atacando"
	var atacando := goblin.estado == "atacando"
	var rosto_atacando := _frente_real_goblin(goblin).dot(direcao_para_jogador) > 0.9
	await _destruir(cena["arena"])
	return rosto_preparando and atacando and rosto_atacando

func test_golpe_as_costas_nao_acerta_sem_mira() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var alvo: Monstro = (load("res://atores/monstro.tscn") as PackedScene).instantiate()
	_arvore().root.add_child(alvo)
	# Costas reais de um jogador parado, medidas pelos ossos — ver code review ciclo 2, achado 1:
	# o antigo "-Z" era, na verdade, o lado do rosto do modelo, não das costas.
	alvo.global_position = jogador.global_position - _frente_real_heroi(jogador) * 1.5
	await _arvore().process_frame
	alvo.paralisar(99.0)
	var vida_antes := alvo.vida
	jogador.atacar("leve") # jogador.alvo == null: sem mira travada
	await _avancar(0.6)
	var resultado := alvo.vida == vida_antes
	alvo.queue_free()
	await _destruir(cena["arena"])
	return resultado

func test_golpe_leve_acertado_repoe_energia() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0)
	jogador.alvo = goblin
	jogador.energia.atual = 50.0
	var energia_antes := jogador.energia.atual
	jogador.atacar("leve")
	await _avancar(0.6)
	# +4 do golpe leve acertado, mais a recarga natural de energia (5/s, no máximo uns 0,6 s).
	var resultado := jogador.energia.atual >= energia_antes + 4.0 and jogador.energia.atual <= energia_antes + 7.0
	await _destruir(cena["arena"])
	return resultado

func test_golpe_pesado_acertado_nao_repoe_energia_extra() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.paralisar(99.0)
	jogador.alvo = goblin
	jogador.energia.atual = 50.0
	var energia_antes := jogador.energia.atual
	jogador.atacar("pesado")
	await _avancar(1.1)
	# Sem o bônus de +4 do leve: só a recarga natural de energia (5/s, no máximo uns 1,1 s).
	var resultado := jogador.energia.atual >= energia_antes and jogador.energia.atual <= energia_antes + 5.5
	await _destruir(cena["arena"])
	return resultado

# Guarda de regressão da issue 5 (observação do code review da issue 4, ciclo 3): um goblin que
# morre enquanto ainda está congelado por um golpe anterior ficava com Death_A pausada para
# sempre, porque receber_golpe() desligava a física sem restaurar o speed_scale — e, desligada a
# física, _physics_process nunca mais rodaria para corrigir isso sozinho.

func test_morte_durante_congelamento_nao_trava_a_animacao() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena["jogador"]
	var goblin: Monstro = cena["goblin"]
	goblin.congelar(0.1)
	goblin.receber_golpe(9999, jogador, false)
	var resultado := goblin.estado == "morto" and is_equal_approx(goblin._anim.speed_scale, 1.0) and goblin._tempo_congelado == 0.0
	await _avancar(0.2) # além dos 0,1 s de congelamento que a morte não deveria mais estar segurando
	resultado = resultado and is_equal_approx(goblin._anim.speed_scale, 1.0)
	await _destruir(cena["arena"])
	return resultado
