extends RefCounted
## Regiões em cena própria: atravessar e voltar, cair longe de casa, acordar onde se dormiu e o mapa.
## A de teste é testes/regiao_teste.tscn, ligada a Firstia por uma passagem posta aqui, nos campos.

const Teste := preload("res://testes/regiao_teste.gd")
const SALVO := "user://teste_regioes_%d.json"
const PASSAGEM := Vector3(20.0, 0.0, 60.0)


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _avancar(segundos: float) -> void:
	for i in ceili(segundos * Engine.physics_ticks_per_second):
		await _arvore().physics_frame


func _ate(pronto: Callable, segundos: float = 20.0) -> bool:
	var fim := Time.get_ticks_msec() + segundos * 1000.0
	while not pronto.call():
		if Time.get_ticks_msec() > fim:
			return false
		await _arvore().physics_frame
	return true


func _cena() -> Regiao:
	return _arvore().current_scene as Regiao


## Firstia como a cena de verdade, com uma passagem para a região de teste nos campos.
func _abrir() -> Jogador:
	Teste.registrar()
	Jogo.caminho_salvo = SALVO
	Jogo.nova(1)
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	_por_passagem(mundo)
	_arvore().root.add_child(mundo)
	_arvore().current_scene = mundo
	await _avancar(0.3)
	return mundo._jogador


func _por_passagem(mundo: Mundo) -> void:
	var chao := Vector3.UP * Mundo.terreno_de_firstia().altura(PASSAGEM.x, PASSAGEM.z)
	var passagem: Passagem = load("res://mundo/passagem.tscn").instantiate()
	passagem.destino = "teste"
	passagem.chegada = "entrada"
	passagem.position = PASSAGEM + chao
	mundo.add_child(passagem)


func _fechar() -> void:
	Input.action_release("frente")
	await _ate(func() -> bool: return not Travessia.em_curso)
	_arvore().unload_current_scene()
	await _avancar(0.1)
	Teste.retirar()
	Jogo.caminho_salvo = Jogo.CAMINHO_SALVO
	Jogo.espaco = 0
	for fim in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SALVO % 1 + fim):
			DirAccess.remove_absolute(SALVO % 1 + fim)


## Anda para a passagem com a tecla, como quem joga, e espera chegar do outro lado.
func _atravessar(jogador: Jogador, passagem: Vector3, de: Vector3) -> bool:
	var antes := _cena()
	jogador.teletransportar(passagem + de + Vector3.UP * 0.3)
	jogador._pivot.rotation.y = atan2(de.x, de.z)
	await _avancar(0.3)
	Input.action_press("frente")
	var saiu := await _ate(func() -> bool: return Travessia.em_curso)
	Input.action_release("frente")
	return saiu and await _ate(func() -> bool: return not Travessia.em_curso) and _cena() != antes


func _confere(provas: Dictionary) -> bool:
	for prova: String in provas:
		if not provas[prova]:
			print("  não: ", prova)
	return provas.values().all(func(v: bool) -> bool: return v)


func test_ida_e_volta_sem_perder_nada() -> bool:
	var jogador := await _abrir()
	var p := Jogo.partida
	p.inventario.ouro = 321
	p.inventario.adicionar("pocao", 2)
	p.missoes.indice = 1
	p.relogio.segundos = 200.0
	jogador.vida = 37
	jogador.energia.atual = 20.0
	var arma := jogador._arma
	var peca := jogador._pecas[0]
	var itens := p.inventario.itens.duplicate()
	var chao := Vector3.UP * Mundo.altura_em(PASSAGEM.x, PASSAGEM.z)
	var foi := await _atravessar(jogador, PASSAGEM + chao, Vector3(0, 0, -4))
	if not foi:
		await _fechar()
		return false
	var nova := _cena()
	var hud: HUD = nova.get_node("HUD")
	await _avancar(0.2)
	var ok := _confere({
		"é a região de teste": nova.id == "teste" and Regiao.aberta == nova,
		"o mesmo herói": nova.get_node("%Jogador") == jogador and _arvore().get_nodes_in_group("jogador").size() == 1,
		"uma região só": _arvore().get_nodes_in_group("mundo").size() == 1,
		"vida": jogador.vida == 37,
		"energia": jogador.energia.atual >= 20.0 and jogador.energia.atual < jogador.energia.maximo,
		"arma na mão": jogador._arma == arma and is_instance_valid(peca) and peca.is_inside_tree(),
		"bolsa e missão": Jogo.partida == p and p.inventario.ouro == 321 and p.inventario.itens == itens and p.missoes.indice == 1,
		"de pé na entrada": Vector2(jogador.global_position.x, jogador.global_position.z).distance_to(Vector2(0, 12)) < 1.0 and jogador.is_on_floor(),
		"de frente para dentro": jogador.direcao_frente().dot(Vector3.BACK) > 0.99,
		"controle de volta": jogador.estado == "livre" and not jogador.invulneravel,
		"câmera do herói": jogador._camera.is_current(),
		"chão desta região": is_equal_approx(Mundo.altura_em(0.0, 60.0), 4.0),
		"nome na tela": (hud._caixa_regiao.get_child(0) as Label).text == "Campo de teste",
		"barra de vida": hud._barra_vida.value == 37.0,
		"descoberto": "campo_teste" in p.descobertos,
		"guardado": "campo_teste" in Salvamento.carregar(SALVO % 1).get("descobertos", []),
		"relógio anda": p.relogio.segundos > 200.0,
		"monstros no morro": nova.get_node("Bando").get_children().all(func(m: Node3D) -> bool: return m.global_position.y > 2.0),
	})
	# A volta: Firstia não tem a chegada "da_teste", então cai na pousada, mas não trava.
	var voltou := await _atravessar(jogador, Vector3(0, 0, 4), Vector3(0, 0, 4))
	ok = _confere({
		"voltou a Firstia": voltou and _cena() is Mundo and _cena().get_node("%Jogador") == jogador,
		"ainda com a mesma vida": jogador.vida == 37 and p.inventario.ouro == 321 and jogador._arma == arma,
	}) and ok
	# O HUD novo escuta o herói, e cair aqui leva à pousada uma vez só.
	p.inventario.ouro = 100
	jogador.receber_golpe(9999, jogador)
	ok = _confere({"uma multa só": p.inventario.ouro == 90, "na pousada": jogador.global_position.distance_to(_cena().ponto_da_pousada().global_position) < 0.5}) and ok
	await _fechar()
	return ok


func test_cair_longe_volta_a_cidade_em_que_dormiu() -> bool:
	var jogador := await _abrir()
	var p := Jogo.partida
	Travessia.ir(_cena(), "teste", "pousada_vila_teste")
	await _ate(func() -> bool: return not Travessia.em_curso)
	var chegou: bool = _cena().id == "teste" and _cena().local_atual == "vila_teste" and p.dormiu.regiao == "firstia"
	# Ainda não dormiu na vila: a queda leva de volta a Firstia.
	p.inventario.ouro = 100
	jogador.receber_golpe(9999, jogador)
	await _ate(func() -> bool: return not Travessia.em_curso)
	var em_firstia := _cena() is Mundo and jogador.global_position.distance_to(_cena().get_node("Firstia/PontoPousada").global_position) < 0.6
	var inteiro := jogador.vida == jogador.vida_maxima and p.inventario.ouro == 90 and jogador.estado == "livre"
	Travessia.ir(_cena(), "teste", "pousada_vila_teste")
	await _ate(func() -> bool: return not Travessia.em_curso)
	Pousada.dormir("noite")
	jogador.teletransportar(Vector3(0, 1, 30))
	jogador.receber_golpe(9999, jogador)
	await _avancar(0.1)
	var na_vila: bool = _cena().id == "teste" and jogador.global_position.distance_to(Vector3(10, 0, 130)) < 0.6
	var guardado: Dictionary = Salvamento.carregar(SALVO % 1).get("dormiu", {})
	# Quem carrega a partida, ou volta do treino do F4, acorda na mesma vila.
	var abre_la := Regiao.cena_da_partida() == "res://testes/regiao_teste.tscn"
	await _fechar()
	return _confere({"chegou à vila": chegou, "caiu e acordou em Firstia": em_firstia, "curado e multado": inteiro,
		"caiu e acordou na vila": na_vila, "guardado": guardado == {"regiao": "teste", "cidade": "vila_teste"}, "abre lá": abre_la})


func test_f4_volta_para_a_regiao_em_que_dormiu() -> bool:
	await _abrir()
	Jogo.partida.dormiu = {"regiao": "teste", "cidade": "vila_teste"}
	var partida := Jogo.partida
	for i in 2:
		var tecla := InputEventKey.new()
		tecla.keycode = KEY_F4
		tecla.pressed = true
		_arvore().current_scene._unhandled_input(tecla)
		await _avancar(0.5)
	var ok: bool = _cena() != null and _cena().id == "teste" and Jogo.partida == partida and _cena().local_atual == "vila_teste"
	await _fechar()
	return ok


func test_save_sem_cama_ou_com_cama_desconhecida_acorda_em_firstia() -> bool:
	Jogo.nova(0)
	var antigo := Jogo.partida.exportar()
	antigo.erase("dormiu") # 0.2.0 e as versões até aqui
	var ok := true
	for cama: Variant in [null, {"regiao": "lugar_nenhum", "cidade": "x"}, "firstia", {"regiao": 3}, {}]:
		var dados := antigo.duplicate(true)
		if cama != null:
			dados["dormiu"] = cama
		Jogo.nova(0)
		Jogo.partida.importar(JSON.parse_string(JSON.stringify(dados)))
		ok = ok and Regiao.cena_da_partida() == "res://mundo/mundo.tscn" and Regiao.onde_acorda(Jogo.partida).cidade == "firstia"
	return ok


## Partida de antes do mapa, com feito em lugar que não é da fila de Firstia: nada novo é dado por visto.
func test_partida_antiga_nao_ganha_lugar_novo() -> bool:
	Jogo.nova(0)
	Jogo.partida.feitos.registrar("matou", "goblin", "borda", 1)
	Jogo.partida.feitos.registrar("matou", "goblin", "arena", 1)
	Jogo.partida.feitos.registrar("matou", "goblin", "campo_teste", 1)
	var dados := Jogo.partida.exportar()
	dados.erase("descobertos")
	Jogo.nova(0)
	Jogo.partida.importar(JSON.parse_string(JSON.stringify(dados)))
	return Jogo.partida.descobertos == ["firstia", "campos", "borda"]


func test_passagem_sem_regiao_nao_faz_nada() -> bool:
	var jogador := await _abrir()
	var mundo := _cena()
	var passagem := mundo.find_children("*", "Passagem", true, false).filter(func(p: Passagem) -> bool: return p.destino == "teste")[0] as Passagem
	passagem.destino = "lugar_nenhum"
	passagem._ready()
	jogador.teletransportar(passagem.global_position)
	await _avancar(0.5)
	var ok := not Travessia.em_curso and _cena() == mundo and jogador.estado == "livre"
	Travessia.ir(mundo, "lugar_nenhum", "x")
	ok = ok and not Travessia.em_curso
	await _fechar()
	return ok


func test_chefe_vencido_nao_volta_com_a_regiao() -> bool:
	await _abrir()
	var clareira: ClareiraRei = _cena().get_node("Floresta/PontoRei/ClareiraRei")
	var antes := clareira.estado == "esperando" and clareira._rei.visible
	Jogo.partida.encerrados = {"rei_goblin": true, "lycaon": Jogo.partida.relogio.dia}
	for regiao: String in ["teste", "firstia"]:
		Travessia.ir(_cena(), regiao, "pousada_vila_teste" if regiao == "teste" else "pousada_firstia")
		await _ate(func() -> bool: return not Travessia.em_curso)
	clareira = _cena().get_node("Floresta/PontoRei/ClareiraRei")
	var nevoa: NevoaLycaon = _cena().get_node("Floresta/PontoLycaon/Nevoa")
	var fora := clareira.estado == "vencido" and not clareira._rei.visible and nevoa._dia_reconhecido == Jogo.partida.relogio.dia
	Pousada.dormir("manha")
	await _avancar(0.2)
	var voltou := clareira.estado == "esperando" and clareira._rei.visible and clareira._rei.estado == "trono"
	await _fechar()
	return _confere({"estava no trono": antes, "continua vencido": fora, "volta depois do sono": voltou})


func test_mapa_mostra_a_regiao_atual_e_as_visitadas() -> bool:
	await _abrir()
	Travessia.ir(_cena(), "teste", "entrada")
	await _ate(func() -> bool: return not Travessia.em_curso)
	await _arvore().process_frame
	var tela := Tela.abrir_cena("res://interface/mapa.tscn") as TelaMapa
	tela.mostrar(true)
	var nomes: Array = tela._abas.map(func(b: Button) -> String: return b.text)
	var atual := tela.qual == "teste" and tela.vista.heroi_uv.distance_to(TelaMapa.uv_do_mundo(0.0, 12.0, "teste")) < 0.01
	var tecla := InputEventAction.new()
	tecla.action = "mira"
	tecla.pressed = true
	tela._input(tecla)
	var outra := tela.na_regiao and tela.qual == "firstia" and tela.vista.heroi_uv == Vector2.INF and tela.vista.destino_uv != Vector2.INF
	tela._input(tecla)
	var continente := not tela.na_regiao
	# No continente, a seta fica no meio da estrada para Secondil.
	var estrada := TelaMapa.curva(TelaMapa.DADOS.caminhos[0])
	var seta := tela.vista.heroi_uv.distance_to(estrada[int(0.52 * (estrada.size() - 1))]) < 0.02
	tela.fechar()
	await _fechar()
	return _confere({"abas: " + str(nomes): nomes == ["Velho Continente", "Região de teste", "Firstia e arredores"], "atual com o herói": atual,
		"Tab mostra Firstia, sem o herói e com o destino": outra, "Tab volta ao continente": continente, "seta no continente": seta})


func test_ceu_e_som_sao_da_regiao() -> bool:
	await _abrir()
	Travessia.ir(_cena(), "teste", "entrada")
	await _ate(func() -> bool: return not Travessia.em_curso)
	var r := _cena()
	var ceu: Ceu = r.get_node("Ceu")
	ceu._atualizar(300.0)
	var fechado := ceu._mata
	r._jogador.teletransportar(Vector3(0, 1, 130))
	await _avancar(0.3)
	ceu._atualizar(300.0)
	var aberto := ceu._mata
	var branco := ceu._sol.light_color
	r.cor_do_sol = Color(1.0, 0.5, 0.25)
	r.neblina_aberta = Vector2(30.0, 330.0)
	ceu._atualizar(300.0)
	var ambiente := ceu._ambiente.environment
	var dourado := ceu._sol.light_color.is_equal_approx(branco * r.cor_do_sol) and ambiente.fog_depth_begin == 30.0 and ambiente.fog_depth_end == 330.0
	ceu._atualizar(900.0)
	var noturno := ceu._sol.light_color
	r.cor_do_sol = Color.WHITE
	ceu._atualizar(900.0)
	dourado = dourado and ceu._sol.light_color.is_equal_approx(noturno)
	var som := SomDoMundo.musica_para(r.musicas, "vila_teste", false) == "cidade" and SomDoMundo.musica_para(r.musicas, "campo_teste", false) == "floresta" and SomDoMundo.musica_para(r.musicas, "vila_teste", true) == "noite"
	var tocando := Som.musica_atual == "cidade"
	await _fechar()
	return _confere({"mata na entrada": fechado > 0.9, "aberto na vila": aberto == 0.0, "sol e neblina da região": dourado, "música": som, "tocando a da vila": tocando})


## Vale para toda região do jogo, também as que ainda vão chegar.
func test_regioes_do_jogo_sao_coerentes() -> bool:
	var ok := true
	var locais := {}
	for id: String in TelaMapa.DADOS.mapas:
		if not Regiao.existe(id):
			print("  ", id, " está no mapa e não tem cena")
			ok = false
			continue
		var regiao: Regiao = load(Regiao.cena_de(id)).instantiate()
		var fim := -INF
		for caminho: String in TelaMapa.DADOS.mapas[id].get("carrega", []):
			var tem := not ResourceLoader.list_directory(caminho).is_empty() if caminho.ends_with("/") else ResourceLoader.exists(caminho)
			ok = _confere({caminho + " existe": tem}) and ok
		for zona: Dictionary in TelaMapa.DADOS.mapas[id].zonas:
			var donos: Array = (TelaMapa.DADOS.cidades + TelaMapa.DADOS.regioes).filter(func(l: Dictionary) -> bool: return zona.id == l.id or zona.id in l.get("locais", []))
			ok = _confere({
				zona.id + " é único": not locais.has(zona.id),
				zona.id + " tem nome": Conversa.TEXTOS.regioes.has(zona.id),
				zona.id + " fica em um lugar do continente": donos.size() == 1,
				zona.id + " emenda na anterior": fim == -INF or zona.de == fim,
			}) and ok
			locais[zona.id] = true
			fim = zona.ate
		ok = _confere({id + " no próprio arquivo": regiao.id == id}) and ok
		for cidade: String in regiao.cidades:
			ok = _confere({cidade + " tem pousada": regiao.chegada("pousada_" + cidade) != null}) and ok
		for passagem: Passagem in regiao.find_children("*", "Passagem", true, false):
			if Regiao.existe(passagem.destino):
				var outra: Regiao = load(Regiao.cena_de(passagem.destino)).instantiate()
				ok = _confere({"%s chega em %s" % [id, passagem.chegada]: outra.chegada(passagem.chegada) != null}) and ok
				outra.free()
		regiao.free()
	# As faixas de Firstia são as mesmas que o código usa.
	var z: Array = TelaMapa.DADOS.mapas.firstia.zonas.map(func(f: Dictionary) -> float: return f.ate)
	return ok and z.slice(0, 4) == [Mundo.Z_PORTAO, Mundo.Z_FLORESTA, Mundo.Z_FUNDO, Mundo.Z_CLAREIRA]


## A cortina mostra para onde se vai: o nome, o mapa em volta de onde se chega e nada do que ainda não se viu.
func test_cortina_mostra_o_destino() -> bool:
	var jogador := await _abrir()
	Jogo.partida.descobertos.assign(["firstia"])
	while not Travessia.preparar("teste"):
		await _arvore().process_frame
	Travessia.ir(_cena(), "teste", "entrada")
	var cortina: Travessia = _arvore().root.get_children().filter(func(no: Node) -> bool: return no is Travessia)[0]
	var vista := cortina._vista
	var nomes := cortina.find_children("*", "Label", true, false).map(func(no: Label) -> String: return no.text)
	var provas := {
		"mapa desde o começo": vista.visible and vista.heroi_uv.is_equal_approx(TelaMapa.uv_do_mundo(0.0, 12.0, "teste")),
		"nome": Teste.MAPA.nome in nomes,
		"dica": Conversa.TEXTOS.travessia.dicas.any(func(dica: String) -> bool: return dica in nomes),
		"só a zona da chegada": vista._pintura.material.get_shader_parameter("quantos") == 1,
		"marcador": Travessia.ponto_de_chegada("firstia", "da_alvorada").origin.is_equal_approx(Vector3(76, 1.05, 356)),
		"pousada de dentro da cidade": TelaMapa.DADOS.mapas.firstia.zonas[0].pos[0] == Travessia.ponto_de_chegada("firstia", "pousada_firstia").origin.x,
	}
	await _ate(func() -> bool: return not Travessia.em_curso)
	provas["chegou"] = _cena().id == "teste" and jogador.estado == "livre"
	await _fechar()
	return _confere(provas)


## Da trilha do fundo à boca do túnel, a pé, sem chegar perto da clareira do rei. A passagem leva e traz.
func test_saida_da_mata_a_pe_sem_o_rei() -> bool:
	var jogador := await _abrir()
	var mundo := _cena()
	for no in mundo.get_node("Floresta").get_children():
		if no is Grupo:
			no.queue_free()
	var passagem: Passagem = mundo.get_node("Floresta/PassagemAlvorada")
	var alvo := Vector3(passagem.global_position.x, 0, passagem.global_position.z)
	alvo.y = Mundo.altura_em(alvo.x, alvo.z)
	var mapa := jogador.get_world_3d().get_navigation_map()
	var inicio := Vector3(10, Mundo.altura_em(10, 332), 332)
	await _ate(func() -> bool: return NavigationServer3D.map_get_closest_point(mapa, inicio).distance_to(inicio) < 2.0)
	var caminho := NavigationServer3D.map_get_path(mapa, inicio, Vector3(80, Mundo.altura_em(80, 356), 356), true, Floresta.NAVEGACAO_FLORESTA)
	caminho.append(alvo)
	var longe_do_rei := Array(caminho).all(func(p: Vector3) -> bool: return p.z < Mundo.Z_CLAREIRA - 20.0)
	passagem.destino = "teste"
	passagem.chegada = "entrada"
	passagem._ready()
	jogador.teletransportar(inicio + Vector3.UP * 0.2)
	Input.action_press("frente")
	Input.action_press("correr")
	var carregou_antes := false
	var fim := Time.get_ticks_msec() + 60000
	for ponto in caminho:
		while not Travessia.em_curso and Vector2(jogador.global_position.x - ponto.x, jogador.global_position.z - ponto.z).length() > 0.8 and Time.get_ticks_msec() < fim:
			jogador._pivot.rotation.y = atan2(jogador.global_position.x - ponto.x, jogador.global_position.z - ponto.z)
			carregou_antes = carregou_antes or (not Travessia.em_curso and Travessia._reservas.has("teste") and Travessia.preparar("teste"))
			await _arvore().physics_frame
	Input.action_release("frente")
	Input.action_release("correr")
	var parou := jogador.global_position
	await _ate(func() -> bool: return not Travessia.em_curso)
	var chegou: bool = _cena().id == "teste"
	# De volta, sai do túnel de costas para ele e não é levado outra vez.
	Travessia.ir(_cena(), "firstia", "da_alvorada")
	await _ate(func() -> bool: return not Travessia.em_curso)
	await _avancar(0.5)
	var voltou := _cena() is Mundo and jogador.is_on_floor() and jogador.global_position.distance_to(Vector3(76, 1.05, 356)) < 0.5 and jogador.direcao_frente().dot(Vector3.LEFT) > 0.99
	await _fechar()
	return _confere({"longe do rei": longe_do_rei, "carregou antes de chegar": carregou_antes, "atravessou (parou em %s)" % parou: chegou, "voltou pela boca": voltou})
