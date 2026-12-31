class_name EncontroLycaon
extends RefCounted

## 3 minutos (spec: sobreviver 3 minutos faz Lycaon ir embora).
const DURACAO := 180.0

var estado: String = "ativo"
var tempo: float = 0.0

## Sair da névoa ou morrer encerra para sempre — chamadas seguintes devolvem o mesmo estado, sem
## voltar a contar tempo.
func avancar(delta: float, dentro: bool, vivo: bool) -> String:
	if estado != "ativo":
		return estado
	if not dentro or not vivo:
		estado = "encerrado"
		return estado
	tempo += delta
	if tempo >= DURACAO:
		estado = "sobreviveu"
	return estado
