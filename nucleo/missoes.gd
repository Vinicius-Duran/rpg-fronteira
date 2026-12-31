class_name Missoes
extends RefCounted

## Dicionário completo de dados/missoes.json, em sequência.
var _defs: Array
var indice: int = 0

func _init(defs: Array) -> void:
	_defs = defs

func atual() -> Dictionary:
	if indice >= _defs.size():
		return {}
	return _defs[indice]

## Conta tudo que já foi feito, mesmo antes de a missão estar em andamento — achar a carroça
## cedo não trava a sequência.
func pronta(f: Feitos) -> bool:
	var m := atual()
	if m.is_empty():
		return false
	return progresso(f) >= int(m.quantidade)

## Quanto da missão atual já foi feito, sem passar do pedido.
func progresso(f: Feitos) -> int:
	var m := atual()
	return 0 if m.is_empty() else mini(f.contar(m.feito[0], m.feito[1]), int(m.quantidade))

func entregar(f: Feitos) -> Dictionary:
	if not pronta(f):
		return {}
	var m := atual()
	indice += 1
	return m
