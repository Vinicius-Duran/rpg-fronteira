class_name Packhound
extends Criatura
## Ao ver o herói, para e uiva. Se terminar, a matilha vem; qualquer golpe antes disso o cala de vez.

const MATILHA := 15.0
const COMECA_O_SOM := 0.45 # a cabeça já subiu
const ENTRE_ONDAS := 0.45

## Cada um uiva uma vez só; quem veio pelo chamado já ouviu.
var ja_uivou := false

var _voz: Node
var _proxima_onda := 0.0


func _processar_parado() -> void:
	super()
	if estado == "perseguindo":
		_uivar()


## Ferido de longe também uiva: a flecha seguinte ainda o cala.
func acordar() -> void:
	if estado == "parado":
		super()
		_uivar()


func _uivar() -> void:
	if ja_uivou:
		return
	ja_uivou = true
	for outro: Packhound in _companheiros(MATILHA): # um uivo por bando
		outro.ja_uivou = true
	estado = "uivando"
	_tempo_estado = 0.0
	_proxima_onda = COMECA_O_SOM
	_tocar_animacao("Uivo")


func _processar_outro(delta: float) -> void:
	if estado != "uivando":
		return
	velocity.x = 0.0
	velocity.z = 0.0
	_olhar_para(_jogador.global_position)
	var antes := _tempo_estado
	_tempo_estado += delta
	if antes < COMECA_O_SOM and _tempo_estado >= COMECA_O_SOM:
		_voz = Som.tocar("packhound_uivo", global_position)
	if _tempo_estado >= _proxima_onda:
		_proxima_onda += ENTRE_ONDAS
		EfeitosCombate.onda(get_parent(), _ponto_da_arma(), 2.2, Color(1.0, 0.55, 0.2), 0.6)
	if _tempo_estado >= float(_dados["uivo"]["duracao"]):
		_voz = null
		estado = "perseguindo"
		_tempo_estado = 0.0
		_chamar()


func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	var uivava := estado == "uivando"
	super(dano, origem, interrompe)
	if uivava:
		_calar()
		if estado == "uivando":
			estado = "ferido"
			_tempo_estado = 0.0
			_tocar_animacao("Hit_A")


## Aparo, paralisia e puxão também calam.
func _largar_ataque() -> void:
	super()
	if estado == "uivando":
		_calar()
		estado = "perseguindo"
		_tempo_estado = 0.0


func _calar() -> void:
	if is_instance_valid(_voz):
		_voz.queue_free()
	_voz = null


## Nascem em volta, no chão em que se anda e de preferência fora da câmera, e chegam correndo.
func _chamar() -> void:
	var regra: Dictionary = _dados["uivo"]
	var mapa := get_world_3d().navigation_map
	var pontos: Array[Vector3] = []
	for k in 12:
		var a := TAU * k / 12.0
		pontos.append(NavigationServer3D.map_get_closest_point(mapa, global_position + Vector3(sin(a), 0.0, cos(a)) * float(regra["distancia"])))
	pontos.shuffle()
	var visto := func(p: Vector3) -> bool: return (_jogador as Jogador).camera_ve(p + Vector3.UP * 0.6)
	pontos.sort_custom(func(a: Vector3, b: Vector3) -> bool: return int(visto.call(a)) < int(visto.call(b)))
	var usados: Array[Vector3] = [global_position, _jogador.global_position]
	for ponto in pontos:
		if usados.size() - 2 >= int(regra["chama"]):
			return
		if usados.any(func(u: Vector3) -> bool: return u.distance_to(ponto) < 2.0):
			continue
		usados.append(ponto)
		var reforco: Packhound = (load(scene_file_path) as PackedScene).instantiate()
		reforco.ja_uivou = true
		reforco.position = (get_parent() as Node3D).to_local(ponto + Vector3.UP * 0.1)
		get_parent().add_child(reforco)
		reforco._origem = _origem # desistem e voltam para o mesmo lugar que ele
		reforco.estado = "perseguindo"
