class_name HUD
extends CanvasLayer

## HUD simples desta tarefa: vida, fôlego, energia e as 5 casas (4 habilidades + suprema), ainda
## sem conteúdo — a árvore e o equipamento são da Tarefa 12. Fonte padrão do Godot (sem serifa).

const COR_VIDA := Color(0.85, 0.2, 0.25)
const COR_FOLEGO := Color(0.25, 0.75, 0.35)
const COR_ENERGIA := Color(0.25, 0.55, 0.9)
const NUMERO_CASAS_COMUNS := 4
const MARGEM := 24.0

var _jogador: Jogador
var _barra_vida: ProgressBar
var _barra_folego: ProgressBar
var _barra_energia: ProgressBar

func _ready() -> void:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)

	var recursos := VBoxContainer.new()
	recursos.position = Vector2(MARGEM, MARGEM)
	recursos.add_theme_constant_override("separation", 4)
	raiz.add_child(recursos)
	_barra_vida = _criar_barra(recursos, COR_VIDA)
	_barra_folego = _criar_barra(recursos, COR_FOLEGO)
	_barra_energia = _criar_barra(recursos, COR_ENERGIA)

	var habilidades := HBoxContainer.new()
	habilidades.add_theme_constant_override("separation", 8)
	raiz.add_child(habilidades)
	for i in NUMERO_CASAS_COMUNS:
		_criar_casa(habilidades, str(i + 1))
	_criar_casa(habilidades, "R")
	# O tamanho final do contêiner só existe depois que os filhos entram na árvore — por isso o
	# posicionamento no canto inferior direito espera um quadro.
	await get_tree().process_frame
	if not is_instance_valid(habilidades):
		return
	habilidades.position = get_viewport().get_visible_rect().size - habilidades.size - Vector2(MARGEM, MARGEM)

func _criar_barra(pai: Control, cor: Color) -> ProgressBar:
	var barra := ProgressBar.new()
	barra.custom_minimum_size = Vector2(240, 16)
	barra.max_value = 100.0
	barra.value = 100.0
	barra.show_percentage = false
	barra.modulate = cor
	pai.add_child(barra)
	return barra

func _criar_casa(pai: Control, rotulo: String) -> void:
	var casa := PanelContainer.new()
	casa.custom_minimum_size = Vector2(48, 48)
	var texto := Label.new()
	texto.text = rotulo
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	casa.add_child(texto)
	pai.add_child(casa)

func vincular(jogador: Jogador) -> void:
	_jogador = jogador

func _process(_delta: float) -> void:
	if _jogador == null or not is_instance_valid(_jogador):
		return
	_barra_vida.max_value = _jogador.vida_maxima
	_barra_vida.value = _jogador.vida
	_barra_folego.max_value = _jogador.folego.maximo
	_barra_folego.value = _jogador.folego.atual
	_barra_energia.max_value = _jogador.energia.maximo
	_barra_energia.value = _jogador.energia.atual
