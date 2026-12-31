class_name Interacao
extends PanelContainer

## Aviso "E  Falar com Fulano" para o que estiver mais perto do herói, e a tecla que o aciona.
## Interagível é quem está no grupo "interagiveis" e tem `rotulo_interacao()` e `interagir(quem)`.
## Os baús já respondem à tecla sozinhos: aqui eles só ganham o aviso.

const ALCANCE := 3.0
const ALCANCE_BAU := 1.3 # o canto da área dele

var jogador: Jogador
var atual: Node3D

var _texto := Label.new()


func _ready() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	_texto.add_theme_font_size_override("font_size", 22)
	var margem := MarginContainer.new()
	margem.add_theme_constant_override("margin_left", 14)
	margem.add_theme_constant_override("margin_right", 14)
	margem.add_theme_constant_override("margin_top", 4)
	margem.add_theme_constant_override("margin_bottom", 4)
	margem.add_child(_texto)
	add_child(margem)
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 200)
	grow_horizontal = GROW_DIRECTION_BOTH


func _process(_delta: float) -> void:
	atual = null
	if is_instance_valid(jogador) and not Jogo.tela_aberta and jogador.estado != "caido":
		atual = mais_perto()
	visible = atual != null
	if visible:
		var textos: Dictionary = Conversa.TEXTOS.interacao
		_texto.text = "%s   %s" % [textos.tecla, textos.bau if atual is Bau else atual.rotulo_interacao()]


func mais_perto() -> Node3D:
	var achado: Node3D = null
	var menor := ALCANCE
	for no: Node3D in get_tree().get_nodes_in_group("interagiveis"):
		var d := no.global_position.distance_to(jogador.global_position)
		if d < menor and no.rotulo_interacao() != "":
			achado = no
			menor = d
	menor = minf(menor, ALCANCE_BAU)
	for bau: Bau in get_tree().get_nodes_in_group("baus"):
		var d := bau.global_position.distance_to(jogador.global_position)
		if d < menor and not bau.aberto:
			achado = bau
			menor = d
	return achado


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("interagir") and is_instance_valid(atual) and not atual is Bau and not Jogo.tela_aberta:
		get_viewport().set_input_as_handled()
		atual.interagir(jogador)
