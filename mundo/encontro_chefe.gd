class_name EncontroChefe
extends Node3D
## O que toda luta marcante precisa em volta do monstro: cena com câmera própria, faixas pretas e o
## nome na tela, registro do feito, aviso da suprema liberada e a percepção de que o jogador dormiu.

# Salto do relógio maior que isto só acontece ao dormir (ou ao carregar outra partida).
const SALTO_DE_SONO := 5.0
const ALTURA_FAIXA := 0.11 # fração da tela

var _jogador: Jogador
var _instante: float = 0.0
var _camera_jogo: Camera3D
var _camera_cena: Camera3D
var _olho: Vector3
var _mira: Vector3
var _tela: CanvasLayer
var _faixas: Array[ColorRect] = []

func _ready() -> void:
	_jogador = get_tree().get_first_node_in_group("jogador")
	_instante = _agora()

func _exit_tree() -> void:
	# A cena pode ser trocada (F4) no meio de uma apresentação: o jogador não pode ficar preso nela.
	if _camera_cena:
		_devolver_controle()

func _agora() -> float:
	if Jogo.partida == null:
		return 0.0
	return Jogo.partida.relogio.dia * Relogio.DURACAO_DIA + Jogo.partida.relogio.segundos

## Verdadeiro uma vez, no quadro seguinte ao sono.
func _dormiu() -> bool:
	var antes := _instante
	_instante = _agora()
	return _instante - antes > SALTO_DE_SONO

func _distancia_do_jogador() -> float:
	var ate := _jogador.global_position - global_position
	return Vector2(ate.x, ate.z).length()

func _hud() -> Node:
	return _jogador.get_parent().get_node_or_null("HUD") if _jogador.get_parent() else null

func _chamar_hud(metodo: StringName, argumentos: Array = []) -> bool:
	var hud := _hud()
	if hud == null or not hud.has_method(metodo):
		return false
	hud.callv(metodo, argumentos)
	return true

func _tremer(forca: float) -> void:
	if _jogador.has_method("tremer"):
		_jogador.tremer(forca)

# --- Feitos e supremas ---

## Registra os feitos, equipa na casa vazia a suprema que algum liberar e salva. Devolve os dados das
## liberadas, para anunciar quando a cena acabar: fechar o jogo no meio dela não custa nada.
func _registrar_feitos(tipos: Array, alvo: String) -> Array:
	var partida := Jogo.partida
	var liberadas := []
	var antes := partida.arvore.supremas_liberadas(partida.feitos)
	for tipo in tipos:
		partida.feitos.registrar(tipo, alvo, _jogador.local_atual(), partida.relogio.dia)
	for id: String in partida.arvore.supremas_liberadas(partida.feitos):
		if id in antes:
			continue
		if partida.suprema == "":
			partida.equipar_suprema(id)
			_jogador.reequipar()
		liberadas.append(JSON.parse_string(FileAccess.get_file_as_string(Habilidade.CAMINHO_DADOS))["supremas"][id])
	# No fim do quadro: "matou" e a recompensa entram logo depois do sinal de morte (Jogador.ferir).
	Jogo.salvar.call_deferred()
	return liberadas

func _anunciar_suprema(dados: Dictionary) -> void:
	if not _chamar_hud("avisar", [dados["nome"], dados["liberada"]]):
		_cartaz(dados["nome"], dados["liberada"], 5.0, Color(0.55, 0.85, 1.0))

# --- Cena ---

func _abrir_cena(olho: Vector3, mira: Vector3, abertura: float = 55.0) -> void:
	if _camera_cena == null:
		_camera_jogo = get_viewport().get_camera_3d()
		_camera_cena = Camera3D.new()
		add_child(_camera_cena)
		_camera_cena.top_level = true
	_camera_cena.fov = abertura
	_olho = olho
	_mira = mira
	_mirar_camera()
	_camera_cena.make_current()
	_jogador._encerrar_golpe() # antes de trocar o estado: um golpe com salto o deixaria no ar
	_jogador.invulneravel = true
	_jogador.estado = "assistindo" # fora de "livre", nenhum comando do jogador é aceito
	_jogador.velocity = Vector3.ZERO
	_jogador.tocar_animacao_de_golpe(Jogador.espera_de(_jogador._arma))
	var hud := _hud()
	if hud:
		hud.visible = false
	_mostrar_faixas(true)

## Leva a câmera até o novo enquadramento e espera chegar.
func _mover_camera(olho: Vector3, mira: Vector3, duracao: float, suave := Tween.TRANS_SINE) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "_olho", olho, duracao).set_trans(suave)
	tween.tween_property(self, "_mira", mira, duracao).set_trans(suave)
	await tween.finished

func _fechar_cena(duracao: float = 0.6) -> void:
	if _camera_cena == null:
		return
	_mostrar_faixas(false)
	var de := _camera_cena.global_transform
	var abertura := _camera_cena.fov
	_mira = Vector3.INF # a câmera deixa de seguir a mira e volta para trás do herói
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		if _camera_cena and is_instance_valid(_camera_jogo):
			_camera_cena.global_transform = de.interpolate_with(_camera_jogo.global_transform, t)
			_camera_cena.fov = lerpf(abertura, _camera_jogo.fov, t), 0.0, 1.0, duracao).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_devolver_controle()

func _devolver_controle() -> void:
	if is_instance_valid(_camera_jogo) and _camera_jogo.is_inside_tree():
		_camera_jogo.make_current()
	_camera_cena.queue_free()
	_camera_cena = null
	if not is_instance_valid(_jogador):
		return
	_jogador.invulneravel = false
	if _jogador.estado == "assistindo":
		_jogador.estado = "livre"
	var hud := _hud()
	if hud:
		hud.visible = true

func _process(_delta: float) -> void:
	if _camera_cena: # uma habilidade interrompida pela cena desliga isto ao terminar
		_jogador.invulneravel = true
	_mirar_camera()

func _mirar_camera() -> void:
	if _camera_cena and _mira.is_finite():
		_camera_cena.look_at_from_position(_olho, _mira)

func _criar_tela() -> void:
	if _tela:
		return
	_tela = CanvasLayer.new()
	_tela.layer = 20
	add_child(_tela)
	for em_cima in [true, false]:
		var faixa := ColorRect.new()
		faixa.color = Color(0.01, 0.01, 0.015)
		faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tela.add_child(faixa)
		faixa.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if em_cima else Control.PRESET_BOTTOM_WIDE)
		_faixas.append(faixa)

func _mostrar_faixas(visiveis: bool) -> void:
	_criar_tela()
	var alvo := ALTURA_FAIXA if visiveis else 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_faixas[0], "anchor_bottom", alvo, 0.45)
	tween.tween_property(_faixas[1], "anchor_top", 1.0 - alvo, 0.45)

## Nome do chefe (ou da suprema) em letras grandes: as letras se juntam enquanto o risco abre.
func _cartaz(titulo: String, subtitulo: String, duracao: float, cor: Color) -> void:
	_criar_tela()
	var caixa := VBoxContainer.new()
	caixa.alignment = BoxContainer.ALIGNMENT_CENTER
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_theme_constant_override("separation", 6)
	_tela.add_child(caixa)
	caixa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caixa.anchor_top = 0.56
	caixa.anchor_bottom = 0.88
	var fonte := SystemFont.new()
	fonte.font_names = ["Bahnschrift", "Segoe UI", "sans-serif"]
	fonte.font_weight = 700
	var letras := FontVariation.new()
	letras.base_font = fonte
	letras.spacing_glyph = 34
	var nome := _rotulo(caixa, titulo.to_upper(), letras, 64, Color.WHITE)
	nome.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	nome.add_theme_constant_override("outline_size", 14)
	var risco := ColorRect.new()
	risco.color = cor
	risco.custom_minimum_size = Vector2(0.0, 3.0)
	risco.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caixa.add_child(risco)
	var sub := _rotulo(caixa, subtitulo, fonte, 22, cor.lightened(0.35))
	sub.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.85))
	sub.add_theme_constant_override("outline_size", 8)
	caixa.modulate.a = 0.0
	var tween := caixa.create_tween()
	tween.tween_property(caixa, "modulate:a", 1.0, 0.25)
	tween.parallel().tween_property(letras, "spacing_glyph", 8, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.parallel().tween_property(risco, "custom_minimum_size:x", 520.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.tween_interval(maxf(duracao - 1.0, 0.1))
	tween.tween_property(caixa, "modulate:a", 0.0, 0.4)
	tween.tween_callback(caixa.queue_free)

func _rotulo(pai: Control, texto: String, fonte: Font, tamanho: int, cor: Color) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.add_theme_font_override("font", fonte)
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	pai.add_child(rotulo)
	return rotulo
