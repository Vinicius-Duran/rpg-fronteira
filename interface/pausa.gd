class_name TelaPausa
extends Tela
## Pausa: a lista à esquerda; à direita, a missão, as opções ou as teclas.

var _textos: Dictionary = Conversa.TEXTOS.pausa
var _lista: VBoxContainer
var _lado: VBoxContainer
var _falhou: bool = false # a gravação já falhou uma vez: o próximo aperto sai sem guardar
var _falhou_em: int = 0
var _aberto: Button = null # botão cujo painel tem o foco, para onde Esc volta


func _ready() -> void:
	super()
	var coluna := montar_janela(1360.0, 780.0)
	var topo := linha_em(coluna, 16)
	rotulo(topo, _textos.titulo, "Titulo")
	vao(topo)
	var relogio := Jogo.partida.relogio
	var hora := rotulo(topo, _textos.dia % relogio.dia + (_textos.noite if relogio.eh_noite() else ""), "Subtitulo")
	hora.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var corpo := linha_em(coluna, 48)
	corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lista = coluna_em(corpo, 12)
	_lista.custom_minimum_size.x = 400.0
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = "Faixa"
	faixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corpo.add_child(faixa)
	_lado = coluna_em(faixa, 18)
	botao(_lista, _textos.continuar, fechar)
	botao(_lista, _textos.arvore, trocar_por.bind("res://interface/arvore.tscn"))
	botao(_lista, _textos.inventario, trocar_por.bind("res://interface/inventario.tscn"))
	botao(_lista, _textos.ficha, trocar_por.bind("res://interface/ficha.tscn"))
	_com_painel(botao(_lista, _textos.opcoes, _entrar_nas_opcoes), _mostrar_opcoes)
	_com_painel(botao(_lista, _textos.controles, Callable()), _mostrar_controles)
	vao(_lista)
	botao(_lista, _textos.menu if Mundo.tem_espaco() else _textos.sem_guardar, _ir_ao_menu)
	for i in [0, 1, 2, 3, _lista.get_child_count() - 1]:
		_com_painel(_lista.get_child(i), _mostrar_missao)
	dar_a_volta(_lista.get_child(0), _lista.get_child(-1))
	teclas(coluna, _textos.teclas).alignment = BoxContainer.ALIGNMENT_END
	(_lista.get_child(0) as Button).grab_focus()


## O lado direito acompanha o item aceso.
func _com_painel(b: Button, mostrar: Callable) -> void:
	b.focus_entered.connect(func() -> void:
		if _aberto != b:
			esvaziar(_lado)
			mostrar.call()
		_aberto = null)


func _mostrar_missao() -> void:
	var missao := Jogo.partida.missoes.atual()
	rotulo(_lado, _textos.missao, "Rotulo")
	var etapa := Jogo.partida.etapa_da_missao()
	rotulo(_lado, Conversa.TEXTOS.rastreador.guilda if etapa == "apresentar" else missao.get("nome", _textos.sem_missao), "Titulo")
	if etapa == "fim":
		return
	if etapa in ["apresentar", "aceitar"]:
		rotulo(_lado, Conversa.TEXTOS.rastreador[etapa], "Ouro")
		return
	paragrafo(_lado, missao.pedido, "", 700.0)
	rotulo(_lado, Conversa.TEXTOS.rastreador.andamento % [missao.objetivo, Jogo.partida.missoes.progresso(Jogo.partida.feitos), missao.quantidade], "Ouro")


func _mostrar_opcoes() -> void:
	_lado.add_child(Opcoes.new())


func _entrar_nas_opcoes() -> void:
	_aberto = get_viewport().gui_get_focus_owner()
	(_lado.get_child(0) as Opcoes).focar()


func _mostrar_controles() -> void:
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 32)
	grade.add_theme_constant_override("v_separation", 16)
	_lado.add_child(grade)
	for par: Array in _textos.lista_controles:
		teclas(grade, [par], "").custom_minimum_size.x = 370.0


func _ir_ao_menu() -> void:
	if not Mundo.guardar_e_sair(_falhou):
		mostrar_falha()
		return
	fechar()
	mouse_livre(true)
	get_tree().change_scene_to_file("res://interface/menu.tscn")


func mostrar_falha() -> void:
	_falhou = true
	_falhou_em = Time.get_ticks_msec()
	add_to_group("falha_ao_guardar")
	layer = 30 # acima das faixas da cena de chefe
	som("menu_erro")
	(_lista.get_child(-1) as Button).text = _textos.sem_guardar
	esvaziar(_lado)
	rotulo(_lado, _textos.falha, "Titulo")
	paragrafo(_lado, _textos.falha_texto, "", 700.0)


## Dois pedidos de fechar colados são um só: o aviso nem teria aparecido.
func deu_para_ler() -> bool:
	return Time.get_ticks_msec() - _falhou_em > 700


func _input(evento: InputEvent) -> void:
	if evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		if _aberto:
			_aberto.grab_focus()
		else:
			fechar()
