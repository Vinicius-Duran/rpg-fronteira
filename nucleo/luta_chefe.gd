class_name LutaChefe
extends RefCounted

var _em_luta: bool = false
var _pocao_durante: bool = false

func iniciar() -> void:
	_em_luta = true
	_pocao_durante = false

func pocao_usada() -> void:
	_pocao_durante = true

func abandonar() -> void:
	_em_luta = false

## Tipos de feito a registrar. Chamar fora de uma luta em andamento (nunca iniciada, ou já
## abandonada) não registra nada.
func vencer() -> Array:
	if not _em_luta:
		return []
	_em_luta = false
	var feitos := ["matou"]
	if not _pocao_durante:
		feitos.append("venceu_sem_pocao")
	return feitos
