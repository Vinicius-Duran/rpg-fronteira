class_name Progressao
extends RefCounted

var nivel: int = 1
var xp: int = 0

static func xp_para_subir(n: int) -> int:
	if n >= 10:
		return 0
	return 50 * n

static func vida_max(n: int) -> int:
	return 100 + 15 * (n - 1)

func ganhar(q: int) -> int:
	xp += q
	var subidos := 0
	while nivel < 10 and xp >= xp_para_subir(nivel):
		xp -= xp_para_subir(nivel)
		nivel += 1
		subidos += 1
	if nivel >= 10:
		xp = 0
	return subidos
