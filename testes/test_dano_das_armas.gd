extends RefCounted
# Quanto cada arma tira do Rei Goblin por segundo, apertando o botão de verdade e em cada jeito de lutar:
# sequência inteira, carga depois de cada leve (solta logo ou cheia), e mergulhos seguidos. Ver issue 54.

const TODAS := ["espada", "laminas", "espada_longa", "machado", "lanca", "arco", "cajado", "punhos"]
const DE_LONGE := ["arco", "cajado"]
const PRESSA := 12 # passos da física continuam de 1/60 s, só que doze vezes mais por segundo real
const FOLGA := 0.15
const TETO_EM_GRUPO := 1.5
const MERGULHOS := 6 # seguidos: o que um deixa no alvo (o atordoamento) conta no próximo

var _cena: Node3D
var _jogador: Jogador
var _alvos: Array[Monstro] = []

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _correr(pressa: int) -> void:
	Engine.physics_ticks_per_second = 60 * pressa
	Engine.max_physics_steps_per_frame = 8 * pressa
	Engine.time_scale = pressa

## Diante do Rei Goblin, ou com um goblin em cada ângulo de `roda` (graus) a `raio` metros do herói.
func _preparar(arma: String, roda: Array = [], raio: float = 0.0, vivos: bool = false) -> void:
	_correr(PRESSA) # a cada vez: o herói que sai da cena devolve o tempo ao normal
	Jogo.nova(0)
	Jogo.partida.personagem = {"arma": arma}
	Jogo.partida.progressao.nivel = 5
	Jogo.partida.inventario.espada = 2
	_cena = Node3D.new()
	_arvore().root.add_child(_cena)
	var chao := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	colisao.shape = BoxShape3D.new()
	colisao.shape.size = Vector3(200.0, 1.0, 200.0)
	colisao.position.y = -0.5
	chao.add_child(colisao)
	_cena.add_child(chao)
	if vivos: # sem por onde andar, os goblins de mentira não saem do lugar antes da medida
		var malha := NavigationMesh.new()
		malha.vertices = PackedVector3Array([Vector3(-90.0, 0.0, -90.0), Vector3(90.0, 0.0, -90.0), Vector3(90.0, 0.0, 90.0), Vector3(-90.0, 0.0, 90.0)])
		malha.add_polygon(PackedInt32Array([0, 1, 2, 3]))
		var regiao := NavigationRegion3D.new()
		regiao.navigation_mesh = malha
		_cena.add_child(regiao)
	_jogador = load("res://atores/jogador.tscn").instantiate()
	_jogador.position.z = 7.0
	_cena.add_child(_jogador)
	_alvos.clear()
	if roda.is_empty():
		_alvos.append(load("res://atores/rei_goblin.tscn").instantiate())
	for graus: float in roda:
		var goblin: Monstro = load("res://atores/monstro.tscn").instantiate()
		goblin.position = Vector3(0.0, 0.0, 2.0) + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(graus)) * raio
		_alvos.append(goblin)
	for alvo in _alvos:
		_cena.add_child(alvo)
	await _arvore().process_frame
	for alvo in _alvos:
		alvo.estado = "perseguindo"
		alvo.vida = 10000000
		alvo.set_physics_process(vivos) # é só o alvo: não anda, não bate e não cai
		if alvo is ReiGoblin:
			alvo.fase = 2 # nada de virada no meio da conta
	await _tique(20)

func _tique(quantos: int = 1) -> void:
	for i in quantos:
		await _arvore().physics_frame
		for alvo in _alvos:
			if alvo.estado == "atordoado" and not alvo.is_physics_processing(): # o atordoamento que o machado dá também acaba
				alvo._processar_atordoado(1.0 / 60.0)

func _vida() -> int:
	return _alvos.reduce(func(soma: int, alvo: Monstro) -> int: return soma + alvo.vida, 0)

func _destruir() -> void:
	_botao(false)
	_alvos.clear()
	_cena.queue_free()
	Jogo.nova(0)
	await _arvore().process_frame

func _botao(apertado: bool) -> void:
	var evento := InputEventAction.new()
	evento.action = "leve"
	evento.pressed = apertado
	Input.parse_input_event(evento)
	Input.flush_buffered_events()

## Põe o herói a `distancia` do rei, de frente, com tudo zerado.
func _posicionar(distancia: float, altura: float = 0.0) -> void:
	_jogador.teletransportar(Vector3(0.0, altura, distancia))
	_jogador._visual.basis = Basis()
	_jogador._rumo_anterior = 0.0
	_jogador.folego.atual = _jogador.folego.maximo

## Dano por segundo de `leves` golpes leves seguidos de uma carga ("", "solta" ou "cheia"), duas vezes seguidas.
func _medir(distancia: float, leves: int, carga: String) -> float:
	_jogador._combo = 0
	_jogador._clique_guardado = ""
	_posicionar(distancia)
	await _tique(3)
	var vida := _vida()
	var tempo := 0
	for volta in 2:
		for n in leves:
			_botao(true)
			await _tique(2)
			_botao(false)
			tempo += 2
			while _jogador._clique_guardado != "" and tempo < 1200:
				await _tique()
				tempo += 1
			if n == 0 and volta > 0: # o recuo e os avanços tiram do lugar
				_posicionar(distancia)
		if carga != "":
			_botao(true)
			while _jogador.estado != "carregando" and tempo < 1200:
				await _tique()
				tempo += 1
			while carga == "cheia" and _jogador._carga < 1.0 and tempo < 1200:
				await _tique()
				tempo += 1
			_botao(false)
			await _tique(2)
			tempo += 2
	while _jogador.estado != "livre" and tempo < 1200:
		await _tique()
		tempo += 1
	await _tique(45) # o que ainda voa
	return (vida - _vida()) * 60.0 / tempo

## Pular e mergulhar sem parar. Com `distancia` negativa o herói fica onde a luta o deixar.
func _medir_mergulho(distancia: float) -> float:
	_posicionar(absf(distancia))
	await _tique(3)
	var vida := _vida()
	var tempo := 0
	for n in MERGULHOS:
		if n > 0 and distancia > 0.0:
			_posicionar(distancia)
		if distancia < 0.0:
			_jogador.vida = _jogador.vida_maxima
			_jogador.folego.atual = _jogador.folego.maximo
		while not _jogador.pular() and tempo < 1800: # ferido, espera
			await _tique()
			tempo += 1
		await _tique(18)
		tempo += 18
		_jogador.atacar("pesado")
		while (_jogador.estado != "livre" or not _jogador.is_on_floor()) and tempo < 1800:
			await _tique()
			tempo += 1
	await _tique(45)
	return (vida - _vida()) * 60.0 / tempo

## O melhor desta distância: no chão (entre todas as formas), como foi, e mergulhando.
func _melhor(distancia: float) -> Dictionary:
	var melhor := {"chao": 0.0, "como": "", "mergulho": 0.0}
	var total := _jogador._finalizadores().size()
	var formas := [[total, ""]]
	for n in total:
		formas.append([n, "solta"])
		formas.append([n, "cheia"])
	for forma: Array in formas:
		var d := await _medir(distancia, forma[0], forma[1])
		if d > melhor.chao:
			melhor.chao = d
			melhor.como = "%d leves %s" % forma
	melhor.mergulho = await _medir_mergulho(distancia)
	return melhor

func _mostrar(arma: String, onde: String, m: Dictionary, espada: Dictionary) -> void:
	print("  %s, %s: no chão %.1f por segundo, %.2f da espada (%s); mergulho %.1f, %.2f da espada" % [arma, onde, m.chao, m.chao / espada.chao, m.como, m.mergulho, m.mergulho / espada.mergulho])

## Nem no chão nem mergulhando uma arma passa de 15% do melhor da espada, a nenhuma distância; e no
## alcance que é o seu, nenhuma fica mais de 15% atrás.
func test_armas_ficam_perto_da_espada_em_dano() -> bool:
	var ok := true
	var da_espada := {}
	for arma: String in TODAS:
		await _preparar(arma)
		var maior := 0.0
		for distancia: float in [2.0, 4.0, 7.0]:
			var m := await _melhor(distancia)
			if da_espada.is_empty():
				da_espada = m # a espada vem primeiro, e é a 2 m que ela tira mais
			_mostrar(arma, "a %d m" % distancia, m, da_espada)
			maior = maxf(maior, m.chao)
			if m.chao > da_espada.chao * (1.0 + FOLGA) or m.mergulho > da_espada.mergulho * (1.0 + FOLGA):
				print("  falhou, passa da espada: ", arma)
				ok = false
		if maior < da_espada.chao * (1.0 - FOLGA):
			print("  falhou, fica atrás da espada: ", arma)
			ok = false
		await _destruir()
	_correr(1)
	Engine.max_physics_steps_per_frame = 8
	return ok

## Contra cinco goblins, à frente ou em volta, onde eles batem (1,8 m) ou onde cercam (2,5 m), o
## machado tira no máximo uma vez e meia o que a espada tira do mesmo grupo.
func test_machado_contra_grupo_fica_perto_da_espada() -> bool:
	var ok := true
	var rodas := {"à frente": [-60.0, -30.0, 0.0, 30.0, 60.0], "em volta": [0.0, 72.0, 144.0, 216.0, 288.0]}
	for onde: String in rodas:
		for raio: float in [1.8, 2.5]:
			var da_espada := {}
			for arma: String in ["espada", "machado"]:
				await _preparar(arma, rodas[onde], raio)
				var m := await _melhor(2.0)
				da_espada = m if arma == "espada" else da_espada
				_mostrar(arma, "cinco %s a %.1f m" % [onde, raio], m, da_espada)
				if m.chao > da_espada.chao * TETO_EM_GRUPO or m.mergulho > da_espada.mergulho * TETO_EM_GRUPO:
					print("  falhou: ", arma)
					ok = false
				await _destruir()
	_correr(1)
	Engine.max_physics_steps_per_frame = 8
	return ok


## O mesmo com os goblins lutando: andam, cercam, batem e são jogados longe. Média de três lutas.
func test_mergulhos_seguidos_contra_grupo_vivo() -> bool:
	var ok := true
	for quantos: int in [3, 5]:
		var media := {}
		for arma: String in ["espada", "machado"]:
			media[arma] = 0.0
			for luta in 3:
				seed(luta + 7)
				await _preparar(arma, range(quantos).map(func(i: int) -> float: return (i - quantos / 2) * 30.0), 1.8, true)
				media[arma] += await _medir_mergulho(-2.0) / 3.0
				await _destruir()
		print("  %d goblins vivos, mergulhos seguidos: machado %.1f, espada %.1f, %.2f" % [quantos, media.machado, media.espada, media.machado / media.espada])
		if media.machado > media.espada * TETO_EM_GRUPO or media.espada == 0.0:
			print("  falhou")
			ok = false
	_correr(1)
	Engine.max_physics_steps_per_frame = 8
	return ok
