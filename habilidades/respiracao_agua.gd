class_name RespiracaoAgua
extends Habilidade

const DURACAO_ENTRE_CORTES := 0.15

var _jogador: Jogador
var _cortes_restantes: int = 0
var _tempo_proximo_corte: float = 0.0

func _process(delta: float) -> void:
	super._process(delta)
	if _cortes_restantes <= 0:
		return
	_tempo_proximo_corte -= delta
	if _tempo_proximo_corte <= 0.0:
		_cortar()

func _executar(jogador: Jogador) -> void:
	_jogador = jogador
	_cortes_restantes = int(_definicao.get("golpes", 3))
	_tempo_proximo_corte = 0.0
	jogador.estado = "usando"

func _cortar() -> void:
	var alcance: float = float(_definicao.get("alcance", 3.0))
	var arco := deg_to_rad(float(_definicao.get("arco_graus", 180.0)))
	var mult: float = float(_definicao.get("multiplicador", 1.2))
	for monstro in _jogador.get_tree().get_nodes_in_group("monstros"):
		if monstro.estado == "morto":
			continue
		if _jogador.global_position.distance_to(monstro.global_position) > alcance:
			continue
		if not _jogador.no_arco_frontal(monstro.global_position, arco):
			continue
		var dano := Combate.dano(_jogador.dano_base, _jogador.nivel, mult)
		monstro.receber_golpe(dano, _jogador, false)
		monstro.flash()
		_mostrar_numero_dano(monstro.global_position, dano)
	_efeito_visual()
	_cortes_restantes -= 1
	_tempo_proximo_corte = DURACAO_ENTRE_CORTES
	if _cortes_restantes <= 0:
		_jogador.estado = "livre"

func _mostrar_numero_dano(posicao: Vector3, dano: int) -> void:
	var numero := preload("res://mundo/numero_dano.tscn").instantiate()
	get_tree().root.add_child(numero)
	numero.global_position = posicao + Vector3(0.0, 2.0, 0.0)
	numero.definir(dano)

## Fita azul e branca com espuma, acompanhando o arco de cada corte — ver "Aparência" da spec.
## Construída por código (sem asset novo), como as demais instruções pedem.
func _efeito_visual() -> void:
	var arco_graus: float = float(_definicao.get("arco_graus", 180.0))
	var alcance: float = float(_definicao.get("alcance", 3.0))
	var fita := MeshInstance3D.new()
	fita.mesh = _malha_fita(arco_graus, alcance)
	fita.material_override = _material_fita()
	_jogador.get_tree().root.add_child(fita)
	fita.global_position = _jogador.global_position + Vector3(0.0, 1.1, 0.0)
	fita.basis = Basis.looking_at(_jogador.direcao_frente(), Vector3.UP, true)
	var tween := fita.create_tween()
	tween.tween_property(fita, "transparency", 1.0, 0.22).from(0.0)
	tween.tween_callback(fita.queue_free)

## Tira em arco (faixa larga perto do corpo, estreitando para fora) com espuma: cor alterna entre
## branco e azul-claro ao longo do arco, e o alfa cai da borda interna (opaca) para a externa.
func _malha_fita(arco_graus: float, alcance: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var segmentos := 16
	var meio := deg_to_rad(arco_graus) / 2.0
	var raio_interno := alcance * 0.55
	var raio_externo := alcance * 0.8
	for i in range(segmentos + 1):
		var t := float(i) / float(segmentos)
		var angulo := lerpf(-meio, meio, t)
		var direcao := Vector3(sin(angulo), 0.0, cos(angulo))
		var espuma := 0.35 if i % 3 == 0 else 0.0
		st.set_color(Color(0.65 + espuma, 0.85 + espuma, 1.0, 1.0))
		st.add_vertex(direcao * raio_interno)
		st.set_color(Color(0.3, 0.6, 1.0, 0.0))
		st.add_vertex(direcao * raio_externo)
	return st.commit()

func _material_fita() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
