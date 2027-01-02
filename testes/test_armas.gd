extends RefCounted
# As oito armas do herói e os atributos da classe (issue 54).

const OUTRAS := ["laminas", "espada_longa", "machado", "lanca", "arco", "cajado", "punhos"]
const TODAS := ["espada", "laminas", "espada_longa", "machado", "lanca", "arco", "cajado", "punhos"]
const HABILIDADES := ["respiracao_agua", "getsuga", "chidori", "azul", "shunpo", "segunda_marcha", "kamehameha", "vazio_ilimitado"]

var _arena: Node3D

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

## Herói criado com `personagem` e um monstro parado à frente, perto ou longe conforme a arma.
func _preparar(personagem: Dictionary) -> Array:
	Jogo.nova(0)
	Jogo.partida.personagem = personagem
	Jogo.partida.progressao.nivel = 6 # no ar já ataca e mergulha
	_arena = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(_arena)
	await _arvore().process_frame
	_arvore().get_first_node_in_group("monstros").free()
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	jogador.teletransportar(Vector3(0.0, 0.05, 4.0))
	jogador._visual.basis = Basis()
	var monstro: Monstro = load("res://atores/monstro.tscn").instantiate()
	monstro.position = Vector3(0.0, 0.05, 4.0 - (7.0 if _de_longe(personagem) else 1.4))
	_arena.add_child(monstro)
	monstro.vida = 100000
	monstro.paralisar(999.0)
	await _avancar(0.3)
	return [jogador, monstro]

func _de_longe(personagem: Dictionary) -> bool:
	return Personagem.arma(personagem) in ["arco", "cajado"]

func _destruir() -> void:
	Input.action_release("leve")
	_arena.queue_free()
	Jogo.nova(0)
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame

func _ate(condicao: Callable, limite: float = 4.0) -> bool:
	for i in ceili(limite * Engine.physics_ticks_per_second):
		if condicao.call():
			return true
		await _arvore().physics_frame
	return false

func _falhou(ok: bool, onde: String) -> bool:
	if not ok:
		print("  falhou: ", onde)
	return not ok

## Cada golpe leve da sequência fere, na ordem, e a sequência recomeça no fim. O golpe final pode ser
## corpo a corpo mesmo em arma de longe (o cajado bate no chão): aí o monstro vem para perto.
func test_sequencia_de_cada_arma_fere() -> bool:
	var ok := true
	for arma: String in OUTRAS:
		var cena := await _preparar({"arma": arma})
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		var total := jogador._finalizadores().size()
		for n in range(1, total + 1):
			var golpe: Dictionary = jogador._golpes["leve%d" % n]
			monstro.velocity = Vector3.ZERO
			monstro._empurrao = Vector3.ZERO
			monstro.global_position = jogador.global_position + Vector3.FORWARD * (7.0 if golpe.has("projetil") else 1.3)
			monstro.reset_physics_interpolation()
			var antes := monstro.vida
			jogador.atacar("leve")
			var certo := jogador._golpe_atual == golpe
			certo = await _ate(func() -> bool: return monstro.vida < antes, 2.0) and certo
			certo = await _ate(func() -> bool: return jogador.estado == "livre", 2.0) and certo
			ok = ok and not _falhou(certo, "%s leve%d" % [arma, n])
		ok = ok and not _falhou(jogador._combo == 0, arma + " não recomeça")
		await _destruir()
	return ok

func test_golpe_carregado_de_cada_arma_fere() -> bool:
	var ok := true
	for arma: String in OUTRAS:
		var cena := await _preparar({"arma": arma})
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		var nomes := jogador._finalizadores()
		for n in nomes.size():
			var golpe: Dictionary = jogador._golpes[nomes[n]]
			await _ate(func() -> bool: return jogador.estado == "livre" and jogador.is_on_floor())
			monstro._empurrao = Vector3.ZERO
			monstro.velocity = Vector3.ZERO
			monstro.global_position = jogador.global_position + Vector3.FORWARD * (7.0 if golpe.has("projetil") else 1.5)
			monstro.reset_physics_interpolation()
			var antes := monstro.vida
			jogador._combo = n
			Input.action_press("leve")
			jogador._segurando = 0.3
			jogador._iniciar_carga()
			var certo := jogador.estado == "carregando"
			await _avancar(0.3)
			Input.action_release("leve")
			jogador._segurando = -1.0
			certo = await _ate(func() -> bool: return monstro.vida < antes, 2.5) and certo
			ok = ok and not _falhou(certo, "%s %s" % [arma, nomes[n]])
			await _ate(func() -> bool: return jogador.estado == "livre")
		await _destruir()
	return ok

func test_ataque_no_ar_e_mergulho_de_cada_arma_ferem() -> bool:
	var ok := true
	for arma: String in OUTRAS:
		var cena := await _preparar({"arma": arma})
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		jogador.pular()
		await _avancar(0.25)
		var antes := monstro.vida
		var atacou := jogador.atacar("leve") and jogador._golpe_aereo
		atacou = await _ate(func() -> bool: return monstro.vida < antes, 1.5) and atacou
		ok = ok and not _falhou(atacou, arma + " no ar")
		await _ate(func() -> bool: return jogador.estado == "livre" and jogador.is_on_floor() and monstro.is_on_floor(), 6.0)
		monstro._empurrao = Vector3.ZERO
		monstro.global_position = jogador.global_position + Vector3.FORWARD * (5.0 if _de_longe({"arma": arma}) else 1.4)
		jogador.pular()
		await _avancar(0.35)
		antes = monstro.vida
		var mergulhou := jogador.atacar("pesado")
		mergulhou = await _ate(func() -> bool: return monstro.vida < antes, 2.0) and mergulhou
		ok = ok and not _falhou(mergulhou, arma + " mergulho")
		await _destruir()
	return ok

func test_aparar_e_esquivar_com_cada_arma() -> bool:
	var ok := true
	for arma: String in OUTRAS:
		var cena := await _preparar({"arma": arma})
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		monstro.global_position = jogador.global_position + Vector3.FORWARD * 1.4
		var vida := jogador.vida
		var antes := monstro.vida
		var aparou := jogador.aparar(Vector3.ZERO)
		await _arvore().physics_frame
		jogador.receber_golpe(10, monstro)
		aparou = aparou and jogador.vida == vida and monstro.vida < antes
		ok = ok and not _falhou(aparou, arma + " aparo")
		await _ate(func() -> bool: return jogador.estado == "livre")
		ok = ok and not _falhou(jogador.esquivar(Vector3.BACK), arma + " esquiva")
		await _destruir()
	return ok

## Só no clique, pelos dados: nenhuma arma some nem domina diante da espada. As outras formas de lutar
## estão em test_dano_das_armas.gd.
func test_so_no_clique_as_armas_ficam_perto_da_espada() -> bool:
	var ok := true
	var da_espada := _por_segundo("espada")
	for arma: String in OUTRAS:
		var parte := _por_segundo(arma) / da_espada
		print("  %s: %.2f da espada" % [arma, parte])
		ok = ok and not _falhou(parte > 0.6 and parte < 1.3, arma)
	return ok

func _por_segundo(arma: String) -> float:
	var golpes := Jogador.golpes_de(arma)
	var quantos: int = Jogador.COMBATE.armas.get(arma, {}).get("finalizadores", Jogador.COMBATE.finalizadores).size()
	var mult := 0.0
	var tempo := 0.0
	for n in range(1, quantos + 1):
		var g: Dictionary = golpes["leve%d" % n]
		var regra: Dictionary = g.get("projetil", {})
		mult += float(g.mult) * int(g.get("acertos", 1)) * (1.0 + (int(regra.get("leque", 1)) - 1) * float(regra.get("repetido", 0.0)))
		tempo += (float(g.livre) - float(g.inicio)) / float(g.get("ritmo", 1.0))
	return mult / tempo

func test_habilidades_funcionam_com_cada_arma() -> bool:
	var ok := true
	for arma: String in TODAS:
		var cena := await _preparar({"arma": arma})
		var jogador: Jogador = cena[0]
		var monstro: Monstro = cena[1]
		for id: String in HABILIDADES:
			await _ate(func() -> bool: return jogador.estado == "livre" and not jogador.habilidade_em_curso(), 8.0)
			monstro._empurrao = Vector3.ZERO
			monstro.velocity = Vector3.ZERO
			monstro.global_position = jogador.global_position + jogador._visual.basis * Vector3.FORWARD * 2.0
			monstro.reset_physics_interpolation()
			jogador.energia.atual = jogador.energia.maximo
			var habilidade := jogador._criar_habilidade(id)
			var antes := monstro.vida
			var certo := habilidade.usar(jogador)
			if certo and not id in ["segunda_marcha", "vazio_ilimitado", "shunpo"]:
				certo = await _ate(func() -> bool: return monstro.vida < antes, 6.0)
			ok = ok and not _falhou(certo, "%s com %s" % [id, arma])
		var voltou := await _ate(func() -> bool: return jogador.estado == "livre" and not jogador.habilidade_em_curso(), 12.0)
		ok = ok and not _falhou(voltou and jogador._pecas[0].is_visible_in_tree(), "arma some depois das habilidades: " + arma)
		await _destruir()
	return ok

func test_montar_de_novo_troca_a_arma_sem_sobra() -> bool:
	var heroi: Node3D = load("res://modelos/personagens/heroi.glb").instantiate()
	_arvore().root.add_child(heroi)
	var esqueleto: Skeleton3D = heroi.find_child("Skeleton3D", true, false)
	var limpo := esqueleto.get_child_count()
	Jogador.montar_arma(heroi, "espada", 1)
	var com_espada := esqueleto.get_child_count()
	for arma: String in TODAS:
		for nivel in [1, 2, 3]:
			Jogador.montar_arma(heroi, arma, nivel)
	Jogador.montar_arma(heroi, "espada", 1)
	var ok := com_espada > limpo and esqueleto.get_child_count() == com_espada
	heroi.queue_free()
	await _arvore().process_frame
	return ok

func test_partida_sem_personagem_continua_com_a_espada_de_sempre() -> bool:
	var cena := await _preparar({})
	var jogador: Jogador = cena[0]
	var ok: bool = jogador._arma == "espada" and jogador._golpes == Jogador.GOLPES and jogador._finalizadores() == Jogador.COMBATE.finalizadores \
		and jogador.vida_maxima == Progressao.vida_max(jogador.nivel) and jogador.folego.maximo == 100.0 and jogador.energia.maximo == 100.0 \
		and jogador.calcular_dano(1.0) == Combate.dano(jogador.dano_base, jogador.nivel, 1.0) \
		and Loja.nome_da_arma(1) == "Espada de bronze" and Loja.icone_da_arma(1) == "espada_1"
	await _destruir()
	return ok

func test_atributos_valem_no_heroi() -> bool:
	var p := {"nome": "Ana", "classe": "guerreiro", "subclasse": "guardiao", "origem": "andarilho", "arma": "espada"}
	for classe: String in Personagem.DADOS.classes: # a classe do guardião, seja qual for a chave
		if Personagem.DADOS.classes[classe].subclasses.has("guardiao"):
			p.classe = classe
	var a := Personagem.atributos(p)
	var cena := await _preparar(p)
	var jogador: Jogador = cena[0]
	var ok: bool = a.defesa > 1.1 and a.dano < 1.0 and jogador.vida_maxima == roundi(Progressao.vida_max(jogador.nivel) * a.vida) \
		and is_equal_approx(jogador.folego.maximo, 100.0 * a.folego) and is_equal_approx(jogador.energia.maximo, 100.0 * a.energia) \
		and jogador.calcular_dano(1.0) == Combate.dano(jogador.dano_base, jogador.nivel, a.dano)
	var antes := jogador.vida
	jogador.receber_golpe(40, cena[1])
	ok = ok and antes - jogador.vida == roundi(40.0 / a.defesa)
	await _destruir()
	cena = await _preparar({})
	jogador = cena[0]
	jogador._atributos.velocidade = 1.5
	cena[1].free()
	Input.action_press("frente")
	await _avancar(0.6)
	var rapida := jogador._no_plano(jogador.velocity).length()
	Input.action_release("frente")
	ok = ok and is_equal_approx(rapida, Jogador.VELOCIDADE_ANDAR * 1.5)
	await _destruir()
	return ok

func test_critico_fere_mais_so_quando_o_sorteio_cai_na_sorte() -> bool:
	var cena := await _preparar({})
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	var danos: Array[int] = []
	for par: Array in [[0.2, 0.19], [0.2, 0.2], [0.0, 0.0]]: # [sorte, sorteado]
		jogador._atributos.sorte = par[0]
		jogador.sorteio = func() -> float: return par[1]
		var antes := monstro.vida
		jogador.ferir(monstro, 50)
		danos.append(antes - monstro.vida)
	await _destruir()
	return str(danos) == "[90, 50, 50]"

func test_loja_ferreiro_e_inventario_tratam_a_arma_do_heroi() -> bool:
	var ok := true
	for arma: String in OUTRAS:
		Jogo.nova(0)
		Jogo.partida.personagem = {"arma": arma}
		var inv := Jogo.partida.inventario
		inv.ouro = 1000
		inv.itens = {"presa_vorpal": 3}
		var nomes := {}
		for nivel in [1, 2, 3]:
			nomes[Loja.nome_da_arma(nivel)] = true
			ok = ok and not _falhou(Casa.icone_de(Loja.icone_da_arma(nivel)) != null, "ícone de " + arma)
		ok = ok and nomes.size() == 3 and not nomes.has("Espada de bronze") and Conversa.TEXTOS.armas.has(arma)
		ok = ok and Loja.reforcar() and inv.dano_da_espada(Loja.ITENS) == 14
		ok = ok and Loja.comprar("espada_2") and inv.dano_da_espada(Loja.ITENS) == 18 and inv.ouro == 860
	Jogo.nova(0)
	return ok

func test_machado_quebra_a_postura_menos_a_de_chefe() -> bool:
	var cena := await _preparar({"arma": "machado"})
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	var golpe: Dictionary = jogador._golpes.pesado
	jogador.acertar_monstro(golpe, 0.0, monstro, Vector3.FORWARD, monstro.global_position, true)
	var ok := monstro.estado == "atordoado"
	monstro._acabar_atordoamento()
	monstro.estado = "perseguindo"
	monstro._dados = monstro._dados.duplicate()
	monstro._dados.interrompivel = false
	jogador.acertar_monstro(golpe, 0.0, monstro, Vector3.FORWARD, monstro.global_position, true)
	ok = ok and monstro.estado != "atordoado"
	await _destruir()
	return ok

func test_investida_da_lanca_atravessa_e_volta_a_esbarrar() -> bool:
	var cena := await _preparar({"arma": "lanca"})
	var jogador: Jogador = cena[0]
	var monstro: Monstro = cena[1]
	monstro.global_position.z = jogador.global_position.z - 2.5
	var antes := monstro.vida
	jogador._iniciar_golpe("investida")
	await _ate(func() -> bool: return jogador.estado == "livre")
	var ok := monstro.vida < antes and jogador.global_position.z < monstro.global_position.z - 0.5 and jogador.get_collision_exceptions().is_empty()
	await _destruir()
	return ok

func test_pontos_de_atributo_chegam_ao_heroi() -> bool:
	var cena := await _preparar({})
	var jogador: Jogador = cena[0]
	var dano := jogador.calcular_dano(10.0)
	var ok := dano == jogador.calcular_dano_de_habilidade(10.0)
	ok = ok and Jogo.partida.gastar_ponto("forca", 10) and Jogo.partida.gastar_ponto("tecnica", 10)
	jogador.atualizar_atributos()
	ok = ok and jogador.calcular_dano(10.0) > dano and jogador.calcular_dano_de_habilidade(10.0) > jogador.calcular_dano(10.0)
	await _destruir()
	return ok
