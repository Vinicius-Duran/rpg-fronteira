extends Node
## Autoload (ver project.godot, [autoload]). Guarda a Partida em jogo e faz a ponte entre ela e
## `Salvamento` — as cenas 3D leem e alteram `Jogo.partida`, nunca tocam `Salvamento` direto (ver
## plano, "Architecture"). Não carrega nada sozinho em `_ready()`: isso tocaria os espaços de save
## reais (`user://espaco_1.json` a `espaco_3.json`) toda vez que o jogo (ou a suíte de testes, que
## também sobe este autoload) iniciar. Quem decide carregar ou começar do zero é o menu
## (`interface/menu.gd`). Sem ele, `Jogador._ready()` chama `nova(0)` se não houver partida, para a arena continuar
## jogável sozinha, como um treino que nunca grava em disco (ver `salvar()`).

const CAMINHO_HABILIDADES := "res://dados/habilidades.json"
const CAMINHO_MISSOES := "res://dados/missoes.json"
const CAMINHO_SALVO := "user://espaco_%d.json"
const ESPACO_MINIMO := 1
const ESPACO_MAXIMO := 3

var partida: Partida
var espaco: int = 0
## Verdadeiro enquanto conversa, loja, árvore ou menu está aberto: o jogador ignora comandos.
var tela_aberta: bool = false

func _ready() -> void:
	Config.carregar()
	Config.aplicar_volume()
	# As teclas de andar também percorrem as telas, e a de interagir confirma.
	for par: Array in [["ui_up", KEY_W], ["ui_down", KEY_S], ["ui_left", KEY_A], ["ui_right", KEY_D], ["ui_accept", KEY_E]]:
		var tecla := InputEventKey.new()
		tecla.physical_keycode = par[1]
		InputMap.action_add_event(par[0], tecla)

## espaco 0 é só em memória (treino) — não existe "espaco_0.json", e `salvar()` recusa esse espaço.
func nova(p_espaco: int) -> void:
	espaco = p_espaco
	partida = Partida.new(
		JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_HABILIDADES)),
		JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_MISSOES))
	)

## Falso se o espaço não tiver nada legível — `partida` fica como estava, para quem chamou decidir
## (ex.: mostrar "espaço vazio" em vez de começar do zero por engano). Ponto de entrada para "Carregar
## sempre põe o jogador na pousada" (plano, Tarefa 7, Step 4): `Jogo` só repõe os dados da `Partida`
## — a pousada e o resto do Mundo só existem a partir da Tarefa 11, e é a cena que carregar a arena
## ou o Mundo depois de um `carregar()` bem-sucedido quem vai decidir onde posicionar o jogador.
## Fora de [1,3] não há arquivo de espaço real — devolve falso sem tentar ler nada.
func carregar(p_espaco: int) -> bool:
	if p_espaco < ESPACO_MINIMO or p_espaco > ESPACO_MAXIMO:
		return false
	var dados := Salvamento.carregar(CAMINHO_SALVO % p_espaco)
	if dados.is_empty():
		return false
	nova(p_espaco)
	partida.importar(dados)
	return true

## Fora de [1,3] (ex.: espaco 0, treino da arena) nunca toca em disco — só o Mundo (Tarefa 11)
## escolhe um espaço de verdade (code review da Tarefa 7, achado 3: a arena sozinha chegava a
## sobrescrever o espaço 1 de verdade ao subir de nível).
func salvar() -> bool:
	if partida == null or espaco < ESPACO_MINIMO or espaco > ESPACO_MAXIMO:
		return false
	return Salvamento.gravar(CAMINHO_SALVO % espaco, partida.exportar())
