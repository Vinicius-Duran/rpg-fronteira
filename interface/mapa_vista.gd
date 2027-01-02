class_name VistaMapa
extends Control
## A pintura com a névoa, os caminhos e as marcas. Aproxima com a roda, move arrastando.

const APROXIMACAO_MAXIMA := 3.5
const PASSO_DA_RODA := 1.2
const ARRASTO_MINIMO := 6.0 # antes disso é clique de mão trêmula
const MAXIMO_ABERTOS := 96 # igual ao do shader

var proporcao: float = 1.6
## Linhas entre lugares: {"pontos": PackedVector2Array em UV, "aberta": bool}
var caminhos: Array = []
## Posição em UV e ângulo na tela. Sem herói no mundo (arena), não aparece.
var heroi_uv := Vector2.INF
var heroi_angulo: float = 0.0
## Onde a missão manda ir: centro em UV e raio em fração da largura.
var destino_uv := Vector2.INF
var destino_raio: float = 0.0
## Largura do que a pintura mostra, em metros; 0 não desenha a régua.
var metros: float = 0.0

var _pintura := TextureRect.new()
var _riscos := Control.new()
var _marcas := Control.new()
var _frente := Control.new()
var _aproximacao: float = 1.0
var _centro := Vector2(0.5, 0.5)
var _arrastando: bool = false
var _arrasto: float = 0.0 # quanto o mouse andou desde que apertou
var _tempo: float = 0.0


func _init() -> void:
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pintura.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pintura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pintura.material = ShaderMaterial.new()
	_pintura.material.shader = load("res://interface/mapa.gdshader")
	for filho: Control in [_pintura, _riscos, _marcas, _frente]:
		filho.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(filho)
	_riscos.draw.connect(_desenhar_riscos)
	_frente.draw.connect(_desenhar_frente)
	resized.connect(_arrumar)


func _ready() -> void:
	var tinta: ShaderMaterial = _pintura.material
	tinta.set_shader_parameter("escuro", get_theme_color("clara", "Cores"))
	tinta.set_shader_parameter("claro", get_theme_color("fraco", "Cores").darkened(0.35))
	tinta.set_shader_parameter("holo", get_theme_color("holo", "Cores"))


func pintar(textura: Texture2D, abertos: PackedVector4Array, rastro: float) -> void:
	_pintura.texture = textura
	proporcao = float(textura.get_width()) / textura.get_height()
	var tinta: ShaderMaterial = _pintura.material
	assert(abertos.size() <= MAXIMO_ABERTOS)
	tinta.set_shader_parameter("quantos", abertos.size())
	abertos.resize(MAXIMO_ABERTOS)
	tinta.set_shader_parameter("abertos", abertos)
	tinta.set_shader_parameter("proporcao", 1.0 / proporcao)
	tinta.set_shader_parameter("rastro", rastro)


func limpar() -> void:
	Tela.esvaziar(_marcas)
	caminhos = []
	destino_uv = Vector2.INF
	heroi_uv = Vector2.INF
	_aproximacao = 1.0
	_centro = Vector2(0.5, 0.5)


func marcar(marca: MarcaMapa) -> MarcaMapa:
	_marcas.add_child(marca)
	marca.focus_entered.connect(_mostrar.bind(marca))
	marca.pressed.connect(aproximar_em.bind(marca))
	marca.mouse_filter = Control.MOUSE_FILTER_PASS # a roda e o arraste em cima de um nome também valem
	return marca


func marcas() -> Array:
	return _marcas.get_children()


## Tamanho da pintura na tela: no mínimo cobre a vista inteira, sem sobrar borda.
func _tamanho() -> Vector2:
	var largura := maxf(size.x, size.y * proporcao) * _aproximacao
	return Vector2(largura, largura / proporcao)


func na_tela(uv: Vector2) -> Vector2:
	return _pintura.position + uv * _pintura.size


func _arrumar() -> void:
	var t := _tamanho()
	if t.x <= 0.0:
		return
	var folga := size / (2.0 * t)
	_centro = _centro.clamp(folga, Vector2.ONE - folga)
	_pintura.size = t
	_pintura.position = size / 2.0 - _centro * t
	_distribuir()
	_riscos.queue_redraw()
	_frente.queue_redraw()


## Cidade sempre aparece inteira, depois o lugar escolhido, depois os visitados. O nome que cairia em cima de
## outro vira um ponto, e volta quando se aproxima ou se escolhe o lugar.
func _distribuir() -> void:
	var fila: Array = _marcas.get_children()
	var vez := func(m: MarcaMapa) -> int:
		if m.tipo in [MarcaMapa.Tipo.CIDADE, MarcaMapa.Tipo.DESTINO]:
			return 0
		if m.has_focus():
			return 1
		return (2 if m.aberta else 4) + int(m.tipo == MarcaMapa.Tipo.PONTO or m.dados.get("secreta", false))
	var ordem := {}
	for i in fila.size():
		ordem[fila[i]] = vez.call(fila[i]) * 100 + i
	fila.sort_custom(func(a: MarcaMapa, b: MarcaMapa) -> bool: return ordem[a] < ordem[b])
	var ocupado: Array[Rect2] = []
	for marca: MarcaMapa in fila:
		marca.resumir(false)
		marca.position = (na_tela(marca.uv) - marca.ancora()).round()
		var livre := ocupado.all(func(r: Rect2) -> bool: return not r.intersects(marca.get_rect()))
		if not livre and ordem[marca] >= 200:
			marca.resumir(true)
			marca.position = (na_tela(marca.uv) - marca.ancora()).round()
		marca.z_index = int(marca.has_focus())
		# O destino é um sinal sobre o lugar: não tira o nome de ninguém.
		if marca.tipo != MarcaMapa.Tipo.DESTINO:
			ocupado.append(marca.get_rect())


func mudar_aproximacao(nova: float, em: Vector2) -> void:
	var uv := (em - _pintura.position) / _pintura.size
	_aproximacao = clampf(nova, 1.0, APROXIMACAO_MAXIMA)
	_centro = uv + (size / 2.0 - em) / _tamanho()
	_arrumar()


## Enquadra um ponto da pintura, sem ninguém mexendo.
func enquadrar(uv: Vector2, aproximacao: float) -> void:
	_aproximacao = aproximacao
	_centro = uv
	_arrumar()


## Confirmar num lugar chega perto dele; de novo, volta a mostrar tudo.
func aproximar_em(marca: MarcaMapa) -> void:
	_aproximacao = 2.2 if _aproximacao < 1.5 else 1.0
	_centro = marca.uv
	_arrumar()


## Cada tecla leva ao lugar mais perto naquele quarto da tela. A escolha automática do Godot mede pelas
## bordas dos nomes, e deixava lugares aonde nenhuma tecla levava.
func ligar_vizinhas() -> void:
	var todas: Array = marcas().filter(func(m: MarcaMapa) -> bool: return m.focus_mode != Control.FOCUS_NONE)
	var lados := {SIDE_LEFT: Vector2.LEFT, SIDE_TOP: Vector2.UP, SIDE_RIGHT: Vector2.RIGHT, SIDE_BOTTOM: Vector2.DOWN}
	for marca: MarcaMapa in todas:
		for lado: Side in lados:
			var melhor: MarcaMapa = null
			var menor := INF
			for outra: MarcaMapa in todas:
				var ate := (outra.uv - marca.uv) * Vector2(proporcao, 1.0)
				var frente := ate.dot(lados[lado])
				if outra != marca and frente >= absf(ate.cross(lados[lado])) and ate.length() < menor:
					menor = ate.length()
					melhor = outra
			marca.set_focus_neighbor(lado, marca.get_path_to(melhor) if melhor else NodePath("."))


## Andando pelo teclado com o mapa aproximado, o lugar escolhido nunca fica fora da vista. Com o mouse em cima
## dele o mapa não se mexe: fugiria de baixo do ponteiro.
func _mostrar(marca: MarcaMapa) -> void:
	if not marca.is_hovered() and size.x > 120.0 and size.y > 120.0 and not Rect2(Vector2.ZERO, size).grow(-60.0).has_point(na_tela(marca.uv)):
		_centro = marca.uv
	_arrumar()


func _gui_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		if evento.button_index == MOUSE_BUTTON_LEFT:
			_arrastando = evento.pressed
			_arrasto = 0.0
		elif evento.pressed and evento.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var vezes := PASSO_DA_RODA if evento.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / PASSO_DA_RODA
			mudar_aproximacao(_aproximacao * vezes, evento.position)
	elif evento is InputEventMouseMotion and _arrastando:
		_arrasto += evento.relative.length()
		if _arrasto < ARRASTO_MINIMO:
			return
		# Arrastar a partir de um nome não é clicar nele: desligar e religar o botão esquece o aperto.
		var marca := get_viewport().gui_get_focus_owner() as MarcaMapa
		if marca:
			marca.disabled = true
			marca.disabled = false
		_centro -= evento.relative / _pintura.size
		_arrumar()


func _process(delta: float) -> void:
	if heroi_uv != Vector2.INF:
		_tempo += delta
		_frente.queue_redraw()


func _cor(nome: String) -> Color:
	return get_theme_color(nome, "Cores")


func _desenhar_riscos() -> void:
	for caminho: Dictionary in caminhos:
		var linha := PackedVector2Array()
		for uv: Vector2 in caminho.pontos:
			linha.append(na_tela(uv))
		if caminho.aberta:
			_riscos.draw_polyline(linha, Color(_cor("tinta"), 0.85), 8.0, true)
			_riscos.draw_polyline(linha, _cor("texto"), 3.5, true)
		else:
			_pontilhar(linha)
	if destino_uv != Vector2.INF:
		var c := na_tela(destino_uv)
		var raio := maxf(destino_raio * _pintura.size.x, 26.0)
		_riscos.draw_circle(c, raio, Color(_cor("ouro"), 0.16))
		_riscos.draw_arc(c, raio, 0.0, TAU, 64, Color(_cor("tinta"), 0.8), 6.0, true)
		_riscos.draw_arc(c, raio, 0.0, TAU, 64, _cor("ouro"), 2.5, true)


## Caminho que só se conhece de ouvir falar.
func _pontilhar(linha: PackedVector2Array) -> void:
	var falta := 0.0
	for i in linha.size() - 1:
		var trecho := linha[i].distance_to(linha[i + 1])
		while falta < trecho:
			var p := linha[i].lerp(linha[i + 1], falta / trecho)
			_riscos.draw_circle(p, 4.0, Color(_cor("tinta"), 0.8), true, -1.0, true)
			_riscos.draw_circle(p, 2.4, _cor("fraco"), true, -1.0, true)
			falta += 13.0
		falta -= trecho


func _desenhar_frente() -> void:
	if heroi_uv != Vector2.INF:
		var c := na_tela(heroi_uv)
		# Um anel que abre e some, para achar a seta de relance.
		var fase := fmod(_tempo / 1.8, 1.0)
		_frente.draw_arc(c, 16.0 + 24.0 * (1.0 - pow(1.0 - fase, 3.0)), 0.0, TAU, 48, Color(_cor("holo"), 0.8 * (1.0 - fase)), 3.0, true)
		for par: Array in [[1.3, _cor("tinta")], [1.0, Color.WHITE]]:
			var seta := PackedVector2Array()
			for p: Vector2 in [Vector2(19, 0), Vector2(-13, 13), Vector2(-6, 0), Vector2(-13, -13)]:
				seta.append(c + (p * par[0]).rotated(heroi_angulo))
			_frente.draw_colored_polygon(seta, par[1])
			seta.append(seta[0])
			_frente.draw_polyline(seta, par[1], 1.5, true)
	if metros > 0.0:
		_regua()


## Uma distância redonda que caiba em uns 200 pixels.
func _regua() -> void:
	var por_metro := _pintura.size.x / metros
	var quanto := 10
	for opcao in [20, 50, 100]:
		if opcao * por_metro <= 240.0:
			quanto = opcao
	var l := quanto * por_metro
	var a := Vector2(28.0, size.y - 28.0)
	for par: Array in [[9.0, _cor("tinta")], [3.0, _cor("texto")]]:
		_frente.draw_polyline([a + Vector2(0, -9), a, a + Vector2(l, 0), a + Vector2(l, -9)], par[1], par[0])
	var fonte := get_theme_font("font", "Rotulo")
	var texto: String = Conversa.TEXTOS.mapa.escala % quanto
	_frente.draw_string_outline(fonte, a + Vector2(8, -8), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 9, _cor("tinta"))
	_frente.draw_string(fonte, a + Vector2(8, -8), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, _cor("texto"))
	# Norte no alto.
	var n := Vector2(44.0, 60.0)
	_frente.draw_colored_polygon([n + Vector2(0, -32), n + Vector2(17, 14), n + Vector2(0, 5), n + Vector2(-17, 14)], _cor("tinta"))
	_frente.draw_colored_polygon([n + Vector2(0, -24), n + Vector2(11, 8), n + Vector2(0, 1)], _cor("fraco"))
	_frente.draw_colored_polygon([n + Vector2(0, -24), n + Vector2(0, 1), n + Vector2(-11, 8)], _cor("texto"))
	_frente.draw_string_outline(fonte, n + Vector2(-6, 34), Conversa.TEXTOS.mapa.norte, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 9, _cor("tinta"))
	_frente.draw_string(fonte, n + Vector2(-6, 34), Conversa.TEXTOS.mapa.norte, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, _cor("texto"))
