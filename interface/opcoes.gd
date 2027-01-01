class_name Opcoes
extends VBoxContainer
## Volume da música e dos efeitos, sensibilidade e tela cheia. A mesma lista serve à pausa e ao menu inicial. Vale na hora e é
## gravado ao sair da lista.

const LARGURA_ROTULO := 280.0


func _init() -> void:
	add_theme_constant_override("separation", 18)
	var textos: Dictionary = Conversa.TEXTOS.opcoes
	_regua(textos.musica, 0.0, 1.0, Config.musica, func(v: float) -> void:
		Config.musica = v
		Config.aplicar_volume())
	_regua(textos.efeitos, 0.0, 1.0, Config.efeitos, func(v: float) -> void:
		Config.efeitos = v
		Config.aplicar_volume())
	_regua(textos.sensibilidade, Config.SENSIBILIDADE_MINIMA, Config.SENSIBILIDADE_MAXIMA, Config.sensibilidade, func(v: float) -> void:
		Config.sensibilidade = v)
	var linha := Tela.linha_em(self, 20)
	Tela.rotulo(linha, textos.tela_cheia, "Numero").custom_minimum_size.x = LARGURA_ROTULO
	var estado := func() -> String: return textos.ligada if Config.tela_cheia else textos.desligada
	var chave := Tela.botao(linha, estado.call(), Callable())
	chave.custom_minimum_size.x = 160.0
	chave.pressed.connect(func() -> void:
		Config.tela_cheia = not Config.tela_cheia
		Config.aplicar_tela()
		chave.text = estado.call())


func _exit_tree() -> void:
	Config.gravar()


func focar() -> void:
	(find_children("*", "HSlider", true, false)[0] as HSlider).grab_focus()


func _regua(nome: String, menor: float, maior: float, valor: float, mudar: Callable) -> void:
	var linha := Tela.linha_em(self, 20)
	var titulo := Tela.rotulo(linha, nome, "Numero")
	titulo.custom_minimum_size.x = LARGURA_ROTULO
	var regua := HSlider.new()
	regua.min_value = menor
	regua.max_value = maior
	regua.step = 0.05
	regua.value = valor
	regua.custom_minimum_size = Vector2(320.0, 40.0)
	regua.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	linha.add_child(regua)
	var numero := Tela.rotulo(linha, "", "Numero")
	numero.custom_minimum_size.x = 80.0
	var escrever := func(v: float) -> void: numero.text = Conversa.TEXTOS.opcoes.porcento % roundi(v * 100.0)
	escrever.call(valor)
	regua.value_changed.connect(mudar)
	regua.value_changed.connect(escrever)
	regua.value_changed.connect(func(_v: float) -> void: Tela.som("menu_mover")) # deixa ouvir o volume escolhido
	Tela.seguir_mouse(regua)
	var holo := titulo.get_theme_color("holo", "Cores")
	regua.focus_entered.connect(titulo.add_theme_color_override.bind("font_color", holo))
	regua.focus_exited.connect(titulo.remove_theme_color_override.bind("font_color"))
