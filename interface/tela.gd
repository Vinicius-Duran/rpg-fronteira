class_name Tela
extends CanvasLayer
## Base de toda tela que toma o comando do jogador: solta o mouse, para o mundo, esconde o HUD e devolve
## tudo ao fechar. Traz também as peças que as telas repetem.

## Do mais fraco ao mais forte: abrir uma lista acende um botão, e só um dos dois sons deve sair.
const SONS := ["", "menu_mover", "menu_confirmar", "menu_voltar", "menu_fechar", "menu_abrir", "menu_erro"]

static var _som: String = ""

var pausa_o_mundo: bool = true
var _huds: Array[Node] = [] # os que esta tela escondeu: na cena de chefe ele já estava escondido


## Na arena de treino não há mapa: o lugar não fica no continente e a partida é emprestada.
static func pode_abrir(caminho: String) -> bool:
	return not caminho.ends_with("/mapa.tscn") or (Engine.get_main_loop() as SceneTree).get_first_node_in_group("arena") == null


## Nada abre por cima de outra tela.
static func abrir_cena(caminho: String) -> Tela:
	if Jogo.tela_aberta:
		return null
	if not pode_abrir(caminho):
		som("menu_erro")
		return null
	var tela: Tela = load(caminho).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(tela)
	return tela


func _ready() -> void:
	layer = 10
	add_to_group("telas")
	process_mode = Node.PROCESS_MODE_ALWAYS
	Jogo.tela_aberta = true
	mouse_livre(true)
	som("menu_abrir")
	if pausa_o_mundo:
		get_tree().paused = true
		_huds = get_tree().get_nodes_in_group("hud").filter(func(hud: Node) -> bool: return hud.visible)
		for hud in _huds:
			hud.hide()


func fechar() -> void:
	if is_queued_for_deletion():
		return
	Jogo.tela_aberta = false
	mouse_livre(false)
	som("menu_fechar")
	if pausa_o_mundo:
		get_tree().paused = false
		for hud in _huds:
			if is_instance_valid(hud):
				hud.show()
	queue_free()


## Toca no fim do quadro, e só o mais forte dos que foram pedidos nele.
static func som(nome: String) -> void:
	if _som == "":
		(func() -> void:
			if is_instance_valid(Som): # fechar o jogo numa conversa também passa por aqui
				Som.tocar(_som)
			_som = "").call_deferred()
	if SONS.find(nome) > SONS.find(_som):
		_som = nome


## Fecha esta e abre outra no lugar.
func trocar_por(caminho: String) -> void:
	if not pode_abrir(caminho):
		som("menu_erro")
		return
	fechar()
	Tela.abrir_cena(caminho)


static func mouse_livre(livre: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if livre else Input.MOUSE_MODE_CAPTURED


## A tela é o último nó da raiz, então recebe antes do herói o que a interface não usou: nada de golpe,
## habilidade ou pulo com ela aberta.
func _unhandled_input(_evento: InputEvent) -> void:
	get_viewport().set_input_as_handled()


# --- Peças ---

## Fundo escuro e janela no meio. Sem altura, ocupa a tela toda com margem. Devolve a coluna de dentro.
func montar_janela(largura: float = 1824.0, altura: float = 0.0) -> VBoxContainer:
	var fundo := ColorRect.new()
	fundo.color = Color(fundo.get_theme_color("tinta", "Cores"), 0.55)
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margem := MarginContainer.new()
	add_child(margem)
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		margem.add_theme_constant_override("margin_" + lado, 48)
	# Em tela muito larga a janela não estica: o conteúdo ficaria espalhado.
	var painel := PanelContainer.new()
	painel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	painel.custom_minimum_size = Vector2(largura, altura)
	if altura > 0.0:
		painel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margem.add_child(painel)
	return coluna_em(painel, 20)


static func coluna_em(pai: Node, separacao: int) -> VBoxContainer:
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", separacao)
	pai.add_child(coluna)
	return coluna


static func linha_em(pai: Node, separacao: int) -> HBoxContainer:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", separacao)
	pai.add_child(linha)
	return linha


static func rotulo(pai: Node, texto: String, tipo: String = "") -> Label:
	var r := Label.new()
	r.text = texto
	r.theme_type_variation = tipo
	pai.add_child(r)
	return r


## Texto corrido, que quebra a linha na largura dada.
static func paragrafo(pai: Node, texto: String, tipo: String, largura: float) -> Label:
	var r := rotulo(pai, texto, tipo)
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size.x = largura
	return r


static func vao(pai: Node) -> void:
	var v := Control.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(v)


static func botao(pai: Node, texto: String, acao: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if acao.is_valid():
		b.pressed.connect(acao)
	pai.add_child(b)
	return seguir_mouse(b)


## Um só item aceso por vez: mover o mouse leva o foco, como o teclado faria. Mouse parado em cima não
## conta, senão a tela abriria com o foco onde o ponteiro calhou de estar.
static func seguir_mouse(b: Control) -> Control:
	b.gui_input.connect(func(evento: InputEvent) -> void:
		if evento is InputEventMouseMotion and evento.relative != Vector2.ZERO and b.focus_mode != Control.FOCUS_NONE and not b.has_focus():
			b.grab_focus())
	b.focus_entered.connect(som.bind("menu_mover"))
	if b is Button:
		b.pressed.connect(som.bind("menu_confirmar"))
	var tinta := b.get_theme_color("tinta", "Cores")
	b.focus_entered.connect(b.add_theme_color_override.bind("font_hover_color", tinta))
	b.focus_exited.connect(b.remove_theme_color_override.bind("font_hover_color"))
	return b


## Lista em que subir do primeiro leva ao último, e descer do último volta ao primeiro.
static func dar_a_volta(primeiro: Control, ultimo: Control) -> void:
	primeiro.focus_neighbor_top = primeiro.get_path_to(ultimo)
	ultimo.focus_neighbor_bottom = ultimo.get_path_to(primeiro)


## Teclas e o que fazem, no rodapé. `pares`: [["E", "confirma"], ...].
static func teclas(pai: Node, pares: Array, tipo: String = "Fraco") -> HBoxContainer:
	var linha := linha_em(pai, 28)
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for par: Array in pares:
		var item := linha_em(linha, 10)
		var caixa := PanelContainer.new()
		caixa.theme_type_variation = "Tecla"
		item.add_child(caixa)
		rotulo(caixa, par[0], "Rotulo").add_theme_color_override("font_color", Color.WHITE)
		rotulo(item, par[1], tipo)
	return linha


static func esvaziar(no: Node) -> void:
	for filho in no.get_children():
		no.remove_child(filho)
		filho.queue_free()
