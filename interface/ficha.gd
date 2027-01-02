class_name TelaFicha
extends Tela
## Ficha do herói: quem ele é, os atributos e o que eles valem. Os pontos só saem ao confirmar.

const LARGURA_HEROI := 500.0
const TITULO := 44 # tamanho da letra do nome, que encolhe se não couber
const GIRO_POR_PIXEL := 0.01
const DE_FRENTE := PI + 1.3 # o modelo olha para -Z; neste giro a espada aponta para cá e cabe inteira
# Anéis projetados no chão, com marcas que giram devagar: a ficha é uma janela do sistema do jogo.
const SHADER_CHAO := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 cor : source_color;
float anel(float raio, float onde, float largura) {
	return 1.0 - smoothstep(largura, largura + 0.012, abs(raio - onde));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float raio = length(p);
	float volta = atan(p.y, p.x) / TAU;
	float marcas = step(0.55, fract(volta * 48.0 + TIME * 0.35));
	float arcos = step(0.34, fract(volta * 3.0 - TIME * 0.04));
	float forca = anel(raio, 0.62, 0.006) + anel(raio, 0.76, 0.022) * marcas * 0.55 + anel(raio, 0.92, 0.008) * arcos;
	ALBEDO = cor;
	ALPHA = clamp(forca + (1.0 - smoothstep(0.1, 0.62, raio)) * 0.16, 0.0, 0.9);
}"

var _textos: Dictionary = Conversa.TEXTOS.ficha
var _partida: Partida = Jogo.partida
var _distribuidor := Distribuidor.new()
var _heroi: Node3D
var _confirmar: Button
var _desfazer: Button
var _aviso: Label
var _avisou: bool = false # já disse que há ponto por confirmar: o próximo pedido de sair vale


func _ready() -> void:
	super()
	var coluna := montar_janela()
	var corpo := linha_em(coluna, 36)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_montar_heroi(corpo)
	_distribuidor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corpo.add_child(_distribuidor)
	_distribuidor.montar(_partida)
	_distribuidor.mudou.connect(func(_pontos: Dictionary) -> void: _atualizar())
	var base := linha_em(coluna, 16)
	_confirmar = botao(base, _textos.confirmar, _ao_confirmar)
	_desfazer = botao(base, _textos.desfazer, func() -> void:
		_distribuidor.desfazer()
		_distribuidor.focar())
	_aviso = rotulo(base, _textos.por_confirmar, "Ouro")
	_aviso.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vao(base)
	teclas(base, _textos.teclas).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_atualizar()
	_distribuidor.focar()


func _montar_heroi(pai: Control) -> void:
	var lado := coluna_em(pai, 0)
	lado.custom_minimum_size.x = LARGURA_HEROI
	var p := _partida.personagem
	var nome := rotulo(lado, p.get("nome", _textos.sem_nome), "Titulo")
	var largura := nome.get_theme_font("font").get_string_size(nome.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITULO).x
	nome.add_theme_font_size_override("font_size", mini(TITULO, floori(TITULO * LARGURA_HEROI / largura)))
	nome.custom_minimum_size.y = 58.0
	nome.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if p.is_empty():
		rotulo(lado, _textos.sem_classe, "Subtitulo")
		rotulo(lado, _textos.sem_registro, "Fraco")
	else:
		rotulo(lado, _textos.classe % [Personagem.DADOS.classes[p.classe].nome, Personagem.subclasse(p).nome], "Subtitulo")
		rotulo(lado, _textos.origem % [Personagem.raca(p).nome, Personagem.origem(p).nome], "Fraco")
	var janela := SubViewportContainer.new()
	janela.stretch = true
	janela.size_flags_vertical = Control.SIZE_EXPAND_FILL
	janela.mouse_default_cursor_shape = Control.CURSOR_DRAG
	janela.gui_input.connect(func(evento: InputEvent) -> void:
		if evento is InputEventMouseMotion and evento.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_heroi.rotation.y += evento.relative.x * GIRO_POR_PIXEL)
	lado.add_child(janela)
	janela.add_child(_palco())
	_montar_nivel(lado)


func _montar_nivel(pai: Control) -> void:
	var p := _partida.progressao
	var falta := Progressao.xp_para_subir(p.nivel)
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	pai.add_child(faixa)
	var coluna := coluna_em(faixa, 4)
	var linha := linha_em(coluna, 12)
	rotulo(linha, _textos.nivel, "Subtitulo").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ouro := linha.get_theme_color("ouro", "Cores")
	rotulo(linha, str(p.nivel), "Titulo").add_theme_color_override("font_color", ouro)
	vao(linha)
	var xp: String = _textos.experiencia % [p.xp, falta] if falta > 0 else _textos.nivel_maximo
	rotulo(linha, xp, "Numero").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var barra := Barra.criar(ouro, Vector2(0.0, 14.0), falta / 10.0)
	barra.max_value = maxf(falta, 1.0)
	barra.value = p.xp if falta > 0 else 1
	coluna.add_child(barra)


## O modelo num palco só dele: não depende da luz nem das paredes de onde o herói está.
func _palco() -> SubViewport:
	var palco := SubViewport.new()
	palco.own_world_3d = true
	palco.transparent_bg = true
	palco.msaa_3d = Viewport.MSAA_4X
	_heroi = TelaInventario.heroi_de_vitrine(_partida.personagem, _partida.inventario.espada)
	palco.add_child(_heroi)
	Armadura.vestir(_heroi, _partida.personagem, _partida.armaduras)
	_heroi.rotation_degrees.y = TelaInventario.giro_de_vitrine(Personagem.arma(_partida.personagem), rad_to_deg(DE_FRENTE))
	var chao := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2.ONE * 1.6
	plano.material = ShaderMaterial.new()
	plano.material.shader = Shader.new()
	plano.material.shader.code = SHADER_CHAO
	plano.material.set_shader_parameter("cor", _distribuidor.get_theme_color("holo", "Cores"))
	chao.mesh = plano
	chao.position.y = -0.08 # abaixo da sola: por cima, o anel pintaria o sapato
	palco.add_child(chao)
	var camera := Camera3D.new()
	var arma := Personagem.arma(_partida.personagem)
	var quadro := [28.0, 0.0, 0.82] # com folga para o penacho do elmo
	if arma == "cajado": # passa da cabeça
		quadro = [35.0, 0.0, 0.97]
	elif arma in TelaInventario.COMPRIDAS:
		quadro = TelaInventario.QUADRO[arma].duplicate()
		quadro[2] -= 0.1 # aqui há um anel no chão
	camera.fov = quadro[0]
	palco.add_child(camera)
	var longe := TelaInventario.recuo(_heroi, quadro, 4.9)
	camera.look_at_from_position(Vector3(quadro[1], quadro[2] + 0.3, 4.9) * longe, Vector3(quadro[1], quadro[2], 0.0) * longe)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
	sol.light_energy = 0.7
	palco.add_child(sol)
	var ambiente := WorldEnvironment.new()
	ambiente.environment = Environment.new()
	ambiente.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambiente.environment.ambient_light_color = Color(0.62, 0.7, 0.75)
	palco.add_child(ambiente)
	return palco


func _atualizar() -> void:
	_avisou = false
	_aviso.hide()
	for b: Button in [_confirmar, _desfazer]:
		b.disabled = not _distribuidor.tem_mudanca()
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL


func _ao_confirmar() -> void:
	if not _distribuidor.confirmar():
		return
	var jogador: Jogador = get_tree().get_first_node_in_group("jogador")
	if jogador:
		jogador.atualizar_atributos()
	Jogo.salvar()
	_atualizar()
	_distribuidor.focar()


## Com pontos por confirmar, o primeiro pedido de sair só avisa; o segundo sai sem gastar.
func _pode_sair() -> bool:
	if _avisou or not _distribuidor.tem_mudanca():
		return true
	_avisou = true
	_aviso.show()
	_confirmar.grab_focus()
	som("menu_erro")
	return false


func _input(evento: InputEvent) -> void:
	for par: Array in [["pausa", ""], ["ficha", ""], ["arvore", "res://interface/arvore.tscn"], ["inventario", "res://interface/inventario.tscn"], ["mapa", "res://interface/mapa.tscn"]]:
		if evento.is_action_pressed(par[0]):
			get_viewport().set_input_as_handled()
			if _pode_sair():
				if par[1] == "":
					fechar()
				else:
					trocar_por(par[1])
			return
