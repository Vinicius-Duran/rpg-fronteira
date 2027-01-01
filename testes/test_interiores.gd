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
		jogador.global_position = casa * Vector3(Construtor.x_da_porta(ficha) / 2.0, 0.05, 0.6)
		jogador.velocity = Vector3.ZERO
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

func test_interior_so_aparece_com_o_heroi_perto() -> bool:
	var cena := await _preparar_mundo()
	var firstia: Node3D = cena["mundo"].get_node("Firstia")
	var dentro: Node3D = firstia.get_node("DentroSalaoDaGuilda")
	var jogador: Jogador = cena["jogador"]
	jogador.global_position = Vector3(0.0, 0.0, 60.0)
	await _arvore().process_frame
	await _arvore().process_frame
	var longe := dentro.visible
	jogador.global_position = (firstia.get_node("Postos/recepcionista") as Node3D).global_position + Vector3(0.0, 0.0, 2.5)
	await _arvore().process_frame
	await _arvore().process_frame
	var perto := dentro.visible
	await _destruir(cena["mundo"])
	return not longe and perto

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
