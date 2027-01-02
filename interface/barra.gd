class_name Barra
extends ProgressBar
## Barra inclinada, dividida em segmentos. O que acabou de ser perdido fica claro por um instante antes
## de sumir, para dar para ver o tamanho do golpe.

const INCLINACAO := 0.45
const ESPERA := 0.35
const TEMPO_PARA_SUMIR := 0.4

var cor: Color
var trilho: String = "tinta" # cor do tema atrás da barra
var segmento: float = 0.0 # quanto vale cada divisão; 0 não divide
var mostra_perda: bool = false

var _perda: float = 0.0
var _espera: float = 0.0
var _caixa := StyleBoxFlat.new()


static func criar(p_cor: Color, tamanho: Vector2, p_segmento: float = 0.0, p_mostra_perda: bool = false) -> Barra:
	var barra := Barra.new()
	barra.cor = p_cor
	barra.custom_minimum_size = tamanho
	barra.segmento = p_segmento
	barra.mostra_perda = p_mostra_perda
	return barra


func _init() -> void:
	show_percentage = false
	step = 0.0
	max_value = 100.0
	value = 100.0
	mouse_filter = MOUSE_FILTER_IGNORE
	_caixa.skew.x = INCLINACAO


func _process(delta: float) -> void:
	if not mostra_perda or _perda == value:
		return
	if _perda < value:
		_perda = value
	elif _espera < ESPERA:
		_espera += delta
	else:
		_perda = maxf(_perda - max_value * delta / TEMPO_PARA_SUMIR, value)
	if _perda == value:
		_espera = 0.0
	queue_redraw()


func _draw() -> void:
	_faixa(1.0, Color(get_theme_color(trilho, "Cores"), 0.8))
	if mostra_perda and _perda > value:
		_faixa(_perda / max_value, get_theme_color("texto", "Cores"))
	_faixa(ratio, cor)
	if segmento <= 0.0:
		return
	var tinta := get_theme_color("tinta", "Cores")
	var desvio := size.y * INCLINACAO / 2.0
	var x := segmento
	while x < max_value:
		var px := size.x * x / max_value
		draw_line(Vector2(px + desvio, 0.0), Vector2(px - desvio, size.y), tinta, 2.0)
		x += segmento


func _faixa(parte: float, p_cor: Color) -> void:
	if parte <= 0.0:
		return
	_caixa.bg_color = p_cor
	draw_style_box(_caixa, Rect2(0.0, 0.0, size.x * minf(parte, 1.0), size.y))
