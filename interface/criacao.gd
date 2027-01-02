class_name Criacao
extends Control
## Criação de personagem: raça e corpo, classe, origem, atributos, arma, aparência e nome, com volta livre
## entre os passos. Não toca na partida nem no save: entrega tudo em `terminou`, e quem abriu decide.
## Nas listas, passar por uma opção mostra como ficaria; apertar escolhe e segue.

signal terminou(personagem: Dictionary, pontos: Dictionary)
signal cancelou

const PASSOS := ["raca", "classe", "origem", "atributos", "arma", "aparencia", "nome"]
const LARGURAS := {"raca": 660.0, "classe": 764.0, "atributos": 704.0, "aparencia": 660.0}
const COLADOS := ["raca", "classe", "atributos", "aparencia"] # passos com muita linha: menos espaço entre elas
const ABAS := {
	"rosto": ["rosto", "largura", "queixo", "abertura", "inclinacao", "sobrancelha", "olhos", "pele"],
	"cabelo": ["penteado", "cabelo", "barba", "mascara", "pintura", "pintura_cor", "cicatriz"],
	"roupa": ["traje", "cima", "baixo", "calcado", "maos", "extra", "cor_cima", "cor_baixo", "cor_calcado", "cor_detalhe"],
}
const LEVES := ["altura", "largura", "queixo", "abertura", "inclinacao"] # não trocam malha: seguem o arrasto
const PRESAS := ["traje_homem.glb", "traje_mulher.glb", "rostos.glb", "tracos.glb"]
const LARGURA_ESQUERDA := 620.0
const LARGURA_FICHA := 520.0
const TOPO := 124.0
const MARGEM := 64.0
const GIRO_INICIAL := 215.0
const GIRO_DO_ROSTO := 192.0
const GIRO_DA_LISTA := 255.0 # a arma aponta para a câmera: de lado, a lista larga a cobriria
const GIRO_POR_SEGUNDO := 170.0
const ALTURA_DO_MODELO := 1.74 # metros, do chão ao alto da testa
# Câmera do palco: posição, abertura e até que altura um herói cabe sem encostar nos passos do alto.
const CORPO := [Vector3(-0.19, 0.8, 4.9), 28.0, 1.93]
const AO_LADO := [Vector3(-0.42, 0.8, 4.9), 28.0, 1.93] # no meio do vão entre a lista larga e a ficha
const EM_PE := [Vector3(-0.2, 0.9, 4.9), 31.0, 1.97] # à vontade ele fica mais alto, e a galhada precisa caber
const ROSTO := [Vector3(-0.2, 1.53, 2.6), 17.0, 1.82]
const INTEIRO := [Vector3(-0.2, 1.03, 4.9), 33.0, 2.17] # não acompanha a altura: o anão fica baixo na tela
const CURTAS := ["espada", "punhos"] # as outras armas pedem a câmera mais aberta
## Câmera ao lado das listas largas, nos outros passos, altura e abertura dela: no balanço inteiro da espera a arma
## fica a 15 pontos ou mais dos painéis e da trilha.
const COM_ARMA := {
	"espada_longa": [-0.50, -0.18, 1.24, 36.0], "machado": [-0.63, -0.23, 0.84, 36.0], "lanca": [-0.28, -0.16, 0.84, 36.0],
	"laminas": [-0.36, -0.18, 0.84, 36.0], "arco": [-0.36, -0.18, 0.84, 36.0], "cajado": [-0.25, -0.18, 1.06, 41.0],
}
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

## Pontos de atributo gastos. Enquanto ninguém mexe neles, são a sugestão da classe.
var pontos: Dictionary = {}

var _pontos_meus: bool = false
var _vista: Dictionary = {} # o escolhido mais o que está só em foco
var _ate: int = 0 # passo mais longe já aberto: a ficha só conta o que o jogador já viu
var _aba: String = "rosto"
var _cor: PanelContainer # ajuste de cor livre, à direita
var _linha_da_cor: Seletor
var _presas: Array = [] # sem isto, cada troca leria de novo os modelos do disco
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
var _plano: Array = CORPO
var _trilha: HBoxContainer
var _conteudo: VBoxContainer
var _ficha: PanelContainer
var _ficha_nome: Label
var _ficha_resumo: Label
var _ficha_texto: Label
var _acoes: VBoxContainer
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
	var raca: String = _dados.racas.keys()[0]
	var opcoes: Dictionary = _dados.aparencia
	var aparencia := {"corpo": "homem", "rosto": opcoes.rosto.keys()[0], "cor_pintura": opcoes.pintura_cor[0]}
	for parte in ["penteado", "barba", "mascara", "pintura", "cicatriz"]:
		aparencia[parte] = ""
	for parte in ["largura", "queixo", "abertura", "inclinacao"]:
		aparencia[parte] = 0.5
	aparencia["sobrancelha"] = opcoes.sobrancelha.keys()[0]
	for parte in ["cabelo", "pele", "olhos"]:
		aparencia[parte] = opcoes[parte][0]
	aparencia.merge(_dados.racas[raca].corpo)
	aparencia.merge(AparenciaHeroi.traje(opcoes.trajes.keys()[0]))
	personagem = {
		"nome": "", "raca": raca, "classe": classe, "subclasse": _dados.classes[classe].subclasses.keys()[0],
		"origem": _dados.origens.keys()[0], "arma": "", "aparencia": aparencia,
	}
	personagem["arma"] = Personagem.armas(personagem)[0]
	pontos = _pontos_de(personagem)
	for arquivo: String in PRESAS:
		_presas.append(load(AparenciaHeroi.PASTA + arquivo))
	_medir_limites()


func _medir_limites() -> void:
	for r: String in _dados.racas:
		for c: String in _dados.classes:
			for s: String in _dados.classes[c].subclasses:
				for o: String in _dados.origens:
					var a := Personagem.atributos({"raca": r, "classe": c, "subclasse": s, "origem": o})
					for nome: String in a:
						var faixa: Vector2 = _limites.get(nome, Vector2(a[nome], a[nome]))
						_limites[nome] = Vector2(minf(faixa.x, a[nome]), maxf(faixa.y, a[nome]))
	for id: String in _dados.pontos.atributos: # e o que os pontos do começo ainda somam
		var a := Personagem.atributos({}, {id: int(_dados.pontos.iniciais)})
		for nome: String in a:
			_limites[nome].y = _limites[nome].y + a[nome] if nome == "sorte" else _limites[nome].y * a[nome]


# --- Pontos de atributo ---

func _total_de_pontos(p: Dictionary) -> int:
	return int(_dados.pontos.iniciais) + int(Personagem.raca(p).get("pontos", 0))


## A sugestão em dados/classes.json soma 5 e se repete até gastar tudo. O que o jogador distribuiu fica;
## se a raça nova dá menos pontos, o excesso sai de onde há mais.
func _pontos_de(p: Dictionary) -> Dictionary:
	var total := _total_de_pontos(p)
	var r := {}
	if not _pontos_meus:
		var sugestao: Dictionary = _dados.classes[p.classe].sugestao
		for id: String in sugestao:
			r[id] = int(sugestao[id]) * total / 5
		return r
	r = pontos.duplicate()
	while r.values().reduce(func(a: int, b: int) -> int: return a + b, 0) > total:
		r[r.find_key(r.values().max())] -= 1
	return r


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
	_cor = PanelContainer.new()
	add_child(_cor)
	get_viewport().gui_focus_changed.connect(func(quem: Control) -> void:
		if not is_same(_vista, personagem) and not (quem is Button and quem in _cartoes): # a prévia acaba com o foco no cartão
			_mostrar(personagem)
		if quem != _linha_da_cor and not _cor.is_ancestor_of(quem): # aberto, D cairia nele de qualquer linha
			_cor.hide()
			_linha_da_cor = null)
	_cor.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_cor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_cor.offset_left = -MARGEM
	_cor.offset_right = -MARGEM
	_cor.offset_top = TOPO
	_cor.custom_minimum_size.x = LARGURA_FICHA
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
	if passo == "raca":
		return INTEIRO
	if passo == "aparencia":
		return EM_PE if _aba == "roupa" else ROSTO
	var de_lista := passo in ["classe", "atributos"]
	var plano: Array = AO_LADO if de_lista else CORPO
	if _vista.arma in CURTAS:
		return plano
	var lugar: Array = COM_ARMA[_vista.arma]
	var no_alto: float = lugar[2] + (plano[2] - plano[0].y) * tan(deg_to_rad(lugar[3] / 2.0)) / tan(deg_to_rad(plano[1] / 2.0))
	return [Vector3(lugar[0 if de_lista else 1], lugar[2], plano[0].z), lugar[3], no_alto]


func _enquadrar(plano: Array) -> void:
	_plano = plano
	if _tween_camera:
		_tween_camera.kill()
	var longe := 1.0 if plano == INTEIRO else AparenciaHeroi.altura(_vista)
	var alvo: Vector3 = plano[0] * AparenciaHeroi.afastar(_heroi, plano[2], longe)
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
	_acoes = Tela.coluna_em(coluna, 10)


func _lista(pai: Control, titulo: String) -> VBoxContainer:
	var bloco := Tela.coluna_em(pai, 4)
	Tela.rotulo(bloco, titulo, "Rotulo")
	return Tela.coluna_em(bloco, 0)


## Só o que o jogador já viu: na primeira passagem, a raça aparece sozinha.
func _conhecido() -> Dictionary:
	var p := {"raca": _vista.raca}
	for i in range(1, _ate + 1):
		if PASSOS[i] == "classe":
			p["subclasse"] = _vista.subclasse
		if _vista.has(PASSOS[i]):
			p[PASSOS[i]] = _vista[PASSOS[i]]
	return p


func _fontes() -> Array:
	var p := _conhecido()
	return [Personagem.raca(p), _dados.classes.get(p.get("classe", ""), {}), Personagem.subclasse(p), Personagem.origem(p)].filter(func(f: Dictionary) -> bool: return not f.is_empty())


## Quanto da barra enche: do pior ao melhor valor que alguma combinação alcança.
func _parte(nome: String, valor: float) -> float:
	return lerpf(10.0, 100.0, inverse_lerp(_limites[nome].x, _limites[nome].y, valor))


func _atualizar_ficha() -> void:
	var passo: String = PASSOS[_passo]
	var sub := Personagem.subclasse(_vista)
	var raca := Personagem.raca(_vista)
	var classe: Dictionary = _dados.classes[_vista.classe]
	var resumo: Array = [raca.nome, classe.nome, Personagem.origem(_vista).nome]
	_ficha_nome.text = sub.nome
	match passo:
		"raca":
			_ficha_nome.text = raca.nome
			_ficha_texto.text = raca.texto
			resumo = [_dados.aparencia.corpo[_vista.aparencia.corpo]]
		"classe":
			_ficha_texto.text = classe.texto
			resumo.resize(2)
		"origem": _ficha_texto.text = Personagem.origem(_vista).texto
		"arma": _ficha_texto.text = _textos.armas[_vista.arma]
		"nome":
			if _vista.nome != "":
				_ficha_nome.text = _vista.nome
				resumo[1] = sub.nome
	_ficha_resumo.text = ", ".join(resumo)
	if passo == "nome":
		_ficha_resumo.text = _textos.resumo_arma % [_ficha_resumo.text, _dados.armas[_vista.arma]]
	_ficha_texto.visible = not passo in ["nome", "atributos"]
	for lista in [_forcas, _fraquezas]:
		lista.get_parent().visible = passo != "atributos" # ali o assunto é a conta, e cabem os botões
	for par: Array in [[_forcas, "forte", "+", "holo"], [_fraquezas, "fraco", "−", "fraco"]]:
		Tela.esvaziar(par[0])
		var ditas := []
		for fonte: Dictionary in _fontes():
			if fonte[par[1]] in ditas:
				continue # raça e classe podem ter a mesma fraqueza
			ditas.append(fonte[par[1]])
			var linha := Tela.linha_em(par[0], 10)
			var sinal := Tela.rotulo(linha, par[2], "Numero")
			sinal.custom_minimum_size.x = 16.0
			sinal.add_theme_color_override("font_color", get_theme_color(par[3], "Cores"))
			Tela.rotulo(linha, fonte[par[1]])
	var atributos := Personagem.atributos(_conhecido(), pontos if _ate >= PASSOS.find("atributos") else {})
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
	_ate = maxi(_ate, passo)
	var nome: String = PASSOS[passo]
	_campo = null
	_cartoes.clear()
	_cor.hide()
	_linha_da_cor = null
	Tela.esvaziar(_acoes)
	Tela.esvaziar(_conteudo)
	Tela.rotulo(_conteudo, _textos.perguntas[nome], "Titulo")
	call("_passo_" + nome)
	_montar_trilha()
	Tela.esvaziar(_rodape)
	Tela.teclas(_rodape, _textos.teclas.get(nome, _textos.teclas.escolher), "")
	_rodape.reset_size()
	_rodape.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 32)
	if nome in ["atributos", "aparencia"]: # o painel vai até embaixo: as teclas ficam no meio do que sobra
		_rodape.position.x += (MARGEM + LARGURAS[nome]) / 2.0
	var painel: Control = _conteudo.get_parent()
	painel.custom_minimum_size.x = LARGURAS.get(nome, LARGURA_ESQUERDA)
	_conteudo.add_theme_constant_override("separation", 8 if nome in COLADOS else 14)
	painel.reset_size()
	painel.reset_size.call_deferred() # texto que quebra linha só sabe a altura depois de ter a largura
	_ficha.reset_size.call_deferred()
	_mostrar(personagem)
	_ficha.visible = nome != "aparencia"
	_ficha.reset_size()
	_enquadrar(_plano_do_passo())
	var de_perto := nome == "aparencia" and _aba != "roupa"
	_giro_do_passo = GIRO_DO_ROSTO if de_perto else (GIRO_DA_LISTA if nome in ["classe", "origem", "atributos"] else GIRO_INICIAL)
	_giro = _giro_do_passo if nome in ["raca", "aparencia"] else TelaInventario.giro_de_vitrine(_vista.arma, _giro_do_passo)
	_posar(nome in ["raca", "aparencia"])


## O que leva adiante é tingido, para não se confundir com as opções.
func _botao_seguir(pai: Control, texto: String = _textos.seguir, acao: Callable = _seguir) -> Button:
	var b := Tela.botao(pai, texto + "  ›", acao)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var caixa: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
	caixa.bg_color = get_theme_color("tinta", "Cores").lerp(get_theme_color("holo", "Cores"), 0.36)
	b.add_theme_stylebox_override("normal", caixa)
	return b


func _seguir() -> void:
	ir_para(_passo + 1)


func voltar() -> void:
	Tela.som("menu_voltar")
	if _cor.visible: # fecha o ajuste de cor, não o passo
		if not _linha_da_cor.has_focus():
			_linha_da_cor.grab_focus()
		_cor.hide() # depois do foco, que o abre
	elif _passo == 0:
		cancelou.emit()
	else:
		ir_para(_passo - 1)


## Os passos no alto: o atual fica cheio, os outros levam direto a eles.
func _montar_trilha() -> void:
	Tela.esvaziar(_trilha)
	for i in PASSOS.size():
		if i > 0:
			var traco := ColorRect.new()
			traco.color = Color(get_theme_color("holo", "Cores"), 0.9 if i <= _passo else 0.3)
			traco.custom_minimum_size = Vector2(28.0, 2.0)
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
		anexo.visible = anexo.is_in_group("aparencia") or not a_vontade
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
		Aparencia.descartar(_heroi)
		_heroi = novo
		_heroi.rotation_degrees.y = _giro
		_enquadrar(_plano_do_passo())
	else:
		AparenciaHeroi.vestir(_heroi, _vista)
	_atualizar_ficha()
	_enquadrar(_plano)


## Mostra como ficaria, sem escolher.
func _prever(mudanca: Dictionary) -> void:
	_mostrar(_com(mudanca))


func _com(mudanca: Dictionary) -> Dictionary:
	# Contadas na hora, e não ao montar a lista: o corpo e a cara podem ter mudado depois. A raça já
	# escolhida não repõe as medidas, que o jogador pode ter mexido.
	if mudanca.get("raca", personagem.raca) != personagem.raca:
		mudanca = _medidas_da_raca(mudanca.raca)
	var p := personagem.duplicate(true)
	p.merge(mudanca, true)
	if not p.arma in Personagem.armas(p):
		p.arma = Personagem.armas(p)[0]
	return p


func _escolher(mudanca: Dictionary) -> void:
	_mudar(mudanca)
	_seguir()


func _mudar(mudanca: Dictionary) -> void:
	personagem = _com(mudanca)
	pontos = _pontos_de(personagem)


## Opção com nome e uma linha de apoio. A escolhida leva contorno claro; a em foco fica cheia.
func _cartao(pai: Control, titulo: String, texto: String, mudanca: Dictionary, acao: Callable = _escolher) -> Button:
	var b := Tela.botao(pai, "", acao.bind(mudanca))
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


func _passo_raca() -> void:
	var grade := GridContainer.new()
	grade.columns = 2
	for eixo in ["h_separation", "v_separation"]:
		grade.add_theme_constant_override(eixo, 8)
	_conteudo.add_child(grade)
	for r: String in _dados.racas:
		_cartao(grade, _dados.racas[r].nome, _dados.racas[r].forte, {"raca": r}, _escolher_raca)
	var opcoes: Dictionary = _dados.aparencia
	_seletor("corpo", opcoes.corpo.keys(), opcoes.corpo.values())
	_barra("altura", func(v: float) -> String: return _textos.metros % ("%.2f" % (v * ALTURA_DO_MODELO)).replace(".", ","))
	_barra("peso")
	_barra("musculos")
	_botao_seguir(_conteudo)
	_focar(_cartoes[0])


func _medidas_da_raca(r: String) -> Dictionary:
	var a: Dictionary = personagem.aparencia.duplicate()
	a.merge(_dados.racas[r].corpo, true)
	if "barba_cheia" in _dados.racas[r].tracos and a.corpo == "homem":
		a.barba = "longa"
	elif "barba_cheia" in Personagem.raca(personagem).tracos:
		a.barba = ""
	return {"raca": r, "aparencia": a}


## Fica no passo: o corpo vem logo abaixo.
func _escolher_raca(mudanca: Dictionary) -> void:
	_mudar(mudanca)
	ir_para(_passo)
	_focar(_conteudo.find_children("*", "Seletor", false, false)[0])


func _passo_classe() -> void:
	for c: String in _dados.classes:
		var linha := Tela.linha_em(_conteudo, 10)
		var nome := Tela.rotulo(linha, _dados.classes[c].nome, "Numero")
		nome.custom_minimum_size.x = 156.0
		var subclasses: Dictionary = _dados.classes[c].subclasses
		for s: String in subclasses:
			var armas: String = _textos.ou.join(subclasses[s].armas.map(func(a: String) -> String: return _textos.armas_curtas.get(a, _dados.armas[a]).to_lower()))
			var b := _cartao(linha, subclasses[s].nome, armas[0].to_upper() + armas.substr(1), {"classe": c, "subclasse": s})
			b.custom_minimum_size = Vector2((LARGURAS.classe - 64.0 - 156.0 - 20.0) / 2.0, 62.0)
	_focar(_cartoes[0])


func _passo_origem() -> void:
	for o: String in _dados.origens:
		var origem: Dictionary = _dados.origens[o]
		_cartao(_conteudo, origem.nome, origem.forte, {"origem": o})
	_focar(_cartoes[0])


func _passo_atributos() -> void:
	var partida := Partida.new({}, []) # só para a conta dos pontos
	partida.personagem = personagem
	for id: String in pontos:
		partida.gastar_ponto(id, pontos[id])
	var d := Distribuidor.new()
	d.mostra_valores = false # a ficha ao lado já mostra
	_conteudo.add_child(d)
	d.montar(partida, true)
	d.mudou.connect(func(novos: Dictionary) -> void:
		_pontos_meus = true
		pontos = novos.duplicate()
		_atualizar_ficha())
	Tela.botao(_acoes, _textos.sugestao, func() -> void:
		_pontos_meus = false
		pontos = _pontos_de(personagem)
		ir_para(_passo))
	var seguir := _botao_seguir(_acoes)
	var linhas: Array = d._linhas.values()
	linhas[-1].focus_neighbor_bottom = linhas[-1].get_path_to(seguir)
	seguir.focus_neighbor_bottom = seguir.get_path_to(linhas[0])
	linhas[0].focus_neighbor_top = linhas[0].get_path_to(seguir)
	_focar(linhas[0])


func _passo_arma() -> void:
	for a: String in Personagem.armas(personagem):
		_cartao(_conteudo, _dados.armas[a], _textos.armas[a].get_slice(". ", 0) + ".", {"arma": a})
	Tela.rotulo(_conteudo, _textos.armas_ajuda % Personagem.subclasse(personagem).nome, "Fraco")
	_focar(_cartoes[0])


func _passo_aparencia() -> void:
	var abas := Tela.linha_em(_conteudo, 8)
	for aba: String in ABAS:
		var b := Tela.botao(abas, _textos.abas[aba], _abrir_aba.bind(aba))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if aba == _aba:
			var caixa: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
			caixa.set_border_width_all(2)
			caixa.border_color = get_theme_color("holo", "Cores")
			b.add_theme_stylebox_override("normal", caixa)
	var opcoes: Dictionary = _dados.aparencia
	var mulher: bool = personagem.aparencia.corpo == "mulher"
	var primeiro: Seletor
	for parte: String in ABAS[_aba]:
		var s: Seletor
		if parte == "traje":
			s = _seletor_de_traje()
		elif parte == "barba" and mulher:
			continue
		elif _textos.extremos.has(parte):
			s = _barra(parte)
		elif parte.begins_with("cor_"):
			s = _seletor(parte, opcoes.roupa)
		elif parte == "pintura_cor":
			s = _seletor(parte, opcoes.pintura_cor, [], "cor_pintura")
		elif opcoes[parte] is Dictionary:
			var ids: Array = opcoes[parte].keys().filter(func(id: String) -> bool: return mulher or not (parte == "cima" and id in opcoes.so_mulher))
			s = _seletor(parte, ids, ids.map(func(id: String) -> String: return opcoes[parte][id]))
		else:
			s = _seletor(parte, opcoes[parte])
		if primeiro == null:
			primeiro = s
	var fim := Tela.linha_em(_conteudo, 8)
	Tela.botao(fim, _textos.sortear, _sortear).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_botao_seguir(fim)
	_focar(primeiro)


func _abrir_aba(aba: String) -> void:
	_aba = aba
	ir_para(_passo)


func _seletor_de_traje() -> Seletor:
	var ids := _trajes()
	var atual := ""
	for id: String in ids:
		if personagem.aparencia.merged(AparenciaHeroi.traje(id), true) == personagem.aparencia:
			atual = id
	var nomes: Array = ids.map(func(id: String) -> String: return _dados.aparencia.trajes[id].nome)
	if atual == "": # mexeu em alguma peça: a combinação dele entra na lista, e andar volta aos prontos
		ids.push_front("")
		nomes.push_front(_textos.traje_proprio)
	var s := Seletor.criar(_textos.aparencia.traje, ids, atual, nomes)
	_conteudo.add_child(s)
	s.mudou.connect(func(id: String) -> void:
		if id != "":
			personagem.aparencia.merge(AparenciaHeroi.traje(id), true)
			ir_para(_passo)) # as linhas de baixo mostram as peças dele
	return s


func _trajes() -> Array:
	var trajes: Dictionary = _dados.aparencia.trajes
	return trajes.keys().filter(func(id: String) -> bool: return personagem.aparencia.corpo in trajes[id].corpos)


## Rosto, cabelo, marcas e roupa ao acaso. Raça, corpo e medidas ficam: são do primeiro passo.
func _sortear() -> void:
	var opcoes: Dictionary = _dados.aparencia
	var a: Dictionary = personagem.aparencia
	a.merge(AparenciaHeroi.traje(_trajes().pick_random()), true)
	for parte in ["rosto", "penteado", "sobrancelha"]:
		a[parte] = opcoes[parte].keys().pick_random()
	for parte in ["cabelo", "pele", "olhos"]:
		a[parte] = opcoes[parte].pick_random()
	a.cor_pintura = opcoes.pintura_cor.pick_random()
	for parte in ["largura", "queixo", "abertura", "inclinacao"]:
		a[parte] = snappedf(randf_range(0.2, 0.8), 0.02)
	for parte in ["barba", "mascara", "pintura", "cicatriz"]: # marca em todo mundo não marca ninguém
		a[parte] = opcoes[parte].keys().pick_random() if randf() < 0.35 else ""
	if a.corpo == "mulher":
		a.barba = ""
	elif "barba_cheia" in Personagem.raca(personagem).tracos:
		a.barba = "longa"
	ir_para(_passo)
	_focar(_conteudo.get_child(-1).get_child(0)) # apertar de novo sorteia de novo


## `chave` é onde o valor mora na aparência, quando não é o nome da linha.
func _seletor(parte: String, valores: Array, nomes: Array = [], chave: String = parte) -> Seletor:
	return _ligar(Seletor.criar(_textos.aparencia[parte], valores, personagem.aparencia[chave], nomes, AparenciaHeroi.COR_DA_PELE if parte == "pele" else Color.WHITE), chave)


func _barra(parte: String, escrever: Callable = Callable()) -> Seletor:
	var faixa: Array = _dados.aparencia[parte] if _dados.aparencia.has(parte) else [0.0, 1.0]
	if not escrever.is_valid():
		escrever = func(v: float) -> String:
			return _textos.meio if absf(v - 0.5) < 0.1 else _textos.extremos[parte][int(v > 0.5)]
	return _ligar(Seletor.criar_barra(_textos.aparencia[parte], faixa[0], faixa[1], personagem.aparencia[parte], escrever), parte)


func _ligar(s: Seletor, chave: String) -> Seletor:
	_conteudo.add_child(s)
	s.focus_entered.connect(_mostrar_cor.bind(s))
	s.pediu_cor.connect(func() -> void:
		_mostrar_cor(s, true)
		_cor.find_children("*", "Seletor", true, false)[0].grab_focus())
	s.mudou.connect(func(valor: Variant) -> void:
		personagem.aparencia[chave] = valor
		if chave == "corpo":
			_trocar_corpo(valor)
		if is_same(_vista, personagem) and (chave in AparenciaHeroi.CORES or chave in LEVES):
			AparenciaHeroi.recolorir(_heroi, personagem)
			if chave == "altura":
				_enquadrar(_plano)
		else:
			_mostrar(personagem)
		if s.has_focus():
			_mostrar_cor(s, true))
	return s


## O que um corpo não veste dá lugar ao primeiro traje; o rosto vai para um dos que nasceram com ele.
func _trocar_corpo(corpo: String) -> void:
	var a: Dictionary = personagem.aparencia
	a.rosto = "nobre" if corpo == "mulher" else "capuz"
	a.penteado = "nobre" if corpo == "mulher" else ""
	a.barba = "longa" if corpo == "homem" and "barba_cheia" in Personagem.raca(personagem).tracos else ""
	if corpo == "homem" and a.cima in _dados.aparencia.so_mulher:
		a.merge(AparenciaHeroi.traje(_dados.aparencia.trajes.keys()[0]), true)


## Matiz, saturação e brilho da linha de cor em foco.
func _mostrar_cor(s: Seletor, refazer: bool = false) -> void:
	_cor.visible = s.eh_cor()
	if not s.eh_cor() or (s == _linha_da_cor and not refazer):
		return
	_linha_da_cor = s
	Tela.esvaziar(_cor)
	var coluna := Tela.coluna_em(_cor, 8)
	Tela.rotulo(coluna, _textos.cor_livre, "Titulo")
	Tela.rotulo(coluna, s._nome.text, "Fraco")
	var cor := Color(String(s.valores[s.indice]))
	var hsv := [cor.h, cor.s, cor.v]
	var barras: Array[Seletor] = []
	var pintar := func() -> void:
		for i in 3:
			barras[i].pintar(range(24).map(func(k: int) -> Color:
				var parte := k / 23.0
				return Color.from_hsv(parte if i == 0 else hsv[0], [1.0, parte, hsv[1]][i], [1.0, maxf(hsv[2], 0.35), parte][i])))
	for i in 3:
		var barra := Seletor.criar_barra(_textos.cor[i], 0.0, 1.0, hsv[i], func(v: float) -> String:
			return _textos.graus % roundi(v * 360.0) if i == 0 else _textos.por_cento % roundi(v * 100.0))
		barra._nome.custom_minimum_size.x = 112.0
		barra._texto.custom_minimum_size.x = 64.0
		barras.append(barra)
		coluna.add_child(barra)
		barra.mudou.connect(func(v: float) -> void:
			hsv[i] = v
			pintar.call()
			s.definir_cor(Color.from_hsv(hsv[0], hsv[1], hsv[2])))
	Tela.dar_a_volta(barras[0], barras[2])
	pintar.call()
	_cor.reset_size()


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
	_botao_seguir(_conteudo, _textos.comecar, _terminar).focus_mode = Control.FOCUS_NONE
	_focar(_campo)


func _terminar() -> void:
	if not Personagem.valido(personagem):
		Tela.som("menu_erro")
		_erro.text = _textos.nome_falta
		_erro.add_theme_color_override("font_color", get_theme_color("vida", "Cores"))
		_focar(_campo)
		return
	terminou.emit(personagem, pontos)


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		voltar()
