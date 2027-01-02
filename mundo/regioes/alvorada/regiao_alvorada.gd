extends Regiao
## A região da Floresta da Alvorada, com Secondil no fim. Aqui só fica o que a base pergunta a cada
## região; o cenário é de `alvorada.gd` e a vila, de `secondil.gd`.

const ALTURAS := "res://mundo/regioes/alvorada/alturas.res"
## Trecho fechado depois da ponte, onde a pantera caça: centro, miolo e borda.
const SOMBRA := Vector2(-18.0, 190.0)
const RAIOS_DA_SOMBRA := Vector2(18.0, 46.0)

static var _grade: Terreno = null


func _enter_tree() -> void:
	if _grade == null:
		_grade = Terreno.criar(load(ALTURAS), Mundo.INICIO_TERRENO, Mundo.PASSO_TERRENO)
	terreno = _grade
	super()


func profundidade(ponto: Vector3) -> float:
	return 0.7 * (1.0 - smoothstep(RAIOS_DA_SOMBRA.x, RAIOS_DA_SOMBRA.y, Vector2(ponto.x, ponto.z).distance_to(SOMBRA)))


func superficie(ponto: Vector3) -> String:
	return ($Secondil as Secondil).superficie_em(ponto) if eh_cidade(local_de(ponto)) else "terra"
