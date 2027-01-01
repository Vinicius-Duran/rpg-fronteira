class_name Partida
extends RefCounted

const NUMERO_CASAS := 4
## Do portão para fora: só se chega a um passando pelos anteriores.
const LOCAIS := ["firstia", "campos", "borda", "fundo", "clareira"]

var progressao: Progressao = Progressao.new()
var arvore: Arvore
var feitos: Feitos = Feitos.new()
var inventario: Inventario = Inventario.new()
var missoes: Missoes
var relogio: Relogio = Relogio.new()
var equipadas: Array = ["", "", "", ""]
var suprema: String = ""
## Ver nucleo/personagem.gd. Vazio nas partidas anteriores à criação de personagem.
var personagem: Dictionary = {}
## Regiões e cidades já visitadas, para o mapa do mundo.
var descobertos: Array = []

func _init(habilidades: Dictionary, missoes_defs: Array) -> void:
	arvore = Arvore.new(habilidades)
	missoes = Missoes.new(missoes_defs)

## Cada habilidade só ocupa uma casa por vez: equipar numa casa nova tira das demais, em vez de
## duplicar (ver testes/test_partida.gd::test_equipar).
func equipar(casa: int, id: String) -> bool:
	if casa < 0 or casa >= NUMERO_CASAS:
		return false
	if id != "" and not id in arvore.compradas:
		return false
	if id != "":
		for i in NUMERO_CASAS:
			if equipadas[i] == id:
				equipadas[i] = ""
	equipadas[casa] = id
	return true

func equipar_suprema(id: String) -> bool:
	if id != "" and not id in arvore.supremas_liberadas(feitos):
		return false
	suprema = id
	return true

func devolver_pontos(preco: int) -> bool:
	if not inventario.gastar(preco):
		return false
	arvore.devolver()
	equipadas = ["", "", "", ""]
	return true

func exportar() -> Dictionary:
	return {
		"nivel": progressao.nivel,
		"xp": progressao.xp,
		"compradas": arvore.compradas,
		"feitos": feitos.lista,
		"ouro": inventario.ouro,
		"espada": inventario.espada,
		"itens": inventario.itens,
		"reforcos": inventario.reforcos,
		"missao_indice": missoes.indice,
		"dia": relogio.dia,
		"segundos": relogio.segundos,
		"equipadas": equipadas,
		"suprema": suprema,
		"personagem": personagem,
		"descobertos": descobertos,
	}

## JSON devolve número com vírgula (float): cada campo numérico, mesmo dentro de array ou
## dicionário aninhado, volta para `int` aqui (ver plano, Tarefa 7, Step 3).
func importar(d: Dictionary) -> void:
	if d.is_empty():
		return
	progressao.nivel = int(d.get("nivel", 1))
	progressao.xp = int(d.get("xp", 0))
	arvore.compradas = d.get("compradas", [])
	feitos.lista = []
	for feito in d.get("feitos", []):
		feitos.lista.append({"tipo": feito.tipo, "alvo": feito.alvo, "local": feito.local, "dia": int(feito.dia)})
	inventario.ouro = int(d.get("ouro", 0))
	inventario.espada = int(d.get("espada", 1))
	inventario.itens = {}
	for id in d.get("itens", {}):
		inventario.itens[id] = int(d.itens[id])
	inventario.reforcos = {}
	for numero in d.get("reforcos", {}):
		inventario.reforcos[numero] = int(d.reforcos[numero])
	missoes.indice = int(d.get("missao_indice", 0))
	relogio.dia = int(d.get("dia", 1))
	relogio.segundos = float(d.get("segundos", 0.0))
	equipadas = d.get("equipadas", ["", "", "", ""])
	suprema = d.get("suprema", "")
	personagem = d.get("personagem", {})
	if not Personagem.valido(personagem):
		personagem = {}
	descobertos = d.get("descobertos", [])
	_deduzir_descobertos()

## Partida de antes do mapa: quem fez algo num lugar já esteve nele e em todos os do caminho.
func _deduzir_descobertos() -> void:
	var mais_longe := -1
	for feito in feitos.lista:
		mais_longe = maxi(mais_longe, LOCAIS.find(feito.local))
	for i in mais_longe + 1:
		descobrir(LOCAIS[i])

func descobrir(id: String) -> void:
	if not id in descobertos:
		descobertos.append(id)
