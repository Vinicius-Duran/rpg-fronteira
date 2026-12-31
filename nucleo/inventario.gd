class_name Inventario
extends RefCounted

## Ver spec "Loja": poções de vida vendidas até 5 carregadas.
const MAX_POCOES := 5

var ouro: int = 0
var espada: int = 1
var itens: Dictionary = {}

## Devolve quanto foi de fato adicionado — menos que `q` quando um limite (como o de poções)
## corta a quantia.
func adicionar(id: String, q: int) -> int:
	if q <= 0:
		return 0
	var atual: int = itens.get(id, 0)
	var add := q
	if id == "pocao":
		add = clampi(q, 0, MAX_POCOES - atual)
	itens[id] = atual + add
	return add

func remover(id: String, q: int) -> bool:
	if q <= 0 or itens.get(id, 0) < q:
		return false
	itens[id] -= q
	return true

func gastar(q: int) -> bool:
	if q <= 0 or ouro < q:
		return false
	ouro -= q
	return true

func penalidade_derrota() -> void:
	ouro = roundi(ouro * 0.9)
