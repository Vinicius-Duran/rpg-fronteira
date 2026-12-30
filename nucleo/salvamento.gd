class_name Salvamento
extends RefCounted

## Grava sempre em .tmp e só troca os arquivos de verdade por renome, para um fechamento no meio
## da gravação (Review Focus da Tarefa 7) nunca deixar `caminho` pela metade: o pior caso é o
## `.tmp` ficar incompleto, e nem gravar nem carregar tocam nele depois de escrito.
static func gravar(caminho: String, dados: Dictionary) -> bool:
	var tmp := caminho + ".tmp"
	var arquivo := FileAccess.open(tmp, FileAccess.WRITE)
	if arquivo == null:
		return false
	var escreveu := arquivo.store_string(JSON.stringify(dados))
	arquivo.close()
	# Com disco cheio o .tmp pode sair cortado sem erro na abertura — por isso relê e confirma que
	# ele está legível e completo antes de trocar qualquer arquivo de verdade. Sem isso, um .tmp
	# ruim viraria o principal e apagaria o .bak (code review da Tarefa 7, achado 1).
	if not escreveu or not _legivel(tmp):
		DirAccess.remove_absolute(tmp)
		return false
	var bak := caminho + ".bak"
	# Só vira ".bak" quem já estava íntegro — sem isso, gravar por cima de um arquivo corrompido
	# apagaria a última cópia boa que `carregar` poderia usar. A ordem garante que `carregar` ache
	# uma partida boa a cada instante: o ".bak" só sai enquanto "caminho" (a última boa) ainda
	# existe, e qualquer falha de renome aborta sem já ter perdido essa última boa.
	if _legivel(caminho):
		if FileAccess.file_exists(bak) and DirAccess.remove_absolute(bak) != OK:
			return false
		if DirAccess.rename_absolute(caminho, bak) != OK:
			return false
	elif FileAccess.file_exists(caminho) and DirAccess.remove_absolute(caminho) != OK:
		return false
	return DirAccess.rename_absolute(tmp, caminho) == OK

## Vazio se nem o principal nem a cópia tiverem nada legível.
static func carregar(caminho: String) -> Dictionary:
	var dados := _ler(caminho)
	if not dados.is_empty():
		return dados
	return _ler(caminho + ".bak")

static func _legivel(caminho: String) -> bool:
	return not _ler(caminho).is_empty()

static func _ler(caminho: String) -> Dictionary:
	if not FileAccess.file_exists(caminho):
		return {}
	var resultado = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return resultado if resultado is Dictionary else {}
