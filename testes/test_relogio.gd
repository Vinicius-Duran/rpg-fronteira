extends RefCounted
func test_ciclo() -> bool:
	var r := Relogio.new()
	r.avancar(719.0)
	var claro := not r.eh_noite()
	r.avancar(1.0)
	var escuro := r.eh_noite()
	r.avancar(480.0)
	return claro and escuro and r.dia == 2 and not r.eh_noite()
func test_dormir() -> bool:
	var r := Relogio.new()
	r.dormir_ate("noite")
	var hoje := r.eh_noite() and r.dia == 1
	r.dormir_ate("noite")
	var amanha := r.eh_noite() and r.dia == 2
	r.dormir_ate("manha")
	return hoje and amanha and r.dia == 3 and not r.eh_noite()
