class_name Combate
extends RefCounted

static func dano(base: int, nivel: int, mult: float) -> int:
	var escalado := roundi(base * (1.0 + 0.05 * (nivel - 1)))
	return roundi(escalado * mult)
