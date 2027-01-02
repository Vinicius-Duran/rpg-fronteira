class_name GoblinComum
extends Monstro
## Goblin e Bruto: só a aparência (modelos/criaturas, feitos por ferramentas/criaturas/goblins.py). Herda de
## Monstro, e não de Criatura, para lutar exatamente como sempre: nada aqui toca em tempo, giro ou alcance.

@export var variantes: Array[PackedScene] = []
@export var cor_olhos: Array[Color] = [] # na ordem das variantes
@export var tamanho := 1.0
@export var variacao_tamanho := 0.0
@export var passada := 2.98 # metros por segundo que Running_A cobre com tamanho 1

static var _proxima := randi() # em sequência: num grupo, ninguém sai igual ao vizinho

var variante := -1


func _ready() -> void:
	if variante < 0:
		variante = _proxima % variantes.size()
		_proxima += 1
	_visual = variantes[variante].instantiate()
	_visual.name = nome_no_visual
	_visual.scale = Vector3.ONE * tamanho
	add_child(_visual)
	_anim = _visual.get_node("AnimationPlayer")
	super()


func _montar_aparencia() -> void:
	_anim.playback_default_blend_time = 0.1
	var olhos := AparenciaGoblin.luminoso(cor_olhos[variante], 1.5)
	# Meio tom a mais ou a menos de cor, para dois da mesma variante ainda diferirem.
	var tom := Vector4(randf_range(0.92, 1.08), randf_range(0.94, 1.06), randf_range(0.90, 1.06), 1.0)
	for malha: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		Aparencia.aplicar(malha)
		(malha.get_active_material(0) as ShaderMaterial).set_shader_parameter("tom", tom)
		malha.set_surface_override_material(1, olhos)
	_visual.scale *= randf_range(1.0 - variacao_tamanho, 1.0 + variacao_tamanho)


## A passada acompanha o chão; os golpes seguem no ritmo de sempre.
func _tocar_animacao(nome: StringName, loop: bool = false) -> void:
	super(nome, loop)
	if _anim.current_animation != nome:
		return
	var ritmo := clampf(Vector2(velocity.x, velocity.z).length() / (passada * tamanho), 0.5, 1.9) if nome == &"Running_A" else 1.0
	if _tempo_congelado > 0.0:
		_velocidade_anim_salva = ritmo
	else:
		_anim.speed_scale = ritmo
