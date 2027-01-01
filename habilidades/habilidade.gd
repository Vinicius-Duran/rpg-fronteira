class_name Habilidade
extends Node3D

const CAMINHO_DADOS := "res://dados/habilidades.json"

## Preenchido no editor (ver .tscn de cada habilidade). Chave de busca em dados/habilidades.json —
## "Global Constraints": todo número de balanceamento vem de dados/, nunca do código.
@export var id: String = ""

var custo_energia: float = 0.0
var recarga: float = 0.0
var restante: float = 0.0

## Definição completa lida de dados/habilidades.json, para as subclasses lerem seus próprios
## números (alcance, arco, multiplicador etc.) sem duplicar o carregamento do arquivo.
var _definicao: Dictionary = {}

func _ready() -> void:
	if id == "":
		return
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_DADOS))
	_definicao = dados["comuns"].get(id, dados["supremas"].get(id, {}))
	custo_energia = float(_definicao.get("custo_energia", 0.0))
	recarga = float(_definicao.get("recarga", 0.0))

func _process(delta: float) -> void:
	restante = maxf(restante - delta, 0.0)

## Falso se em recarga, sem energia ou o jogador fora de "livre" — nesses casos nada muda.
func usar(jogador: Jogador) -> bool:
	if restante > 0.0:
		return false
	if jogador.estado != "livre":
		return false
	if not jogador.energia.gastar(custo_energia):
		return false
	restante = recarga
	_executar(jogador)
	Som.tocar(id, jogador.global_position)
	return true

## Ainda em curso depois de devolver o herói a "livre", e uma cena a cortaria no meio.
func aberta() -> bool:
	return false

## Sobrescrever na subclasse. É dela a responsabilidade de levar `jogador.estado` de volta a
## "livre" quando o efeito terminar.
func _executar(_jogador: Jogador) -> void:
	pass
