class_name Arvore
extends RefCounted

## Dicionário completo de dados/habilidades.json ("comuns" e "supremas") — ver "Global
## Constraints": números de balanceamento vêm de dados/, nunca do código.
var defs: Dictionary
var compradas: Array = []

func _init(p_defs: Dictionary) -> void:
	defs = p_defs

func gastos() -> int:
	var total := 0
	for id in compradas:
		total += int(defs.comuns[id].custo)
	return total

## Cada nível dá 1 ponto (spec "Valores iniciais"): 9 no nível 10.
func pontos_livres(nivel: int) -> int:
	return (nivel - 1) - gastos()

func comprar(id: String, nivel: int) -> bool:
	if id in compradas:
		return false
	if not defs.comuns.has(id):
		return false
	var def: Dictionary = defs.comuns[id]
	if gastos() < int(def.exige):
		return false
	if int(def.custo) > pontos_livres(nivel):
		return false
	compradas.append(id)
	return true

func devolver() -> void:
	compradas.clear()

## Supremas nunca se compram: liberam sozinhas quando o feito exigido existir em `f`.
func supremas_liberadas(f: Feitos) -> Array:
	var liberadas: Array = []
	for id in defs.supremas:
		var feito: Array = defs.supremas[id].feito
		if f.contar(feito[0], feito[1]) > 0:
			liberadas.append(id)
	return liberadas
