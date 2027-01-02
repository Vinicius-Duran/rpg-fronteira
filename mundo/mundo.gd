class_name Mundo
extends Regiao

## A região inicial: Firstia, os campos e a floresta (borda, fundo e clareira).

const Z_PORTAO := 40.0
const Z_FLORESTA := 160.0
const Z_FUNDO := 270.0
const Z_CLAREIRA := 400.0
const Z_FIM := 470.0

const PONTO_PORTAO := Vector3(0.0, 0.0, Z_PORTAO)
const PONTO_CLAREIRA := Vector3(0.0, 0.0, 437.0)

# Onde cada começo de Personagem.origem(p).inicio acorda, na primeira vez. Os dois olham para a cidade.
const NASCIMENTOS := {
	"floresta": Vector3(-2.0, 0.0, 168.5), # na trilha, onde o chão é plano para quem acorda deitado, longe do primeiro goblin
	"estrada": Vector3(0.0, 0.0, 52.0), # diante do portão, do lado de fora
}

# Grade de alturas do lado de fora, calculada por `ferramentas/mundo/assar.gd`. A mesma grade vira a
# malha e a colisão do terreno: por isso `altura_em` devolve exatamente o chão em que se pisa.
const PASSO_TERRENO := 2.0
const COLUNAS_TERRENO := 151
const LINHAS_TERRENO := 321
const INICIO_TERRENO := Vector2(-150.0, -130.0)
const CAMINHO_ALTURAS := "res://mundo/terreno/alturas.res"

static var _terreno: Terreno = null


func _enter_tree() -> void:
	terreno = terreno_de_firstia()
	super()


static func terreno_de_firstia() -> Terreno:
	if _terreno == null:
		_terreno = Terreno.criar(load(CAMINHO_ALTURAS), INICIO_TERRENO, PASSO_TERRENO)
	return _terreno


## Lê outra grade do mesmo tamanho; só as ferramentas usam.
static func ler_grade(grade: PackedFloat32Array, x: float, z: float) -> float:
	return terreno_de_firstia().ler(grade, x, z)


func _nascer() -> void:
	var ponto: Vector3 = NASCIMENTOS[Personagem.origem(Jogo.partida.personagem).inicio]
	ponto.y = altura_em(ponto.x, ponto.z)
	_jogador.teletransportar(ponto)
	_jogador.get_node("Heroi").basis = Basis.IDENTITY # de frente para a cidade


func chegada(nome: String) -> Marker3D:
	return $Firstia/PontoPousada if nome == "pousada_firstia" else super(nome)


## 0 nos campos, 1 no fundo, meio-termo na clareira.
func profundidade(ponto: Vector3) -> float:
	var z := ponto.z
	return smoothstep(165.0, 215.0, z) * 0.45 + smoothstep(240.0, 310.0, z) * 0.55 - smoothstep(392.0, 412.0, z) * 0.35


func superficie(ponto: Vector3) -> String:
	return ($Firstia as Firstia).superficie_em(ponto) if ponto.z < Z_PORTAO else "terra"


func navegacao_de(monstro: String) -> int:
	return Floresta.NAVEGACAO_CAMPOS if monstro == "coelho" else Floresta.NAVEGACAO_FLORESTA
