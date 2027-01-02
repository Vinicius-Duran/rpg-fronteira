class_name Interacao
extends PanelContainer

## Aviso "E  Falar com Fulano" para o que estiver mais perto do herói, e a tecla que o aciona.
## Interagível é quem está no grupo "interagiveis" e tem `rotulo_interacao()` e `interagir(quem)`.
## Os baús já respondem à tecla sozinhos: aqui eles só ganham o aviso.

const ALCANCE := 3.0
const ALTURA_DA_VISTA := 1.4 # acima dos balcões, abaixo das prateleiras altas
const FOLGA_DO_MOVEL := 0.9 # o sino, a estante do livro: o móvel do próprio ponto não o esconde
const ALCANCE_BAU := 1.3 # o canto da área dele

var jogador: Jogador
var atual: Node3D

var _texto: Label


func _ready() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	theme_type_variation = "Dica"
	var linha := Tela.teclas(self, [[Conversa.TEXTOS.interacao.tecla, ""]], "Numero")
	_texto = linha.get_child(0).get_child(1)
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 200)
	grow_horizontal = GROW_DIRECTION_BOTH


func _process(_delta: float) -> void:
	atual = null
	if is_instance_valid(jogador) and not Jogo.tela_aberta and not jogador.estado in ["caido", "assistindo"]:
		atual = mais_perto()
	visible = atual != null
	if visible:
		var textos: Dictionary = Conversa.TEXTOS.interacao
		_texto.text = textos.bau if atual is Bau else atual.rotulo_interacao()


func mais_perto() -> Node3D:
	var achado: Node3D = null
	var menor := ALCANCE
	for no: Node3D in get_tree().get_nodes_in_group("interagiveis"):
		var d := no.global_position.distance_to(jogador.global_position)
		if d < menor and no.rotulo_interacao() != "" and _a_vista(no):
			achado = no
			menor = d
	menor = minf(menor, ALCANCE_BAU)
	for bau: Bau in get_tree().get_nodes_in_group("baus"):
		var d := bau.global_position.distance_to(jogador.global_position)
		if d < menor and not bau.aberto:
			achado = bau
			menor = d
	return achado


## Parede e piso entre os dois não deixam conversar: pela rua não se compra dos fundos da loja.
func _a_vista(no: Node3D) -> bool:
	var altura := Vector3.UP * ALTURA_DA_VISTA
	var raio := PhysicsRayQueryParameters3D.create(jogador.global_position + altura, no.global_position + altura, 1, [jogador.get_rid()])
	if no.get_parent() is CollisionObject3D: # o quadro é o próprio corpo sólido
		raio.exclude = [jogador.get_rid(), no.get_parent().get_rid()]
	var batida := jogador.get_world_3d().direct_space_state.intersect_ray(raio)
	return batida.is_empty() or (batida.collider.is_in_group("moveis") and batida.position.distance_to(raio.to) < FOLGA_DO_MOVEL)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("interagir") and is_instance_valid(atual) and not atual is Bau and not Jogo.tela_aberta:
		get_viewport().set_input_as_handled()
		atual.interagir(jogador)
