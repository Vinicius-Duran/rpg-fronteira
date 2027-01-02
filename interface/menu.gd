class_name Menu
extends Node
## Menu inicial: o herói diante da fronteira, e por cima a lista, os três espaços e as opções.
## O jogo abre aqui, e é aqui que se decide qual espaço de save está em uso.

signal comecou

const HORA_DO_FUNDO := 690.0 # o sol já baixou, a noite ainda não chegou
const POSICAO_HEROI := Vector3(0.0, 0.0, 46.0)

## Trocado nos testes, para nunca tocar em save de verdade.
var caminho: String = Jogo.CAMINHO_SALVO

var _textos: Dictionary = Conversa.TEXTOS.menu
var _camada := CanvasLayer.new()
var _coluna: VBoxContainer
var _conteudo: VBoxContainer
var _escuro := ColorRect.new()
var _camera := Camera3D.new()
var _tempo: float = 0.0
var _voltar: Callable = Callable()
var _margem := MarginContainer.new()
var _heroi: Node3D
var _longe: float = 1.0 # quanto a câmera recua para o herói caber
var _criacao: Criacao


func _ready() -> void:
	get_tree().paused = false
	Jogo.tela_aberta = true
	if get_tree().current_scene == self:
		Config.aplicar_tela()
		_montar_fundo()
	Tela.mouse_livre(true)
	add_child(_camada)
	var margem := _margem
	margem.add_theme_constant_override("margin_left", 120)
	margem.add_theme_constant_override("margin_top", 96)
	margem.add_theme_constant_override("margin_bottom", 64)
	_camada.add_child(margem)
	margem.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_coluna = Tela.coluna_em(margem, 24)
	Tela.rotulo(_coluna, _textos.titulo, "Marca")
	Tela.vao(_coluna)
	_conteudo = Tela.coluna_em(_coluna, 12)
	Tela.vao(_coluna)
	Tela.teclas(_coluna, _textos.teclas, "SoltoTexto")
	_camada.add_child(_escuro)
	_escuro.color = Color.BLACK
	_escuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_escuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	create_tween().tween_property(_escuro, "modulate:a", 0.0, 0.8).set_delay(0.2)
	mostrar_inicio()


func _montar_fundo() -> void:
	Jogo.nova(0)
	var recente := mais_recente()
	if recente > 0: # quem espera diante da fronteira é o herói da última partida jogada
		var salva := ler_espaco(recente)
		Jogo.partida.personagem = salva.personagem
		Jogo.partida.armaduras = salva.armaduras
	Jogo.partida.relogio.segundos = HORA_DO_FUNDO
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	add_child(mundo)
	mundo.get_node("HUD").hide()
	var jogador: Jogador = mundo.get_node("%Jogador")
	_heroi = jogador
	jogador.global_position = POSICAO_HEROI + Vector3.UP * Mundo.altura_em(POSICAO_HEROI.x, POSICAO_HEROI.z)
	jogador.get_node("Heroi").basis = Basis.looking_at(Vector3.BACK, Vector3.UP)
	jogador.remove_from_group("jogador") # nenhum monstro o enxerga
	_longe = AparenciaHeroi.afastar(jogador.get_node("Heroi"), 2.0)
	add_child(_camera)
	_camera.fov = 48.0
	_camera.make_current()


## A câmera respira devagar em volta do herói, que fica no terço direito.
func _process(delta: float) -> void:
	if not _camera.is_inside_tree():
		return
	_tempo += delta
	var olho := Vector3(1.5 + sin(_tempo * 0.13) * 0.25, 1.35 + sin(_tempo * 0.19) * 0.06, -3.4)
	_camera.look_at_from_position(POSICAO_HEROI + olho * _longe, POSICAO_HEROI + Vector3(1.25, 1.55, 6.0) * _longe)


# --- Páginas ---

func _nova_pagina(titulo: String, voltar: Callable) -> void:
	Tela.esvaziar(_conteudo)
	_voltar = voltar
	if titulo != "":
		Tela.rotulo(_conteudo, titulo, "SoltoTitulo")


func mostrar_inicio() -> void:
	_nova_pagina("", Callable())
	var recente := mais_recente()
	if recente > 0:
		_opcao(_textos.continuar, carregar.bind(recente))
	_opcao(_textos.jogar, mostrar_espacos)
	_opcao(_textos.opcoes, mostrar_opcoes)
	_opcao(_textos.sair, get_tree().quit)
	Tela.dar_a_volta(_conteudo.get_child(0), _conteudo.get_child(-1))
	_focar_primeiro()


func _opcao(texto: String, acao: Callable) -> void:
	var b := Tela.botao(_conteudo, texto, acao)
	b.custom_minimum_size.x = 450.0
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func mostrar_opcoes() -> void:
	_nova_pagina(_textos.opcoes, mostrar_inicio)
	var painel := PanelContainer.new()
	_conteudo.add_child(painel)
	var opcoes := Opcoes.new()
	painel.add_child(opcoes)
	_opcao(_textos.voltar, mostrar_inicio)
	opcoes.focar()


func mostrar_espacos() -> void:
	_nova_pagina(_textos.espacos, mostrar_inicio)
	for n in range(Jogo.ESPACO_MINIMO, Jogo.ESPACO_MAXIMO + 1):
		var painel := PanelContainer.new()
		_conteudo.add_child(painel)
		var linha := Tela.linha_em(painel, 24)
		Tela.rotulo(linha, str(n), "Titulo").custom_minimum_size.x = 44.0
		var texto := Tela.coluna_em(linha, 0)
		texto.custom_minimum_size.x = 420.0
		texto.alignment = BoxContainer.ALIGNMENT_CENTER
		var partida := ler_espaco(n)
		if partida:
			Tela.rotulo(texto, _resumo(partida), "Subtitulo")
			Tela.rotulo(texto, _detalhe(partida), "Fraco")
			_acao_do_espaco(linha, _textos.carregar, carregar.bind(n))
		else:
			Tela.rotulo(texto, _textos.danificado if ocupado(n) else _textos.vazio, "Subtitulo")
		_acao_do_espaco(linha, _textos.nova if ocupado(n) else _textos.comecar, nova_partida.bind(n))
	_opcao(_textos.voltar, mostrar_inicio)
	_focar_primeiro()


func _acao_do_espaco(linha: Control, texto: String, acao: Callable) -> void:
	var b := Tela.botao(linha, texto, acao)
	b.custom_minimum_size.x = 210.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _resumo(partida: Partida) -> String:
	var nivel: String = _textos.resumo % partida.progressao.nivel
	return "%s   %s" % [partida.personagem.nome, nivel] if partida.personagem else nivel


func _detalhe(partida: Partida) -> String:
	var noite: String = Conversa.TEXTOS.pausa.noite if partida.relogio.eh_noite() else ""
	return _textos.detalhe % [partida.relogio.dia, noite, partida.inventario.ouro]


func _pedir_confirmacao(n: int) -> void:
	_nova_pagina(_textos.confirmar % n, mostrar_espacos)
	var painel := PanelContainer.new()
	_conteudo.add_child(painel)
	var coluna := Tela.coluna_em(painel, 20)
	var partida := ler_espaco(n)
	var qual: String = "%s   %s" % [_resumo(partida), _detalhe(partida)] if partida else _textos.danificado
	Tela.paragrafo(coluna, _textos.confirmar_texto % qual, "", 640.0)
	var linha := Tela.linha_em(coluna, 16)
	Tela.botao(linha, _textos.confirmar_nao, mostrar_espacos)
	Tela.botao(linha, _textos.confirmar_sim, _comecar_do_zero.bind(n))
	_focar_primeiro() # a resposta que não apaga nada


func _focar_primeiro() -> void:
	(_conteudo.find_children("*", "Button", true, false)[0] as Button).grab_focus()


# --- Espaços ---

## Tem arquivo, mesmo que ninguém consiga ler.
func ocupado(n: int) -> bool:
	return FileAccess.file_exists(caminho % n) or FileAccess.file_exists(caminho % n + ".bak")


## A partida guardada no espaço, ou null se não há nada legível.
func ler_espaco(n: int) -> Partida:
	var dados := Salvamento.carregar(caminho % n)
	if dados.is_empty():
		return null
	var partida := Partida.new(JSON.parse_string(FileAccess.get_file_as_string(Jogo.CAMINHO_HABILIDADES)), [])
	partida.importar(dados)
	return partida


## 0 se nenhum espaço tem partida.
func mais_recente() -> int:
	var achado := 0
	var quando := -1
	for n in range(Jogo.ESPACO_MINIMO, Jogo.ESPACO_MAXIMO + 1):
		var instante := FileAccess.get_modified_time(caminho % n) if FileAccess.file_exists(caminho % n) else 0
		if instante > quando and ler_espaco(n) != null:
			achado = n
			quando = instante
	return achado


func carregar(n: int) -> bool:
	if ler_espaco(n) == null or not Jogo.carregar(n):
		return false
	_entrar()
	return true


func nova_partida(n: int) -> void:
	if ocupado(n):
		_pedir_confirmacao(n)
	else:
		_comecar_do_zero(n)


## O espaço só troca de dono quando a criação termina: desistir no meio deixa a partida antiga como estava.
func _comecar_do_zero(n: int) -> void:
	_criacao = Criacao.new()
	_criacao.terminou.connect(_nascer.bind(n))
	_criacao.cancelou.connect(func() -> void:
		_mostrar_criacao(false)
		mostrar_espacos())
	_mostrar_criacao(true)


func _mostrar_criacao(aberta: bool) -> void:
	_margem.visible = not aberta
	set_process_input(not aberta) # Esc é da criação
	if _heroi:
		_heroi.visible = not aberta
	if aberta:
		_camada.add_child(_criacao)
		_camada.move_child(_criacao, _margem.get_index() + 1) # abaixo do escuro da troca de cena
	else:
		_criacao.queue_free()


func _nascer(personagem: Dictionary, pontos: Dictionary, n: int) -> void:
	_criacao.process_mode = Node.PROCESS_MODE_DISABLED # um segundo Enter não recomeça
	Jogo.nova(n)
	Jogo.partida.personagem = personagem
	for id: String in pontos:
		Jogo.partida.gastar_ponto(id, pontos[id])
	Jogo.partida.inventario.ouro += int(Personagem.origem(personagem).get("ouro", 0))
	Jogo.nascendo = true
	_entrar()


func _entrar() -> void:
	comecou.emit()
	set_process_input(false)
	if get_tree().current_scene != self:
		return
	get_viewport().gui_release_focus()
	_escuro.mouse_filter = Control.MOUSE_FILTER_STOP
	var passo := create_tween()
	passo.tween_property(_escuro, "modulate:a", 1.0, 0.35)
	passo.tween_callback(func() -> void:
		Jogo.tela_aberta = false
		get_tree().change_scene_to_file("res://mundo/mundo.tscn"))


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa") and _voltar.is_valid():
		get_viewport().set_input_as_handled()
		Tela.som("menu_voltar")
		_voltar.call()
