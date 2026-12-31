extends RefCounted
const C := "user://teste_salvamento.json"
func _limpar() -> void:
	for s in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(C + s): DirAccess.remove_absolute(C + s)
func _estragar(t: String) -> void:
	var f := FileAccess.open(C, FileAccess.WRITE)
	f.store_string(t)
	f.close()
func test_ida_e_volta() -> bool:
	_limpar()
	return Salvamento.gravar(C, {"nivel": 3, "nome": "Tenshō"}) and int(Salvamento.carregar(C).nivel) == 3 and Salvamento.carregar(C).nome == "Tenshō"
func test_arquivo_cortado_usa_a_copia() -> bool:
	_limpar()
	Salvamento.gravar(C, {"nivel": 3})
	Salvamento.gravar(C, {"nivel": 4})
	_estragar("{\"nivel\": 4")
	return int(Salvamento.carregar(C).nivel) == 3
func test_gravar_por_cima_de_estragado_preserva_a_copia() -> bool:
	_limpar()
	Salvamento.gravar(C, {"nivel": 3})
	Salvamento.gravar(C, {"nivel": 4})
	_estragar("")
	Salvamento.gravar(C, {"nivel": 5})
	_estragar("lixo")
	return int(Salvamento.carregar(C).nivel) == 3
func test_sem_arquivo() -> bool:
	_limpar()
	return Salvamento.carregar(C).is_empty()
func test_falha_ao_gravar_preserva_ultima_boa() -> bool:
	_limpar()
	Salvamento.gravar(C, {"nivel": 3})
	DirAccess.make_dir_absolute(C + ".tmp")
	var gravou := Salvamento.gravar(C, {"nivel": 4})
	DirAccess.remove_absolute(C + ".tmp")
	return not gravou and int(Salvamento.carregar(C).nivel) == 3
