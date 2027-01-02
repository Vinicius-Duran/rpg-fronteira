class_name Redcap
extends Criatura
## Molha o gorro no sangue de quem cai: a cada companheiro morto por perto, corre mais, arma o golpe
## mais depressa e descansa menos. Vale deixar o grupo ferido por igual em vez de matar um a um.

const ALCANCE_DO_LUTO := 20.0

var furia := 0


func receber_golpe(dano: int, origem: Node3D, interrompe: bool) -> void:
	var vivo := estado != "morto"
	super(dano, origem, interrompe)
	if vivo and estado == "morto":
		for outro: Redcap in _companheiros(ALCANCE_DO_LUTO):
			outro.enfurecer()


func enfurecer() -> void:
	var regra: Dictionary = _dados["furia"]
	if furia >= int(regra["maximo"]):
		return
	furia += 1
	for chave: String in ["velocidade", "preparacao", "intervalo"]:
		_dados[chave] = float(_dados[chave]) * float(regra[chave]) # _dados é só dele
	Som.tocar("redcap_furia", global_position)
	flash()
	EfeitosCombate.faiscas(get_parent(), global_position + Vector3.UP * altura(), Vector3.UP, 10 * furia, Color(0.9, 0.05, 0.08), 4.0)
	_olhos.albedo_color = cor_olhos.lerp(Color(1.0, 0.08, 0.02), float(furia) / float(regra["maximo"])) * (forca_olhos + 0.5 * furia)
	for malha in _malhas_visuais:
		(malha.get_active_material(0) as ShaderMaterial).set_shader_parameter("tom", Vector4(1.0 + 0.16 * furia, 1.0 - 0.07 * furia, 1.0 - 0.07 * furia, 1.0))
