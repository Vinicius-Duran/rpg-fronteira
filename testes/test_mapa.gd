extends RefCounted
## O mapa: lugares, névoa, destino da missão e o que fica guardado na partida.


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _partida(descobertos: Array) -> Partida:
	Jogo.nova(0)
	Jogo.partida.descobertos = descobertos
	return Jogo.partida


func _tecla(acao: String) -> InputEventAction:
	var tecla := InputEventAction.new()
	tecla.action = acao
	tecla.pressed = true
	return tecla


func _abrir(regiao: bool) -> TelaMapa:
	await _arvore().process_frame
	var tela := Tela.abrir_cena("res://interface/mapa.tscn") as TelaMapa
	tela.mostrar(regiao)
	await _arvore().process_frame
	return tela


func _nomes(tela: TelaMapa) -> Array:
	return tela.vista.marcas().map(func(m: MarcaMapa) -> String: return m.nome)


func _texto(no: Node) -> String:
	return "|".join(no.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


func _tudo() -> Array:
	var ids: Array = Partida.LOCAIS.duplicate()
	for lugar: Dictionary in TelaMapa.DADOS.cidades + TelaMapa.DADOS.regioes:
		ids.append(lugar.id)
	return ids


func test_tecla_m_abre_e_fecha() -> bool:
	_partida(["firstia"])
	await _arvore().process_frame
	var hud: HUD = load("res://interface/hud.tscn").instantiate()
	_arvore().root.add_child(hud)
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	_arvore().root.add_child(jogador)
	hud.vincular(jogador)
	hud._unhandled_input(_tecla("mapa"))
	var tela := _arvore().root.get_child(-1) as TelaMapa
	var abriu := tela != null and Jogo.tela_aberta
	if tela:
		tela._input(_tecla("mapa"))
	var fechou := not Jogo.tela_aberta
	hud.free()
	jogador.free()
	var evento := InputMap.action_get_events("mapa")[0] as InputEventKey
	return abriu and fechou and evento.physical_keycode == KEY_M and ["M", "Mapa"] in Conversa.TEXTOS.pausa.lista_controles


func test_lugares_da_lista_do_autor() -> bool:
	var cidades: Array = TelaMapa.DADOS.cidades.map(func(c: Dictionary) -> String: return c.nome)
	var ligam: Array = TelaMapa.DADOS.regioes.filter(func(r: Dictionary) -> bool: return r.liga.size() > 1)
	var secretas: Array = TelaMapa.DADOS.regioes.filter(func(r: Dictionary) -> bool: return r.get("secreta", false))
	return cidades == ["Firstia", "Secondil", "Thirdrema", "Fourfolkshire", "Fivelle", "Sixenveldt", "Sevanseble", "Eighthold", "Neenesshill", "Tenverdt", "Eleventar", "Twelvemuth", "Thirteed", "Fourtean", "Fifticia"] \
		and ligam.size() == 16 and secretas.size() == 4 and TelaMapa.DADOS.regioes.size() == 23


func test_de_firstia_se_chega_a_todas() -> bool:
	var numeros: Array = TelaMapa.DADOS.cidades.map(func(c: Dictionary) -> int: return int(c.numero))
	var vistas := ["firstia"]
	for id: String in vistas: # cresce enquanto anda
		for outra: String in TelaMapa._vizinhas(id):
			if not outra in vistas:
				vistas.append(outra)
	return numeros == range(1, 16) and vistas.size() == 15


## De Thirdrema saem três rotas, e as três acabam em Fifticia, no extremo oeste.
func test_caminhos_ligam_tudo() -> bool:
	for c: Dictionary in TelaMapa.DADOS.caminhos:
		if TelaMapa._lugar(c.liga[0]).is_empty() or TelaMapa._lugar(c.liga[1]).is_empty() or not c.liga.all(func(id: String) -> bool: return id in TelaMapa._lugar(c.por).liga):
			return false
	var oeste: Dictionary = TelaMapa.DADOS.cidades[0]
	for c: Dictionary in TelaMapa.DADOS.cidades:
		oeste = c if c.pos[0] < oeste.pos[0] else oeste
	var chegam := 0
	for saida: String in TelaMapa._vizinhas("thirdrema"):
		if saida == "secondil":
			continue
		var vistos := ["thirdrema", saida]
		var fila := [saida]
		while not fila.is_empty():
			for outra: String in TelaMapa._vizinhas(fila.pop_back()):
				if not outra in vistos:
					vistos.append(outra)
					if outra != "fifticia":
						fila.append(outra)
		chegam += int("fifticia" in vistos)
	return oeste.id == "fifticia" and chegam == 3 and TelaMapa._vizinhas("firstia") == ["secondil"]


func test_segredo_so_aparece_descoberto() -> bool:
	var segredos := ["Jardim Oculto", "Penhasco do Ninho de Cristal", "Tearlight Lake", "Destroços Gloriosos do Glory Ellis"]
	_partida(["firstia"])
	var tela := await _abrir(false)
	var antes := segredos.filter(func(n: String) -> bool: return n in _nomes(tela))
	tela.fechar()
	_partida(_tudo())
	tela = await _abrir(false)
	var depois := segredos.filter(func(n: String) -> bool: return n in _nomes(tela))
	tela.fechar()
	return antes.is_empty() and depois.size() == 4


func test_lugar_encoberto_nao_conta_o_que_tem() -> bool:
	_partida(["firstia"])
	var tela := await _abrir(false)
	var ok := true
	for marca: MarcaMapa in tela.vista.marcas():
		if marca.tipo == MarcaMapa.Tipo.REGIAO:
			marca.grab_focus()
			ok = ok and not marca.aberta and not "Chefe de área" in _texto(tela) and "Ainda não visitado" in _texto(tela)
	tela.fechar()
	_partida(["firstia", "campos", "borda"])
	tela = await _abrir(false)
	for marca: MarcaMapa in tela.vista.marcas():
		if marca.dados.get("id", "") == "floresta_desenfreada":
			marca.grab_focus()
			ok = ok and marca.aberta and "Vorpal Bunny" in _texto(tela)
	tela.fechar()
	return ok


func test_zona_encoberta_sem_nome_nem_marco() -> bool:
	_partida(["firstia", "campos"])
	var tela := await _abrir(true)
	var nomes := _nomes(tela)
	tela.fechar()
	return "Moinho" in nomes and not "Ruína" in nomes and not "Clareira do Rei" in nomes and nomes.count("Lugar sem registro") == 3


## Lycaon não tem marca, e nenhum texto do mapa diz o nome dele.
func test_nao_entrega_lycaon() -> bool:
	return not "lycaon" in FileAccess.get_file_as_string("res://dados/continente.json").to_lower()


func test_nomes_nao_se_atropelam() -> bool:
	var ok := true
	_partida(_tudo())
	for regiao in [false, true]:
		var tela := await _abrir(regiao)
		tela.vista.set_anchors_preset(Control.PRESET_TOP_LEFT)
		tela.vista.size = Vector2(1296, 861)
		var marcas := tela.vista.marcas()
		for i in marcas.size():
			for j in i:
				var a: MarcaMapa = marcas[i]
				var b: MarcaMapa = marcas[j]
				# Um ponto pode encostar no nome de outro lugar; nome em cima de nome, não.
				if a.resumida or b.resumida or MarcaMapa.Tipo.DESTINO in [a.tipo, b.tipo]:
					continue
				if (a.has_focus() or b.has_focus()) and MarcaMapa.Tipo.CIDADE in [a.tipo, b.tipo]:
					continue
				if a.get_rect().grow(-2.0).intersects(b.get_rect().grow(-2.0)):
					print("  em cima um do outro: ", a.nome, a.numero, " e ", b.nome, b.numero)
					ok = false
		# Com tudo aberto, a maioria dos nomes cabe de primeira; aproximando, cabem quase todos.
		var resumidas := marcas.filter(func(m: MarcaMapa) -> bool: return m.resumida).map(func(m: MarcaMapa) -> String: return m.nome)
		if resumidas.size() > 5:
			print("  sem espaço: ", resumidas)
			ok = false
		tela.fechar()
	return ok


func test_posicao_em_escala() -> bool:
	# Oeste (+z) à esquerda, norte (-x) no alto, mesma escala nos dois eixos.
	var centro := TelaMapa.uv_do_mundo(0.0, 190.0)
	var metros: Array = TelaMapa.DADOS.mapas.firstia.metros
	var imagem: Texture2D = load("res://interface/mapas/firstia.webp")
	return centro.is_equal_approx(Vector2(0.5, 0.5)) and TelaMapa.uv_do_mundo(0.0, 300.0).x < 0.5 and TelaMapa.uv_do_mundo(-50.0, 190.0).y < 0.5 \
		and is_equal_approx(imagem.get_width() / metros[0], imagem.get_height() / metros[1])


func test_heroi_com_posicao_e_direcao() -> bool:
	_partida(["firstia"])
	await _arvore().process_frame
	var mundo: Node3D = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	for i in 5:
		await _arvore().physics_frame
	var jogador := _arvore().get_first_node_in_group("jogador") as Jogador
	jogador.global_position = Vector3(8.0, 1.0, 215.0)
	(jogador.get_node("Heroi") as Node3D).basis = Basis.looking_at(Vector3(0.0, 0.0, 1.0))
	for i in 3:
		await _arvore().physics_frame
	var tela := await _abrir(true)
	var no_lugar := tela.vista.heroi_uv.distance_to(TelaMapa.uv_do_mundo(8.0, 215.0)) < 0.005
	var para_oeste := absf(angle_difference(tela.vista.heroi_angulo, PI)) < 0.01
	tela.fechar()
	# Chegar a um lugar novo fica guardado.
	var guardou: bool = Jogo.partida.descobertos == ["firstia", "borda"]
	mundo.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame
	return no_lugar and para_oeste and guardou


func test_destino_segue_a_missao() -> bool:
	var p := _partida(["firstia"])
	var tela := await _abrir(true)
	var coelhos := tela.destino()
	for i in 5:
		p.feitos.registrar("matou", "coelho", "campos", 1)
	var entregar := tela.destino()
	p.missoes.indice = 99
	var nenhum := tela.destino()
	tela.fechar()
	# Toda missão sabe para onde mandar.
	var todas := true
	for m: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://dados/missoes.json")):
		todas = todas and TelaMapa.DADOS.mapas.values().any(func(mapa: Dictionary) -> bool: return mapa.missoes.has(m.id))
	return coelhos.nome == "Praga de coelhos" and entregar.nome == Conversa.TEXTOS.mapa.entregar and nenhum.is_empty() and todas


func test_partida_antiga_deduz_o_que_visitou() -> bool:
	var p := _partida([])
	p.feitos.registrar("sobreviveu", "lycaon", "fundo", 1)
	var q := _partida([])
	q.importar(p.exportar())
	var vazia := _partida([])
	vazia.importar({})
	# Quem já tem mapa só conta o que visitou: o Andarilho acorda na borda sem ter passado pelos campos.
	var andarilho := _partida(["borda"])
	andarilho.feitos.registrar("matou", "goblin", "borda", 1)
	var volta := _partida([])
	volta.importar(andarilho.exportar())
	return q.descobertos == ["firstia", "campos", "borda", "fundo"] and vazia.descobertos == [] and volta.descobertos == ["borda"]


func test_todo_local_do_jogo_fica_em_um_lugar_do_continente() -> bool:
	var resultado := true
	for local: String in Partida.LOCAIS:
		_partida([local])
		var tela := await _abrir(false)
		var donos: Array = (TelaMapa.DADOS.cidades + TelaMapa.DADOS.regioes).filter(func(l: Dictionary) -> bool: return tela.aberta(l))
		if donos.size() != 1:
			print("  ", local, " fica em ", donos.size(), " lugares")
			resultado = false
		tela.fechar()
	return resultado


func test_tab_troca_e_aproximar_nao_sai_da_pintura() -> bool:
	_partida(_tudo())
	var tela := await _abrir(false)
	tela._input(_tecla("mira"))
	var trocou := tela.na_regiao
	tela.vista.mudar_aproximacao(99.0, Vector2.ZERO)
	var canto := tela.vista.na_tela(Vector2.ZERO)
	var fim := tela.vista.na_tela(Vector2.ONE)
	var cobre := canto.x <= 0.5 and canto.y <= 0.5 and fim.x >= tela.vista.size.x - 0.5 and fim.y >= tela.vista.size.y - 0.5
	tela.fechar()
	return trocou and cobre


func _mouse(onde: Vector2, anda := Vector2.ZERO) -> void:
	var evento := InputEventMouseMotion.new()
	evento.position = onde
	evento.global_position = onde
	evento.relative = anda
	_arvore().root.push_input(evento, true)


func _botao(onde: Vector2, apertado: bool, qual := MOUSE_BUTTON_LEFT) -> void:
	var evento := InputEventMouseButton.new()
	evento.position = onde
	evento.global_position = onde
	evento.button_index = qual
	evento.pressed = apertado
	_arvore().root.push_input(evento, true)


func _com_zoom(vista: VistaMapa, centro: Vector2) -> void:
	vista.set_anchors_preset(Control.PRESET_TOP_LEFT)
	vista.size = Vector2(1296, 861)
	vista._aproximacao = 2.2
	vista._centro = centro
	vista._arrumar()


## Lugares na beira da vista, onde o teclado recentralizaria, e o ponto da janela em que o mouse os toca.
func _na_beira(vista: VistaMapa) -> Array:
	var saida := []
	for m: MarcaMapa in vista.marcas():
		var c := vista.na_tela(m.uv)
		if m.focus_mode != Control.FOCUS_NONE and not m.has_focus() and Rect2(Vector2.ZERO, vista.size).grow(-4.0).has_point(c) and not Rect2(Vector2.ZERO, vista.size).grow(-60.0).has_point(c):
			saida.append([m, vista.get_global_transform() * c])
	return saida


func test_mouse_com_zoom_nao_puxa_o_mapa() -> bool:
	_partida(_tudo())
	var tela := await _abrir(false)
	var vista := tela.vista
	var ok := true
	var provas := 0
	for centro: Vector2 in [Vector2(0.35, 0.4), Vector2(0.5, 0.6), Vector2(0.65, 0.45), Vector2(0.4, 0.5), Vector2(0.6, 0.6)]:
		_com_zoom(vista, centro)
		await _arvore().process_frame
		for par: Array in _na_beira(vista):
			_com_zoom(vista, centro)
			var marca: MarcaMapa = par[0]
			var antes := vista._pintura.position
			_mouse(par[1] - Vector2(2, 0), Vector2(3, 0))
			_mouse(par[1], Vector2(2, 0))
			if not marca.has_focus(): # outro nome por cima
				continue
			provas += 1
			ok = ok and vista._pintura.position.is_equal_approx(antes)
			# Pelo teclado, sem o mouse em cima, o mapa vai até o lugar.
			_mouse(Vector2(-50, -50), Vector2(-5, 0))
			marca.release_focus()
			marca.grab_focus()
			ok = ok and not vista._pintura.position.is_equal_approx(antes)
	tela.fechar()
	if provas < 3:
		print("  só %d lugares na beira" % provas)
	return ok and provas >= 3


func test_arrastar_em_cima_de_um_nome_move_o_mapa() -> bool:
	_partida(_tudo())
	var tela := await _abrir(false)
	var vista := tela.vista
	_com_zoom(vista, Vector2(0.5, 0.6))
	await _arvore().process_frame
	var onde: Vector2 = _na_beira(vista)[0][1]
	_mouse(onde, Vector2(1, 0))
	var antes := vista._pintura.position
	_botao(onde, true)
	for i in 4:
		onde += Vector2(10, 5)
		_mouse(onde, Vector2(10, 5))
	_botao(onde, false)
	var moveu := (vista._pintura.position - antes).distance_to(Vector2(40, 20)) < 0.1
	var sem_clique := is_equal_approx(vista._aproximacao, 2.2)
	# Clique parado ainda aproxima ou afasta, e a roda vale em cima do nome.
	_botao(onde, true, MOUSE_BUTTON_WHEEL_UP)
	var rodou := vista._aproximacao > 2.3
	_botao(onde, true)
	_botao(onde, false)
	var clicou := is_equal_approx(vista._aproximacao, 1.0)
	tela.fechar()
	if not (moveu and sem_clique and rodou and clicou):
		print("  moveu, sem_clique, rodou, clicou: ", [moveu, sem_clique, rodou, clicou])
	return moveu and sem_clique and rodou and clicou


func test_teclado_chega_a_todo_lugar() -> bool:
	var ok := true
	for descobertos: Array in [[], ["firstia"], _tudo()]:
		for regiao in [false, true]:
			_partida(descobertos)
			var tela := await _abrir(regiao)
			var todas := tela.vista.marcas().filter(func(m: MarcaMapa) -> bool: return m.focus_mode != Control.FOCUS_NONE)
			for inicio: MarcaMapa in todas:
				var vistas: Array = [inicio]
				for m: MarcaMapa in vistas: # cresce enquanto anda
					for lado: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
						var outra := m.find_valid_focus_neighbor(lado)
						if outra and not outra in vistas:
							vistas.append(outra)
				if vistas.size() != todas.size():
					print("  de ", inicio.nome, " não se chega a ", todas.filter(func(m: MarcaMapa) -> bool: return not m in vistas).map(func(m: MarcaMapa) -> String: return m.nome))
					ok = false
			tela.fechar()
	return ok


func test_na_arena_o_mapa_nao_abre() -> bool:
	_partida(["firstia"])
	await _arvore().process_frame
	var arena: Node3D = load("res://mundo/arena.tscn").instantiate()
	_arvore().root.add_child(arena)
	var direto := Tela.abrir_cena("res://interface/mapa.tscn")
	var inventario := Tela.abrir_cena("res://interface/inventario.tscn")
	inventario._input(_tecla("mapa"))
	var ficou := Jogo.tela_aberta and not inventario.is_queued_for_deletion()
	inventario.fechar()
	arena.free()
	await _arvore().process_frame
	return direto == null and ficou


func test_telas_trocam_entre_si() -> bool:
	_partida(["firstia"])
	var ok := true
	var cenas := {"inventario": "", "arvore": "", "ficha": "", "mapa": ""}
	for de: String in cenas:
		for para: String in cenas:
			if de == para:
				continue
			await _arvore().process_frame
			var tela := Tela.abrir_cena("res://interface/%s.tscn" % de)
			tela._input(_tecla(para))
			var nova := _arvore().root.get_child(-1) as Tela
			if nova == null or nova.scene_file_path != "res://interface/%s.tscn" % para:
				print("  de ", de, " não se vai a ", para)
				ok = false
			if Jogo.tela_aberta and nova:
				nova.fechar()
	await _arvore().process_frame
	return ok


func test_chefe_do_lago_fica_em_segredo() -> bool:
	var ok := true
	for achou in [false, true]:
		_partida(["ruina_ferro_divindade"] + (["tearlight_lake"] if achou else []))
		var tela := await _abrir(false)
		for m: MarcaMapa in tela.vista.marcas():
			if m.dados.get("id", "") == "ruina_ferro_divindade":
				m.grab_focus()
				ok = ok and ("Livestide Lake Serpent" in _texto(tela)) == achou
		tela.fechar()
	return ok
