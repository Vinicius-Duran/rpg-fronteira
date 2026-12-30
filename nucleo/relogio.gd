class_name Relogio
extends RefCounted

## Duração do dia inteiro (manhã + noite) e o instante em que a noite começa, em segundos.
const DURACAO_DIA := 1200.0
const INICIO_NOITE := 720.0

var dia: int = 1
var segundos: float = 0.0

func avancar(delta: float) -> void:
	segundos += delta
	while segundos >= DURACAO_DIA:
		segundos -= DURACAO_DIA
		dia += 1

func eh_noite() -> bool:
	return segundos >= INICIO_NOITE

## Avança direto para o próximo período pedido. Se o relógio já está nele ou já passou,
## avança um dia inteiro em vez de ficar parado no mesmo instante.
func dormir_ate(periodo: String) -> void:
	var alvo := INICIO_NOITE if periodo == "noite" else 0.0
	if segundos < alvo:
		segundos = alvo
	else:
		dia += 1
		segundos = alvo
