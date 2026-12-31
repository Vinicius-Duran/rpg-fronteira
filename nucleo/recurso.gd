class_name Recurso
extends RefCounted

var maximo: float
var por_segundo: float
var atual: float

func _init(p_maximo: float, p_por_segundo: float) -> void:
	maximo = p_maximo
	por_segundo = p_por_segundo
	atual = p_maximo

func gastar(q: float) -> bool:
	if atual < q:
		return false
	atual -= q
	return true

func repor(q: float) -> void:
	atual = min(atual + q, maximo)

func avancar(delta: float) -> void:
	atual = min(atual + por_segundo * delta, maximo)
