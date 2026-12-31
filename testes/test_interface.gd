extends RefCounted

const CAMINHO_TESTE := "user://teste_interface_%d.json"


func _apagar() -> void:
	for n in range(1, 4):
		for fim in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(CAMINHO_TESTE % n + fim)


func _raiz() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _tela(nome: String) -> Tela:
	await (Engine.get_main_loop() as SceneTree).process_frame # no primeiro teste a árvore ainda não começou
	return Tela.abrir_cena("res://interface/%s.tscn" % nome)


func _menu() -> Menu:
	await (Engine.get_main_loop() as SceneTree).process_frame
	var menu: Menu = load("res://interface/menu.tscn").instantiate()
	menu.caminho = CAMINHO_TESTE
	_raiz().add_child(menu)
	return menu


func _fechar_menu(menu: Menu) -> void:
	menu.free()
	Jogo.tela_aberta = false
	Jogo.partida = null
	Jogo.espaco = 0
	_apagar()


func _textos_de(no: Node) -> String:
	var tudo := ""
	for r in no.find_children("*", "Label", true, false):
		tudo += r.text + "\n"
	return tudo


func test_suprema_bloqueada_mostra_pista() -> bool:
	Jogo.nova(0)
	var tela: TelaArvore = await _tela("arvore")
	var ok: bool = true
	for id: String in Jogo.partida.arvore.defs.supremas:
		var def: Dictionary = Jogo.partida.arvore.defs.supremas[id]
		(tela._nos[id] as Casa).grab_focus()
		var texto := _textos_de(tela)
		ok = ok and tela._nome.text == "???" and tela._descricao.text == def.pista and not def.nome in texto
		(tela._nos[id] as Casa).pressed.emit() # Enter nela não faz nada
		ok = ok and Jogo.partida.suprema == ""
	tela.fechar()
	return ok


func test_comprar_atualiza_pontos() -> bool:
	Jogo.nova(0)
	Jogo.partida.progressao.nivel = 3
	var tela: TelaArvore = await _tela("arvore")
	var antes := tela._pontos.text
	(tela._nos["respiracao_agua"] as Casa).pressed.emit()
	var depois := tela._pontos.text
	var equipou: bool = Jogo.partida.equipadas[0] == "respiracao_agua" and tela._casas[0].id == "respiracao_agua"
	(tela._nos["segunda_marcha"] as Casa).pressed.emit() # faixa fechada: não compra
	var recusou: bool = tela._pontos.text == depois and not "segunda_marcha" in Jogo.partida.arvore.compradas
	tela.fechar()
	return int(depois) == int(antes) - 1 and equipou and recusou


func test_suprema_liberada_so_cabe_na_casa_r() -> bool:
	Jogo.nova(0)
	var partida := Jogo.partida
	partida.progressao.nivel = 2
	partida.feitos.registrar("venceu_sem_pocao", "rei_goblin", "clareira", 1)
	var tela: TelaArvore = await _tela("arvore")
	tela._usar_no("respiracao_agua")
	tela._selecionar("respiracao_agua")
	var ok: bool = "respiracao_agua" in partida.arvore.compradas and partida.equipadas[0] == "respiracao_agua"
	tela._usar_casa(Partida.NUMERO_CASAS)
	ok = ok and partida.suprema == ""
	tela._usar_casa(0) # já está ali: esvazia
	ok = ok and partida.equipadas[0] == ""
	tela._selecionar("kamehameha")
	tela._usar_casa(0)
	ok = ok and partida.equipadas[0] == "" and partida.suprema == ""
	tela._usar_casa(Partida.NUMERO_CASAS)
	ok = ok and partida.suprema == "kamehameha" and tela._casas[Partida.NUMERO_CASAS].id == "kamehameha"
	tela.fechar()
	return ok


func test_menu_pausa_o_mundo() -> bool:
	Jogo.nova(0)
	var tela := await _tela("pausa")
	var arvore: SceneTree = Engine.get_main_loop()
	var parou: bool = arvore.paused and Jogo.tela_aberta and await _tela("inventario") == null
	tela.fechar()
	return parou and not arvore.paused and not Jogo.tela_aberta


func test_inventario_mostra_o_que_tem() -> bool:
	Jogo.nova(0)
	Jogo.partida.inventario.itens = {"pocao": 2}
	var tela: TelaInventario = await _tela("inventario")
	var ok: bool = tela._grade.get_child_count() == 2 and (tela._grade.get_child(1) as Casa).quantidade == 2
	tela._mostrar("pocao")
	ok = ok and tela._nome.text == Loja.ITENS.nomes.pocao
	tela.fechar()
	return ok


func test_espaco_vazio_nao_carrega() -> bool:
	_apagar()
	Jogo.partida = null
	var menu := await _menu()
	var ok: bool = not menu.carregar(2) and Jogo.partida == null and menu.mais_recente() == 0 and not menu.ocupado(2)
	menu.mostrar_espacos()
	var botoes := menu._conteudo.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	ok = ok and not Conversa.TEXTOS.menu.carregar in botoes and botoes.count(Conversa.TEXTOS.menu.comecar) == 3
	_fechar_menu(menu)
	return ok


func test_nova_partida_pede_confirmacao() -> bool:
	_apagar()
	Jogo.nova(0)
	Jogo.partida.progressao.nivel = 7
	Salvamento.gravar(CAMINHO_TESTE % 2, Jogo.partida.exportar())
	Jogo.partida = null
	var menu := await _menu()
	var comecos := [0]
	menu.comecou.connect(func() -> void: comecos[0] += 1)
	menu.nova_partida(2)
	var foco := menu.get_viewport().gui_get_focus_owner() as Button
	var perguntou: bool = comecos[0] == 0 and Jogo.partida == null and foco.text == Conversa.TEXTOS.menu.confirmar_nao
	menu.nova_partida(1) # vazio: começa direto
	var direto: bool = comecos[0] == 1 and Jogo.espaco == 1
	_fechar_menu(menu)
	return perguntou and direto and Jogo.partida == null


func test_espaco_danificado_aparece_ocupado() -> bool:
	_apagar()
	var arquivo := FileAccess.open(CAMINHO_TESTE % 3, FileAccess.WRITE)
	arquivo.store_string("{ quebrado")
	arquivo.close()
	var menu := await _menu()
	menu.mostrar_espacos()
	var ok: bool = menu.ocupado(3) and not menu.carregar(3) and Conversa.TEXTOS.menu.danificado in _textos_de(menu)
	_fechar_menu(menu)
	return ok


func test_config_grava_e_prende_na_faixa() -> bool:
	var caminho := "user://teste_config.cfg"
	var antes := [Config.musica, Config.efeitos, Config.sensibilidade, Config.tela_cheia]
	Config.musica = 0.4
	Config.efeitos = 0.7
	Config.sensibilidade = 99.0
	Config.tela_cheia = false
	Config.gravar(caminho)
	Config.musica = 1.0
	Config.efeitos = 1.0
	Config.tela_cheia = true
	Config.carregar(caminho)
	var ok: bool = is_equal_approx(Config.musica, 0.4) and is_equal_approx(Config.efeitos, 0.7) and Config.sensibilidade == Config.SENSIBILIDADE_MAXIMA and not Config.tela_cheia
	DirAccess.remove_absolute(caminho)
	Config.musica = antes[0]
	Config.efeitos = antes[1]
	Config.sensibilidade = antes[2]
	Config.tela_cheia = antes[3]
	return ok


## Toda habilidade, item e região que a tela mostra tem texto e ícone.
func test_tudo_tem_texto_e_icone() -> bool:
	Jogo.nova(0)
	var ok: bool = true
	var defs := Jogo.partida.arvore.defs
	for id: String in defs.comuns.keys() + defs.supremas.keys():
		ok = ok and Conversa.TEXTOS.habilidades.has(id) and Casa.icone_de(id) != null
	for id: String in Loja.ITENS.nomes:
		ok = ok and Conversa.TEXTOS.inventario.itens.has(id) and Casa.icone_de(id) != null
	for i in Loja.ITENS.espadas.size():
		ok = ok and Casa.icone_de("espada_%d" % (i + 1)) != null
	for local in ["firstia", "borda", "fundo", "clareira"]:
		ok = ok and Conversa.TEXTOS.regioes.has(local)
	return ok


## Sem partida para exportar, `Jogo.salvar()` falha sem chegar perto do disco.
func test_falha_ao_gravar_fica_na_pausa() -> bool:
	Jogo.nova(0)
	var tela: TelaPausa = await _tela("pausa")
	var guardada := Jogo.partida
	Jogo.partida = null
	Jogo.espaco = 1
	tela._ir_ao_menu()
	var ficou: bool = not tela.is_queued_for_deletion() and Conversa.TEXTOS.pausa.falha in _textos_de(tela)
	ficou = ficou and (tela._lista.get_child(-1) as Button).text == Conversa.TEXTOS.pausa.sem_guardar
	ficou = ficou and Mundo.guardar_e_sair(true) # insistir sai assim mesmo
	Jogo.partida = guardada
	Jogo.espaco = 0
	tela.fechar()
	return ficou


## Na arena, a falha não pode trocar o treino pela partida de verdade.
func test_falha_ao_gravar_na_arena_mantem_o_treino() -> bool:
	var antes := [Mundo._partida_guardada, Mundo._espaco_guardado]
	Jogo.nova(0)
	var treino := Jogo.partida
	var falsa := Partida.new({"comuns": {}, "supremas": {}}, [])
	Mundo._partida_guardada = falsa
	Mundo._espaco_guardado = 9 # espaço que não existe: `Jogo.salvar()` recusa sem tocar em disco
	var ok: bool = not Mundo.guardar_e_sair() and Jogo.partida == treino and Jogo.espaco == 0 and Mundo._partida_guardada == falsa
	Mundo._partida_guardada = antes[0]
	Mundo._espaco_guardado = antes[1]
	return ok


## Da arena, a partida de verdade volta a ser a que vale; o espaço 9 não existe e nada vai a disco.
func test_fechar_a_janela_guarda_a_partida() -> bool:
	Jogo.nova(0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var hud: HUD = load("res://interface/hud.tscn").instantiate()
	_raiz().add_child(hud)
	var antes := [Mundo._partida_guardada, Mundo._espaco_guardado]
	var de_verdade := Partida.new({"comuns": {}, "supremas": {}}, [])
	Mundo._partida_guardada = de_verdade
	Mundo._espaco_guardado = 9
	hud.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var ok: bool = Jogo.partida == de_verdade and Jogo.espaco == 9 and Mundo._partida_guardada == null
	Mundo._partida_guardada = antes[0]
	Mundo._espaco_guardado = antes[1]
	hud.free()
	Jogo.nova(0)
	return ok


func test_menus_nao_abrem_na_cena_de_chefe() -> bool:
	Jogo.nova(0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var jogador: Jogador = load("res://atores/jogador.tscn").instantiate()
	_raiz().add_child(jogador)
	var hud: HUD = load("res://interface/hud.tscn").instantiate()
	_raiz().add_child(hud)
	hud.vincular(jogador)
	var tecla := InputEventAction.new()
	tecla.pressed = true
	var ok: bool = true
	jogador.estado = "assistindo"
	for acao: String in HUD.TELAS:
		tecla.action = acao
		hud._unhandled_input(tecla)
		ok = ok and not Jogo.tela_aberta
	jogador.estado = "livre"
	hud._unhandled_input(tecla)
	ok = ok and Jogo.tela_aberta
	(_raiz().get_child(-1) as Tela).fechar()
	hud.free()
	jogador.free()
	return ok


func test_sem_placa_para_rei_no_trono_nem_lycaon() -> bool:
	Jogo.nova(0)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var placas := Placas.new()
	var heroi: Jogador = load("res://atores/jogador.tscn").instantiate()
	_raiz().add_child(heroi)
	placas.jogador = heroi
	var ok: bool = true
	for caso: Array in [["rei_goblin", "trono", false], ["rei_goblin", "perseguindo", true], ["lycaon", "perseguindo", false]]:
		var monstro: Monstro = load("res://atores/%s.tscn" % caso[0]).instantiate()
		_raiz().add_child(monstro)
		monstro.estado = caso[1]
		ok = ok and placas.mostra(monstro) == caso[2]
		monstro.free()
	placas.free()
	heroi.free()
	return ok


func test_casa_esvaziada_perde_a_contagem() -> bool:
	var casa := Casa.criar(72.0, "1", "shunpo")
	casa.mostrar_recarga(3.0, 6.0)
	var contava := casa.restante == 3.0
	casa.id = ""
	var ok: bool = contava and casa.restante == 0.0
	casa.free()
	return ok
