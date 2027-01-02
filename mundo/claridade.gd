class_name Claridade
extends Node3D
## O que se vê no fim do túnel: a mata da outra região em camadas, na luz dela, a névoa que entra e a poeira no ar.
## É pintura: a outra região não está carregada. De dia é sol, de noite é luar com vaga-lumes.
## +Z olha para quem chega; a origem fica no chão da saída.

const LUAR := Color(0.42, 0.60, 1.0)
const MATA_NOITE := Color(0.05, 0.10, 0.20)

## Luz e folhagem do outro lado, de dia.
@export var sol := Color(0.74, 0.92, 0.96)
@export var mata := Color(0.10, 0.30, 0.24)

var _noite: float = -1.0

@onready var _luz: OmniLight3D = $Luz
@onready var _vista: ShaderMaterial = $Vista.material_override.duplicate()
@onready var _bruma: ShaderMaterial = $Brumas.get_child(0).material_override.duplicate()
@onready var _poeira: StandardMaterial3D = $Poeira.material_override.duplicate()


func _ready() -> void:
	$Vista.material_override = _vista
	$Poeira.material_override = _poeira
	for no: MeshInstance3D in $Brumas.get_children():
		no.material_override = _bruma
	_process(0.0)


func _process(_delta: float) -> void:
	var ceu := get_tree().get_first_node_in_group("ceu") as Ceu
	var noite := ceu._fator_noite(Jogo.partida.relogio.segundos) if ceu and Jogo.partida else 0.0
	if absf(noite - _noite) < 0.004:
		return
	_noite = noite
	var luz := sol.lerp(LUAR, noite)
	_vista.set_shader_parameter("sol", luz)
	_vista.set_shader_parameter("mata", mata.lerp(MATA_NOITE, noite))
	_vista.set_shader_parameter("noite", noite)
	_bruma.set_shader_parameter("cor", luz)
	_bruma.set_shader_parameter("forca", lerpf(0.20, 0.17, noite))
	_poeira.albedo_color = Color(luz, 0.8)
	_luz.light_color = luz
	_luz.light_energy = lerpf(3.2, 2.2, noite)
