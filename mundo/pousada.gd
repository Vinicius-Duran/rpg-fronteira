class_name Pousada
extends RefCounted

## Cama da taberna. O chefe renasce sozinho quando vê o relógio saltar (ver mundo/encontro_chefe.gd).

## `periodo` é "manha" ou "noite".
static func dormir(periodo: String) -> void:
	Jogo.partida.relogio.dormir_ate(periodo)
	var jogador: Jogador = Engine.get_main_loop().get_first_node_in_group("jogador")
	if jogador:
		jogador.curar_completamente()
		var mundo := jogador.get_tree().get_first_node_in_group("mundo") as Regiao
		var local := mundo.local_de(jogador.global_position) if mundo else ""
		if mundo and mundo.eh_cidade(local):
			Jogo.partida.dormiu = {"regiao": mundo.id, "cidade": local}
	Jogo.partida.encerrados = {}
	Jogo.salvar()


static func pagar_e_dormir(periodo: String) -> bool:
	if not Jogo.partida.inventario.gastar(int(Loja.ITENS.pousada.noite)):
		return false
	dormir(periodo)
	return true


## Chave do texto de recusa, ou "" se devolveu.
static func devolver_pontos() -> String:
	if Jogo.partida.arvore.compradas.is_empty() and Jogo.partida.pontos.is_empty():
		return "sem_pontos"
	if not Jogo.partida.devolver_pontos(int(Loja.ITENS.pousada.devolver_pontos)):
		return "sem_ouro"
	var jogador: Jogador = Engine.get_main_loop().get_first_node_in_group("jogador")
	if jogador:
		jogador.reequipar()
		jogador.atualizar_atributos()
	Jogo.salvar()
	return ""
