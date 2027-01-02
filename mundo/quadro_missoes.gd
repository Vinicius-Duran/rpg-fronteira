class_name QuadroMissoes
extends Marker3D

## Ponto de conversa sem morador: os quadros, a cama da pousada e o que se lê nas casas. `chave` é o
## caminho dele em dados/textos.json, com nome e serviço ou texto.

@export var chave: String = "quadro"

var dados: Dictionary


func _ready() -> void:
	dados = Conversa.TEXTOS
	for parte in chave.split("/"):
		dados = dados[parte]
	add_to_group("interagiveis")


func rotulo_interacao() -> String:
	return dados.get("rotulo", Conversa.TEXTOS.interacao.ler)


## Para onde a câmera da conversa olha: os papéis do quadro, o colchão ou o tampo da mesa.
func altura_do_rosto() -> float:
	return global_position.y + dados.get("altura", 0.95)


func interagir(_quem: Node3D) -> void:
	Conversa.abrir(self)


## Registra o que se combina no balcão da guilda: ["falou", "guilda"] ou ["aceitou", missão].
static func combinar(tipo: String, alvo: String) -> void:
	Jogo.partida.feitos.registrar(tipo, alvo, "firstia", Jogo.partida.relogio.dia)
	Jogo.salvar()


## Entrega a missão atual, paga e salva. Vazio se ela ainda não está pronta.
static func entregar() -> Dictionary:
	var partida := Jogo.partida
	if partida.etapa_da_missao() != "pronta":
		return {}
	var missao := partida.missoes.entregar(partida.feitos)
	var arvore: SceneTree = Engine.get_main_loop()
	var jogador: Jogador = arvore.get_first_node_in_group("jogador")
	jogador.ganhar_recompensa(int(missao.xp), int(missao.ouro))
	Jogo.salvar()
	Som.tocar("missao_cumprida")
	var avisos: Dictionary = Conversa.TEXTOS.avisos
	arvore.call_group("hud", "avisar", avisos.missao_concluida, avisos.recompensa % [missao.nome, missao.xp, missao.ouro])
	return missao
