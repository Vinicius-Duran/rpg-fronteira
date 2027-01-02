extends RefCounted
## A Floresta da Alvorada a pé: da entrada ao posto da guilda e de volta, os desvios, os baús e onde cada
## monstro nasce. Usa as caminhadas de test_terreno.gd.

const ENTRADA := Vector2(0.0, -108.0)
const PORTAO := Vector2(0.0, 368.0)
## A vila fica fora da malha dos monstros: do portão ao balcão vai-se pela rua, e o último ponto é a porta.
const RUA := [Vector2(0, 380), Vector2(0, 405), Vector2(0, 420), Vector2(1.6, 421.9), Vector2(7.2, 424.5), Vector2(7.2, 431.5), Vector2(1.6, 434.2), Vector2(0, 438), Vector2(0, 452), Vector2(0, 459)]


static func caminhada() -> RefCounted:
	var t: RefCounted = load("res://testes/test_terreno.gd").new()
	t.cena_da_regiao = "res://mundo/regioes/alvorada.tscn"
	t.floresta = "res://mundo/regioes/alvorada/floresta_da_alvorada.tscn"
	t.entrada = ENTRADA
	t.fundo = Vector3(0.0, 12.0, 360.0)
	return t


func test_da_entrada_ao_posto_da_guilda_e_de_volta() -> bool:
	var t := caminhada()
	var cena: Dictionary = await t._preparar_mundo()
	cena["mundo"].get_node("Moradores").queue_free() # quem passeia pode estar na frente
	var jogador: Jogador = cena["jogador"]
	var entrada: Vector3 = t._no_chao(ENTRADA.x, ENTRADA.y)
	var portao: Vector3 = t._no_chao(PORTAO.x, PORTAO.y)
	var ida: PackedVector3Array = t._caminho(cena["mapa"], entrada, portao)
	var chega := ida.size() > 2 and ida[-1].distance_to(portao) < 2.0
	for p: Vector2 in RUA:
		ida.append(t._no_chao(p.x, p.y))
	jogador.global_position = entrada
	jogador.velocity = Vector3.ZERO
	var motivo: String = await t._percorrer(jogador, ida, 1.0)
	var na_vila := Regiao.aberta.local_de(jogador.global_position) == "secondil"
	if motivo == "":
		ida.reverse()
		motivo = await t._percorrer(jogador, ida, 1.5)
	var voltou: bool = t._plano(jogador.global_position).distance_to(ENTRADA) < 3.0
	await t._destruir(cena["mundo"])
	return chega and na_vila and motivo == "" and voltou


func test_desvios_se_ligam_a_pe() -> bool:
	# Lagoa, árvore oca, cogumelos, forte, outra margem, cascata, toca, acampamento e portão.
	var t := caminhada()
	var cena: Dictionary = await t._preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	var paradas := [ENTRADA, Vector2(-42, -36), Vector2(-3, 62), Vector2(-66, 104), Vector2(64, 112), Vector2(0, 182), Vector2(-56, 222), Vector2(54, 218), Vector2(24, 300), PORTAO]
	jogador.global_position = t._no_chao(ENTRADA.x, ENTRADA.y)
	jogador.velocity = Vector3.ZERO
	var ok := true
	for p: Vector2 in paradas.slice(1):
		var alvo: Vector3 = t._no_chao(p.x, p.y)
		var caminho: PackedVector3Array = t._caminho(cena["mapa"], jogador.global_position, alvo)
		if caminho.is_empty() or t._plano(caminho[-1]).distance_to(p) > 2.5:
			print("  sem caminho até ", p, ": para em ", "" if caminho.is_empty() else str(caminho[-1]))
			ok = false
			continue
		if await t._percorrer(jogador, caminho, 1.5) != "":
			ok = false
			jogador.global_position = alvo
	await t._destruir(cena["mundo"])
	return ok


func test_baus_alcancaveis_andando() -> bool:
	return await caminhada().test_baus_do_chao_alcancaveis_andando()


func test_nenhum_bau_debaixo_dagua() -> bool:
	var t := caminhada()
	var cena: Dictionary = await t._preparar_mundo()
	var regiao: Node3D = cena["mundo"]
	var aguas: Array = ["Corrego", "CorregoBaixo", "Poco", "Lagoa"].map(func(nome: String) -> Node: return regiao.find_child(nome, true, false))
	var coberto := func(p: Vector3) -> bool:
		return aguas.any(func(agua: MeshInstance3D) -> bool:
			return not agua.mesh.generate_triangle_mesh().intersect_ray(agua.global_transform.affine_inverse() * p, Vector3.UP).is_empty())
	var ok: bool = coberto.call(t._no_chao(-64.0, -36.0)) # o fundo da lagoa: a prova enxerga a água
	var baus := regiao.get_tree().get_nodes_in_group("baus")
	for bau: Bau in baus:
		if coberto.call(bau.global_position + Vector3.UP * 0.3):
			print("  ", bau.id, " está debaixo d'água")
			ok = false
	await t._destruir(regiao)
	return ok and baus.size() == 6


func test_monstros_nascem_onde_da_para_andar() -> bool:
	return await caminhada().test_monstros_nascem_onde_da_para_andar()


## Correndo contra a borda em todo o contorno, o herói não sai do mapa nem cai dele.
func test_ninguem_sai_da_regiao() -> bool:
	var t := caminhada()
	var cena: Dictionary = await t._preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	jogador.invulneravel = true
	var ok := true
	for z in range(-100, 360, 20):
		for lado: float in [-1.0, 1.0]:
			# Parte do ponto andável mais para fora daquela altura e corre para fora.
			var de: Vector3 = NavigationServer3D.map_get_closest_point(cena["mapa"], t._no_chao(0.0, z))
			jogador.global_position = de + Vector3.UP * 0.2
			jogador.velocity = Vector3.ZERO
			Input.action_press("frente")
			Input.action_press("correr")
			for i in 60 * 14:
				t._virar(jogador, jogador.global_position + Vector3(lado * 10.0, 0.0, 0.0))
				if i % 90 == 89:
					jogador.pular()
				await jogador.get_tree().physics_frame
			var p := jogador.global_position
			if absf(p.x) > 140.0 or p.y < Mundo.altura_em(p.x, p.z) - 0.6:
				print("  saiu por ", p, " partindo de ", de)
				ok = false
	Input.action_release("frente")
	Input.action_release("correr")
	await t._destruir(cena["mundo"])
	return ok
