extends RefCounted
# Cada criatura da Alvorada contra as oito armas, com o herói atacando de verdade, e o tempo que os avisos dão.

const TODAS := ["espada", "laminas", "espada_longa", "machado", "lanca", "punhos", "arco", "cajado"]
const DE_LONGE := ["arco", "cajado"]
const CRIATURAS := ["redcap", "lobo_jovem", "packhound", "javali", "pantera", "tigre", "slime_verde", "mantis", "serpente"]
const PRESSA := 12 # passos da física continuam de 1/60 s, só que doze vezes mais por segundo real
const LIMITE := 30.0 # segundos de luta, com a arma do começo e nível 5
const REACAO := 0.2 # do lampejo até o dedo

var _arena: Node3D
var _jogador: Jogador

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _correr(pressa: int) -> void:
	Engine.physics_ticks_per_second = 60 * pressa
	Engine.max_physics_steps_per_frame = 8 * pressa
	Engine.time_scale = pressa

func _preparar(arma: String, id: String, distancia: float) -> Monstro:
	Jogo.nova(0)
	Jogo.partida.personagem = {"arma": arma}
	Jogo.partida.progressao.nivel = 5
	_arena = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(_arena)
	await _arvore().process_frame
	_arena.get_node("Goblin").free()
	_correr(PRESSA)
	_jogador = _arvore().get_first_node_in_group("jogador")
	_jogador.teletransportar(Vector3(0.0, 0.05, 8.5))
	_jogador._visual.basis = Basis()
	await _tique(20) # a navegação da arena entra no mapa
	var c: Monstro = Grupo.cena_de(id).instantiate()
	c.position = Vector3(0.0, 0.05, 8.5 - distancia)
	_arena.add_child(c)
	await _tique(20)
	return c

func _tique(quantos: int = 1) -> void:
	for i in quantos:
		await _arvore().physics_frame

func _destruir() -> void:
	_arena.queue_free()
	Jogo.nova(0)
	await _arvore().process_frame
	_correr(1)
	Engine.max_physics_steps_per_frame = 8

func _vivos() -> Array:
	return _arvore().get_nodes_in_group("monstros").filter(func(m: Monstro) -> bool: return m.estado != "morto")

## Aperta "leve" sempre que pode, virado para o inimigo mais perto, até não sobrar nenhum (filhotes e matilha
## contam). Devolve os segundos, ou INF.
func _lutar() -> float:
	for i in ceili(LIMITE * 60.0):
		var vivos := _vivos()
		if vivos.is_empty():
			return i / 60.0
		_jogador.vida = _jogador.vida_maxima
		_jogador.folego.atual = _jogador.folego.maximo
		if _jogador.estado == "livre":
			vivos.sort_custom(func(a: Monstro, b: Monstro) -> bool: return a.global_position.distance_squared_to(_jogador.global_position) < b.global_position.distance_squared_to(_jogador.global_position))
			var ate: Vector3 = vivos[0].global_position - _jogador.global_position
			_jogador._visual.rotation.y = atan2(-ate.x, -ate.z)
			_jogador._pivot.rotation.y = _jogador._visual.rotation.y # de longe se atira para onde a câmera olha
			_jogador.atacar("leve")
		await _tique()
	return INF

func _contra(armas: Array) -> bool:
	var ok := true
	for id: String in CRIATURAS:
		var linha := id
		for arma: String in armas:
			var c := await _preparar(arma, id, 15.5 if arma in DE_LONGE else 6.0)
			if arma in DE_LONGE:
				var parada := c.estado == "parado"
				_jogador.atacar("leve")
				for i in 180:
					if c.vida < c.vida_maxima:
						break
					await _tique()
				var ferida := c.vida < c.vida_maxima
				await _tique(210) # cabe o uivo inteiro
				var veio := c.global_position.distance_to(_jogador.global_position) < 11.0
				if not (parada and ferida and veio):
					print("  %s com %s: parada %s, ferida %s, veio %s (%s)" % [id, arma, parada, ferida, veio, c.estado])
					ok = false
			else:
				c.acordar()
			var tempo := await _lutar()
			linha += "  %s %.1f" % [arma, tempo]
			ok = ok and tempo < LIMITE
			await _destruir()
		print(linha)
	return ok

func test_toda_criatura_cai_com_arma_de_perto() -> bool:
	return await _contra(TODAS.filter(func(a: String) -> bool: return not a in DE_LONGE))

## Ferida fora da percepção, vem atrás de quem atirou; e cai.
func test_ferida_de_longe_persegue_e_cai() -> bool:
	return await _contra(DE_LONGE)

## Rolar de lado 0,2 s depois do lampejo livra de todo golpe, inclusive investida, salto e segunda mordida.
func test_rolar_ao_ver_o_lampejo_livra_de_todo_golpe() -> bool:
	var ok := true
	for id: String in CRIATURAS:
		var c := await _preparar("espada", id, 14.0) # fora da percepção: ninguém uiva antes da hora
		if c is Packhound:
			c.ja_uivou = true
		if c is Redcap: # no auge da fúria, o aviso mais curto de todos
			for i in 3:
				c.enfurecer()
		c.global_position.z += 7.0
		c._origem = c.global_position
		c.acordar()
		var faltam: Array[int] = []
		var avisos := [0]
		c.child_entered_tree.connect(func(no: Node) -> void:
			if no is MeshInstance3D:
				avisos[0] += 1
				faltam.append(roundi(REACAO * 60.0)))
		var levou := 0
		for i in 25 * 60:
			for k in faltam.size():
				faltam[k] -= 1
			if not faltam.is_empty() and faltam[0] <= 0:
				faltam.pop_front()
				_jogador.folego.atual = _jogador.folego.maximo
				var lado := (c.global_position - _jogador.global_position).cross(Vector3.UP)
				# Para o lado do meio da arena: encostado no muro ninguém rola.
				_jogador.esquivar(lado if lado.dot(-_jogador.global_position) > 0.0 else -lado)
			if _jogador.vida < _jogador.vida_maxima:
				levou += 1
				print("  %s acertou em %s, %.2f s no estado" % [id, c.estado, c._tempo_estado])
				_jogador.vida = _jogador.vida_maxima
			await _tique()
		print("%s: %d avisos, %d golpes levados" % [id, avisos[0], levou])
		ok = ok and levou == 0 and avisos[0] >= 4
		await _destruir()
	return ok

## Com um anel do corpo ao lado e mais perto que a cabeça, o golpe de frente na cabeça acerta.
func test_golpe_na_cabeca_da_serpente_vale_com_o_corpo_ao_lado() -> bool:
	var c := await _preparar("punhos", "serpente", 6.0) as Serpente
	c.set_physics_process(false)
	_jogador._visual.basis = Basis()
	c.global_position = _jogador.global_position + Vector3(0.0, 0.0, -0.95)
	c._corpo.active = false
	for k in c._corpo._nos.size():
		c._corpo._nos[k] = _jogador.global_position + Vector3(0.45 + 0.27 * k, 0.0, 0.0)
	_jogador._frente_golpe = Basis()
	_jogador._tentar_acertar(_jogador._golpes.leve1)
	var ok := c.vida < c.vida_maxima
	await _destruir()
	return ok

func _grupo(ids: Array, nome: String = "teste") -> Grupo:
	(await _preparar("espada", "goblin", 6.0)).free()
	var grupo := Grupo.new()
	grupo.ids.assign(ids)
	grupo.nome_grupo = nome
	_arena.add_child(grupo)
	return grupo

func _cortar(monstro: Monstro) -> void:
	_jogador.ferir(monstro, 9999, true, Color.WHITE, 1.0, true)

func _vitorias() -> int:
	return Jogo.partida.feitos.contar("venceu_grupo", "teste")

## Um só golpe derruba todos, em qualquer ordem: a vitória vem uma vez, e só depois dos filhotes.
func test_grupo_so_e_vencido_depois_dos_filhotes() -> bool:
	var ok := true
	for ids: Array in [["slime_verde"], ["slime_verde", "goblin"], ["goblin", "slime_verde"], ["slime_verde", "slime_verde"]]:
		var grupo := await _grupo(ids)
		for monstro: Monstro in grupo._vivos.duplicate():
			_cortar(monstro)
		var cedo := _vitorias()
		await _tique(5)
		cedo += _vitorias()
		var filhotes := grupo._vivos.duplicate()
		var certos: bool = filhotes.size() == 2 * ids.count("slime_verde") and filhotes.all(func(f: Monstro) -> bool: return f.find_children("*", "MeshInstance3D", true, false)[0].visibility_range_end == Grupo.ALCANCE_VISIVEL)
		for filhote: Monstro in filhotes:
			_cortar(filhote)
		await _tique(5)
		if cedo != 0 or not certos or _vitorias() != 1:
			print("  ", ids, " cedo ", cedo, " filhotes ", filhotes.size(), " vitórias ", _vitorias())
			ok = false
		await _destruir()
	return ok

## Um adulto morre no mesmo golpe que os filhotes do outro.
func test_adulto_e_filhotes_no_mesmo_golpe_vencem_uma_vez() -> bool:
	var grupo := await _grupo(["slime_verde", "slime_verde"])
	var adulto: Monstro = grupo._vivos[1]
	_cortar(grupo._vivos[0])
	await _tique(5)
	_cortar(adulto)
	for m: Monstro in grupo._vivos.duplicate():
		if m.estado != "morto":
			_cortar(m)
	await _tique(5)
	var ok := _vitorias() == 0 and grupo._vivos.size() == 2
	for m: Monstro in grupo._vivos.duplicate():
		_cortar(m)
	ok = ok and _vitorias() == 1
	await _destruir()
	return ok

## Comido pela serpente o último coelho, o grupo volta a nascer, mas a missão não anda.
func test_coelho_comido_nao_e_vitoria_do_heroi() -> bool:
	var ok := true
	for comido: bool in [true, false]:
		var grupo := await _grupo(["coelho"])
		var serpente: Serpente = Grupo.cena_de("serpente").instantiate()
		serpente.position = Vector3(20.0, 0.05, 0.0)
		_arena.add_child(serpente)
		grupo._vivos[0].receber_golpe(9999, serpente if comido else _jogador, true)
		ok = ok and _vitorias() == (0 if comido else 1) and grupo._tempo_desde_morte >= 0.0
		await _destruir()
	return ok

## O herói foge: o reforço vai embora sem ser visto e o bando volta ao que era, podendo uivar de novo. Se algum
## reforço morreu, não uiva mais.
func test_reforco_vai_embora_quando_o_heroi_foge() -> bool:
	var ok := true
	for mata_um: bool in [false, true]:
		var grupo := await _grupo(["packhound"])
		var dono: Packhound = grupo._vivos[0]
		dono.acordar()
		for i in 240:
			await _tique()
			_jogador.vida = _jogador.vida_maxima
			if grupo._vivos.size() == 4:
				break
		var vieram := grupo._vivos.size()
		if mata_um:
			_cortar(grupo._vivos[3])
		_jogador.teletransportar(Vector3(0.0, 0.05, 60.0))
		_jogador.set_physics_process(false)
		_jogador._pivot.rotation = Vector3(0.0, PI, 0.0) # de costas para o bando
		for m: Monstro in grupo._vivos:
			m.estado = "voltando"
		await _tique(120)
		var certo: bool = vieram == 4 and grupo._vivos == [dono] and dono.ja_uivou == mata_um and _vitorias() == 0
		_cortar(dono)
		certo = certo and _vitorias() == 1
		if not certo:
			print("  matou ", mata_um, " vieram ", vieram, " ficaram ", grupo._vivos.size(), " uivou ", dono.ja_uivou, " vitórias ", _vitorias())
		ok = ok and certo
		await _destruir()
	return ok
