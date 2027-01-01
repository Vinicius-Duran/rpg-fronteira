class_name MarcaMapa
extends Button
## Um lugar no mapa. É um botão para o teclado andar de um lugar a outro pela posição deles na tela.

enum Tipo { CIDADE, REGIAO, ZONA, PONTO, DESTINO }

const LADO := 34.0

var tipo: Tipo
var nome: String
var numero: int = 0
var aberta: bool = true
var atual: bool = false
var uv: Vector2
var dados: Dictionary


static func criar(p_tipo: Tipo, p_nome: String, p_uv: Vector2, p_dados: Dictionary = {}, p_aberta: bool = true) -> MarcaMapa:
	var marca := MarcaMapa.new()
	marca.tipo = p_tipo
	marca.nome = p_nome
	marca.uv = p_uv
	marca.dados = p_dados
	marca.aberta = p_aberta
	marca.numero = int(p_dados.get("numero", 0))
	return marca


func _ready() -> void:
	for estado in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	var texto := _medida()
	match tipo:
		Tipo.CIDADE: size = Vector2(maxf(texto.x + 12.0, LADO), LADO + (28.0 if nome != "" else 0.0))
		Tipo.PONTO: size = Vector2(texto.x + 24.0, 26.0)
		Tipo.DESTINO: size = Vector2(40.0, 40.0)
		_: size = texto + Vector2(28.0, 12.0)
	pivot_offset = ancora()


func _fonte() -> Font:
	return get_theme_font("font", "Rotulo" if tipo == Tipo.PONTO else "Numero")


func _tamanho() -> int:
	return 18 if tipo in [Tipo.PONTO, Tipo.CIDADE] else 20


func _medida() -> Vector2:
	return _fonte().get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho())


## O ponto da marca que fica em cima do lugar.
func ancora() -> Vector2:
	match tipo:
		Tipo.CIDADE: return Vector2(size.x / 2.0, LADO / 2.0)
		Tipo.PONTO: return Vector2(8.0, 13.0)
	return size / 2.0


func _draw() -> void:
	var holo := get_theme_color("holo", "Cores")
	var tinta := get_theme_color("tinta", "Cores")
	var ouro := get_theme_color("ouro", "Cores")
	var claro := get_theme_color("texto", "Cores") if aberta else get_theme_color("fraco", "Cores")
	var aceso := has_focus()
	match tipo:
		Tipo.CIDADE:
			var c := ancora()
			_losango(c, LADO / 2.0 + 3.0, tinta)
			_losango(c, LADO / 2.0, holo if aceso or aberta else Color(claro, 0.75))
			if not aceso:
				_losango(c, LADO / 2.0 - 3.0, tinta)
			var algarismo := str(numero)
			var l := _fonte().get_string_size(algarismo, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(_fonte(), c + Vector2(-l / 2.0, 6.5), algarismo, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, tinta if aceso else claro)
			if nome != "":
				_escrever(Vector2((size.x - _medida().x) / 2.0, LADO + 19.0), holo if aceso else claro)
		Tipo.REGIAO, Tipo.ZONA:
			if aceso or aberta:
				_placa(holo if aceso else Color(tinta, 0.8), Color(holo, 1.0 if aceso else 0.5))
				draw_string(_fonte(), Vector2(14.0, size.y / 2.0 + 7.0), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho(), tinta if aceso else claro)
			else:
				_escrever(Vector2(14.0, size.y / 2.0 + 7.0), claro)
		Tipo.PONTO:
			_losango(ancora(), 8.0, tinta)
			_losango(ancora(), 5.0, holo)
			_escrever(Vector2(22.0, 19.0), holo if aceso else claro)
		Tipo.DESTINO:
			_losango(size / 2.0, 19.0, tinta)
			_losango(size / 2.0, 15.0, holo if aceso else ouro)
			draw_rect(Rect2(size / 2.0 + Vector2(-2.0, -8.0), Vector2(4.0, 9.0)), tinta)
			draw_rect(Rect2(size / 2.0 + Vector2(-2.0, 4.0), Vector2(4.0, 4.0)), tinta)


func _losango(c: Vector2, r: float, cor: Color) -> void:
	draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)], cor)


func _escrever(onde: Vector2, cor: Color) -> void:
	draw_string_outline(_fonte(), onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho(), 9, Color(get_theme_color("tinta", "Cores"), 0.92))
	draw_string(_fonte(), onde, nome, HORIZONTAL_ALIGNMENT_LEFT, -1, _tamanho(), cor)


## Canto cortado em cima à direita e embaixo à esquerda, como toda janela do jogo.
func _placa(cor: Color, linha: Color) -> void:
	var q: PackedVector2Array = [Vector2(1, 1), Vector2(size.x - 10, 1), Vector2(size.x - 1, 10), size - Vector2(1, 1), Vector2(10, size.y - 1), Vector2(1, size.y - 10)]
	draw_colored_polygon(q, cor)
	q.append(q[0])
	draw_polyline(q, linha, 2.0, true)
