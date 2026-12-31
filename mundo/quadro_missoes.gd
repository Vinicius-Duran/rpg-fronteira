class_name QuadroMissoes
extends Marker3D

## Ponto de conversa sem morador: o quadro da praça e a cama da pousada. `chave` é a entrada dele em
## dados/textos.json, com nome e serviço.

@export var chave: String = "quadro"

var dados: Dictionary


func _ready() -> void:
	dados = Conversa.TEXTOS[chave]
	add_to_group("interagiveis")


func rotulo_interacao() -> String:
	return Conversa.TEXTOS.interacao[chave]


## Para onde a câmera da conversa olha: os papéis do quadro, ou o colchão.
func altura_do_rosto() -> float:
	return global_position.y + (2.0 if chave == "quadro" else 0.9)


func interagir(_quem: Node3D) -> void:
	Conversa.abrir(self)


## Entrega a missão atual, paga e salva. Vazio se ela ainda não está pronta.
static func entregar() -> Dictionary:
	var partida := Jogo.partida
	var missao := partida.missoes.entregar(partida.feitos)
	if missao.is_empty():
		return {}
	var arvore: SceneTree = Engine.get_main_loop()
	var jogador: Jogador = arvore.get_first_node_in_group("jogador")
	jogador.ganhar_recompensa(int(missao.xp), int(missao.ouro))
	Jogo.salvar()
	Som.tocar("missao_cumprida")
	var avisos: Dictionary = Conversa.TEXTOS.avisos
	arvore.call_group("hud", "avisar", avisos.missao_concluida, avisos.recompensa % [missao.nome, missao.xp, missao.ouro])
	return missao
