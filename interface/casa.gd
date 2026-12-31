class_name Casa
extends Button
## Quadro de canto cortado com um ícone: casa de luta, habilidade da árvore e item do inventário.
## Sabe mostrar a tecla, a quantidade e a recarga que falta.

const CORTE := 12.0

var id: String = "":
	set(novo):
		if novo == id:
			return
		id = novo
		restante = 0.0 # a contagem era da habilidade que saiu
		_icone = icone_de(id)
		queue_redraw()
var tecla: String = ""
var quantidade: int = -1:
	set(nova):
		if nova != quantidade:
			quantidade = nova
			queue_redraw()
## Segundos que faltam e o total: pinta a parte que falta e escreve os segundos.
var restante: float = 0.0
var recarga: float = 0.0
var cor: Color = Color.WHITE

var _icone: Texture2D
var _lampejo: float = 0.0


static func criar(lado: float, p_tecla: String = "", p_id: String = "") -> Casa:
	var casa := Casa.new()
	casa.theme_type_variation = "Casa"
	casa.custom_minimum_size = Vector2.ONE * lado
	casa.tecla = p_tecla
	casa.id = p_id
	return casa


static func icone_de(p_id: String) -> Texture2D:
	for fim: String in [".svg", ".png"]:
		var caminho := "res://interface/icones/" + p_id + fim
		if p_id != "" and ResourceLoader.exists(caminho):
			return load(caminho)
	return null


func mostrar_recarga(p_restante: float, p_recarga: float) -> void:
	if p_restante == restante:
		return
	if p_restante <= 0.0 and restante > 0.0:
		_lampejo = 1.0
		create_tween().tween_method(func(v: float) -> void:
			_lampejo = v
			queue_redraw(), 1.0, 0.0, 0.3)
	restante = p_restante
	recarga = p_recarga
	queue_redraw()


func _draw() -> void:
	var acesa := has_focus()
	var tinta := get_theme_color("tinta", "Cores")
	var fonte := get_theme_font("font")
	if _icone:
		var lado := minf(size.x, size.y) * 0.64
		# Foto de item tem cor própria; ícone de traço acompanha a casa.
		var tom := Color.WHITE if _icone.resource_path.ends_with(".png") else (tinta if acesa else cor)
		draw_texture_rect(_icone, Rect2((size - Vector2.ONE * lado) / 2.0, Vector2.ONE * lado), false, tom)
	if restante > 0.0 and recarga > 0.0:
		var falta := Rect2(0.0, 0.0, size.x, size.y * minf(restante / recarga, 1.0))
		for pedaco in Geometry2D.intersect_polygons(_contorno(), _retangulo(falta)):
			draw_colored_polygon(pedaco, Color(tinta, 0.78))
		var texto := str(ceili(restante))
		var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		draw_string(fonte, Vector2((size.x - largura) / 2.0, size.y / 2.0 + 12.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, get_theme_color("texto", "Cores"))
	if _lampejo > 0.0:
		draw_colored_polygon(_contorno(), Color(get_theme_color("holo", "Cores"), _lampejo * 0.8))
	if tecla != "":
		_etiqueta(fonte, tecla, true)
	if quantidade >= 0:
		_etiqueta(fonte, str(quantidade), false)


## Etiqueta escura encostada na borda: tecla em cima à esquerda, quantidade embaixo à direita.
func _etiqueta(fonte: Font, texto: String, em_cima: bool) -> void:
	var largura := fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 12.0
	var canto := Vector2(-4.0, -6.0) if em_cima else size - Vector2(largura - 4.0, 18.0)
	draw_rect(Rect2(canto, Vector2(largura, 24.0)), Color(get_theme_color("clara", "Cores"), 0.98))
	draw_string(fonte, canto + Vector2(6.0, 18.0), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, get_theme_color("texto", "Cores"))


func _contorno() -> PackedVector2Array:
	return [Vector2(2, 2), Vector2(size.x - CORTE, 2), Vector2(size.x - 2, CORTE), Vector2(size.x - 2, size.y - 2), Vector2(CORTE, size.y - 2), Vector2(2, size.y - CORTE)]


func _retangulo(r: Rect2) -> PackedVector2Array:
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
