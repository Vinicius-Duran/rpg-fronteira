class_name Inventario
extends RefCounted

## Ver spec "Loja": poções de vida vendidas até 5 carregadas.
const MAX_POCOES := 5

## Item que entrou de fato, para a tela avisar.
signal recebeu(id: String, q: int)

var ouro: int = 0
var espada: int = 1
var itens: Dictionary = {}
## Reforços do ferreiro: número da espada (texto, por causa do JSON) -> 0 a 3.
var reforcos: Dictionary = {}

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
	if add > 0:
		recebeu.emit(id, add)
	return add

## O que o monstro deixou: `tabela` é id -> chance de largar um.
func saquear(tabela: Dictionary, sorteio: Callable = randf) -> void:
	for id: String in tabela:
		if sorteio.call() < float(tabela[id]):
			adicionar(id, 1)

func reforco() -> int:
	return reforcos.get(str(espada), 0)

## Dano da espada na mão, já com os reforços. `dados` é dados/itens.json.
func dano_da_espada(dados: Dictionary) -> int:
	var total := int(dados.espadas[espada - 1].dano)
	for i in reforco():
		total += int(dados.reforcos[i].dano)
	return total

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
