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

# Mede o rosto real do herói pelos ossos (cabeça e os dois olhos), não pela conta que o próprio
# código faz em `no_arco_frontal`/`direcao_frente` — code review ciclo 2, achado 1: o código
# assumia heroi.glb olhando para +Z local, mas a medição dos ossos mostra -Z (olhos mais negativos
# em Z que a cabeça; confirmado também pelos ossos dos dedos do pé, mais negativos que o
# tornozelo). Um teste que reusasse `direcao_frente()` não pegaria um erro de sinal na própria
# fórmula do código.
func _frente_real_heroi(jogador: Jogador) -> Vector3:
	var skel: Skeleton3D = jogador._visual.find_child("Skeleton3D", true, false)
	var cabeca := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("J_Bip_C_Head")).origin
	var olho_e := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("J_Adj_L_FaceEye")).origin
	var olho_d := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("J_Adj_R_FaceEye")).origin
	var frente := (olho_e + olho_d) * 0.5 - cabeca
	frente.y = 0.0
	return frente.normalized()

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
	# Medido pelos ossos reais (cabeça/olhos), não por `_visual.basis.z` — ver code review ciclo 2,
	# achado 1: o herói andava de costas apesar de `basis.z` "bater" com a direção de movimento,
	# porque o rosto do modelo fica no eixo oposto ao que o código assumia.
	var vira_para_frente := _frente_real_heroi(jogador).dot(Vector3.FORWARD) > 0.9
	await _destruir(jogador)
	return vira_para_frente

func test_velocidade_horizontal_constante_com_camera_inclinada() -> bool:
	var jogador := await _preparar()
	jogador._pivot.rotation.x = Jogador.INCLINACAO_MAXIMA
	Input.action_press("frente")
	await _avancar(0.2)
	var andando := is_equal_approx(Vector2(jogador.velocity.x, jogador.velocity.z).length(), Jogador.VELOCIDADE_ANDAR)
	Input.action_press("correr")
	await _avancar(0.2)
	var correndo := is_equal_approx(Vector2(jogador.velocity.x, jogador.velocity.z).length(), Jogador.VELOCIDADE_CORRER)
	Input.action_release("frente")
	Input.action_release("correr")
	await _destruir(jogador)
	return andando and correndo


func _pressionar(acao: String) -> void:
	for apertado in [true, false]:
		var evento := InputEventAction.new()
		evento.action = acao
		evento.pressed = apertado
		_arvore().root.push_input(evento)

func test_teclas_de_pulo_e_esquiva() -> bool:
	var espaco := InputEventKey.new()
	espaco.physical_keycode = KEY_SPACE
	var ctrl := InputEventKey.new()
	ctrl.physical_keycode = KEY_CTRL
	return espaco.is_action("pular") and not espaco.is_action("esquiva") and ctrl.is_action("esquiva")

func test_pulo_sobe_e_volta_ao_chao() -> bool:
	var jogador := await _preparar()
	(_arvore().get_first_node_in_group("monstros") as Monstro).paralisar(10.0)
	await _avancar(0.1)
	_pressionar("pular")
	var altura := 0.0
	for i in 30:
		await _arvore().physics_frame
		altura = maxf(altura, jogador.global_position.y)
	var no_ar := not jogador.is_on_floor() and not jogador.pular()
	await _avancar(0.6)
	var resultado := altura > 1.8 and altura < 2.2 and no_ar and jogador.is_on_floor()
	await _destruir(jogador)
	return resultado

func test_golpe_no_ar_mantem_o_embalo() -> bool:
	var jogador := await _preparar()
	await _avancar(0.1)
	Input.action_press("frente")
	await _avancar(0.15)
	jogador.pular()
	await _avancar(0.1)
	Input.action_release("frente")
	jogador.atacar("leve")
	var antes := jogador.global_position
	await _avancar(0.2)
	var andou := antes.distance_to(Vector3(jogador.global_position.x, antes.y, jogador.global_position.z))
	var resultado := jogador.estado == "atacando" and andou > 0.5
	await _destruir(jogador)
	return resultado

func test_pulo_tira_do_alcance_do_goblin() -> bool:
	var jogador := await _preparar()
	var goblin := _arvore().get_first_node_in_group("monstros") as Monstro
	await _avancar(0.1)
	var limite := 200
	while goblin.estado != "preparando" and limite > 0:
		await _arvore().physics_frame
		limite -= 1
	# A preparação dura 0,5 s e o pulo fica mais alto 0,45 s depois da tecla.
	jogador.pular()
	await _avancar(0.6)
	var resultado := limite > 0 and goblin.estado == "atacando" and jogador.vida == jogador.vida_maxima
	await _destruir(jogador)
	return resultado

func test_dano_pisca_a_tela_e_cura_nao() -> bool:
	var jogador := await _preparar()
	(_arvore().get_first_node_in_group("monstros") as Monstro).paralisar(10.0)
	var hud := jogador.get_parent().get_node("HUD") as HUD
	jogador.receber_golpe(10, null)
	await _avancar(0.05)
	var piscou: float = hud._aviso_dano.get_shader_parameter("forca")
	await _avancar(0.7)
	jogador.vida += 5
	jogador.vida_mudou.emit(jogador.vida, jogador.vida_maxima)
	await _avancar(0.05)
	var apagado: float = hud._aviso_dano.get_shader_parameter("forca")
	await _destruir(jogador)
	return piscou > 0.5 and apagado == 0.0

func test_esquiva_so_no_chao() -> bool:
	var jogador := await _preparar()
	(_arvore().get_first_node_in_group("monstros") as Monstro).paralisar(10.0)
	await _avancar(0.1)
	jogador.pular()
	await _avancar(0.2)
	var no_ar := jogador.esquivar(Vector3.FORWARD)
	var folego_intacto := jogador.folego.atual == jogador.folego.maximo
	await _avancar(1.0)
	var resultado := not no_ar and folego_intacto and jogador.esquivar(Vector3.FORWARD)
	await _destruir(jogador)
	return resultado

# Guarda da Tarefa 7 (ciclo 1): matar precisa dar ouro e registrar o feito "matou" em
# Jogo.partida, sem entregar missão sozinho (isso é do quadro de missões, issue 12) e sem chamar
# Jogo.salvar() fora de subir de nível — 20 de xp do goblin fica longe dos 50 do próximo nível. A
# arena roda com Jogo.espaco == 0 (treino, nunca grava em disco — ver Jogador._ready()), então
# mesmo que o gatilho disparasse aqui, nenhum save de verdade seria tocado.
func test_abate_registra_ouro_e_feito_matou() -> bool:
	var jogador := await _preparar()
	var goblin := _arvore().get_first_node_in_group("monstros") as Monstro
	goblin.paralisar(99.0)
	goblin.vida = 1
	jogador.alvo = goblin
	var ouro_antes: int = Jogo.partida.inventario.ouro
	var abates_antes := Jogo.partida.feitos.contar("matou", "goblin")
	jogador.atacar("leve")
	await _avancar(0.6)
	var resultado := goblin.estado == "morto" and Jogo.partida.inventario.ouro == ouro_antes + 6 and Jogo.partida.feitos.contar("matou", "goblin") == abates_antes + 1
	await _destruir(jogador)
	return resultado

# Guarda da Tarefa 7 (ciclo 1), achado 3: 3 goblins de 20 xp (60 contra os 50 do nível 2) sobem de
# nível e precisam atualizar nivel/vida_maxima/dano_base no jogador — sem isto, o dano e a vida
# esperados num combate passariam a depender de o jogador já ter subido de nível antes.
func test_abate_sobe_de_nivel_e_atualiza_jogador() -> bool:
	var jogador := await _preparar()
	var goblin := _arvore().get_first_node_in_group("monstros") as Monstro
	goblin.paralisar(99.0)
	jogador.alvo = goblin
	for i in 3:
		goblin.vida = 1
		goblin.estado = "parado"
		jogador.atacar("leve")
		await _avancar(0.6)
	var resultado := jogador.nivel == 2 and jogador.vida_maxima == Progressao.vida_max(2) and jogador.dano_base == 12
	await _destruir(jogador)
	return resultado

# Guarda da Tarefa 7 (ciclo 1), achado 3: a arena usa Jogo.espaco == 0 (treino) e Jogo.salvar()
# tem que recusar gravar nesse espaço, sem tocar em disco algum.
func test_espaco_zero_nao_grava_em_disco() -> bool:
	Jogo.nova(0)
	var caminho := "user://espaco_0.json"
	var gravou := Jogo.salvar()
	return not gravou and not FileAccess.file_exists(caminho)

## Sem ferramentas/juntar_superficies.gd na importação, o cabelo volta a ser 114 desenhos por passada.
func test_modelo_do_heroi_importado_com_superficies_juntas() -> bool:
	var heroi: Node = (load("res://modelos/personagens/heroi.glb") as PackedScene).instantiate()
	var ok := true
	for esperado in [["Hair001", 1, 0], ["Body", 4, 0], ["Face", 10, 39]]: # malha, superfícies, expressões
		var no := heroi.find_child(esperado[0], true, false) as MeshInstance3D
		var malha := no.mesh as ArrayMesh
		ok = ok and no.skin != null and no.get_node_or_null(no.skeleton) is Skeleton3D
		ok = ok and malha.get_surface_count() == esperado[1] and malha.get_blend_shape_count() == esperado[2]
		for i in malha.get_surface_count():
			var partes := malha.surface_get_arrays(i)
			var vertices: int = partes[Mesh.ARRAY_VERTEX].size()
			ok = ok and malha.surface_get_material(i) != null and vertices > 0
			ok = ok and partes[Mesh.ARRAY_BONES] != null and partes[Mesh.ARRAY_BONES].size() >= vertices * 4
			ok = ok and partes[Mesh.ARRAY_WEIGHTS] != null and partes[Mesh.ARRAY_WEIGHTS].size() >= vertices * 4
	heroi.free()
	return ok

func _corpo_do_heroi(jogador: Jogador) -> Array[Node]:
	return jogador._visual.find_children("*", "MeshInstance3D", true, false).filter(
		func(m: MeshInstance3D) -> bool: return m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

## Quadro a quadro até a câmera assentar: devolve cada valor da presença do herói.
func _presencas(jogador: Jogador) -> Array[float]:
	var valores: Array[float] = []
	for i in 60:
		await _arvore().process_frame
		await _arvore().physics_frame
		valores.append(jogador._presenca)
	return valores

func test_heroi_some_com_a_camera_dentro_dele_e_volta_sem_piscar() -> bool:
	var jogador := await _preparar()
	await _avancar(0.3)
	var so_sombra := func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var inteiro := func(m: MeshInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and m.get_instance_shader_parameter("presenca") in [null, 1.0]
	var comeca_inteiro := _corpo_do_heroi(jogador).all(inteiro)
	var parede := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(10.0, 6.0, 0.4)
	parede.add_child(forma)
	jogador.get_parent().add_child(parede)
	parede.global_position = jogador.global_position + jogador._pivot.global_basis.z * 0.6
	var sumindo := await _presencas(jogador)
	var itens: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Jogador.CAMINHO_ITENS))
	jogador.espada().vestir(itens.espadas[1]) # trocar de espada sumido não a deixa flutuando
	await _arvore().process_frame
	await _arvore().process_frame
	var sumiu: bool = sumindo[-1] == 0.0 and _corpo_do_heroi(jogador).all(so_sombra)
	jogador._presenca = 1.0
	jogador._sumir_perto_da_camera(Jogador.DURACAO_SUMIR * 0.5)
	var aos_poucos := is_equal_approx(jogador._presenca, 0.5)
	# Câmera de conversa ou de chefe: ele aparece mesmo encostado na parede.
	var outra := Camera3D.new()
	jogador.get_parent().add_child(outra)
	outra.make_current()
	await _arvore().process_frame
	await _arvore().process_frame
	var aparece_na_cena := _corpo_do_heroi(jogador).all(inteiro)
	jogador._camera.make_current()
	await _presencas(jogador)
	parede.free()
	var voltando := await _presencas(jogador)
	var voltou: bool = voltando[-1] == 1.0 and _corpo_do_heroi(jogador).all(inteiro)
	# Sem piscar: uma vez indo, só vai.
	var sem_piscar := true
	for i in range(1, sumindo.size()):
		sem_piscar = sem_piscar and sumindo[i] <= sumindo[i - 1] and voltando[i] >= voltando[i - 1]
	await _destruir(jogador)
	return comeca_inteiro and sumiu and aos_poucos and aparece_na_cena and voltou and sem_piscar
