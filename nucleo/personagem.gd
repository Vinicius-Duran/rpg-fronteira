class_name Personagem
extends RefCounted

## Quem o jogador criou: nome, classe, subclasse, origem, arma inicial e aparência, guardados em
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


## Multiplicadores de classe, subclasse e origem. "sorte" é a chance de crítico e soma, em vez de multiplicar.
static func atributos(p: Dictionary) -> Dictionary:
	var total := {}
	for nome: String in DADOS.atributos:
		total[nome] = 0.0 if nome == "sorte" else 1.0
	for fonte: Dictionary in [DADOS.classes.get(p.get("classe", ""), {}), subclasse(p), origem(p)]:
		var efeito: Dictionary = fonte.get("efeito", {})
		for nome: String in efeito:
			if nome == "sorte":
				total[nome] += float(efeito[nome])
			else:
				total[nome] *= float(efeito[nome])
	return total
