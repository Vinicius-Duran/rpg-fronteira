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

func _ready() -> void:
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

	var habilidades := HBoxContainer.new()
	habilidades.add_theme_constant_override("separation", 8)
	raiz.add_child(habilidades)
	for i in NUMERO_CASAS_COMUNS:
		_casas.append(_criar_casa(habilidades, str(i + 1)))
	_casas.append(_criar_casa(habilidades, "R"))
	# Ancorado ao canto inferior direito (em vez de posição calculada uma vez, que ficava fora da
	# tela ao redimensionar a janela — code review do ciclo 0): acompanha o tamanho do viewport
	# sozinho, sem precisar esperar um quadro para conhecer o tamanho do contêiner.
	habilidades.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGEM))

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

func _process(_delta: float) -> void:
	if _jogador == null or not is_instance_valid(_jogador):
		return
	_barra_vida.max_value = _jogador.vida_maxima
	_barra_vida.value = _jogador.vida
	_barra_folego.max_value = _jogador.folego.maximo
	_barra_folego.value = _jogador.folego.atual
	_barra_energia.max_value = _jogador.energia.maximo
	_barra_energia.value = _jogador.energia.atual
	_atualizar_casas()

func _atualizar_casas() -> void:
	var habilidades: Array = _jogador.habilidades + [_jogador.suprema_equipada]
	for i in _casas.size():
		var habilidade: Habilidade = habilidades[i]
		var recarregando := habilidade != null and habilidade.restante > 0.0
		(_casas[i].get_child(0) as Label).text = str(ceili(habilidade.restante)) if recarregando else "1234R"[i]
		_casas[i].modulate.a = 0.45 if habilidade == null or recarregando else 1.0
