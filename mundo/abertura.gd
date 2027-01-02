class_name Abertura
extends EncontroChefe
## O que passa na primeira vez que um personagem entra no mundo: quatro vistas da fronteira com o texto
## por cima e, no fim, o herói nascendo. Tudo é função do tempo `_t`: pular é só levar o tempo ao fim.

signal acabou

## Cada vista: texto, hora do relógio, câmera (de, até) e para onde ela olha (de, até).
const VISTAS := [
	{"texto": "mata", "duracao": 8.0, "hora": 40.0, "olho": [Vector3(-26.0, 34.0, 120.0), Vector3(-10.0, 30.0, 150.0)], "mira": [Vector3(4.0, 8.0, 230.0), Vector3(6.0, 8.0, 260.0)]},
	{"texto": "cidade", "duracao": 7.0, "hora": 260.0, "olho": [Vector3(16.0, 9.0, 74.0), Vector3(4.0, 6.5, 58.0)], "mira": [Vector3(0.0, 5.0, 30.0), Vector3(0.0, 4.5, 20.0)]},
	{"texto": "guilda", "duracao": 11.0, "hora": 655.0, "olho": [Vector3(-3.0, 5.0, 196.0), Vector3(3.0, 4.2, 204.0)], "mira": [Vector3(11.0, 1.0, 215.0), Vector3(11.0, 1.0, 216.0)]},
	{"texto": "uivo", "duracao": 8.0, "hora": 930.0, "olho": [Vector3(-1.0, 3.0, 184.0), Vector3(1.0, 3.4, 194.0)], "mira": [Vector3(6.0, 7.0, 240.0), Vector3(8.0, 12.0, 250.0)]},
]
const DURACAO_NASCER := 10.0
const TRANSICAO := 0.7
const SEGURAR := 0.6 # segundos com a tecla apertada para pular
const CAMINHADA := Vector2(7.0, 4.6) # metros e segundos de quem chega pela estrada
const LEVANTA := 3.2 # quando quem acordou na mata começa a se erguer

var _t: float = 0.0
var _vista: int = -1
var _acabando: bool = false
var _segurado: float = 0.0
var _ponto: Vector3
var _na_mata: bool = false
var _de_pe: bool = false
var _ceu: Ceu
var _uivo: Node
var _textos: Dictionary = Conversa.TEXTOS.abertura
var _quem: Label
var _texto: Label
var _preto := ColorRect.new()
var _pular: Control
var _barra_pular: Barra


static func duracao() -> float:
	return VISTAS.reduce(func(soma: float, v: Dictionary) -> float: return soma + v.duracao, 0.0) + DURACAO_NASCER


func _ready() -> void:
	super()
	_ponto = _jogador.global_position
	_na_mata = Personagem.origem(Jogo.partida.personagem).inicio == "floresta"
	_ceu = get_tree().get_first_node_in_group("ceu")
	if _ceu:
		_ceu.set_process(false) # a hora das vistas é só do céu: o relógio da partida não é tocado
	_criar_tela()
	_montar()
	_abrir_cena(VISTAS[0].olho[0], VISTAS[0].mira[0], 50.0)
	_atualizar()


func _exit_tree() -> void:
	super()
	if is_instance_valid(_ceu):
		_ceu.set_process(true)


func _montar() -> void:
	var coluna := Tela.coluna_em(_tela, 6)
	coluna.alignment = BoxContainer.ALIGNMENT_END
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coluna.anchor_bottom = 1.0 - ALTURA_FAIXA
	coluna.offset_bottom = -36.0
	_quem = Tela.rotulo(coluna, "", "SoltoNumero")
	_quem.add_theme_color_override("font_color", _quem.get_theme_color("holo", "Cores"))
	_texto = Tela.paragrafo(coluna, "", "SoltoTexto", 1180.0)
	_texto.add_theme_font_size_override("font_size", 34)
	_texto.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for r: Label in [_quem, _texto]:
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tela.add_child(_preto)
	_preto.color = Color.BLACK
	_preto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pular = Tela.coluna_em(_tela, 6)
	_pular.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 32)
	_pular.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_pular.grow_vertical = Control.GROW_DIRECTION_BEGIN
	Tela.teclas(_pular, [_textos.pular], "SoltoTexto")
	_barra_pular = Barra.criar(_quem.get_theme_color("holo", "Cores"), Vector2(0.0, 6.0))
	_barra_pular.trilho = "clara"
	_barra_pular.max_value = SEGURAR
	_barra_pular.value = 0.0
	_pular.add_child(_barra_pular)


func _process(delta: float) -> void:
	super(delta)
	if _acabando:
		return
	_t += delta
	var apertada := Input.is_action_pressed("interagir") or Input.is_action_pressed("pular") or Input.is_action_pressed("pausa")
	_segurado = _segurado + delta if apertada else 0.0
	_barra_pular.value = _segurado
	if _segurado >= SEGURAR:
		pular()
	elif _t >= duracao():
		_terminar(1.2)
	else:
		_atualizar()


func pular() -> void:
	if not _acabando:
		_terminar(0.01)


func _atualizar() -> void:
	var inicio := 0.0
	var i := 0
	while i < VISTAS.size() and _t >= inicio + VISTAS[i].duracao:
		inicio += VISTAS[i].duracao
		i += 1
	var t := _t - inicio
	if i != _vista:
		_vista = i
		_comecar_vista()
	if i == VISTAS.size():
		_nascer(t)
		_preto.modulate.a = 1.0 - smoothstep(0.0, TRANSICAO * 2.0, t)
		_texto.modulate.a = smoothstep(1.4, 2.0, t)
		_quem.modulate.a = _texto.modulate.a
		return
	var v: Dictionary = VISTAS[i]
	var p := t / float(v.duracao)
	_olho = v.olho[0].lerp(v.olho[1], p)
	_mira = v.mira[0].lerp(v.mira[1], p)
	_olho.y += Mundo.altura_em(_olho.x, _olho.z)
	_mira.y += Mundo.altura_em(_mira.x, _mira.z)
	_mirar_camera()
	_iluminar(v.hora + t)
	_preto.modulate.a = 1.0 - smoothstep(0.0, TRANSICAO, t) * (1.0 - smoothstep(v.duracao - TRANSICAO, v.duracao, t))
	_texto.modulate.a = smoothstep(TRANSICAO, TRANSICAO * 2.0, t) * (1.0 - smoothstep(v.duracao - TRANSICAO * 1.6, v.duracao - TRANSICAO * 0.6, t))


func _iluminar(segundos: float) -> void:
	if _ceu:
		_ceu._atualizar(segundos)


func _comecar_vista() -> void:
	if _vista < VISTAS.size():
		_texto.text = _textos.cenas[VISTAS[_vista].texto]
		if VISTAS[_vista].texto == "uivo":
			_uivo = Som.tocar("lycaon_uivo")
		return
	_quem.text = Jogo.partida.personagem.nome
	_texto.text = _textos.falas[Jogo.partida.personagem.origem]
	if _na_mata:
		_jogador._anim.play("Death01")
		_jogador._anim.seek(_jogador._anim.current_animation_length, true)
		_jogador._anim.pause()
	else:
		_jogador._anim.play("Walk")


## Quem acorda na mata se levanta do chão; os outros terminam de chegar pela estrada.
func _nascer(t: float) -> void:
	var p := smoothstep(0.0, DURACAO_NASCER, t)
	if _na_mata:
		_olho = _ponto + Vector3(2.6, lerpf(1.1, 1.7, p), -2.2).rotated(Vector3.UP, p * 0.5)
		_mira = _ponto + Vector3.UP * lerpf(0.2, 1.0, smoothstep(LEVANTA, LEVANTA + 2.5, t))
		if t >= LEVANTA and not _de_pe:
			_de_pe = true
			_jogador._anim.play_backwards("Death01")
			_jogador._anim.queue(Jogador.espera_de(_jogador._arma))
	else:
		_olho = _ponto + Vector3(lerpf(2.6, 2.0, p), 1.5, lerpf(-3.4, -2.6, p))
		_mira = _ponto + Vector3(0.0, 1.0, lerpf(3.0, 0.0, smoothstep(0.0, CAMINHADA.y, t)))
		if t >= CAMINHADA.y and not _de_pe:
			_de_pe = true
			_jogador._anim.play(Jogador.espera_de(_jogador._arma), 0.35)
	_mirar_camera()
	_iluminar(Jogo.partida.relogio.segundos)


## O passo de quem chega anda junto com a física, que é quem mantém o corpo no chão.
func _physics_process(_delta: float) -> void:
	if _acabando or _na_mata or _vista < VISTAS.size():
		return
	var t := _t - (duracao() - DURACAO_NASCER)
	var falta := CAMINHADA.x * (1.0 - clampf(t / CAMINHADA.y, 0.0, 1.0))
	var onde := _ponto + Vector3(0.0, 0.0, falta)
	_jogador.global_position = Vector3(onde.x, maxf(Mundo.altura_em(onde.x, onde.z), 0.0) if falta > 0.0 else _jogador.global_position.y, onde.z)


func _terminar(duracao_da_volta: float) -> void:
	_acabando = true
	if is_instance_valid(_uivo):
		_uivo.queue_free()
	_jogador.teletransportar(_ponto)
	if not _de_pe:
		_jogador._anim.play(Jogador.espera_de(_jogador._arma))
	_preto.hide()
	_pular.hide()
	_quem.hide()
	_texto.hide()
	if _ceu:
		_ceu.set_process(true)
	await _fechar_cena(duracao_da_volta)
	acabou.emit()
	queue_free()
