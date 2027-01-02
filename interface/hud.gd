class_name HUD
extends CanvasLayer
## Tudo que fica na tela durante o jogo: recursos do herói, casas de luta, poção, ouro, missão, nome da
## região, avisos, barra do chefe e placas dos inimigos. Também abre árvore, inventário e pausa.

const MARGEM := 32
const DURACAO_AVISO_DANO := 0.45
const DURACAO_AVISO := 3.5
const DURACAO_REGIAO := 2.6
const DURACAO_ITEM := 2.5
const DURACAO_TECLAS := 20.0
const INTERVALO_MISSAO := 0.25
const LARGURA_BARRA := 340.0
const VIDA_POR_SEGMENTO := 25.0
const TELAS := {
	"arvore": "res://interface/arvore.tscn",
	"inventario": "res://interface/inventario.tscn",
	"mapa": "res://interface/mapa.tscn",
	"ficha": "res://interface/ficha.tscn",
	"pausa": "res://interface/pausa.tscn",
}
const COR_DANO := Color(0.85, 0.03, 0.05, 1.0)
const COR_ESFORCO := Color(1.0, 0.62, 0.66, 0.4) # vida gasta de propósito: um rubor leve nas bordas
# Forte nas bordas e fraco no centro, para avisar sem esconder a luta.
const SHADER_AVISO_DANO := "shader_type canvas_item;
uniform float forca = 0.0;
uniform vec4 cor;
void fragment() {
	float borda = smoothstep(0.15, 0.75, distance(UV, vec2(0.5)));
	COLOR = vec4(cor.rgb, cor.a * forca * mix(0.12, 0.85, borda));
}"

var _jogador: Jogador
var _raiz := Control.new()
var _barra_vida: Barra
var _barra_folego: Barra
var _barra_energia: Barra
var _barra_xp: Barra
var _numero_vida: Label
var _numero_nivel: Label
var _nome: Label
var _nivel: int = 0
var _pontos_livres: HBoxContainer
var _aviso_dano: ShaderMaterial
var _tween_dano: Tween
var _interacao := Interacao.new()
var _placas := Placas.new()
var _luta: VBoxContainer
var _casas: Array[Casa] = []
var _casa_pocao: Casa
var _numero_ouro: Label
var _missao_nome: Label
var _missao_objetivo: Label
var _missao_avisada: int = -1
var _ate_missao: float = 0.0
var _itens: VBoxContainer
var _faixa_aviso: PanelContainer
var _aviso_titulo: Label
var _aviso_texto: Label
var _avisos: Array = []
var _tween_aviso: Tween
var _caixa_chefe: VBoxContainer
var _nome_chefe: Label
var _barra_chefe: Barra
var _chefe: Node = null
var _caixa_regiao: VBoxContainer
var _tween_regiao: Tween
var _teclas: Control


func _ready() -> void:
	add_to_group("hud")
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(_placas)
	_placas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_criar_aviso_dano()
	_criar_recursos()
	_criar_luta()
	_criar_missao()
	_criar_topo()
	_criar_aviso()
	_raiz.add_child(_interacao)


func _cor(nome: String) -> Color:
	return _raiz.get_theme_color(nome, "Cores")


## Prende no canto da tela e cresce para dentro dela.
func _prender(caixa: Control, canto: Control.LayoutPreset, margem: int = MARGEM) -> void:
	_raiz.add_child(caixa)
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if canto in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		caixa.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	elif canto in [Control.PRESET_TOP_LEFT, Control.PRESET_BOTTOM_LEFT]:
		caixa.grow_horizontal = Control.GROW_DIRECTION_END
	if canto in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]:
		caixa.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caixa.set_anchors_and_offsets_preset(canto, Control.PRESET_MODE_MINSIZE, margem)


func vincular(jogador: Jogador) -> void:
	_jogador = jogador
	_placas.jogador = jogador
	_interacao.jogador = jogador
	jogador.vida_mudou.connect(_ao_mudar_vida)
	Jogo.partida.inventario.recebeu.connect(_mostrar_item)
	_nivel = Jogo.partida.progressao.nivel
	_nome.text = Jogo.partida.personagem.get("nome", "")
	_nome.visible = _nome.text != ""
	_atualizar_missao()
	jogador.vida_gasta.connect(_ao_gastar_vida)


func _unhandled_input(evento: InputEvent) -> void:
	if Jogo.tela_aberta or _jogador == null or _jogador.estado in ["caido", "assistindo"]:
		return
	for acao: String in TELAS:
		if evento.is_action_pressed(acao):
			get_viewport().set_input_as_handled()
			Tela.abrir_cena(TELAS[acao])
			return


# --- Vida, fôlego, energia e nível ---

func _criar_recursos() -> void:
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 18)
	_prender(linha, Control.PRESET_TOP_LEFT)
	var placa := PanelContainer.new()
	placa.theme_type_variation = "Dica"
	placa.custom_minimum_size.x = 76.0
	linha.add_child(placa)
	var nivel := Tela.coluna_em(placa, -8)
	nivel.alignment = BoxContainer.ALIGNMENT_CENTER
	Tela.rotulo(nivel, Conversa.TEXTOS.hud.nivel, "Rotulo").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_numero_nivel = Tela.rotulo(nivel, "", "Titulo")
	_numero_nivel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var barras := Tela.coluna_em(linha, 7)
	barras.alignment = BoxContainer.ALIGNMENT_CENTER
	_nome = Tela.rotulo(barras, "", "SoltoRotulo")
	_nome.hide()
	var vida := Tela.linha_em(barras, 14)
	_barra_vida = Barra.criar(_cor("vida"), Vector2(LARGURA_BARRA, 22.0), VIDA_POR_SEGMENTO, true)
	_barra_vida.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vida.add_child(_barra_vida)
	_numero_vida = Tela.rotulo(vida, "", "SoltoNumero")
	_barra_folego = _barra_fina(barras, "folego", 10.0)
	_barra_energia = _barra_fina(barras, "energia", 10.0)
	_barra_xp = _barra_fina(barras, "ouro", 4.0)
	_pontos_livres = Tela.teclas(barras, [[Conversa.TEXTOS.hud.ficha, ""]], "SoltoRotulo")


func _barra_fina(pai: Control, cor: String, altura: float) -> Barra:
	var barra := Barra.criar(_cor(cor), Vector2(LARGURA_BARRA, altura))
	barra.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pai.add_child(barra)
	return barra


func _criar_aviso_dano() -> void:
	_aviso_dano = ShaderMaterial.new()
	_aviso_dano.shader = Shader.new()
	_aviso_dano.shader.code = SHADER_AVISO_DANO
	_aviso_dano.set_shader_parameter("forca", 0.0)
	var tela := ColorRect.new()
	tela.material = _aviso_dano
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(tela)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ao_mudar_vida(vida: int, _maxima: int) -> void:
	# A barra ainda mostra a vida do quadro anterior: menor que ela é dano, maior é cura.
	if vida < _barra_vida.value:
		_piscar_bordas(COR_DANO)

func _ao_gastar_vida() -> void:
	_barra_vida.value = _jogador.vida # assim o `vida_mudou` que vem a seguir não conta como dano
	_piscar_bordas(COR_ESFORCO)

func _piscar_bordas(cor: Color) -> void:
	_aviso_dano.set_shader_parameter("cor", cor)
	if _tween_dano:
		_tween_dano.kill()
	_tween_dano = create_tween()
	_tween_dano.tween_property(_aviso_dano, "shader_parameter/forca", 0.0, DURACAO_AVISO_DANO).from(1.0)


# --- Casas de luta, poção e ouro ---

func _criar_luta() -> void:
	_luta = VBoxContainer.new()
	_luta.add_theme_constant_override("separation", 16)
	_prender(_luta, Control.PRESET_BOTTOM_RIGHT)
	var bolsa := Tela.linha_em(_luta, 8)
	bolsa.alignment = BoxContainer.ALIGNMENT_END
	var moeda := TextureRect.new()
	moeda.texture = Casa.icone_de("ouro")
	moeda.custom_minimum_size = Vector2(44.0, 44.0)
	moeda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bolsa.add_child(moeda)
	_numero_ouro = Tela.rotulo(bolsa, "", "SoltoNumero")
	_numero_ouro.add_theme_color_override("font_color", _cor("ouro"))
	var linha := Tela.linha_em(_luta, 12)
	linha.alignment = BoxContainer.ALIGNMENT_END
	_casa_pocao = _criar_casa(linha, 72.0, Conversa.TEXTOS.hud.pocao)
	_casa_pocao.id = "pocao"
	linha.add_spacer(false).custom_minimum_size.x = 12.0
	for i in Partida.NUMERO_CASAS:
		_casas.append(_criar_casa(linha, 72.0, str(i + 1)))
	_casas.append(_criar_casa(linha, 88.0, Conversa.TEXTOS.hud.suprema))


func _criar_casa(pai: Control, lado: float, tecla: String) -> Casa:
	var casa := Casa.criar(lado, tecla)
	casa.focus_mode = Control.FOCUS_NONE
	casa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	casa.size_flags_vertical = Control.SIZE_SHRINK_END
	pai.add_child(casa)
	return casa


func _atualizar_luta() -> void:
	var partida := Jogo.partida
	_numero_ouro.text = str(partida.inventario.ouro)
	var pocoes := int(partida.inventario.itens.get("pocao", 0))
	_casa_pocao.quantidade = pocoes
	_casa_pocao.modulate.a = 1.0 if pocoes > 0 else 0.5
	for i in _casas.size():
		var suprema := i == Partida.NUMERO_CASAS
		var id: String = partida.suprema if suprema else partida.equipadas[i]
		var habilidade: Habilidade = _jogador.suprema_equipada if suprema else _jogador.habilidades[i]
		var casa := _casas[i]
		casa.id = id
		casa.modulate.a = 1.0 if id != "" else 0.5
		var cor := _cor("holo") if habilidade and _jogador.energia.atual >= habilidade.custo_energia else Color(_cor("fraco"), 0.6)
		if casa.cor != cor:
			casa.cor = cor
			casa.queue_redraw()
		if habilidade:
			casa.mostrar_recarga(habilidade.restante, habilidade.recarga)


# --- Missão atual e itens recebidos ---

func _criar_missao() -> void:
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 0)
	_prender(caixa, Control.PRESET_TOP_RIGHT)
	_missao_nome = Tela.rotulo(caixa, "", "SoltoNumero")
	_missao_objetivo = Tela.rotulo(caixa, "", "SoltoTexto")
	_itens = Tela.coluna_em(caixa, 2)
	for r: Label in [_missao_nome, _missao_objetivo]:
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_missao_nome.add_theme_color_override("font_color", _cor("ouro"))


## Uma missão pode ficar pronta por abate, por grupo vencido ou por achado: em vez de escutar cada
## um, confere os feitos algumas vezes por segundo. Avisa uma vez por missão.
func _atualizar_missao() -> void:
	var partida := Jogo.partida
	var missao := partida.missoes.atual()
	var etapa := partida.etapa_da_missao()
	var textos: Dictionary = Conversa.TEXTOS.rastreador
	_missao_nome.text = textos.guilda if etapa == "apresentar" else missao.get("nome", "")
	if etapa in ["fim", "apresentar", "aceitar"]:
		_missao_objetivo.text = textos.get(etapa, "")
		return
	if etapa == "andamento":
		_missao_objetivo.text = textos.andamento % [missao.objetivo, partida.missoes.progresso(partida.feitos), missao.quantidade]
		return
	_missao_objetivo.text = textos.pronta
	if _missao_avisada != partida.missoes.indice:
		_missao_avisada = partida.missoes.indice
		avisar(Conversa.TEXTOS.avisos.missao_pronta, missao.nome)


func _mostrar_item(id: String, q: int) -> void:
	var linha := Tela.linha_em(_itens, 8)
	linha.alignment = BoxContainer.ALIGNMENT_END
	Tela.rotulo(linha, Conversa.TEXTOS.avisos.item % [q, Loja.ITENS.nomes.get(id, id)], "SoltoTexto")
	var icone := TextureRect.new()
	icone.texture = Casa.icone_de(id)
	icone.custom_minimum_size = Vector2(32.0, 32.0)
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	linha.add_child(icone)
	var sumir := linha.create_tween()
	sumir.tween_interval(DURACAO_ITEM)
	sumir.tween_property(linha, "modulate:a", 0.0, 0.4)
	sumir.tween_callback(linha.queue_free)


# --- Aviso grande no centro ---

func _criar_aviso() -> void:
	_faixa_aviso = PanelContainer.new()
	_faixa_aviso.custom_minimum_size.x = 640.0
	_prender(_faixa_aviso, Control.PRESET_CENTER_TOP, 150)
	var coluna := Tela.coluna_em(_faixa_aviso, 0)
	_aviso_titulo = Tela.rotulo(coluna, "", "Titulo")
	_aviso_texto = Tela.rotulo(coluna, "", "")
	for r: Label in [_aviso_titulo, _aviso_texto]:
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_faixa_aviso.modulate.a = 0.0


## Avisos que chegam juntos (missão e suprema, por exemplo) esperam a vez.
func avisar(titulo: String, texto: String) -> void:
	_avisos.append([titulo, texto])
	if _tween_aviso == null or not _tween_aviso.is_running():
		_proximo_aviso()


## A faixa abre do meio para os lados, como uma janela do sistema do jogo.
func _proximo_aviso() -> void:
	if _avisos.is_empty():
		return
	var aviso: Array = _avisos.pop_front()
	_aviso_titulo.text = aviso[0]
	_aviso_texto.text = aviso[1]
	_faixa_aviso.reset_size()
	_faixa_aviso.pivot_offset_ratio = Vector2(0.5, 0.5)
	_tween_aviso = create_tween()
	_tween_aviso.tween_property(_faixa_aviso, "scale", Vector2.ONE, 0.22).from(Vector2(0.6, 0.04)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
	_tween_aviso.parallel().tween_property(_faixa_aviso, "modulate:a", 1.0, 0.1)
	_tween_aviso.tween_interval(DURACAO_AVISO)
	_tween_aviso.tween_property(_faixa_aviso, "modulate:a", 0.0, 0.2)
	_tween_aviso.tween_callback(_proximo_aviso)


# --- Chefe e nome da região, no alto ---

func _criar_topo() -> void:
	var topo := VBoxContainer.new()
	topo.add_theme_constant_override("separation", 18)
	_prender(topo, Control.PRESET_CENTER_TOP)
	_caixa_chefe = Tela.coluna_em(topo, 6)
	_caixa_chefe.visible = false
	_nome_chefe = Tela.rotulo(_caixa_chefe, "", "SoltoTitulo")
	_nome_chefe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_barra_chefe = Barra.criar(_cor("vida"), Vector2(760.0, 20.0), 0.0, true)
	_caixa_chefe.add_child(_barra_chefe)
	_caixa_regiao = Tela.coluna_em(topo, -4)
	_caixa_regiao.modulate.a = 0.0
	for tipo in ["SoltoTitulo", "SoltoTexto"]:
		Tela.rotulo(_caixa_regiao, "", tipo).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## `monstro` precisa de `vida`; sem `vida_maxima`, vale a vida do momento.
func mostrar_chefe(nome: String, monstro: Node) -> void:
	_chefe = monstro
	_placas.chefe = monstro
	_nome_chefe.text = nome
	var maxima: Variant = monstro.get("vida_maxima")
	_barra_chefe.max_value = maxima if maxima != null else monstro.vida
	_barra_chefe.value = monstro.vida
	_caixa_chefe.visible = true


func esconder_chefe() -> void:
	_chefe = null
	_placas.chefe = null
	_caixa_chefe.visible = false


func mostrar_regiao(local: String) -> void:
	var nome: Array = Conversa.TEXTOS.regioes.get(local, [])
	if nome.is_empty():
		return
	for i in 2:
		(_caixa_regiao.get_child(i) as Label).text = nome[i]
	if _tween_regiao:
		_tween_regiao.kill()
	_tween_regiao = create_tween()
	_tween_regiao.tween_property(_caixa_regiao, "modulate:a", 1.0, 0.3)
	_tween_regiao.tween_interval(DURACAO_REGIAO)
	_tween_regiao.tween_property(_caixa_regiao, "modulate:a", 0.0, 0.5)


## As teclas principais, para quem acabou de começar.
func mostrar_teclas() -> void:
	_teclas = Tela.teclas(_raiz, Conversa.TEXTOS.hud.teclas, "SoltoTexto")
	_raiz.remove_child(_teclas)
	_prender(_teclas, Control.PRESET_BOTTOM_LEFT)
	var sumir := _teclas.create_tween()
	sumir.tween_interval(DURACAO_TECLAS)
	sumir.tween_property(_teclas, "modulate:a", 0.0, 0.5)
	sumir.tween_callback(_teclas.queue_free)


func _process(delta: float) -> void:
	_luta.visible = not Jogo.tela_aberta # o painel da conversa passa por ali
	if is_instance_valid(_teclas):
		_teclas.visible = not Jogo.tela_aberta
	if _caixa_chefe.visible:
		if is_instance_valid(_chefe):
			_barra_chefe.value = _chefe.vida
		else:
			esconder_chefe()
	if _jogador == null or not is_instance_valid(_jogador):
		return
	_barra_vida.max_value = _jogador.vida_maxima
	_barra_vida.value = _jogador.vida
	_numero_vida.text = "%d/%d" % [_jogador.vida, _jogador.vida_maxima]
	_barra_folego.max_value = _jogador.folego.maximo
	_barra_folego.value = _jogador.folego.atual
	_barra_energia.max_value = _jogador.energia.maximo
	_barra_energia.value = _jogador.energia.atual
	_atualizar_nivel()
	_atualizar_luta()
	_ate_missao -= delta
	if _ate_missao <= 0.0:
		_ate_missao = INTERVALO_MISSAO
		_atualizar_missao()


func _atualizar_nivel() -> void:
	var p := Jogo.partida.progressao
	var falta := Progressao.xp_para_subir(p.nivel)
	_numero_nivel.text = str(p.nivel)
	_barra_xp.max_value = maxf(falta, 1.0)
	_barra_xp.value = p.xp if falta > 0 else 1
	var livres := Jogo.partida.pontos_atributo_livres()
	_pontos_livres.visible = livres > 0
	(_pontos_livres.get_child(0).get_child(1) as Label).text = Conversa.TEXTOS.hud.ponto_livre if livres == 1 else Conversa.TEXTOS.hud.pontos_livres % livres
	if p.nivel > _nivel:
		avisar(Conversa.TEXTOS.avisos.nivel % p.nivel, Conversa.TEXTOS.avisos.nivel_texto % int(Personagem.DADOS.pontos.por_nivel))
	_nivel = p.nivel
