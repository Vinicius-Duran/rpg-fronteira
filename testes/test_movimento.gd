extends RefCounted
# Andar, virar, pular e sair do golpe sem trancos (issue 53).

var _arena: Node3D
var _jogador: Jogador

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar() -> void:
	_arena = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(_arena)
	await _arvore().process_frame
	_arvore().get_first_node_in_group("monstros").free()
	_jogador = _arvore().get_first_node_in_group("jogador") as Jogador
	_jogador.teletransportar(Vector3(0.0, 0.05, 8.0))
	await _avancar(0.1)

func _destruir() -> void:
	for acao in ["frente", "tras", "correr", "pular", "leve"]:
		Input.action_release(acao)
	_arena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

func _rapidez() -> float:
	return Vector2(_jogador.velocity.x, _jogador.velocity.z).length()

func _osso(nome: String) -> Vector3:
	var esqueleto := _jogador._esqueleto
	return esqueleto.global_transform * esqueleto.get_bone_global_pose(esqueleto.find_bone(nome)).origin

func _rosto() -> Vector3:
	return ((_osso("J_Adj_L_FaceEye") + _osso("J_Adj_R_FaceEye")) * 0.5 - _osso("J_Bip_C_Head")).slide(Vector3.UP).normalized()

func test_acelera_e_para_aos_poucos() -> bool:
	await _preparar()
	Input.action_press("frente")
	Input.action_press("correr")
	var subida: Array[float] = []
	for i in 18:
		await _arvore().physics_frame
		subida.append(_rapidez())
	Input.action_release("frente")
	var parar := 0
	while _rapidez() > 0.0 and parar < 60:
		await _arvore().physics_frame
		parar += 1
	var tempo := parar / float(Engine.physics_ticks_per_second)
	var resultado := subida[1] < 3.0 and is_equal_approx(subida[-1], Jogador.VELOCIDADE_CORRER) and tempo > 0.08 and tempo < 0.2
	for i in range(1, subida.size()):
		resultado = resultado and subida[i] >= subida[i - 1] and subida[i] - subida[i - 1] < 1.1
	await _destruir()
	return resultado

func test_corpo_gira_sem_saltar_e_a_frente_do_golpe_e_imediata() -> bool:
	await _preparar()
	Input.action_press("frente")
	await _avancar(0.3)
	Input.action_release("frente")
	Input.action_press("tras")
	# Passo fixo: com a máquina ocupada, um quadro de tela demorado pareceria um salto do corpo.
	_jogador.set_process(false)
	_jogador._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	var antes := _rosto()
	var maior := 0.0
	var olhou := 0
	for i in 24:
		await _arvore().physics_frame
		_jogador._process(1.0 / 60.0)
		if olhou == 0 and _jogador.direcao_frente().dot(Vector3.BACK) > 0.99:
			olhou = i + 1
		maior = maxf(maior, antes.angle_to(_rosto()))
		antes = _rosto()
	var resultado := olhou in [1, 2] and maior < deg_to_rad(75.0) and _rosto().dot(Vector3.BACK) > 0.95
	if not resultado:
		print("  olhou ", olhou, ", maior giro ", rad_to_deg(maior), ", final ", _rosto())
	await _destruir()
	return resultado

## O pé mais baixo fica quase parado no mundo enquanto o corpo anda.
func test_pe_de_apoio_nao_patina() -> bool:
	var resultado := true
	for correndo in [false, true]:
		await _preparar()
		_jogador.teletransportar(Vector3(0.0, 0.0, 8.0))
		# Com a máquina ocupada, quadro de tela e tique de física se desencontram e a medida mentiria.
		_jogador._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
		Input.action_press("frente")
		if correndo:
			Input.action_press("correr")
		await _avancar(0.5)
		var passos: Array = [] # [altura, quanto o pé andou no mundo por segundo]
		var antes := {}
		for i in 60:
			await _arvore().physics_frame
			for pe in ["J_Bip_L_ToeBase", "J_Bip_R_ToeBase"]:
				var onde := _osso(pe)
				if antes.has(pe):
					passos.append([onde.y, (antes[pe].z - onde.z) * Engine.physics_ticks_per_second])
				antes[pe] = onde
		passos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var soma := 0.0
		for i in 24:
			soma += passos[i][1] / 24.0
		resultado = resultado and absf(soma) < 0.2 * _rapidez()
		if not resultado:
			print("  patina a ", soma, " m/s, correndo: ", correndo)
		await _destruir()
	return resultado

func test_camera_atrasa_pouco_e_abre_ao_correr() -> bool:
	await _preparar()
	Input.action_press("frente")
	Input.action_press("correr")
	await _avancar(0.8)
	await _arvore().process_frame
	var atraso := _jogador._pivot.global_position.distance_to(_jogador._braco.global_position)
	var abriu := _jogador._camera.fov - Jogador.CAMPO_DE_VISAO
	Input.action_release("frente")
	await _avancar(1.2)
	await _arvore().process_frame
	var parada := _jogador._pivot.global_position.distance_to(_jogador._braco.global_position)
	var resultado := atraso > 0.1 and atraso < 0.8 and abriu > 4.0 and abriu <= 7.0 and parada < 0.02 and _jogador._camera.fov < Jogador.CAMPO_DE_VISAO + 0.5
	_jogador.teletransportar(Vector3(5.0, 0.05, 0.0))
	for i in 4:
		await _arvore().process_frame
	resultado = resultado and _jogador._pivot.global_position.distance_to(_jogador._braco.global_position) < 0.05
	await _destruir()
	return resultado

func test_pulo_perdoa_a_borda_e_o_quase_no_chao() -> bool:
	await _preparar()
	var degrau := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	forma.shape = BoxShape3D.new()
	forma.shape.size = Vector3(4.0, 2.0, 4.0)
	degrau.add_child(forma)
	degrau.position = Vector3(0.0, 1.0, 6.0)
	_arena.add_child(degrau)
	var resultado := true
	for caso in [[0.05, true], [0.25, false]]: # tempo depois de sair da borda, ainda pula?
		_jogador.teletransportar(Vector3(0.0, 2.05, 4.8))
		await _avancar(0.1)
		Input.action_press("frente")
		for i in 60:
			await _arvore().physics_frame
			if not _jogador.is_on_floor():
				break
		await _avancar(caso[0])
		resultado = resultado and _jogador.pular() == caso[1]
		Input.action_release("frente")
		await _avancar(1.2)
	_jogador.pular()
	for i in 90: # cai até quase tocar o chão
		await _arvore().physics_frame
		if _jogador.velocity.y < 0.0 and _jogador.global_position.y < 0.5:
			break
	var cedo := not _jogador.pular()
	await _avancar(0.15)
	resultado = resultado and cedo and _jogador.velocity.y > 0.0
	await _destruir()
	return resultado

## Segundos entre o golpe e o herói voltar a ser dono do corpo, e até o golpe seguinte sair.
func _tempos(golpe: String, andando: bool) -> Array[float]:
	await _preparar()
	if andando:
		Input.action_press("frente")
	_jogador.atacar(golpe)
	var quadro := 1.0 / Engine.physics_ticks_per_second
	var livre := 0.0
	while _jogador.estado == "atacando" and livre < 3.0:
		await _arvore().physics_frame
		livre += quadro
	var seguinte := livre
	while not _jogador.atacar("leve") and _jogador.estado == "livre" and seguinte < 3.0:
		await _arvore().physics_frame
		seguinte += quadro
	await _destruir()
	return [livre, seguinte]

func test_andar_encurta_a_recuperacao_sem_acelerar_os_golpes() -> bool:
	var resultado := true
	for golpe in ["leve", "pesado"]:
		var parado := await _tempos(golpe, false)
		var andando := await _tempos(golpe, true)
		resultado = resultado and andando[0] < parado[0] - 0.04 and absf(andando[1] - parado[1]) < 0.04
		if not resultado:
			print("  ", golpe, " parado ", parado, " andando ", andando)
	return resultado

func test_esquiva_e_pulo_cortam_o_fim_do_pesado_mas_nao_o_comeco() -> bool:
	var resultado := true
	for acao in ["esquiva", "pular"]:
		await _preparar()
		_jogador.atacar("pesado")
		await _avancar(0.15)
		var pediu: bool = not (_jogador.esquivar(Vector3.RIGHT) if acao == "esquiva" else _jogador.pular())
		var golpe: Dictionary = Jogador.GOLPES.pesado
		while _jogador.estado == "atacando" and _jogador._pos_golpe < float(golpe.livre):
			await _arvore().physics_frame
		resultado = resultado and pediu and _jogador._pos_golpe > float(golpe.janela_ate) and _jogador._pos_golpe < float(golpe.janela_ate) + 0.05
		resultado = resultado and (_jogador.estado == "esquivando" if acao == "esquiva" else _jogador.velocity.y > 0.0)
		await _destruir()
	return resultado

func test_contragolpe_nao_herda_o_passo_do_aparo() -> bool:
	var resultado := true
	for direcao: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		await _preparar()
		_jogador.aparar(direcao)
		await _avancar(0.05)
		_jogador.receber_golpe(10, null)
		var de := _jogador.global_position
		await _avancar(0.4)
		var andou := de.distance_to(_jogador.global_position)
		if _jogador._golpe_atual != Jogador.GOLPES.aparo or andou > 0.3:
			print("  aparo para ", direcao, " deslizou ", andou)
			resultado = false
		await _destruir()
	return resultado

func test_passo_do_aparo_nao_adianta_na_janela() -> bool:
	# Chegar antes a metade do caminho deixaria o goblin fora do alcance do leve que segue o aparo.
	await _preparar()
	var de := _jogador.global_position
	_jogador.aparar(Vector3.RIGHT)
	await _avancar(0.1)
	var andou := de.distance_to(_jogador.global_position)
	var previsto: float = float(Jogador.COMBATE.aparo.velocidade_passo) * _jogador._tempo_estado
	await _destruir()
	if absf(andou - previsto) > 0.2:
		print("  aparo andou ", andou, ", previsto ", previsto)
	return absf(andou - previsto) <= 0.2

func test_esquivar_depois_de_sair_andando_nao_atrasa_o_golpe() -> bool:
	await _preparar()
	Input.action_press("frente")
	_jogador.atacar("pesado")
	while _jogador.estado == "atacando":
		await _arvore().physics_frame
	var cortou := _jogador._resta_golpe > 0.0
	_jogador.esquivar(Vector3.FORWARD)
	while _jogador.estado == "esquivando":
		await _arvore().physics_frame
	var saiu := _jogador.atacar("leve")
	await _destruir()
	return cortou and saiu
