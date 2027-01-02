class_name Criacao
extends Control
## Criação de personagem: classe e subclasse, origem, arma, aparência e nome, com volta livre entre os
## passos. Não toca em partida nem em save: entrega o personagem pronto em `terminou`, e quem abriu decide.
## Nas listas, passar por uma opção mostra como ficaria; apertar escolhe e segue.

signal terminou(personagem: Dictionary)
signal cancelou

const PASSOS := ["classe", "origem", "arma", "aparencia", "nome"]
const LARGURA_ESQUERDA := 620.0
const LARGURA_CLASSES := 764.0
const LARGURA_FICHA := 520.0
const TOPO := 148.0
const MARGEM := 64.0
const GIRO_INICIAL := 215.0
const GIRO_DO_ROSTO := 192.0
const GIRO_DA_LISTA := 255.0 # a arma aponta para a câmera: de lado, a lista larga a cobriria
const GIRO_POR_SEGUNDO := 170.0
const ALTURA_DO_MODELO := 1.74 # metros, do chão ao alto da testa
const COR_DA_PELE := Color(0.95, 0.82, 0.72) # a da textura, que o tom escolhido multiplica
# Câmera do palco: posição e abertura.
const CORPO := [Vector3(-0.19, 0.8, 4.9), 28.0]
const AO_LADO := [Vector3(-0.42, 0.8, 4.9), 28.0] # no meio do vão entre a lista larga e a ficha
const CURTAS := ["espada", "punhos"] # as outras armas pedem a câmera mais aberta
const ABERTURA_COM_ARMA := 36.0
## Câmera ao lado da lista de classes, nos outros passos, e altura dela: no balanço inteiro da espera a arma
## fica a 15 pontos ou mais dos painéis e da trilha.
const COM_ARMA := {
	"espada_longa": [-0.50, -0.18, 1.24], "machado": [-0.63, -0.23, 0.84], "lanca": [-0.28, -0.16, 0.84],
	"laminas": [-0.36, -0.18, 0.84], "arco": [-0.36, -0.18, 0.84], "cajado": [-0.38, -0.18, 1.06],
}
const EM_PE := [Vector3(-0.2, 0.9, 4.9), 31.0] # à vontade ele fica mais alto, e a galhada precisa caber
const ROSTO := [Vector3(-0.2, 1.53, 2.6), 17.0]
const DO_CORPO := ["roupa", "altura"] # o resto da aparência se vê de perto
const SHADER_DISCO := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 cor : source_color;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float volta = atan(p.y, p.x) / TAU * 48.0 + TIME * 0.6;
	float traco = step(abs(r - 0.96), 0.008) + step(abs(r - 0.74), 0.005);
	traco += step(abs(r - 0.87), 0.035) * step(fract(volta), 0.16);
	traco += step(abs(r - 0.66), 0.03) * step(fract(volta / 12.0), 0.5) * 0.35;
	ALBEDO = cor.rgb;
	ALPHA = clamp(traco, 0.0, 1.0) * 0.75;
}"

var personagem: Dictionary = {}

var _vista: Dictionary = {} # o escolhido mais o que está só em foco
var _passo: int = 0
var _textos: Dictionary = Conversa.TEXTOS.criacao
var _dados: Dictionary = Personagem.DADOS
var _palco: SubViewport
var _heroi: Node3D
var _camera: Camera3D
var _giro: float = GIRO_INICIAL
var _giro_do_passo: float = GIRO_INICIAL
var _arma_montada: String = ""
var _tween_camera: Tween
var _trilha: HBoxContainer
var _conteudo: VBoxContainer
var _ficha: PanelContainer
var _ficha_nome: Label
var _ficha_resumo: Label
var _ficha_texto: Label
var _forcas: VBoxContainer
var _fraquezas: VBoxContainer
var _barras: Dictionary = {}
var _numeros: Dictionary = {}
var _tween_barras: Tween
var _rodape := PanelContainer.new()
var _campo: LineEdit
var _erro: Label
var _cartoes: Array[Button] = []
# Menor e maior valor de cada atributo entre todas as combinações: a barra vai de um ao outro.
var _limites: Dictionary = {}


func _init() -> void:
	var classe: String = _dados.classes.keys()[0]
	var aparencia := {"penteado": "", "mascara": "", "altura": 1.0}
	for parte in ["cabelo", "pele", "olhos", "roupa"]:
		aparencia[parte] = _dados.aparencia[parte][0]
	personagem = {
		"nome": "", "classe": classe, "subclasse": _dados.classes[classe].subclasses.keys()[0],
		"origem": _dados.origens.keys()[0], "arma": "", "aparencia": aparencia,
	}
	personagem["arma"] = Personagem.armas(personagem)[0]
	_medir_limites()


func _medir_limites() -> void:
	for c: String in _dados.classes:
		for s: String in _dados.classes[c].subclasses:
			for o: String in _dados.origens:
				var a := Personagem.atributos({"classe": c, "subclasse": s, "origem": o})
				for nome: String in a:
					var faixa: Vector2 = _limites.get(nome, Vector2(a[nome], a[nome]))
					_limites[nome] = Vector2(minf(faixa.x, a[nome]), maxf(faixa.y, a[nome]))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(get_theme_color("tinta", "Cores"), 0.62)
	add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_montar_palco()
	_trilha = Tela.linha_em(self, 12)
	_trilha.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 52)
	_trilha.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var painel := PanelContainer.new()
	add_child(painel)
	painel.custom_minimum_size.x = LARGURA_ESQUERDA
	painel.position = Vector2(MARGEM, TOPO)
	_conteudo = Tela.coluna_em(painel, 14)
	_montar_ficha()
	_rodape.theme_type_variation = "Dica" # o herói de perto passa por trás das teclas
	add_child(_rodape)
	_rodape.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rodape.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ir_para(0)


# --- Palco ---

func _montar_palco() -> void:
	var janela := SubViewportContainer.new()
	janela.stretch = true
	janela.gui_input.connect(_arrastar)
	add_child(janela)
	janela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arma_montada = personagem.arma
	_heroi = TelaInventario.heroi_de_vitrine(personagem, 1)
	_palco = TelaInventario.montar_palco(_heroi)
	janela.add_child(_palco)
	_camera = _palco.find_children("*", "Camera3D", false, false)[0]
	_camera.position = CORPO[0]
	_camera.fov = CORPO[1]
	var disco := MeshInstance3D.new()
	disco.mesh = PlaneMesh.new()
	disco.mesh.size = Vector2(2.3, 2.3)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SHADER_DISCO
	material.set_shader_parameter("cor", get_theme_color("holo", "Cores"))
	disco.material_override = material
	_palco.add_child(disco)


func _arrastar(evento: InputEvent) -> void:
	if evento is InputEventMouseMotion and evento.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_giro += evento.relative.x * 0.4


func _process(delta: float) -> void:
	if _campo == null: # com o nome em edição, Q e R são letras
		_giro += (float(Input.is_physical_key_pressed(KEY_R)) - float(Input.is_physical_key_pressed(KEY_Q))) * GIRO_POR_SEGUNDO * delta
	_heroi.rotation_degrees.y = _giro


## Com a arma grande a câmera abre: de ponta a ponta ela cabe entre os painéis e abaixo da trilha.
func _plano_do_passo() -> Array:
	var passo: String = PASSOS[_passo]
	if passo == "aparencia": # de rosto, e sem arma
		return ROSTO
	var plano: Array = AO_LADO if passo == "classe" else CORPO
	if _vista.arma in CURTAS:
		return plano
	var lugar: Array = COM_ARMA[_vista.arma]
	return [Vector3(lugar[0 if passo == "classe" else 1], lugar[2], plano[0].z), ABERTURA_COM_ARMA * maxf(AparenciaHeroi.altura(_vista), 1.0)]


func _enquadrar(plano: Array) -> void:
	if _tween_camera:
		_tween_camera.kill()
	var alvo: Vector3 = plano[0]
	alvo.y *= AparenciaHeroi.altura(_vista)
	_tween_camera = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
	_tween_camera.tween_property(_camera, "position", alvo, 0.5)
	_tween_camera.tween_property(_camera, "fov", plano[1], 0.5)


# --- Ficha da direita ---

func _montar_ficha() -> void:
	_ficha = PanelContainer.new()
	add_child(_ficha)
	_ficha.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_ficha.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_ficha.offset_left = -MARGEM
	_ficha.offset_right = -MARGEM
	_ficha.offset_top = TOPO
	_ficha.custom_minimum_size.x = LARGURA_FICHA
	var coluna := Tela.coluna_em(_ficha, 16)
	var largura := LARGURA_FICHA - 64.0
	var topo := Tela.coluna_em(coluna, 0)
	_ficha_nome = Tela.rotulo(topo, "", "Titulo")
	_ficha_resumo = Tela.rotulo(topo, "", "Fraco")
	for r: Label in [_ficha_nome, _ficha_resumo]:
		r.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS # nome largo não alarga a ficha
	_ficha_texto = Tela.paragrafo(coluna, "", "", largura)
	_ficha_texto.custom_minimum_size.y = 62.0 # duas linhas: a ficha não pula de uma opção para outra
	_forcas = _lista(coluna, _textos.forcas)
	_fraquezas = _lista(coluna, _textos.fraquezas)
	var atributos := Tela.coluna_em(coluna, 7)
	Tela.rotulo(atributos, _textos.atributos, "Rotulo")
	for nome: String in _limites:
		if _limites[nome].x == _limites[nome].y:
			continue # nenhuma escolha daqui mexe nele, como o dano das habilidades
		var linha := Tela.linha_em(atributos, 14)
		Tela.rotulo(linha, _textos.nomes_atributos[nome]).custom_minimum_size.x = 112.0
		var barra := Barra.criar(get_theme_color(nome if nome in ["vida", "energia", "folego"] else "texto", "Cores"), Vector2(210.0, 14.0), 10.0)
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(barra)
		barra.trilho = "clara"
		_barras[nome] = barra
		_numeros[nome] = Tela.rotulo(linha, "", "Numero")
		_numeros[nome].custom_minimum_size.x = 84.0
		_numeros[nome].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _lista(pai: Control, titulo: String) -> VBoxContainer:
	var bloco := Tela.coluna_em(pai, 4)
	Tela.rotulo(bloco, titulo, "Rotulo")
	return Tela.coluna_em(bloco, 0)


func _fontes() -> Array:
	return [_dados.classes[_vista.classe], Personagem.subclasse(_vista), Personagem.origem(_vista)]


## Quanto da barra enche: do pior ao melhor valor que alguma combinação alcança.
func _parte(nome: String, valor: float) -> float:
	return lerpf(10.0, 100.0, inverse_lerp(_limites[nome].x, _limites[nome].y, valor))


func _atualizar_ficha() -> void:
	var sub := Personagem.subclasse(_vista)
	var resumo: String = _textos.resumo % [_dados.classes[_vista.classe].nome, Personagem.origem(_vista).nome]
	_ficha_nome.text = sub.nome
	_ficha_resumo.text = resumo
	match PASSOS[_passo]:
		"classe": _ficha_texto.text = _dados.classes[_vista.classe].texto
		"origem": _ficha_texto.text = Personagem.origem(_vista).texto
		"arma": _ficha_texto.text = _textos.armas[_vista.arma]
		"nome":
			if _vista.nome != "":
				_ficha_nome.text = _vista.nome
			_ficha_resumo.text = _textos.resumo_final % [sub.nome if _vista.nome else _dados.classes[_vista.classe].nome, Personagem.origem(_vista).nome, _dados.armas[_vista.arma]]
	_ficha_texto.visible = PASSOS[_passo] != "nome"
	for par: Array in [[_forcas, "forte", "+", "holo"], [_fraquezas, "fraco", "−", "fraco"]]:
		Tela.esvaziar(par[0])
		for fonte: Dictionary in _fontes():
			var linha := Tela.linha_em(par[0], 10)
			var sinal := Tela.rotulo(linha, par[2], "Numero")
			sinal.custom_minimum_size.x = 16.0
			sinal.add_theme_color_override("font_color", get_theme_color(par[3], "Cores"))
			Tela.rotulo(linha, fonte[par[1]])
	var atributos := Personagem.atributos(_vista)
	if _tween_barras:
		_tween_barras.kill()
	_tween_barras = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
	for nome: String in _barras:
		_tween_barras.tween_property(_barras[nome], "value", _parte(nome, atributos[nome]), 0.25)
		var diferenca := roundi((atributos[nome] - 1.0) * 100.0)
		var numero: Label = _numeros[nome]
		if nome == "sorte":
			numero.text = _textos.chance % roundi(atributos[nome] * 100.0)
			diferenca = roundi(atributos[nome] * 100.0)
		else:
			numero.text = _textos.diferenca % diferenca if diferenca != 0 else _textos.normal
		numero.add_theme_color_override("font_color", get_theme_color("holo" if diferenca > 0 else ("texto" if diferenca == 0 else "fraco"), "Cores"))


# --- Passos ---

func ir_para(passo: int) -> void:
	_passo = passo
	var nome: String = PASSOS[passo]
	_campo = null
	_cartoes.clear()
	Tela.esvaziar(_conteudo)
	Tela.rotulo(_conteudo, _textos.perguntas[nome], "Titulo")
	call("_passo_" + nome)
	_montar_trilha()
	Tela.esvaziar(_rodape)
	Tela.teclas(_rodape, _textos.teclas.get(nome, _textos.teclas.escolher), "")
	_rodape.reset_size()
	_rodape.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 32)
	var painel: Control = _conteudo.get_parent()
	painel.custom_minimum_size.x = LARGURA_CLASSES if nome == "classe" else LARGURA_ESQUERDA
	_conteudo.add_theme_constant_override("separation", 8 if nome == "classe" else 14)
	painel.reset_size()
	_mostrar(personagem)
	_ficha.visible = nome != "aparencia"
	_enquadrar(_plano_do_passo())
	_giro_do_passo = {"aparencia": GIRO_DO_ROSTO, "classe": GIRO_DA_LISTA, "origem": GIRO_DA_LISTA}.get(nome, GIRO_INICIAL)
	_giro = _giro_do_passo if nome == "aparencia" else TelaInventario.giro_de_vitrine(_vista.arma, _giro_do_passo)
	_posar(nome == "aparencia")


func _seguir() -> void:
	ir_para(_passo + 1)


func voltar() -> void:
	Tela.som("menu_voltar")
	if _passo == 0:
		cancelou.emit()
	else:
		ir_para(_passo - 1)


## Os cinco passos no alto: o atual fica cheio, os outros levam direto a eles.
func _montar_trilha() -> void:
	Tela.esvaziar(_trilha)
	for i in PASSOS.size():
		if i > 0:
			var traco := ColorRect.new()
			traco.color = Color(get_theme_color("holo", "Cores"), 0.9 if i <= _passo else 0.3)
			traco.custom_minimum_size = Vector2(44.0, 2.0)
			traco.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_trilha.add_child(traco)
		var b := Tela.botao(_trilha, _textos.passos[PASSOS[i]], ir_para.bind(i))
		b.focus_mode = Control.FOCUS_NONE # o teclado já anda por E e Esc
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.x = 150.0
		if i == _passo:
			b.add_theme_stylebox_override("normal", get_theme_stylebox("focus", "Button"))
			b.add_theme_stylebox_override("hover", get_theme_stylebox("focus", "Button"))
			for cor in ["font_color", "font_hover_color"]:
				b.add_theme_color_override(cor, get_theme_color("tinta", "Cores"))


## Na aparência ele fica à vontade e sem arma, de cabeça erguida; no resto, em guarda.
func _posar(a_vontade: bool) -> void:
	for anexo: BoneAttachment3D in _heroi.find_children("*", "BoneAttachment3D", true, false):
		anexo.visible = anexo.name == "Cabeca" or not a_vontade
	var tocador: AnimationPlayer = _heroi.find_children("*", "AnimationPlayer", false, false)[0]
	if not tocador.has_animation_library("moradores"):
		tocador.add_animation_library("moradores", load("res://modelos/animacoes/moradores.res"))
	tocador.play("moradores/parado" if a_vontade else Jogador.espera_de(_vista.arma), 0.25)


func _mostrar(p: Dictionary) -> void:
	_vista = p
	if _vista.arma != _arma_montada:
		if _vista.arma in TelaInventario.COMPRIDAS or _arma_montada in TelaInventario.COMPRIDAS:
			_giro = TelaInventario.giro_de_vitrine(_vista.arma, _giro_do_passo)
		_arma_montada = _vista.arma
		var novo := TelaInventario.heroi_de_vitrine(_vista, 1)
		_palco.add_child(novo)
		_heroi.queue_free()
		_heroi = novo
		_heroi.rotation_degrees.y = _giro
		_enquadrar(_plano_do_passo())
	else:
		AparenciaHeroi.vestir(_heroi, _vista)
	_atualizar_ficha()


## Mostra como ficaria, sem escolher.
func _prever(mudanca: Dictionary) -> void:
	_mostrar(_com(mudanca))


func _com(mudanca: Dictionary) -> Dictionary:
	var p := personagem.duplicate(true)
	p.merge(mudanca, true)
	if not p.arma in Personagem.armas(p):
		p.arma = Personagem.armas(p)[0]
	return p


func _escolher(mudanca: Dictionary) -> void:
	personagem = _com(mudanca)
	_seguir()


## Opção com nome e uma linha de apoio. A escolhida leva contorno claro; a em foco fica cheia.
func _cartao(pai: Control, titulo: String, texto: String, mudanca: Dictionary) -> Button:
	var b := Tela.botao(pai, "", _escolher.bind(mudanca))
	b.custom_minimum_size.y = 76.0
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var coluna := Tela.coluna_em(b, -2)
	coluna.alignment = BoxContainer.ALIGNMENT_CENTER
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0)
	coluna.offset_left = 20.0
	coluna.offset_right = -12.0
	var rotulos := [Tela.rotulo(coluna, titulo, "Numero"), Tela.rotulo(coluna, texto, "Rotulo")]
	var tinta := get_theme_color("tinta", "Cores")
	if personagem.merged(mudanca, true) == personagem:
		var caixa: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
		caixa.set_border_width_all(2)
		caixa.border_color = get_theme_color("holo", "Cores")
		b.add_theme_stylebox_override("normal", caixa)
		b.add_theme_stylebox_override("hover", caixa)
		_cartoes.push_front(b)
	else:
		_cartoes.append(b)
	b.focus_entered.connect(func() -> void:
		for r: Label in rotulos:
			r.add_theme_color_override("font_color", tinta)
		_prever(mudanca))
	b.focus_exited.connect(func() -> void:
		for r: Label in rotulos:
			r.remove_theme_color_override("font_color"))
	return b


## Depois que a página nova se assenta. O passo pode ter mudado de novo no mesmo quadro.
func _focar(alvo: Control) -> void:
	(func() -> void:
		if is_instance_valid(alvo) and alvo.is_inside_tree():
			if alvo is LineEdit:
				alvo.edit()
			else:
				alvo.grab_focus()).call_deferred()


func _passo_classe() -> void:
	for c: String in _dados.classes:
		var linha := Tela.linha_em(_conteudo, 10)
		var nome := Tela.rotulo(linha, _dados.classes[c].nome, "Numero")
		nome.custom_minimum_size.x = 156.0
		var subclasses: Dictionary = _dados.classes[c].subclasses
		for s: String in subclasses:
			var armas: String = _textos.ou.join(subclasses[s].armas.map(func(a: String) -> String: return _textos.armas_curtas.get(a, _dados.armas[a]).to_lower()))
			var b := _cartao(linha, subclasses[s].nome, armas[0].to_upper() + armas.substr(1), {"classe": c, "subclasse": s})
			b.custom_minimum_size = Vector2((LARGURA_CLASSES - 64.0 - 156.0 - 20.0) / 2.0, 62.0)
	_focar(_cartoes[0])


func _passo_origem() -> void:
	for o: String in _dados.origens:
		var origem: Dictionary = _dados.origens[o]
		_cartao(_conteudo, origem.nome, origem.forte, {"origem": o})
	_focar(_cartoes[0])


func _passo_arma() -> void:
	for a: String in Personagem.armas(personagem):
		_cartao(_conteudo, _dados.armas[a], _textos.armas[a].get_slice(". ", 0) + ".", {"arma": a})
	Tela.rotulo(_conteudo, _textos.armas_ajuda % Personagem.subclasse(personagem).nome, "Fraco")
	_focar(_cartoes[0])


func _passo_aparencia() -> void:
	var opcoes: Dictionary = _dados.aparencia
	var alturas := []
	var metros := []
	for i in 7:
		alturas.append(snappedf(lerpf(opcoes.altura[0], opcoes.altura[1], i / 6.0), 0.01))
		metros.append(_textos.metros % ("%.2f" % (alturas[i] * ALTURA_DO_MODELO)).replace(".", ","))
	var primeiro := _seletor("penteado", opcoes.penteado.keys(), opcoes.penteado.values())
	for parte in ["cabelo", "pele", "olhos", "mascara", "roupa"]:
		if opcoes[parte] is Dictionary:
			_seletor(parte, opcoes[parte].keys(), opcoes[parte].values())
		else:
			_seletor(parte, opcoes[parte])
	_seletor("altura", alturas, metros)
	var seguir := Tela.botao(_conteudo, _textos.seguir, _seguir)
	Tela.dar_a_volta(primeiro, seguir)
	_focar(primeiro)


func _seletor(parte: String, valores: Array, nomes: Array = []) -> Seletor:
	var s := Seletor.criar(_textos.aparencia[parte], valores, personagem.aparencia[parte], nomes, COR_DA_PELE if parte == "pele" else Color.WHITE)
	_conteudo.add_child(s)
	var plano: Array = EM_PE if parte in DO_CORPO else ROSTO
	s.focus_entered.connect(_enquadrar.bind(plano))
	s.mudou.connect(func(valor: Variant) -> void:
		personagem.aparencia[parte] = valor
		_mostrar(personagem)
		if parte == "altura":
			_enquadrar(plano))
	return s


func _passo_nome() -> void:
	_campo = LineEdit.new()
	_campo.max_length = Personagem.NOME_MAXIMO
	_campo.text = personagem.nome
	_campo.custom_minimum_size = Vector2(LARGURA_ESQUERDA - 64.0, 76.0)
	_campo.context_menu_enabled = false
	_campo.keep_editing_on_text_submit = true # Enter sem nome avisa e deixa escrever
	_conteudo.add_child(_campo)
	_erro = Tela.rotulo(_conteudo, _textos.nome_ajuda % Personagem.NOME_MAXIMO, "Fraco")
	_campo.text_changed.connect(func(texto: String) -> void:
		personagem.nome = texto.strip_edges()
		_atualizar_ficha()
		_erro.text = _textos.nome_ajuda % Personagem.NOME_MAXIMO
		_erro.remove_theme_color_override("font_color"))
	_campo.text_submitted.connect(func(_t: String) -> void: _terminar())
	# Sem foco: bastava o mouse encostar nele para a letra E, no meio do nome, começar a partida.
	Tela.botao(_conteudo, _textos.comecar, _terminar).focus_mode = Control.FOCUS_NONE
	_focar(_campo)


func _terminar() -> void:
	if not Personagem.valido(personagem):
		Tela.som("menu_erro")
		_erro.text = _textos.nome_falta
		_erro.add_theme_color_override("font_color", get_theme_color("vida", "Cores"))
		_focar(_campo)
		return
	terminou.emit(personagem)


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		voltar()
