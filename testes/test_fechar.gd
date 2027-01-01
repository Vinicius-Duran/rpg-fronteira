extends RefCounted
## Fechar pelo X da janela ou Alt+F4. Nunca manda o aviso de verdade, que encerraria a suíte, e grava
## em arquivos próprios.

const CAMINHO := "user://teste_fechar_%d.json"
const SEM_PASTA := "user://pasta_que_nao_existe/%d.json"


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _preparar(ouro: int = 0, caminho: String = CAMINHO) -> void:
	await _arvore().process_frame # no primeiro teste a árvore ainda não começou
	_apagar()
	Jogo.caminho_salvo = caminho
	Jogo.nova(2)
	Jogo.partida.inventario.ouro = ouro


func _apagar() -> void:
	for fim in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(CAMINHO % 2 + fim)


func _limpar(nos: Array = []) -> void:
	_arvore().call_group("telas", "fechar")
	for no: Node in nos:
		no.queue_free()
	await _arvore().process_frame
	await _arvore().process_frame
	_apagar()
	Jogo.caminho_salvo = Jogo.CAMINHO_SALVO
	Jogo.partida = null
	Jogo.espaco = 0


func _ouro_guardado() -> int:
	return int(Salvamento.carregar(CAMINHO % 2).get("ouro", -1))


func _aviso() -> TelaPausa:
	return _arvore().get_first_node_in_group("falha_ao_guardar") as TelaPausa


func test_fechar_guarda_e_repetir_nao_estraga() -> bool:
	await _preparar(123)
	var ok: bool = not _arvore().auto_accept_quit and Jogo.pode_fechar() and Jogo.pode_fechar() and _ouro_guardado() == 123
	ok = ok and _aviso() == null and Jogo.carregar(2) and Jogo.partida.inventario.ouro == 123
	await _limpar()
	return ok


func test_no_menu_fecha_direto() -> bool:
	await _preparar()
	Jogo.nova(0)
	var ok: bool = Jogo.pode_fechar() and _ouro_guardado() == -1 and _aviso() == null
	await _limpar()
	return ok


func test_na_arena_guarda_a_partida_e_nao_o_treino() -> bool:
	await _preparar(55)
	Mundo._partida_guardada = Jogo.partida
	Mundo._espaco_guardado = 2
	Jogo.nova(0)
	Jogo.partida.inventario.ouro = 999
	var ok: bool = Jogo.pode_fechar() and Jogo.pode_fechar() and _ouro_guardado() == 55
	await _limpar()
	return ok and Mundo._partida_guardada == null


func test_falha_avisa_e_so_o_segundo_pedido_fecha() -> bool:
	for tela_antes in ["", "arvore", "inventario", "pausa", "conversa"]:
		await _preparar(10, SEM_PASTA)
		var nina := Morador.criar("camponesa")
		_arvore().root.add_child(nina)
		if tela_antes == "conversa":
			Conversa.abrir(nina)
		elif tela_antes != "":
			Tela.abrir_cena("res://interface/%s.tscn" % tela_antes)
		var recusou: bool = not Jogo.pode_fechar()
		var aviso := _aviso()
		await _arvore().process_frame
		var abertas := _arvore().get_nodes_in_group("telas")
		var mostrou: bool = abertas == [aviso] and Jogo.tela_aberta and not nina.conversando \
			and aviso.find_children("*", "Label", true, false).any(func(r: Label) -> bool: return r.text == Conversa.TEXTOS.pausa.falha)
		var colado: bool = Jogo.pode_fechar()
		aviso._falhou_em -= 1000
		var insistiu: bool = Jogo.pode_fechar()
		await _limpar([nina])
		if not (recusou and mostrou and not colado and insistiu):
			print("com '", tela_antes, "': recusou ", recusou, " mostrou ", mostrou, " colado ", colado, " insistiu ", insistiu)
			return false
	return true


func test_falha_dispensada_avisa_de_novo_e_depois_grava() -> bool:
	await _preparar(10, SEM_PASTA)
	var ok: bool = not Jogo.pode_fechar()
	_aviso().fechar()
	await _arvore().process_frame
	ok = ok and not Jogo.pode_fechar() and _aviso() != null
	_aviso()._falhou_em -= 1000
	Jogo.caminho_salvo = CAMINHO # o disco voltou
	ok = ok and Jogo.pode_fechar() and _ouro_guardado() == 10
	await _limpar()
	return ok


func test_cena_de_chefe_continua_depois_do_aviso() -> bool:
	await _preparar(10, SEM_PASTA)
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().physics_frame
	var jogador: Jogador = mundo.get_node("%Jogador")
	var clareira: ClareiraRei = mundo.find_children("*", "ClareiraRei", true, false)[0]
	clareira._comecar()
	await _arvore().process_frame
	var hud: CanvasLayer = mundo.get_node("HUD")
	var na_cena := jogador.estado == "assistindo" and not hud.visible
	var recusou: bool = not Jogo.pode_fechar()
	_aviso().fechar()
	await _arvore().process_frame
	var segue := jogador.estado == "assistindo" and not hud.visible and not _arvore().paused
	Jogo.caminho_salvo = CAMINHO
	var guardou: bool = Jogo.pode_fechar() and _ouro_guardado() == 10
	await _limpar([mundo])
	return na_cena and recusou and segue and guardou


func test_caido_guarda_ja_de_volta_na_pousada() -> bool:
	await _preparar(100)
	var mundo: Mundo = load("res://mundo/mundo.tscn").instantiate()
	_arvore().root.add_child(mundo)
	await _arvore().physics_frame
	var jogador: Jogador = mundo.get_node("%Jogador")
	jogador.receber_golpe(99999, null)
	var restou := Jogo.partida.inventario.ouro
	var ok: bool = Jogo.pode_fechar() and _ouro_guardado() == restou and restou < 100 and jogador.estado == "livre"
	await _limpar([mundo])
	return ok


## Antes de escurecer nada foi cobrado; depois, já dormiu e pagou. Nunca um sem o outro.
func test_dormindo_guarda_um_estado_inteiro() -> bool:
	for espera in [0.2, 0.9]:
		await _preparar(500)
		var dona := Morador.criar("taverneira")
		_arvore().root.add_child(dona)
		var tela := Conversa.abrir(dona)
		tela._dormir("noite")
		await _arvore().create_timer(espera).timeout
		var fechou: bool = Jogo.pode_fechar()
		var guardado := Salvamento.carregar(CAMINHO % 2)
		var pagou := int(guardado.ouro) < 500
		var dormiu: bool = float(guardado.segundos) >= Relogio.INICIO_NOITE
		await _limpar([dona])
		if not fechou or pagou != dormiu or pagou != (espera > 0.6):
			print("aos ", espera, " s: fechou ", fechou, " pagou ", pagou, " dormiu ", dormiu)
			return false
	return true
