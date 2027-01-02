extends RefCounted
## Por dentro das casas: a câmera cabe na sala e a guilda dá as missões.

func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar_mundo() -> Dictionary:
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().process_frame
	for i in 5:
		await _arvore().physics_frame
	return {"mundo": mundo, "jogador": _arvore().get_first_node_in_group("jogador")}

func _destruir(no: Node) -> void:
	no.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _predios() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(Firstia.DADOS))["predios"]

func test_camera_fica_dentro_da_sala_e_longe_do_heroi() -> bool:
	# Entre a porta e o meio da sala: nunca fura parede nem forro, e quase nunca gruda.
	var cena := await _preparar_mundo()
	cena["mundo"].get_node("Moradores").free()
	var jogador: Jogador = cena["jogador"]
	var braco := jogador.find_child("SpringArm3D", true, false) as SpringArm3D
	var camera := braco.get_node("Camera3D") as Camera3D
	var pivo := jogador.find_child("CameraPivot", true, false) as Node3D
	var tudo := true
	for ficha: Dictionary in _predios():
		if ficha.get("vitrine", false):
			continue
		var casa := Construtor.lugar(ficha) * Transform3D(Basis.IDENTITY, Vector3(0.0, ficha.get("base", 0.0), 0.0))
		jogador.teletransportar(casa * Vector3(Construtor.x_da_porta(ficha) / 2.0, 0.05, 0.6))
		for i in 3:
			await _arvore().process_frame
		var grudada := 0
		var inclinada: bool = Construtor.andares_abertos(ficha) >= ficha["andares"]
		for inclinacao: float in [-35.0, -10.0, 15.0]:
			for giro in range(0, 360, 45):
				pivo.rotation = Vector3(deg_to_rad(inclinacao), deg_to_rad(giro), 0.0)
				await _arvore().physics_frame
				await _arvore().physics_frame
				var onde := casa.affine_inverse() * camera.global_position
				var forro: float = Construtor.andares_abertos(ficha) * Construtor.ANDAR
				if inclinada:
					forro += (ficha["larg"] / 2.0 - absf(onde.x)) * Construtor.INCLINACAO * ficha.get("achatar", 1.0)
				if absf(onde.x) > ficha["larg"] / 2.0 - 0.2 or absf(onde.z) > ficha["comp"] / 2.0 - 0.2 or onde.y > forro - 0.05 or onde.y < 0.03:
					print("    %s, giro %d, inclinação %d: câmera em %s" % [ficha["nome"], giro, inclinacao, onde])
					tudo = false
				grudada += int(braco.get_hit_length() < 0.8)
		if grudada > 2:
			print("    %s: câmera grudada no herói em %d de 24 ângulos" % [ficha["nome"], grudada])
			tudo = false
	await _destruir(cena["mundo"])
	return tudo

func test_interior_so_aparece_com_a_porta_aberta_ou_o_heroi_dentro() -> bool:
	var cena := await _preparar_mundo()
	var firstia: Node3D = cena["mundo"].get_node("Firstia")
	var dentro: Node3D = firstia.get_node("DentroSalaoDaGuilda")
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = Vector3(0.0, 0.0, 60.0)
	await _arvore().process_frame
	await _arvore().process_frame
	var longe := dentro.visible
	# Encostado na parede de fora, com a porta fechada, nada do que há dentro se vê.
	var ficha: Dictionary = _predios().filter(func(f: Dictionary) -> bool: return f["nome"] == "SalaoDaGuilda")[0]
	var casa := Construtor.lugar(ficha) * Transform3D(Basis.IDENTITY, Vector3(0.0, ficha.get("base", 0.0), 0.0))
	jogador.teletransportar(casa * Vector3(-ficha["larg"] / 2.0 - 0.8, 0.1, 0.0))
	for i in 5:
		await _arvore().physics_frame
	await _arvore().process_frame
	var na_parede := dentro.visible
	var luz := dentro.find_children("*", "OmniLight3D", true, false)[0] as OmniLight3D
	jogador.teletransportar(casa * Vector3(Construtor.x_da_porta(ficha), 0.1, ficha["comp"] / 2.0 + 1.5))
	for i in 5:
		await _arvore().physics_frame
	await _arvore().process_frame
	var na_porta := dentro.visible
	var subindo: bool = luz.light_energy < 0.7 * luz.get_meta("energia")
	jogador.teletransportar((firstia.get_node("Postos/recepcionista") as Node3D).global_position + Vector3(0.0, 0.0, 2.5))
	await _arvore().create_timer(1.2).timeout
	var la_dentro := dentro.visible
	var acesa: bool = luz.light_energy > 0.7 * luz.get_meta("energia")
	await _destruir(cena["mundo"])
	if [longe, na_parede, na_porta, subindo, la_dentro, acesa] != [false, false, true, true, true, true]:
		print("    ", [longe, na_parede, na_porta, subindo, la_dentro, acesa])
		return false
	return true

## A rua só deixa de ser desenhada com o herói e a câmera numa casa de portas fechadas; no telhado ela volta.
func test_rua_some_so_de_dentro_da_casa_fechada() -> bool:
	var cena := await _preparar_mundo()
	var jogador: Jogador = cena["jogador"]
	jogador.set_physics_process(false)
	var ficha: Dictionary = _predios().filter(func(f: Dictionary) -> bool: return f["nome"] == "SalaoDaGuilda")[0]
	var casa := Construtor.lugar(ficha) * Transform3D(Basis.IDENTITY, Vector3(0.0, ficha.get("base", 0.0), 0.0))
	var vistas := []
	for ponto: Vector3 in [Vector3(0.0, 0.1, 0.0), Vector3(0.0, Construtor.altura(ficha) + 0.1, 0.0), Vector3(Construtor.x_da_porta(ficha), 0.1, ficha["comp"] / 2.0 - 1.0), Vector3(0.0, 0.1, 30.0)]:
		jogador.teletransportar(casa * ponto)
		await _arvore().create_timer(1.0).timeout
		vistas.append(jogador._camera.get_cull_mask_value(Pecas.NUMERO_DA_RUA))
	# O Armazém tem treliça sem vidro na frente: por ela se vê a rua.
	jogador.teletransportar(Construtor.lugar(_predios().filter(func(f: Dictionary) -> bool: return f["nome"] == "Armazem")[0]) * Vector3(0.0, 0.1, 0.0))
	await _arvore().create_timer(1.0).timeout
	vistas.append(jogador._camera.get_cull_mask_value(Pecas.NUMERO_DA_RUA))
	# A sacada faz sombra no piso de dentro: fica numa camada que a câmera nunca deixa de ver.
	var fachadas: int = cena["mundo"].get_node("Firstia").find_children("*", "GeometryInstance3D", false, false).filter(func(no: GeometryInstance3D) -> bool: return no.layers == Pecas.CAMADA_FACHADA).size()
	await _destruir(cena["mundo"])
	if vistas != [false, true, true, true, true] or fachadas == 0:
		print("    rua desenhada no salão, no telhado, à porta aberta, fora e no armazém: ", vistas, "; peças de fachada com sombra: ", fachadas)
		return false
	return true

func test_tudo_que_se_le_nas_casas_tem_texto() -> bool:
	var usados := {}
	for ficha: Dictionary in _predios():
		for ponto: Array in ficha.get("pontos", []):
			var dados: Variant = Conversa.TEXTOS
			for parte: String in ponto[0].split("/"):
				dados = dados.get(parte, {})
			if not (dados.has("nome") and dados.has("oficio") and (dados.has("texto") or dados.has("servico"))):
				print("    sem texto: ", ponto[0])
				return false
			usados[ponto[0]] = true
		if not ficha.get("vitrine", false) and not usados.has("casas/" + ficha["nome"]):
			print("    nada conta quem mora em ", ficha["nome"])
			return false
	return usados.size() == Conversa.TEXTOS.casas.size() + 1

## De algum lugar livre no chão o aviso tem de ser o de cada ponto e de cada morador das casas.
func test_todo_ponto_e_morador_de_casa_se_alcanca_do_chao() -> bool:
	var cena := await _preparar_mundo()
	var firstia: Node3D = cena["mundo"].get_node("Firstia")
	var jogador: Jogador = cena["jogador"]
	jogador.process_mode = Node.PROCESS_MODE_DISABLED
	var interacao := Interacao.new()
	_arvore().root.add_child(interacao)
	interacao.jogador = jogador
	var espaco := firstia.get_world_3d().direct_space_state
	var corpo := PhysicsShapeQueryParameters3D.new()
	corpo.shape = CapsuleShape3D.new()
	corpo.shape.radius = 0.35
	corpo.shape.height = 1.75
	corpo.collision_mask = jogador.collision_mask
	corpo.exclude = [jogador.get_rid()]
	var tudo := true
	var quantos := 0
	for ficha: Dictionary in _predios():
		var casa := Construtor.lugar(ficha) * Transform3D(Basis.IDENTITY, Vector3(0.0, ficha.get("base", 0.0), 0.0))
		var alvos := _arvore().get_nodes_in_group("dentro_" + ficha["nome"])
		if ficha.get("aberto", false):
			alvos += firstia.get_node("Dentro" + ficha["nome"]).get_children().filter(func(no: Node) -> bool: return no is QuadroMissoes)
		for alvo: Node3D in alvos:
			quantos += 1
			if alvo is Morador and alvo.dados.get("espera", "") == "sentado":
				var quadril := alvo.global_transform * Vector3(0.0, 1.3, 0.3)
				var assento := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(quadril, quadril + Vector3.DOWN * 0.9, corpo.collision_mask, [jogador.get_rid(), alvo.get_rid()]))
				if assento.is_empty():
					print("    %s: %s está sentado no ar" % [ficha["nome"], alvo.dados.nome])
					tudo = false
			var achou := false
			var centro := casa.affine_inverse() * alvo.global_position
			for i in 625:
				var onde := Vector3(centro.x + (i % 25 - 12) * 0.25, snappedf(centro.y, 3.0), centro.z + (i / 25 - 12) * 0.25)
				if absf(onde.x) > ficha["larg"] / 2.0 - 0.3 or absf(onde.z) > ficha["comp"] / 2.0 - 0.3:
					continue
				var pe := casa * onde
				var chao := espaco.intersect_ray(PhysicsRayQueryParameters3D.create(pe + Vector3.UP * 0.5, pe + Vector3.DOWN * 0.2, corpo.collision_mask, [jogador.get_rid()]))
				if chao.is_empty() or absf(chao.position.y - pe.y) > 0.1:
					continue
				corpo.transform = Transform3D(Basis.IDENTITY, chao.position + Vector3.UP * 0.9)
				if not espaco.intersect_shape(corpo, 1).is_empty():
					continue
				jogador.global_position = chao.position
				if interacao.mais_perto() == alvo:
					achou = true
					break
			if not achou:
				print("    %s: não se alcança %s" % [ficha["nome"], alvo.get("chave") if alvo is QuadroMissoes else alvo.dados.nome])
				tudo = false
	interacao.free()
	await _destruir(cena["mundo"])
	return tudo and quantos > 40

func test_guilda_apresenta_aceita_e_paga_uma_vez() -> bool:
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	_arvore().root.add_child(jogador)
	await _arvore().process_frame
	var p := Jogo.partida
	p.personagem = {"nome": "Ayla"}
	var passos := [p.etapa_da_missao()]
	for i in 5:
		p.feitos.registrar("matou", "coelho", "campos", 1)
	var cedo := QuadroMissoes.entregar() # fez o pedido, mas ainda não falou com a guilda
	QuadroMissoes.combinar("falou", "guilda")
	passos.append(p.etapa_da_missao())
	var sem_aceitar := QuadroMissoes.entregar()
	QuadroMissoes.combinar("aceitou", "coelhos")
	passos.append(p.etapa_da_missao())
	var paga := QuadroMissoes.entregar()
	passos.append(p.etapa_da_missao())
	QuadroMissoes.combinar("aceitou", "trilha")
	passos.append(p.etapa_da_missao())
	var de_novo := QuadroMissoes.entregar()
	# Partida de antes da guilda, sem personagem, continua de onde estava.
	p.personagem = {}
	p.feitos = Feitos.new()
	p.feitos.registrar("venceu_grupo", "trilha", "borda", 1)
	passos.append(p.etapa_da_missao())
	var ouro := p.inventario.ouro
	await _destruir(jogador)
	return cedo.is_empty() and sem_aceitar.is_empty() and paga.get("id") == "coelhos" and de_novo.is_empty() \
		and ouro == 30 and passos == ["apresentar", "aceitar", "pronta", "aceitar", "andamento", "pronta"]

func test_recepcionista_recebe_o_heroi_novo_e_a_praca_so_aponta() -> bool:
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	_arvore().root.add_child(jogador)
	await _arvore().process_frame
	Jogo.partida.personagem = {"nome": "Ayla"}
	var praca := QuadroMissoes.new()
	_arvore().root.add_child(praca)
	var mirena := Morador.criar("recepcionista")
	mirena.position = Vector3(0.0, 0.0, -2.0)
	_arvore().root.add_child(mirena)
	await _arvore().process_frame
	var tela := Conversa.abrir(praca)
	var so_aponta := tela.find_children("*", "Button", true, false).size() == 1
	tela.fechar()
	await _arvore().process_frame
	tela = Conversa.abrir(mirena)
	# Apresenta-se, aceita o primeiro serviço: sempre o primeiro botão.
	for i in 2:
		for botao: Button in tela.find_children("*", "Button", true, false):
			if not botao.is_queued_for_deletion():
				botao.pressed.emit()
				break
		await _arvore().process_frame
	var etapa := Jogo.partida.etapa_da_missao()
	tela.fechar()
	var capitao_manda: bool = not Morador.todos().capitao.has("servico")
	for no: Node in [praca, mirena, jogador]:
		await _destruir(no)
	if not so_aponta or etapa != "andamento":
		print("    praça só aponta: %s, etapa: %s" % [so_aponta, etapa])
	return so_aponta and etapa == "andamento" and capitao_manda

func test_armeiro_vende_espada_e_armadura_dentro_da_loja() -> bool:
	var cena := await _preparar_mundo()
	var armeiro: Morador = cena["mundo"].get_node("Moradores/armeiro")
	var p := Jogo.partida
	p.personagem = {"nome": "Ayla"}
	p.progressao.nivel = 1
	p.inventario.ouro = 5000
	cena["jogador"].teletransportar(armeiro.global_transform * Vector3(0.0, 0.0, -1.8)) # do outro lado do balcão
	for i in 3:
		await _arvore().physics_frame
	var perto: bool = cena["mundo"].get_node("HUD")._interacao.mais_perto() == armeiro
	armeiro.interagir(cena["jogador"])
	var tela := _arvore().root.get_child(-1) as Conversa
	var peca := Armadura.peca("couro_tronco")
	var espada: String = Loja.ITENS.nomes_espadas[1]
	var textos := Conversa.TEXTOS
	var apertou := true
	# Espada, volta ao começo da lista, e daí conjunto e peça, como o jogador faz.
	for comeco: String in [textos.servicos.espadas.opcao, espada, textos.armaduras.opcao, "Conjunto do " + Armadura.DADOS.conjuntos.couro.nome, peca.nome]:
		var linhas := tela.find_children("*", "Button", true, false).filter(func(b: Button) -> bool:
			return not b.is_queued_for_deletion() and b.text.begins_with(comeco))
		if linhas.size() != 1:
			print("    %d linhas com '%s'" % [linhas.size(), comeco])
			apertou = false
			break
		linhas[0].pressed.emit()
		await _arvore().process_frame
	var gasto := 5000 - p.inventario.ouro
	var ok: bool = perto and apertou and p.inventario.espada == 2 and p.armaduras.tronco == "couro_tronco" \
		and gasto == Loja.preco("espada_2") + int(peca.preco)
	if not ok:
		print("    perto: %s, espada %d, tronco '%s', gastou %d" % [perto, p.inventario.espada, p.armaduras.tronco, gasto])
	tela.fechar()
	await _destruir(cena["mundo"])
	return ok
