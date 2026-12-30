extends Node3D
## Malha de navegação simples cobrindo o chão plano da arena, para o `NavigationAgent3D` dos
## monstros perseguirem o jogador. O chão é um único quadrado sem obstáculos, então um único
## polígono retangular já basta — não precisa da ferramenta de bake do editor.

const CENA_GOBLIN := preload("res://atores/monstro.tscn")

@onready var _hud: HUD = $HUD

func _ready() -> void:
	var regiao := NavigationRegion3D.new()
	var malha := NavigationMesh.new()
	var limite := 9.5
	malha.vertices = PackedVector3Array([
		Vector3(-limite, 0.0, -limite), Vector3(limite, 0.0, -limite),
		Vector3(limite, 0.0, limite), Vector3(-limite, 0.0, limite),
	])
	malha.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	regiao.navigation_mesh = malha
	add_child(regiao)
	_hud.vincular(get_tree().get_first_node_in_group("jogador"))
	# Só quando a arena é a cena de verdade em jogo (run/main_scene, ou o jogo exportado) — nunca
	# quando um teste instancia a cena na mão (ver testes/test_golpes.gd, test_jogador.gd,
	# test_habilidades.gd): um goblin extra perseguindo o jogador sem ninguém chamar `paralisar()`
	# contaminaria as medições de dano, energia e tempo deles.
	if get_tree().current_scene == self:
		var goblin_inicial := get_tree().get_first_node_in_group("monstros") as Monstro
		if goblin_inicial:
			goblin_inicial.morreu.connect(_chamar_tres_goblins)

## "Arena com 1 goblin, depois 3" (Step 4) — leitura adotada: começa com o Goblin de `arena.tscn`
## (1,5 m do jogador); vencido ele, entram os três. Nunca colados no jogador (ver code review do
## ciclo 0, achado 6: nascer a 1,5 m de 3 goblins matava quem ficasse parado em 4,5 s): a 8 m,
## espalhados em três direções, cada um gasta pelo menos ~1,9 s perseguindo mais os 0,5 s de
## preparação antes de poder acertar — tempo de sobra para reagir.
func _chamar_tres_goblins(_goblin_morto: Monstro) -> void:
	var jogador := get_tree().get_first_node_in_group("jogador") as Node3D
	if jogador == null or not is_instance_valid(jogador):
		return
	for angulo_graus in [180.0, 135.0, 225.0]:
		var angulo := deg_to_rad(angulo_graus)
		var goblin: Monstro = CENA_GOBLIN.instantiate()
		add_child(goblin)
		var posicao := jogador.global_position + Vector3(sin(angulo), 0.0, cos(angulo)) * 8.0
		posicao.x = clampf(posicao.x, -9.0, 9.0)
		posicao.z = clampf(posicao.z, -9.0, 9.0)
		goblin.global_position = posicao

func _unhandled_input(event: InputEvent) -> void:
	# F5 recomeça a arena (Tarefa 4, Step 4). Tecla fixa, fora do mapa de ações do jogo: é um
	# atalho de teste desta arena de demonstração, não uma ação formal como leve/esquiva/mira.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		get_tree().reload_current_scene()
