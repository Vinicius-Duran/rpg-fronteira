class_name SlimeVerde
extends Criatura
## Um monte de gel que empina como onda e quebra sobre o herói. Morto por lâmina, parte-se em dois menores,
## uma vez só; por murro, flecha ou magia, desmancha inteiro. O gel balança com uma mola, e não por clipe.

const GEL := preload("res://mundo/aparencia/gel.gdshader")
const FILHOTE := "slime_verde_menor"
const TAMANHO_DO_FILHOTE := 0.62
const ARMAS_SEM_FIO := ["arco", "punhos", "cajado", "lanca"]
const MOLA := 90.0
const FREIO := 7.0

var _gel: ShaderMaterial
var _inercia := Vector3.ZERO
var _balanco := Vector3.ZERO
var _velocidade_antes := Vector3.ZERO


func _montar_aparencia() -> void:
	super()
	_gel = ShaderMaterial.new()
	_gel.shader = GEL
	for malha: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		_gel.set_shader_parameter("textura_albedo", (malha.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture)
		malha.set_surface_override_material(2, _gel)
	_marcas = null
	if id == FILHOTE:
		_visual.scale *= TAMANHO_DO_FILHOTE
		var capsula: CapsuleShape3D = _colisao.shape.duplicate() # a da cena é a do adulto
		capsula.radius *= TAMANHO_DO_FILHOTE
		capsula.height *= TAMANHO_DO_FILHOTE
		_colisao.shape = capsula
		_colisao.position *= TAMANHO_DO_FILHOTE


func _process(delta: float) -> void:
	super(delta)
	delta = minf(delta, 0.05)
	var agora := velocity + _empurrao
	_balanco -= global_basis.inverse() * (agora - _velocidade_antes).limit_length(6.0) * 0.45
	_velocidade_antes = agora
	_balanco += (-_inercia * MOLA - _balanco * FREIO) * delta
	_inercia = (_inercia + _balanco * delta).limit_length(0.4)
	_gel.set_shader_parameter("inercia", Vector3(_inercia.x, _inercia.y * 0.5, _inercia.z))


func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	if estado == "morto":
		return
	super(dano, origem, interrompe)
	var de := (global_position - origem.global_position) if origem else Vector3.ZERO
	_balanco += global_basis.inverse() * Vector3(de.x, 0.0, de.z).normalized() * 2.6
	if estado == "morto":
		_gel.set_shader_parameter("fervura", 0.3)
		create_tween().tween_property(_gel, "shader_parameter/contorno", 0.0, 0.5)
		if id != FILHOTE and corta(origem):
			_dividir.call_deferred(de)


## A arma de quem bateu tem fio? O herói guarda o nome dela em `_arma` (feat/armas-2, PR #74); antes disso só há espada.
static func corta(origem: Node3D) -> bool:
	if not origem is Jogador:
		return false
	var arma: Variant = origem.get("_arma")
	return arma == null or not arma in ARMAS_SEM_FIO


func _dividir(de: Vector3) -> void:
	var corte := Vector3(de.x, 0.0, de.z).normalized().cross(Vector3.UP)
	if corte == Vector3.ZERO:
		corte = global_basis.x
	_visual.visible = false # o corpo virou os dois
	Som.tocar("slime_verde_divide", global_position)
	EfeitosCombate.faiscas(get_parent(), global_position + Vector3.UP * 0.4, Vector3.UP, 18, Color("9ee04a"))
	for lado: float in [-1.0, 1.0]:
		var filhote: SlimeVerde = (load(scene_file_path) as PackedScene).instantiate()
		filhote.id = FILHOTE
		filhote.position = (get_parent() as Node3D).to_local(global_position + corte * lado * 0.45 + Vector3.UP * 0.05)
		filhote.rotation.y = rotation.y
		get_parent().add_child(filhote)
		filhote._origem = _origem
		filhote.empurrar(corte * lado * 5.0)
		filhote.estado = "ferido"
		filhote._tocar_animacao("Hit_A")
