class_name MaoFechada
extends SkeletonModifier3D
## Fecha os dedos de uma mão em volta do que ela segura: nem toda animação foi feita com arma.

var _arma: Espada
var _dedos: Dictionary = {} # osso -> giro com o punho fechado

## `lado` é "L" ou "R", como nos ossos do herói. Sem a arma à vista, a mão se abre.
func _init(lado: String, arma: Espada) -> void:
	_arma = arma
	var guarda: Animation = (load("res://modelos/animacoes/heroi.res") as AnimationLibrary).get_animation("Guarda")
	for i in guarda.get_track_count():
		var osso := guarda.track_get_path(i).get_concatenated_subnames()
		if osso.begins_with("J_Bip_%s_" % lado) and osso.right(1).is_valid_int():
			_dedos[osso] = guarda.rotation_track_interpolate(i, 0.0)

func _process_modification_with_delta(_delta: float) -> void:
	if not _arma.is_visible_in_tree():
		return
	var esqueleto := get_skeleton()
	for osso: String in _dedos:
		esqueleto.set_bone_pose_rotation(esqueleto.find_bone(osso), _dedos[osso])
