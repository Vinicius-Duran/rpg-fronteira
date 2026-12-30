class_name RespiracaoAgua
extends Habilidade

const DURACAO_ENTRE_CORTES := 0.15
const ANIMACOES_CORTE := ["Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C"]

var _jogador: Jogador
var _cortes_restantes: int = 0
var _tempo_proximo_corte: float = 0.0
var _indice_corte: int = 0

func _process(delta: float) -> void:
	super._process(delta)
	if _cortes_restantes <= 0:
		return
	if _jogador.estado != "usando":
		# O jogador saiu de "usando" por conta própria (ferido ou derrubado no meio da sequência —
		# ver code review do ciclo 0, achado 3): interrompe sem tocar mais cortes nem no estado.
		# Forçar "livre" aqui ressuscitava quem tinha morrido no meio da Água.
		_cortes_restantes = 0
		return
	_tempo_proximo_corte -= delta
	if _tempo_proximo_corte <= 0.0:
		_cortar()

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_cortes_restantes = int(_definicao.get("golpes", 3))
	_tempo_proximo_corte = 0.0
	_indice_corte = 0
	jogador.estado = "usando"

func _cortar() -> void:
	var alcance: float = float(_definicao.get("alcance", 3.0))
	var arco := deg_to_rad(float(_definicao.get("arco_graus", 180.0)))
	var mult: float = float(_definicao.get("multiplicador", 1.2))
	_jogador.tocar_animacao_de_golpe(ANIMACOES_CORTE[_indice_corte % ANIMACOES_CORTE.size()])
	_indice_corte += 1
	for monstro in _jogador.get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto":
			continue
		if _jogador.global_position.distance_to(monstro.global_position) > alcance:
			continue
		if not _jogador.no_arco_frontal(monstro.global_position, arco):
			continue
		var dano := Combate.dano(_jogador.dano_base, _jogador.nivel, mult)
		monstro.receber_golpe(dano, _jogador, false)
		monstro.flash()
		NumeroDano.mostrar(get_tree().root, monstro.global_position, dano)
	_efeito_visual()
	_cortes_restantes -= 1
	_tempo_proximo_corte = DURACAO_ENTRE_CORTES
	if _cortes_restantes <= 0 and _jogador.estado == "usando":
		_jogador.estado = "livre"

## Fita azul e branca com espuma, soldada na mesma mão que segura a espada (ver
## `jogador.gd:anexar_na_mao`) — assim ela segue a lâmina de verdade durante o golpe tocado em
## `_cortar()`, em vez de ser desenhada em arco fixo no mundo (ver code review do ciclo 0,
## achado 4). Construída por código (sem asset novo), como as demais instruções pedem.
func _efeito_visual() -> void:
	var fita := MeshInstance3D.new()
	fita.mesh = _malha_fita()
	fita.material_override = _material_fita()
	_jogador.anexar_na_mao(fita)
	var tween := fita.create_tween()
	tween.tween_property(fita, "transparency", 1.0, DURACAO_ENTRE_CORTES).from(0.0)
	tween.tween_callback(fita.queue_free)

## Leque curto alinhado ao eixo local da lâmina (a espada estende por +X a partir da palma — ver
## `jogador.gd:_equipar_espada`): cor alterna entre branco e azul-claro ao longo do comprimento,
## com espuma, e o alfa cai da borda junto à mão (opaca) para a ponta (transparente). Por estar
## soldada ao mesmo osso da espada, varre no mundo o mesmo arco real que a lâmina percorre durante
## a animação do golpe.
func _malha_fita() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segmentos := 10
	var comprimento := 0.85
	var largura := 0.22
	for i in range(segmentos + 1):
		var t := float(i) / float(segmentos)
		var espuma := 0.35 if i % 3 == 0 else 0.0
		var x := t * comprimento
		var meia_largura := largura * (1.0 - t)
		st.set_color(Color(0.3, 0.6, 1.0, 0.0))
		st.add_vertex(Vector3(x, -meia_largura, 0.0))
		st.set_color(Color(0.65 + espuma, 0.85 + espuma, 1.0, 0.85))
		st.add_vertex(Vector3(x, meia_largura * 0.4, 0.0))
	return st.commit()

func _material_fita() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	# Mistura normal (não BLEND_MODE_ADD): o aditivo somava para branco sobre o chão claro da
	# arena e o azul ficava imperceptível (code review do ciclo 0, achado 4).
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
