extends Node
## Autoload (ver project.godot, [autoload]). Guarda a Partida em jogo e faz a ponte entre ela e
## `Salvamento` — as cenas 3D leem e alteram `Jogo.partida`, nunca tocam `Salvamento` direto (ver
## plano, "Architecture"). Não carrega nada sozinho em `_ready()`: isso tocaria os espaços de save
## reais (`user://espaco_1.json` a `espaco_3.json`) toda vez que o jogo (ou a suíte de testes, que
## também sobe este autoload) iniciar. Quem decide carregar ou começar do zero é o menu (Tarefa 12)
## — até lá, `Jogador._ready()` chama `nova()` se não houver partida, para a arena continuar
## jogável sozinha.

const CAMINHO_HABILIDADES := "res://dados/habilidades.json"
const CAMINHO_MISSOES := "res://dados/missoes.json"
const CAMINHO_SALVO := "user://espaco_%d.json"

var partida: Partida
var espaco: int = 0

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
func carregar(p_espaco: int) -> bool:
	var dados := Salvamento.carregar(CAMINHO_SALVO % p_espaco)
	if dados.is_empty():
		return false
	nova(p_espaco)
	partida.importar(dados)
	return true

func salvar() -> bool:
	if partida == null:
		return false
	return Salvamento.gravar(CAMINHO_SALVO % espaco, partida.exportar())
