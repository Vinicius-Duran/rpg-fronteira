class_name Personagem
extends RefCounted

## Quem o jogador criou: nome, raça, classe, subclasse, origem, arma inicial e aparência, guardados em
## `Partida.personagem`. Vazio é o herói das partidas anteriores à criação: espada e nenhum ajuste.

const NOME_MAXIMO := 16

static var DADOS: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/classes.json"))


static func subclasse(p: Dictionary) -> Dictionary:
	return DADOS.classes.get(p.get("classe", ""), {}).get("subclasses", {}).get(p.get("subclasse", ""), {})


static func origem(p: Dictionary) -> Dictionary:
	return DADOS.origens.get(p.get("origem", ""), {})


## Armas com que esta subclasse pode começar, a mais natural primeiro.
static func armas(p: Dictionary) -> Array:
	return subclasse(p).get("armas", ["espada"])


## Chave de dados/classes.json "armas".
static func arma(p: Dictionary) -> String:
	return p.get("arma", armas(p)[0])


static func valido(p: Dictionary) -> bool:
	var nome := str(p.get("nome", "")).strip_edges()
	return nome != "" and nome.length() <= NOME_MAXIMO and not subclasse(p).is_empty() \
		and not origem(p).is_empty() and arma(p) in armas(p)


## Raça que não existe vale como humano: o personagem não se perde por isso.
static func raca(p: Dictionary) -> Dictionary:
	return DADOS.racas.get(p.get("raca"), DADOS.racas.humano)


## Multiplicadores de raça, classe, subclasse, origem e dos pontos gastos ({"forca": 3}). "sorte" é a
## chance de crítico e soma, em vez de multiplicar. O jogo usa `Partida.atributos()`.
static func atributos(p: Dictionary, pontos: Dictionary = {}) -> Dictionary:
	var total := {}
	for nome: String in DADOS.atributos:
		total[nome] = 0.0 if nome == "sorte" else 1.0
	for fonte: Dictionary in [raca(p), DADOS.classes.get(p.get("classe", ""), {}), subclasse(p), origem(p)]:
		_somar(total, fonte.get("efeito", {}))
	var gasto := {}
	for id: String in pontos:
		var efeito: Dictionary = DADOS.pontos.atributos[id].efeito
		for nome: String in efeito:
			# Quem não é o atributo da arma ajuda só um terço no dano.
			var parte := 1.0 / 3.0 if nome == "dano" and DADOS.atributo_da_arma[arma(p)] != id else 1.0
			gasto[nome] = gasto.get(nome, 0.0 if nome == "sorte" else 1.0) + float(efeito[nome]) * int(pontos[id]) * parte
	_somar(total, gasto)
	return total


static func _somar(total: Dictionary, efeito: Dictionary) -> void:
	for nome: String in efeito:
		if nome == "sorte":
			total[nome] += float(efeito[nome])
		else:
			total[nome] *= float(efeito[nome])
