class_name Feitos
extends RefCounted

var lista: Array = []

func registrar(tipo: String, alvo: String, local: String, dia: int) -> void:
	lista.append({"tipo": tipo, "alvo": alvo, "local": local, "dia": dia})

func contar(tipo: String, alvo: String) -> int:
	var total := 0
	for feito in lista:
		if feito.tipo == tipo and feito.alvo == alvo:
			total += 1
	return total
