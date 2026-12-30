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
		_adicionar_goblins_extras()

func _adicionar_goblins_extras() -> void:
	# Perto do Goblin original (1.5, 0, 5) e dentro do arco frontal de quem acabou de entrar na
	# arena: dá pra sentir a Respiração da Água acertando vários logo de cara, sem perseguição.
	for posicao in [Vector3(1.5, 0.0, 6.5), Vector3(-1.5, 0.0, 6.0)]:
		var goblin: Monstro = CENA_GOBLIN.instantiate()
		add_child(goblin)
		goblin.global_position = posicao

func _unhandled_input(event: InputEvent) -> void:
	# F5 recomeça a arena (Tarefa 4, Step 4). Tecla fixa, fora do mapa de ações do jogo: é um
	# atalho de teste desta arena de demonstração, não uma ação formal como leve/esquiva/mira.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		get_tree().reload_current_scene()
