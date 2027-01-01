class_name Loja
extends RefCounted

## Compra, venda e reforço contra a partida em jogo. Preços e nomes vêm de dados/itens.json.
## Cada operação tem um `motivo_*` com a chave do texto de recusa em dados/textos.json ("" se dá).

static var ITENS: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/itens.json"))


static func preco(id: String) -> int:
	return int(ITENS.pocao.preco) if id == "pocao" else int(ITENS.espadas[_numero(id) - 1].preco)


## As três armas à venda são sempre do tipo que o herói usa: mesmo preço e mesmo dano, outro modelo.
static func nome_da_arma(nivel: int) -> String:
	return ITENS.nomes_armas.get(Personagem.arma(Jogo.partida.personagem), ITENS.nomes_espadas)[nivel - 1]


static func icone_da_arma(nivel: int) -> String:
	return "%s_%d" % [Personagem.arma(Jogo.partida.personagem), nivel]


## `id` é "pocao" ou "espada_<número>": o número é o nível da arma do herói, seja ela qual for.
static func motivo_compra(id: String) -> String:
	var inv := Jogo.partida.inventario
	if id == "pocao":
		if inv.itens.get("pocao", 0) >= Inventario.MAX_POCOES:
			return "pocoes_cheias"
	elif _numero(id) <= inv.espada:
		return "ja_tem"
	return "" if inv.ouro >= preco(id) else "sem_ouro"


static func comprar(id: String) -> bool:
	if motivo_compra(id) != "":
		return false
	var inv := Jogo.partida.inventario
	inv.gastar(preco(id))
	if id == "pocao":
		inv.adicionar("pocao", 1)
	else:
		inv.espada = _numero(id)
	_concluir()
	return true


static func vender(id: String) -> bool:
	if not ITENS.venda.has(id) or not Jogo.partida.inventario.remover(id, 1):
		return false
	Jogo.partida.inventario.ouro += int(ITENS.venda[id])
	_concluir()
	return true


static func motivo_reforco() -> String:
	var inv := Jogo.partida.inventario
	if inv.reforco() >= ITENS.reforcos.size():
		return "reforco_maximo"
	var pede: Dictionary = ITENS.reforcos[inv.reforco()]
	for id: String in pede.itens:
		if inv.itens.get(id, 0) < int(pede.itens[id]):
			return "sem_material"
	return "" if inv.ouro >= int(pede.ouro) else "sem_ouro"


static func reforcar() -> bool:
	if motivo_reforco() != "":
		return false
	var inv := Jogo.partida.inventario
	var pede: Dictionary = ITENS.reforcos[inv.reforco()]
	inv.gastar(int(pede.ouro))
	for id: String in pede.itens:
		inv.remover(id, int(pede.itens[id]))
	inv.reforcos[str(inv.espada)] = inv.reforco() + 1
	_concluir()
	return true


static func _numero(id: String) -> int:
	return int(id.trim_prefix("espada_"))


static func _concluir() -> void:
	var jogador: Jogador = Engine.get_main_loop().get_first_node_in_group("jogador")
	if jogador:
		jogador._sincronizar_com_partida()
	Jogo.salvar()
