extends RefCounted

# A treva da caçada de Lycaon sobre o céu de verdade, com chão, jogador e névoa e sem o resto do mundo.
# O tempo corre 8 vezes mais rápido com o mesmo passo de física.
const PRESSA := 8
const MEIA_NOITE := Relogio.INICIO_NOITE + 60.0

var _cena: Node3D
var _ceu: Ceu
var _jogador: Jogador
var _nevoa: NevoaLycaon

## Firstia só para dizer ao céu o que é mata e o que é cidade, sem montar nada.
class SoOCeu extends Mundo:
	func _init() -> void:
		id = INICIAL
		cidades = ["firstia"]
	func _enter_tree() -> void:
		pass
	func _exit_tree() -> void:
		pass
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass
	func _physics_process(_delta: float) -> void:
		pass


func _arvore() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _preparar() -> void:
	await _arvore().process_frame
	Engine.physics_ticks_per_second = 60 * PRESSA
	Engine.max_physics_steps_per_frame = 8 * PRESSA
	Engine.time_scale = PRESSA
	_cena = SoOCeu.new()
	_arvore().root.add_child(_cena)
	var chao := StaticBody3D.new()
	var colisao := CollisionShape3D.new()
	colisao.shape = BoxShape3D.new()
	colisao.shape.size = Vector3(160.0, 0.2, 160.0)
	colisao.position.y = -0.1
	chao.add_child(colisao)
	_cena.add_child(chao)
	_jogador = load("res://atores/jogador.tscn").instantiate()
	_jogador.position = Vector3(0.0, 0.0, -40.0)
	_cena.add_child(_jogador)
	Jogo.partida.relogio.segundos = MEIA_NOITE
	var mundo: Node = load("res://mundo/mundo.tscn").instantiate()
	_ceu = mundo.get_node("Ceu")
	_ceu.owner = null
	mundo.remove_child(_ceu)
	mundo.free()
	_cena.add_child(_ceu)
	_nevoa = load("res://mundo/nevoa.tscn").instantiate()
	_cena.add_child(_nevoa)
	_nevoa._apresentado = true
	await _avancar(0.5)

func _destruir() -> void:
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	_cena.queue_free()
	await _arvore().process_frame
	await _arvore().physics_frame

func _avancar(segundos: float) -> void:
	for i in ceili(segundos * 60.0):
		await _arvore().physics_frame

## Entra na área e espera a treva se fechar.
func _cacar() -> void:
	_jogador.global_position = Vector3(0.0, 0.0, -10.0)
	_jogador.invulneravel = true
	await _avancar(5.0)

## Tudo que a treva mexe, na hora pedida e com a câmera no mesmo lugar.
func _clima(hora: float = MEIA_NOITE) -> Array:
	_jogador.global_position = Vector3(0.0, 0.0, -40.0)
	await _avancar(0.3)
	Jogo.partida.relogio.segundos = hora
	return _valores(hora)

func _valores(hora: float) -> Array:
	_ceu._atualizar(hora)
	var a := _ceu._ambiente.environment
	var lista := [_ceu.escuridao, _ceu._sol.light_color, _ceu._sol.light_energy, a.ambient_light_color, a.ambient_light_energy,
		a.fog_light_color, a.fog_depth_begin, a.fog_depth_end, a.fog_sky_affect, a.adjustment_saturation, _ceu._vagalumes.emitting,
		_nevoa._escuridao._halo.visible, _nevoa._escuridao._lua.visible]
	for nome in ["topo", "horizonte", "nuvem_clara", "nuvem_escura", "noite", "escuridao"]:
		lista.append(_ceu._material.get_shader_parameter(nome))
	return lista

func _quase_igual(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i] is Color and not (a[i] as Color).is_equal_approx(b[i]):
			return false
		if a[i] is float and not is_equal_approx(a[i], b[i]):
			return false
		if a[i] is bool and a[i] != b[i]:
			return false
	return true

func test_fecha_aos_poucos_e_so_afunda() -> bool:
	await _preparar()
	_jogador.global_position = Vector3(0.0, 0.0, -10.0)
	_jogador.invulneravel = true
	await _avancar(0.5)
	var fundo: Array[float] = [_ceu.escuridao]
	await _avancar(4.5)
	for tempo in [1.0, 60.0, 120.0, 175.0]:
		_nevoa.encontro.tempo = tempo
		await _avancar(1.5)
		fundo.append(_ceu.escuridao)
	var gradual := fundo[0] > 0.0 and fundo[0] < 0.3
	var ok := gradual
	for i in 4:
		ok = ok and fundo[i + 1] > fundo[i]
	var vermelho := _nevoa.lycaon.corpo._olhos.albedo_color
	ok = ok and fundo[4] < 1.0 and vermelho.r > 2.0 and vermelho.g < 0.3
	if not ok:
		print(fundo, " ", vermelho)
	await _destruir()
	return ok

func test_clone_da_um_passo_a_mais() -> bool:
	await _preparar()
	await _cacar()
	_nevoa.encontro.tempo = 50.0 # antes da hora do clone: aqui só interessa o sinal
	await _avancar(2.0)
	var antes := _ceu.escuridao
	_nevoa.dividido = true
	await _avancar(1.0)
	var depois := _ceu.escuridao
	var distinto := _nevoa.clone.corpo._olhos.albedo_color != _nevoa.lycaon.corpo._olhos.albedo_color
	_nevoa.dividido = false
	await _avancar(1.0)
	var ok := depois > antes + 0.05 and distinto and _ceu.escuridao < depois
	await _destruir()
	return ok

func test_fuga_e_queda_devolvem_a_noite() -> bool:
	await _preparar()
	var normal := await _clima()
	await _cacar()
	var escuro := _ceu.escuridao > 0.5 and _ceu._ambiente.environment.adjustment_saturation < 1.0
	_jogador.global_position = Vector3(0.0, 0.0, -40.0)
	await _avancar(0.5)
	var gradual := _ceu.escuridao > 0.2
	await _avancar(4.5)
	var ok := escuro and gradual and await _clima() == normal
	await _cacar()
	_jogador.invulneravel = false
	_jogador.receber_golpe(99999, _nevoa.lycaon)
	await _avancar(5.0)
	ok = ok and _nevoa.estado == "encerrado" and await _clima() == normal
	await _destruir()
	return ok

func test_reconhecimento_abre_com_a_lua_e_nao_volta() -> bool:
	await _preparar()
	var normal := await _clima()
	await _cacar()
	_nevoa.encontro.tempo = EncontroLycaon.DURACAO - 0.05
	var abriu := false
	var voltou := false
	var menor := 1.0
	for i in 160:
		await _avancar(0.1)
		if _nevoa.estado == "cacando":
			continue
		abriu = abriu or (_nevoa._escuridao._lua.light_energy > 2.0 and _ceu.escuridao < 0.3)
		if _nevoa._dissipar > 0.0 or menor < 0.5:
			menor = minf(menor, _ceu.escuridao)
			voltou = voltou or _ceu.escuridao > menor
	var ok := abriu and not voltou and _nevoa.estado == "encerrado" and await _clima() == normal
	await _destruir()
	return ok

## Ir ao menu ou carregar outro save joga o mundo fora no meio da caçada.
func test_mundo_novo_nasce_sem_treva() -> bool:
	await _preparar()
	var normal := await _clima()
	await _cacar()
	var escuro := _ceu.escuridao > 0.5
	await _destruir()
	await _preparar()
	var ok := escuro and await _clima() == normal
	await _destruir()
	return ok

func test_dia_nao_vaza_para_dentro_da_treva() -> bool:
	await _preparar()
	var ok := true
	for escuro: float in [EscuridaoLycaon.NO_COMECO, 0.75, 1.0]:
		_ceu.escuridao = escuro
		var noite := _valores(MEIA_NOITE)
		for hora: float in [Relogio.DURACAO_DIA - 30.0, Relogio.DURACAO_DIA - 1.0, 0.0, 45.0, 300.0]:
			if not _quase_igual(_valores(hora), noite):
				print("  a hora ", hora, " aparece na treva ", escuro)
				ok = false
	await _destruir()
	return ok

## Na queda ele acorda na pousada no mesmo instante: a cidade não pode aparecer cinza.
func test_longe_da_area_a_treva_acaba_na_hora() -> bool:
	await _preparar()
	await _cacar()
	var escuro := _ceu.escuridao > 0.5
	_jogador.global_position = Vector3(0.0, 0.0, -300.0)
	await _avancar(0.05)
	var ok := escuro and _ceu.escuridao == 0.0 and not _nevoa._escuridao._halo.visible
	await _destruir()
	return ok

func test_amanhecer_no_meio_so_aparece_no_fim() -> bool:
	await _preparar()
	var manha := await _clima(100.0)
	Jogo.partida.relogio.segundos = MEIA_NOITE
	await _avancar(0.5)
	await _cacar()
	Jogo.partida.relogio.segundos = Relogio.DURACAO_DIA - 0.5
	Jogo.partida.relogio.avancar(100.5)
	await _avancar(1.0)
	var segue := _nevoa.estado == "cacando" and _ceu.escuridao > 0.5 and _ceu._ambiente.environment.ambient_light_energy < 0.6
	_jogador.global_position = Vector3(0.0, 0.0, -40.0)
	await _avancar(5.0)
	var ok := segue and await _clima(100.0) == manha
	await _destruir()
	return ok
