class_name Partida
extends RefCounted

const NUMERO_CASAS := 4
## Os da região inicial, do portão para fora: só se chega a um passando pelos anteriores. Só serve às
## partidas de antes do mapa, em que não havia outros.
const LOCAIS := ["firstia", "campos", "borda", "fundo", "clareira"]
const DORMIU_NO_COMECO := {"regiao": "firstia", "cidade": "firstia"}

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
## Pontos de atributo já gastos: id de dados/classes.json "pontos" -> quantos.
var pontos: Dictionary = {}
## Regiões e cidades já visitadas, para o mapa do mundo.
var descobertos: Array = []
## Onde o herói dormiu por último: é onde a partida abre e para onde ele volta ao cair.
var dormiu: Dictionary = DORMIU_NO_COMECO
## Encontros de chefe já vencidos desde o último sono. Não vai para o save: serve para sair da região e
## voltar não trazer o chefe de volta.
var encerrados: Dictionary = {}
## Peça em cada lugar do corpo e se o elmo aparece. Ver atores/armadura.gd.
var armaduras: Dictionary = Armadura.vazia()

func _init(habilidades: Dictionary, missoes_defs: Array) -> void:
	arvore = Arvore.new(habilidades)
	missoes = Missoes.new(missoes_defs)

## Em que pé está a missão atual: "apresentar" (ainda não falou com a guilda), "aceitar", "andamento",
## "pronta" ou "fim". Partida sem personagem é de antes da guilda: entra apresentada e com tudo aceito.
func etapa_da_missao() -> String:
	var missao := missoes.atual()
	if missao.is_empty():
		return "fim"
	if not personagem.is_empty():
		if feitos.contar("falou", "guilda") == 0:
			return "apresentar"
		if feitos.contar("aceitou", missao.id) == 0:
			return "aceitar"
	return "pronta" if missoes.pronta(feitos) else "andamento"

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
	pontos = {}
	return true

## O herói das partidas antigas não passou pela criação: só tem os pontos dos níveis que subiu.
func pontos_atributo_livres() -> int:
	var regra: Dictionary = Personagem.DADOS.pontos
	var total := int(regra.por_nivel) * (progressao.nivel - 1)
	if not personagem.is_empty():
		total += int(regra.iniciais) + int(Personagem.raca(personagem).get("pontos", 0))
	return total - pontos.values().reduce(func(a: int, b: int) -> int: return a + b, 0)

func gastar_ponto(id: String, quantos: int = 1) -> bool:
	var novo := int(pontos.get(id, 0)) + quantos
	if quantos < 1 or quantos > pontos_atributo_livres() or novo > int(Personagem.DADOS.pontos.maximo) \
			or not Personagem.DADOS.pontos.atributos.has(id):
		return false
	pontos[id] = novo
	return true

func atributos() -> Dictionary:
	return Personagem.atributos(personagem, pontos)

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
		"pontos": pontos,
		"descobertos": descobertos,
		"dormiu": dormiu,
		"armaduras": armaduras,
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
	var cama: Variant = d.get("dormiu")
	dormiu = cama if cama is Dictionary and cama.get("regiao") is String and cama.get("cidade") is String else DORMIU_NO_COMECO
	armaduras = Armadura.ler(d.get("armaduras", {}), inventario.itens)
	pontos = {}
	for id: String in d.get("pontos", {}):
		gastar_ponto(id, int(d.pontos[id]))
	if descobertos.is_empty():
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
