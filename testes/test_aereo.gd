extends RefCounted
# Pulo duplo, ataque aéreo com mergulho e pairar, liberados pelo nível (issue 19).

var _base: Node3D
var _jogador: Jogador

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar(nivel: int, altura: float) -> void:
	_base = Node3D.new()
	_arvore().root.add_child(_base)
	var chao := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	colisao.shape = BoxShape3D.new()
	colisao.shape.size = Vector3(60.0, 1.0, 60.0)
	chao.position.y = -0.5
	chao.add_child(colisao)
	_base.add_child(chao)
	Jogo.nova(0)
	Jogo.partida.progressao.nivel = nivel
	_jogador = load("res://atores/jogador.tscn").instantiate()
	_jogador.position.y = 0.05
	_base.add_child(_jogador)
	await _avancar(0.1)
	if altura > 0.0:
		_jogador.global_position.y = altura
		await _avancar(0.05)

func _goblin(z: float, y: float = 0.05) -> Monstro:
	var goblin: Monstro = load("res://atores/monstro.tscn").instantiate()
	goblin.position = Vector3(0.0, y, z)
	_base.add_child(goblin)
	goblin.vida = 1000
	goblin.paralisar(99.0)
	return goblin

func _destruir() -> void:
	Input.action_release("pular")
	_base.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

func _ate(condicao: Callable, limite: float = 3.0) -> bool:
	for i in ceili(limite * Engine.physics_ticks_per_second):
		if condicao.call():
			return true
		await _arvore().physics_frame
	return false

func test_pulo_duplo_vem_no_nivel_3_e_so_uma_vez() -> bool:
	await _preparar(2, 2.0)
	var cedo := _jogador.pular()
	await _destruir()
	await _preparar(3, 2.0)
	var folego := _jogador.folego.atual
	var pulou := _jogador.pular()
	var subindo := _jogador.velocity.y > 0.0 and _jogador.folego.atual < folego
	var terceiro := _jogador.pular()
	await _ate(_jogador.is_on_floor)
	await _avancar(0.05)
	_jogador.pular()
	await _avancar(0.1)
	var de_novo := _jogador.pular() # pisar no chão devolve
	await _destruir()
	return not cedo and pulou and subindo and not terceiro and de_novo

func test_combo_no_ar_segura_o_heroi_e_ergue_o_alvo() -> bool:
	await _preparar(4, 2.2)
	var goblin := _goblin(-1.6)
	await _avancar(0.02)
	_jogador.atacar("leve")
	var altura := _jogador.global_position.y
	var acertou := await _ate(func() -> bool: return goblin.vida < 1000, 1.0)
	await _avancar(0.15)
	var resultado := acertou and _jogador.global_position.y > altura - 0.6 and goblin.global_position.y > 0.5
	await _destruir()
	return resultado

func test_pesado_no_ar_mergulha_e_fere_em_volta() -> bool:
	await _preparar(4, 4.0)
	var frente := _goblin(-2.0)
	var costas := _goblin(2.0)
	_jogador.atacar("pesado")
	var mergulhou := _jogador.estado == "mergulhando"
	var livre := await _ate(func() -> bool: return _jogador.estado == "livre")
	var resultado := mergulhou and livre and frente.vida < 1000 and costas.vida < 1000 and _jogador.is_on_floor()
	await _destruir()
	return resultado

func test_morto_no_ar_cai_ate_o_chao() -> bool:
	for golpe in ["leve", "pesado"]: # combo aéreo e mergulho
		await _preparar(4, 2.2)
		var goblin := _goblin(-1.4, 1.6)
		await _avancar(0.02)
		goblin.vida = 1
		var altura := [0.0]
		goblin.morreu.connect(func(m: Monstro) -> void: altura[0] = m.global_position.y)
		_jogador.atacar(golpe)
		while goblin.estado != "morto" and _jogador.estado != "livre":
			if golpe == "pesado":
				goblin.global_position.y = 1.6 # ainda no alto quando o mergulho chega
			await _arvore().physics_frame
		await _avancar(0.8)
		var resultado: bool = goblin.estado == "morto" and altura[0] > 0.8 and absf(goblin.global_position.y) < 0.05
		await _destruir()
		if not resultado:
			print("  pendurado: ", golpe, " morreu a ", altura[0])
			return false
	return true

func test_sem_nivel_nao_mergulha() -> bool:
	await _preparar(3, 4.0)
	_jogador.atacar("pesado")
	var resultado := _jogador.estado != "mergulhando"
	await _destruir()
	return resultado

func test_pairar_vem_no_nivel_6_freia_e_gasta_folego() -> bool:
	var quedas: Array[float] = []
	for nivel in [5, 6]:
		await _preparar(nivel, 8.0)
		Input.action_press("pular")
		await _avancar(0.5)
		quedas.append(-_jogador.velocity.y)
		if nivel == 6:
			var gastou := _jogador.folego.atual < _jogador.folego.maximo
			await _ate(func() -> bool: return _jogador._resta_pairar <= 0.0, 3.0)
			await _avancar(0.3)
			quedas.append(-_jogador.velocity.y if gastou else 0.0)
		await _destruir()
	# sem nível cai solto; com nível desce devagar; acabado o tempo volta a cair
	return quedas[0] > 5.0 and quedas[1] < 1.3 and quedas[2] > 3.0

func test_apanhar_no_ar_nao_prende() -> bool:
	for acao in ["leve", "pesado", "duplo"]:
		await _preparar(6, 5.0)
		if acao == "duplo":
			_jogador.pular()
		else:
			_jogador.atacar(acao)
		await _avancar(0.05)
		_jogador.receber_golpe(5, null)
		var ferido := _jogador.estado == "ferido"
		await _avancar(1.6)
		var ereto := _jogador._esqueleto.transform.basis.is_equal_approx(Basis.IDENTITY)
		var resultado := ferido and _jogador.estado == "livre" and _jogador.is_on_floor() and ereto
		await _destruir()
		if not resultado:
			print("  preso: ", acao)
			return false
	return true
