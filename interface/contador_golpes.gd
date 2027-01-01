class_name ContadorGolpes
extends CanvasLayer
## Conta os golpes seguidos que acertaram. Some depois de um tempo sem acertar ou quando o herói apanha.

const COR_ALTA := Color(1.0, 0.75, 0.25)
const GOLPES_PARA_COR_ALTA := 15.0

var total: int = 0

var _dano: int = 0
var _tempo: float = 0.0
var _caixa := Control.new()
var _numero := Label.new()
var _detalhe := Label.new()
var _tween: Tween

func _ready() -> void:
	add_child(_caixa)
	_caixa.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caixa.modulate.a = 0.0
	_preparar(_numero, 110, Vector2(-420.0, -190.0))
	_preparar(_detalhe, 26, Vector2(-420.0, -62.0))
	_numero.pivot_offset = Vector2(340.0, 75.0)

func _preparar(rotulo: Label, tamanho: int, posicao: Vector2) -> void:
	rotulo.theme_type_variation = "SoltoTitulo"
	rotulo.position = posicao
	rotulo.size.x = 360.0
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.09))
	rotulo.add_theme_constant_override("outline_size", tamanho / 5)
	_caixa.add_child(rotulo)

func somar(dano: int) -> void:
	total += 1
	_dano += dano
	_tempo = float(Jogador.COMBATE.contador_zera)
	if total < 2:
		return
	_numero.text = str(total)
	_numero.modulate = Color.WHITE.lerp(COR_ALTA, minf(total / GOLPES_PARA_COR_ALTA, 1.0))
	_detalhe.text = Jogador.COMBATE.texto_contador % _dano
	if _tween:
		_tween.kill()
	_caixa.modulate.a = 1.0
	_tween = create_tween()
	_tween.tween_property(_numero, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func zerar() -> void:
	if total == 0:
		return
	total = 0
	_dano = 0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_caixa, "modulate:a", 0.0, 0.3)

func _process(delta: float) -> void:
	if total > 0:
		_tempo -= delta
		if _tempo <= 0.0:
			zerar()
