extends RefCounted
# Combo de cinco golpes, clique e segurar, e o aparo do botão direito (issue 22).

var _arena: Node3D

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

## Jogador no centro e um monstro à frente dele, a `distancia` metros.
func _preparar(cena: String = "monstro", distancia: float = 1.5) -> Array:
	_arena = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(_arena)
	await _arvore().process_frame
	_arvore().get_first_node_in_group("monstros").free()
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	jogador.global_position = Vector3(0.0, 0.05, 4.0)
	jogador._visual.basis = Basis()
	var monstro: Monstro = load("res://atores/%s.tscn" % cena).instantiate()
	monstro.position = Vector3(0.0, 0.05, 4.0 - distancia)
	_arena.add_child(monstro)
	return [jogador, monstro]

func _destruir() -> void:
	Input.action_release("leve")
	_arena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

## Avança até `condicao` valer; falso se passar de `limite` segundos.
func _ate(condicao: Callable, limite: float = 3.0) -> bool:
	for i in ceili(limite * Engine.physics_ticks_per_second):
		if condicao.call():
			return true
		await _arvore().physics_frame
	return false

func _apertar(acao: String) -> void:
	Input.action_press(acao)
	var evento := InputEventAction.new()
	evento.action = acao
	evento.pressed = true
	_arvore().root.push_input(evento)

func test_cliques_seguidos_dao_cinco_golpes_diferentes() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	monstro.vida = 1000
	monstro.paralisar(99.0)
	var golpes: Array[Dictionary] = []
	for i in 180: # 3 s clicando 5 vezes por segundo
		if i % 12 == 0 and golpes.size() < 5:
			jogador.atacar("leve")
		if jogador.estado == "atacando" and (golpes.is_empty() or golpes[-1] != jogador._golpe_atual):
			golpes.append(jogador._golpe_atual)
		if golpes.size() == 5 and jogador.estado == "livre":
			break
		await _arvore().physics_frame
	var esperado := 0
	for n in 5:
		esperado += Combate.dano(jogador.dano_base, jogador.nivel, float(Jogador.GOLPES["leve%d" % (n + 1)].mult))
	var resultado := golpes.size() == 5 and jogador._contador.total == 5 and 1000 - monstro.vida == esperado
	await _destruir()
	return resultado

func test_golpe_avanca_e_o_quinto_empurra() -> bool:
	var cena := await _preparar("monstro", 6.0)
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	monstro.vida = 1000
	monstro.paralisar(99.0)
	await _avancar(0.1)
	var de := jogador.global_position.z
	jogador.atacar("leve")
	await _avancar(0.5)
	var avancou := de - jogador.global_position.z
	monstro.global_position = jogador.global_position + Vector3(0.0, 0.0, -1.5)
	var onde := monstro.global_position.z
	jogador._combo = 4
	jogador.atacar("leve")
	await _avancar(1.2)
	var empurrou := onde - monstro.global_position.z
	await _destruir()
	return avancou > 0.4 and avancou < 0.8 and empurrou > 0.8

func test_sequencia_zera_sem_atacar() -> bool:
	var cena := await _preparar("monstro", 6.0)
	var jogador: Jogador = cena[0]
	cena[1].paralisar(99.0)
	jogador.atacar("leve")
	await _ate(func(): return jogador.estado == "livre")
	await _avancar(0.6)
	var ainda := jogador._combo == 1
	await _avancar(0.4)
	var zerou := jogador._combo == 0
	await _destruir()
	return ainda and zerou

func test_clique_curto_e_leve_e_segurar_e_pesado() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	monstro.vida = 1000
	monstro.paralisar(99.0)
	_apertar("leve")
	var na_hora := jogador.estado == "atacando"
	await _avancar(0.1)
	Input.action_release("leve")
	await _ate(func(): return jogador.estado == "livre")
	var leve := 1000 - monstro.vida == Combate.dano(jogador.dano_base, jogador.nivel, 1.0)
	monstro.vida = 1000
	_apertar("leve")
	var carregou := await _ate(func(): return jogador.estado == "carregando", 0.4)
	var ileso := monstro.vida == 1000
	Input.action_release("leve")
	await _ate(func(): return jogador.estado == "livre")
	# Um leve já tinha saído: o pesado é o segundo da lista de finalizadores.
	var golpe: Dictionary = Jogador.GOLPES[Jogador.COMBATE.finalizadores[1]]
	var pesado: bool = jogador._golpe_atual == golpe and 1000 - monstro.vida >= Combate.dano(jogador.dano_base, jogador.nivel, float(golpe.mult))
	await _destruir()
	return na_hora and leve and carregou and ileso and pesado

func test_carga_cheia_doi_mais() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	monstro.paralisar(99.0)
	var danos: Array[int] = []
	for espera in [0.0, 0.8]:
		monstro.vida = 1000
		monstro.global_position = jogador.global_position + Vector3(0.0, 0.0, -1.5)
		_apertar("leve")
		await _ate(func(): return jogador.estado == "carregando")
		await _avancar(espera)
		Input.action_release("leve")
		await _ate(func(): return jogador.estado == "livre")
		danos.append(1000 - monstro.vida)
	await _destruir()
	return danos[0] > 0 and danos[1] >= roundi(danos[0] * 1.4)

func test_apanhar_carregando_nao_prende() -> bool:
	var cena := await _preparar("monstro", 6.0)
	var jogador: Jogador = cena[0]
	cena[1].paralisar(99.0)
	_apertar("leve")
	await _ate(func(): return jogador.estado == "carregando")
	jogador.receber_golpe(5, null)
	Input.action_release("leve")
	var apagou := not jogador.espada()._luz.visible
	var soltou := await _ate(func(): return jogador.estado == "livre", 1.0)
	await _destruir()
	return apagou and soltou

## Aperta o botão direito quando o lampejo de aviso aparece, com 0,2 s de reação, contra cada inimigo.
func _aparar_no_aviso(cena_monstro: String, distancia: float) -> Array:
	var cena := await _preparar(cena_monstro, distancia)
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	var filhos := monstro.get_child_count()
	await _ate(func(): return monstro.get_child_count() > filhos)
	await _avancar(0.2)
	jogador.aparar(Vector3.ZERO)
	await _ate(func(): return monstro.estado == "atordoado", 0.5)
	return cena

func test_aparar_no_aviso_devolve_e_atordoa() -> bool:
	var resultado := true
	for caso in [["monstro", 1.5, 2.0], ["bruto", 1.9, 1.2], ["coelho", 2.6, 2.0]]:
		var cena := await _aparar_no_aviso(caso[0], caso[1])
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		var dano := int(monstro._dados.dano)
		var certo := monstro.estado == "atordoado" and jogador.vida == jogador.vida_maxima \
			and monstro.vida == int(monstro._dados.vida) - dano and absf(monstro._tempo_atordoado - float(caso[2])) < 0.05 \
			and monstro._vaga_de_ataque_livre()
		await _ate(func(): return jogador.estado == "livre")
		certo = certo and await _ate(func(): return monstro.estado != "atordoado") and monstro._estrelas == null
		if not certo:
			print("  aparo contra ", caso[0], ": ", monstro.estado, " vida ", monstro.vida, " heroi ", jogador.vida)
		resultado = resultado and certo
		Engine.time_scale = 1.0
		await _destruir()
	return resultado

func test_golpe_que_nao_se_apara_fere() -> bool:
	var resultado := true
	for aparavel in [true, false]:
		var cena := await _preparar()
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		monstro.paralisar(99.0)
		monstro.golpe_aparavel = aparavel
		await _avancar(0.1)
		jogador.aparar(Vector3.ZERO)
		jogador.receber_golpe(10, monstro)
		var aparou := jogador.vida == jogador.vida_maxima and monstro.estado == "atordoado"
		var feriu := jogador.vida == jogador.vida_maxima - 10 and jogador.estado == "ferido" and monstro.estado != "atordoado"
		resultado = resultado and (aparou if aparavel else feriu)
		Engine.time_scale = 1.0
		await _destruir()
	return resultado

func test_aparar_cedo_demais_apanha() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	monstro.paralisar(99.0)
	await _avancar(0.1)
	jogador.aparar(Vector3.ZERO)
	var gastou := jogador.folego.atual < jogador.folego.maximo
	await _avancar(0.25)
	jogador.receber_golpe(10, monstro)
	var resultado := gastou and jogador.vida == jogador.vida_maxima - 10 and monstro.estado != "atordoado"
	resultado = resultado and await _ate(func(): return jogador.estado == "livre", 1.0)
	await _destruir()
	return resultado

func test_passo_vai_na_direcao_pedida() -> bool:
	var cena := await _preparar("monstro", 6.0)
	var jogador: Jogador = cena[0]
	cena[1].paralisar(99.0)
	await _avancar(0.1)
	var de := jogador.global_position
	jogador.aparar(Vector3.RIGHT)
	await _ate(func(): return jogador.estado == "livre")
	var andou := jogador.global_position - de
	await _destruir()
	return andou.x > 1.5 and absf(andou.z) < 0.1

func test_primeiro_pesado_no_atordoado_dobra() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	var danos: Array[int] = []
	monstro.atordoar(2.0)
	monstro._tempo_atordoado = 10.0
	for i in 2:
		monstro.vida = 1000
		monstro.global_position = jogador.global_position + Vector3(0.0, 0.0, -1.5)
		jogador.atacar("pesado")
		await _ate(func(): return jogador.estado == "livre")
		danos.append(1000 - monstro.vida)
	await _destruir()
	return danos[1] > 0 and absi(danos[0] - danos[1] * 2) <= 1

func test_cada_espada_tem_modelo_proprio() -> bool:
	var cena := await _preparar()
	var jogador: Jogador = cena[0]
	var malhas := {}
	for i in 3:
		Jogo.partida.inventario.espada = i + 1
		jogador._sincronizar_com_partida()
		malhas[jogador.espada()._malhas[0].mesh] = true
	await _destruir()
	return malhas.size() == 3
