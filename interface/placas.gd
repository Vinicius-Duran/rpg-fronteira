class_name Placas
extends Control
## Nome e barra de vida em cima de cada inimigo desperto, e os colchetes em volta de quem está na mira.

const ALCANCE := 24.0
const LARGURA := 132.0
const ALTURA_BARRA := 9.0
const FOLGA := 0.45 # acima da cabeça, em metros

var jogador: Jogador
var chefe: Node = null # já tem a barra grande


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## Quem merece placa: vivo, perto, e já na briga (desperto, ferido ou na mira). O rei no trono ainda não
## luta; Lycaon nunca perde vida, e a placa o denunciaria debaixo do chão.
func mostra(monstro: Monstro) -> bool:
	if monstro == chefe or monstro is Lycaon or monstro.estado in ["morto", "trono"] or monstro.global_position.distance_to(jogador.global_position) > ALCANCE:
		return false
	return monstro.estado != "parado" or monstro.vida < float(monstro._dados.vida) or monstro == jogador.alvo


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(jogador):
		return
	for monstro: Monstro in get_tree().get_nodes_in_group("monstros"):
		var com_placa := mostra(monstro)
		var na_mira: bool = monstro == jogador.alvo and monstro.estado != "morto"
		if not com_placa and not na_mira:
			continue
		var topo := monstro.global_position + Vector3.UP * monstro.altura()
		if camera.is_position_behind(topo):
			continue
		if com_placa:
			_placa(camera.unproject_position(topo + Vector3.UP * FOLGA), monstro)
		if na_mira:
			_mira(camera.unproject_position(topo), camera.unproject_position(monstro.global_position))


func _placa(onde: Vector2, monstro: Monstro) -> void:
	var fonte := get_theme_font("font", "Rotulo")
	var nome: String = monstro._dados.nome
	var canto := Vector2(onde.x - LARGURA / 2.0, onde.y - ALTURA_BARRA)
	var texto := canto + Vector2(0.0, -8.0)
	draw_string_outline(fonte, texto, nome, HORIZONTAL_ALIGNMENT_CENTER, LARGURA, 18, 7, get_theme_color("tinta", "Cores"))
	draw_string(fonte, texto, nome, HORIZONTAL_ALIGNMENT_CENTER, LARGURA, 18, get_theme_color("texto", "Cores"))
	# Retângulo inclinado pela transformação: StyleBoxFlat e polígono criam uma malha nova a cada chamada.
	var altura := Vector2(0.0, ALTURA_BARRA / 2.0)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-Barra.INCLINACAO, 1.0), canto + altura))
	draw_rect(Rect2(-altura, Vector2(LARGURA, ALTURA_BARRA)).grow(2.0), Color(get_theme_color("tinta", "Cores"), 0.85))
	var parte := clampf(monstro.vida / float(monstro._dados.vida), 0.0, 1.0)
	draw_rect(Rect2(-altura, Vector2(LARGURA * parte, ALTURA_BARRA)), get_theme_color("vida", "Cores"))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _mira(topo: Vector2, base: Vector2) -> void:
	var lado := maxf(topo.distance_to(base), 56.0) * 1.12
	var r := Rect2((topo + base) / 2.0 - Vector2.ONE * lado / 2.0, Vector2.ONE * lado)
	var braco := lado * 0.18
	var holo := get_theme_color("holo", "Cores")
	for canto: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var p := r.position + r.size * canto
		var para_dentro := Vector2.ONE - canto * 2.0
		for ponta: Vector2 in [Vector2(braco * para_dentro.x, 0.0), Vector2(0.0, braco * para_dentro.y)]:
			draw_rect(Rect2(p, ponta).abs().grow(1.5), holo)
