class_name HUD
extends CanvasLayer

## HUD simples: vida, fôlego, energia e as 5 casas (4 habilidades + suprema). Casa sem habilidade
## fica apagada; em recarga, mostra os segundos que faltam. Fonte padrão do Godot (sem serifa).

const COR_VIDA := Color(0.85, 0.2, 0.25)
const COR_FOLEGO := Color(0.25, 0.75, 0.35)
const COR_ENERGIA := Color(0.25, 0.55, 0.9)
const NUMERO_CASAS_COMUNS := 4
const MARGEM := 24.0
const DURACAO_AVISO_DANO := 0.45
const DURACAO_AVISO := 3.5
const DURACAO_ITEM := 2.5
const INTERVALO_MISSAO := 0.25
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
var _barra_vida: ProgressBar
var _barra_folego: ProgressBar
var _barra_energia: ProgressBar
var _casas: Array[PanelContainer] = []
var _aviso_dano: ShaderMaterial
var _tween_dano: Tween
var _interacao := Interacao.new()
var _habilidades := HBoxContainer.new()
var _missao_nome := Label.new()
var _missao_objetivo := Label.new()
var _missao_avisada: int = -1
var _ate_missao: float = 0.0
var _itens := VBoxContainer.new()
var _caixa_aviso := VBoxContainer.new()
var _aviso_titulo := Label.new()
var _aviso_texto := Label.new()
var _avisos: Array = []
var _tween_aviso: Tween
var _caixa_chefe := VBoxContainer.new()
var _nome_chefe := Label.new()
var _barra_chefe: ProgressBar
var _chefe: Node = null

func _ready() -> void:
	add_to_group("hud")
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(raiz)
	_criar_aviso_dano(raiz)

	var recursos := VBoxContainer.new()
	recursos.position = Vector2(MARGEM, MARGEM)
	recursos.add_theme_constant_override("separation", 4)
	raiz.add_child(recursos)
	_barra_vida = _criar_barra(recursos, "Vida", COR_VIDA)
	_barra_folego = _criar_barra(recursos, "Fôlego", COR_FOLEGO)
	_barra_energia = _criar_barra(recursos, "Energia", COR_ENERGIA)

	var habilidades := _habilidades
	habilidades.add_theme_constant_override("separation", 8)
	raiz.add_child(habilidades)
	for i in NUMERO_CASAS_COMUNS:
		_casas.append(_criar_casa(habilidades, str(i + 1)))
	_casas.append(_criar_casa(habilidades, "R"))
	# Ancorado ao canto inferior direito (em vez de posição calculada uma vez, que ficava fora da
	# tela ao redimensionar a janela — code review do ciclo 0): acompanha o tamanho do viewport
	# sozinho, sem precisar esperar um quadro para conhecer o tamanho do contêiner.
	habilidades.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGEM))
	_criar_missao(raiz)
	_criar_chefe(raiz)
	_criar_aviso(raiz)
	raiz.add_child(_interacao)

func _criar_barra(pai: Control, rotulo: String, cor: Color) -> ProgressBar:
	var texto := Label.new()
	texto.text = rotulo
	texto.add_theme_font_size_override("font_size", 12)
	pai.add_child(texto)
	var barra := ProgressBar.new()
	barra.custom_minimum_size = Vector2(240, 16)
	barra.max_value = 100.0
	barra.value = 100.0
	barra.show_percentage = false
	barra.modulate = cor
	pai.add_child(barra)
	return barra

func _criar_casa(pai: Control, rotulo: String) -> PanelContainer:
	var casa := PanelContainer.new()
	casa.custom_minimum_size = Vector2(48, 48)
	var texto := Label.new()
	texto.text = rotulo
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	casa.add_child(texto)
	pai.add_child(casa)
	return casa

func vincular(jogador: Jogador) -> void:
	_jogador = jogador
	jogador.vida_mudou.connect(_ao_mudar_vida)
	_interacao.jogador = jogador
	Jogo.partida.inventario.recebeu.connect(_mostrar_item)
	_atualizar_missao()
	jogador.vida_gasta.connect(_ao_gastar_vida)

func _criar_aviso_dano(pai: Control) -> void:
	_aviso_dano = ShaderMaterial.new()
	_aviso_dano.shader = Shader.new()
	_aviso_dano.shader.code = SHADER_AVISO_DANO
	_aviso_dano.set_shader_parameter("forca", 0.0)
	var tela := ColorRect.new()
	tela.material = _aviso_dano
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(tela)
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

# --- Missão atual ---

func _criar_missao(pai: Control) -> void:
	var caixa := VBoxContainer.new()
	pai.add_child(caixa)
	_preparar(_missao_nome, caixa, 20, HORIZONTAL_ALIGNMENT_RIGHT)
	_preparar(_missao_objetivo, caixa, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	_itens.add_theme_constant_override("separation", 2)
	caixa.add_child(_itens)
	caixa.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	caixa.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGEM))

## Texto solto sobre o mundo: contorno escuro para ler em cima de céu claro.
func _preparar(rotulo: Label, pai: Control, tamanho: int, alinhamento: HorizontalAlignment) -> void:
	rotulo.horizontal_alignment = alinhamento
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.09))
	rotulo.add_theme_constant_override("outline_size", 6)
	pai.add_child(rotulo)

## Uma missão pode ficar pronta por abate, por grupo vencido ou por achado: em vez de escutar cada
## um, confere os feitos algumas vezes por segundo. Avisa uma vez por missão.
func _atualizar_missao() -> void:
	var partida := Jogo.partida
	var missao := partida.missoes.atual()
	_missao_nome.text = missao.get("nome", "")
	if missao.is_empty():
		_missao_objetivo.text = ""
		return
	var textos: Dictionary = Conversa.TEXTOS.rastreador
	if not partida.missoes.pronta(partida.feitos):
		_missao_objetivo.text = textos.andamento % [missao.objetivo, partida.missoes.progresso(partida.feitos), missao.quantidade]
		return
	_missao_objetivo.text = textos.pronta
	if _missao_avisada != partida.missoes.indice:
		_missao_avisada = partida.missoes.indice
		avisar(Conversa.TEXTOS.avisos.missao_pronta, missao.nome)

func _mostrar_item(id: String, q: int) -> void:
	var linha := Label.new()
	_preparar(linha, _itens, 16, HORIZONTAL_ALIGNMENT_RIGHT)
	linha.text = Conversa.TEXTOS.avisos.item % [q, Loja.ITENS.nomes.get(id, id)]
	var sumir := linha.create_tween()
	sumir.tween_interval(DURACAO_ITEM)
	sumir.tween_property(linha, "modulate:a", 0.0, 0.4)
	sumir.tween_callback(linha.queue_free)

# --- Aviso grande no centro ---

func _criar_aviso(pai: Control) -> void:
	pai.add_child(_caixa_aviso)
	_preparar(_aviso_titulo, _caixa_aviso, 48, HORIZONTAL_ALIGNMENT_CENTER)
	_preparar(_aviso_texto, _caixa_aviso, 22, HORIZONTAL_ALIGNMENT_CENTER)
	_caixa_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caixa_aviso.modulate.a = 0.0
	_caixa_aviso.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caixa_aviso.anchor_top = 0.22

## Avisos que chegam juntos (missão e suprema, por exemplo) esperam a vez.
func avisar(titulo: String, texto: String) -> void:
	_avisos.append([titulo, texto])
	if _tween_aviso == null or not _tween_aviso.is_running():
		_proximo_aviso()

func _proximo_aviso() -> void:
	if _avisos.is_empty():
		return
	var aviso: Array = _avisos.pop_front()
	_aviso_titulo.text = aviso[0]
	_aviso_texto.text = aviso[1]
	_tween_aviso = create_tween()
	_tween_aviso.tween_property(_caixa_aviso, "modulate:a", 1.0, 0.25)
	_tween_aviso.tween_interval(DURACAO_AVISO)
	_tween_aviso.tween_property(_caixa_aviso, "modulate:a", 0.0, 0.4)
	_tween_aviso.tween_callback(_proximo_aviso)

# --- Chefe ---

func _criar_chefe(pai: Control) -> void:
	pai.add_child(_caixa_chefe)
	_caixa_chefe.visible = false
	_preparar(_nome_chefe, _caixa_chefe, 24, HORIZONTAL_ALIGNMENT_CENTER)
	_barra_chefe = ProgressBar.new()
	_barra_chefe.custom_minimum_size = Vector2(480, 18)
	_barra_chefe.show_percentage = false
	_barra_chefe.modulate = COR_VIDA
	_caixa_chefe.add_child(_barra_chefe)
	_caixa_chefe.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_caixa_chefe.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, int(MARGEM))

## `monstro` precisa de `vida`; sem `vida_maxima`, vale a vida do momento.
func mostrar_chefe(nome: String, monstro: Node) -> void:
	_chefe = monstro
	_nome_chefe.text = nome
	var maxima: Variant = monstro.get("vida_maxima")
	_barra_chefe.max_value = maxima if maxima != null else monstro.vida
	_barra_chefe.value = monstro.vida
	_caixa_chefe.visible = true

func esconder_chefe() -> void:
	_chefe = null
	_caixa_chefe.visible = false

func _process(delta: float) -> void:
	_habilidades.visible = not Jogo.tela_aberta # o painel da conversa passa por ali
	if _caixa_chefe.visible:
		if is_instance_valid(_chefe):
			_barra_chefe.value = _chefe.vida
		else:
			esconder_chefe()
	if _jogador == null or not is_instance_valid(_jogador):
		return
	_barra_vida.max_value = _jogador.vida_maxima
	_barra_vida.value = _jogador.vida
	_barra_folego.max_value = _jogador.folego.maximo
	_barra_folego.value = _jogador.folego.atual
	_barra_energia.max_value = _jogador.energia.maximo
	_barra_energia.value = _jogador.energia.atual
	_ate_missao -= delta
	if _ate_missao <= 0.0:
		_ate_missao = INTERVALO_MISSAO
		_atualizar_missao()
	_atualizar_casas()

func _atualizar_casas() -> void:
	var habilidades: Array = _jogador.habilidades + [_jogador.suprema_equipada]
	for i in _casas.size():
		var habilidade: Habilidade = habilidades[i]
		var recarregando := habilidade != null and habilidade.restante > 0.0
		(_casas[i].get_child(0) as Label).text = str(ceili(habilidade.restante)) if recarregando else "1234R"[i]
		_casas[i].modulate.a = 0.45 if habilidade == null or recarregando else 1.0
