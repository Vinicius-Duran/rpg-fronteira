# Parte 1: Lutar e evoluir — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** RPG de ação 3D solo para Windows com cidade, floresta, combate, 10 níveis, 8 habilidades, chefe e Lycaon.

**Architecture:** As regras (experiência, árvore, feitos, missões, salvamento) são classes `RefCounted` puras em `nucleo/`, testadas sem abrir janela. As cenas 3D em `atores/`, `habilidades/`, `mundo/` e `interface/` leem e alteram uma única `Partida`, guardada no autoload `Jogo`. Números de balanceamento e nomes exibidos ficam em `dados/*.json`.

**Tech Stack:** Godot 4.8-stable (edição padrão, sem .NET), GDScript, Git LFS para `.glb`, `.bin`, `.fbx`, `.png` e `.ogg`.

**Spec:** `docs/superpowers/specs/2026-12-29-parte-1-lutar-e-evoluir-design.md`

## Global Constraints

- Godot `4.8-stable`, fixado no README. Sem plugins e sem framework de teste externo.
- 60 quadros por segundo em 1920x1080 no PC de referência: RTX 3050 de notebook, i5-11400H, 24 GB.
- Textos em português do Brasil. Só teclado e mouse.
- Todo nome exibido e todo número de balanceamento vem de `dados/`, nunca do código.
- Modelos, animações e sons gratuitos, de preferência CC0, listados em `CREDITOS.md` com origem e licença. Nada extraído de jogos ou animes.
- Nada de online, cavernas, profissões, reputação, roubo ou ataque a moradores.
- Trabalho na branch `feat/parte-1`, nunca na `main`.
- Teste: `godot --headless --path . -s testes/rodar.gd`. `godot` aqui é `.ferramentas/godot/Godot_v4.8-stable_win64_console.exe`. Depois de criar arquivo com `class_name`, rode antes `godot --headless --path . --import`.

## Review Focus

1. Jogo fechado no meio da gravação: a partida anterior continua carregando (Tarefa 7).
2. Shunpo ou Chidori contra parede, névoa ou borda do mapa: o personagem para antes do obstáculo (Tarefa 8).
3. Poção bebida antes da luta, ou em tentativa anterior: não impede o Kamehameha (Tarefa 5).
4. Pausar durante os 3 minutos de Lycaon: o tempo pausado não conta (Tarefa 14).
5. Cair para fora do terreno: o personagem volta ao último chão firme, sem ficar preso (Tarefa 10).

## O que já foi verificado

- Todo bloco de código de teste abaixo rodou no Godot 4.8 contra um protótipo descartado: 31 testes, 0 falhas. O executor acusa falha tanto em resultado falso quanto em erro de execução.
- Os testes de cena (Tarefas 2 em diante) estão em tabela, sem código, porque dependem de cenas que ainda não existem e não puderam ser executados.
- KayKit Adventurers 1.0 (CC0): 5 personagens, mesmo esqueleto de 41 ossos, 76 animações cada. Importa no Godot.
- `Wolf.fbx` (Quaternius, CC0) importa, mas só tem `Idle` e `Walking`. Os ataques de Lycaon são movidos por código.
- Herói (decisão do autor em 29/12/2026): `HairSample_Male`, do VRoid Project, CC0 gravado no arquivo. Cabelo preto, moletom claro, 24.858 triângulos, 54 ossos humanos. O `.vrm` importa renomeado para `.glb`, sem plugin.
- Animações do herói: Universal Animation Library 1 e 2, de Quaternius (CC0). A transferência para o esqueleto do herói foi testada com imagem na tela. O Godot tira `_Loop` do nome ao importar: `Jog_Fwd_Loop` vira `Jog_Fwd`.
- Os arquivos já baixados estão em `.ferramentas/modelos-baixados/`, fora do git, com o script de transferência que funcionou (`transferencia_exemplo.gd`).
- Não foi encontrado coelho nem goblin gratuitos com animação: o coelho é montado com formas simples, e os goblins são personagens KayKit recoloridos.

## Valores iniciais

Calculados por script e ajustáveis depois que o autor jogar. Dano: `round(round(base × (1 + 0,05 × (nível − 1))) × multiplicador)`.

| Monstro | Vida | Dano | Xp | Ouro | Golpes leves para matar |
|---|---|---|---|---|---|
| coelho | 30 | 8 | 10 | 3 | 3 (nível 1, espada 1) |
| goblin | 55 | 12 | 20 | 6 | 5 (nível 1, espada 1); 3 (nível 4, espada 2) |
| bruto | 160 | 28 | 45 | 15 | 7 (nível 5, espada 2); 5 (nível 8, espada 3) |
| rei_goblin | 2800 | 30 | 300 | 150 | 71 (nível 8, espada 3) |
| lycaon | não morre | 45 | 0 | 0 | derruba o jogador em 5 golpes no nível 8 |

- **Espadas:** dano 12, 18 e 26; preço 0, 120 e 350. **Poção:** 15 de ouro, cura 50. **Devolver pontos:** 100.
- **Sequência leve:** ×1,0, ×1,0, ×1,4. **Pesado:** ×1,8, interrompe inimigos comuns.
- **Pulo:** sobe 2 m e dura 0,9 s, com controle no ar. Muros e bordas que devam barrar o herói precisam de colisão acima disso.
- **Esquiva:** dura 0,45 s, com 0,25 s invulnerável. Perfeita se um golpe chegaria nos primeiros 0,15 s: inimigo a 30% da velocidade por 1 s e +20 de energia. Golpe leve acertado: +4.
- **Energia:** Água 20, Shunpo 15, Chidori 35, Getsuga 30, Azul 35, Segunda Marcha 40. **Recarga em segundos:** 3, 2, 8, 5, 10, 25.
- **Velocidade, alcance e preparação dos monstros** (o goblin foi decidido pelo autor; os demais são proposta):

| Monstro | Velocidade (m/s) | Alcance (m) | Preparação (s) | Intervalo entre ataques (s) | Interrompível |
|---|---|---|---|---|---|
| coelho | 5,0 | 3,0 (salto) | 0,5 | 1,8 | sim |
| goblin | 4,2 | 1,8 | 0,5 | 1,5 | sim |
| bruto | 2,8 | 2,4 | 0,9 | 2,2 | não |
| rei_goblin | 3,4 | 3,0 | 0,8 | 1,6 | não |
| lycaon | 7,0 | 3,5 | 0,6 | 1,2 | não |

- **Percepção:** monstros notam o jogador a 12 m e desistem a 20 m do ponto de origem. O dano sai no fim da preparação se o jogador ainda estiver no alcance e num cone de 90° à frente.
- **Espada do jogador:** alcance 2,0 m no leve e 2,4 m no pesado, arco de 120°. Mira trava até 15 m, no inimigo mais perto do centro da tela.
- **Tempos dos golpes**, medidos nas animações (a janela é quando a espada passa de metade da velocidade máxima):

| Golpe | Animação | Começa em (s) | Janela de acerto (s) | Livre para agir em (s) |
|---|---|---|---|---|
| leve 1 | `Sword_Regular_A` | 0 | 0,22 a 0,28 | 0,43 |
| leve 2 | `Sword_Regular_B` | 0 | 0,22 a 0,30 | 0,53 |
| leve 3 | `Sword_Regular_C` | 0,25 | 0,62 a 0,67 | 0,95 |
| pesado | `Sword_Attack` | 0 | 0,38 a 0,47 | 0,90 |

Os tempos contam a partir do início da animação original. O leve 3 pula os primeiros 0,25 s.
- O ouro da rota de referência soma cerca de 849 até o nível 10, e as duas espadas custam 470.

## Estrutura de arquivos

```
project.godot  README.md  CREDITOS.md  DIRECAO.md  export_presets.cfg
dados/       habilidades, monstros, itens, missoes, moradores (.json)
nucleo/      regras puras, uma classe por arquivo
jogo/        jogo.gd (autoload: Partida atual, espaço, salvar, carregar)
atores/      jogador, monstro (base) e um arquivo por monstro especial
habilidades/ habilidade.gd (base) e um arquivo .gd + .tscn por habilidade
mundo/       arena, mundo, firstia, floresta, ceu, aparencia/desenho.gdshader
interface/   hud, arvore, inventario, conversa, loja, menu, tema.tres
testes/      rodar.gd e test_*.gd
```

---

### Task 1: Projeto, executor de testes e regras de combate

**Files:** Create `project.godot`, `.gitignore`, `.gitattributes`, `README.md`, `testes/rodar.gd`, `nucleo/progressao.gd`, `nucleo/combate.gd`, `nucleo/recurso.gd`. Test: `testes/test_progressao.gd`, `testes/test_combate.gd`.

**Interfaces — Produces:**
- `Progressao`: `nivel: int`, `xp: int`, `static xp_para_subir(n: int) -> int`, `static vida_max(n: int) -> int`, `ganhar(q: int) -> int` (níveis subidos)
- `Combate.dano(base: int, nivel: int, mult: float) -> int` (estática)
- `Recurso.new(maximo: float, por_segundo: float)`: `atual`, `gastar(q) -> bool`, `repor(q)`, `avancar(delta)`. Serve para fôlego (100, 25) e energia (100, 5)

- [ ] **Step 1:** O repositório, a branch `feat/parte-1` e o `.gitignore` já existem. Criar `.gitattributes` com Git LFS para as cinco extensões.
- [ ] **Step 2:** Criar `project.godot` (nome "Fronteira", 1920x1080, renderizador Forward+) e as ações de entrada da tabela de teclas da spec, chamadas `frente, tras, esquerda, direita, correr, leve, pesado, esquiva, mira, hab1..hab4, suprema, pocao, interagir, arvore, inventario, pausa`.
- [ ] **Step 3:** Escrever `testes/rodar.gd`:

```gdscript
extends SceneTree
# Teste passa somente se devolver true: erro de execução aborta a função e devolve null.
func _initialize() -> void:
	var falhas := 0
	var total := 0
	for arq in DirAccess.get_files_at("res://testes"):
		if not (arq.begins_with("test_") and arq.ends_with(".gd")):
			continue
		var script = load("res://testes/" + arq)
		if script == null or not script.can_instantiate():
			print("FALHOU ", arq, " (nao compila)")
			falhas += 1
			continue
		for m in script.get_script_method_list():
			if not m.name.begins_with("test_"):
				continue
			total += 1
			var ok = await script.new().call(m.name)
			if ok != true:
				falhas += 1
				print("FALHOU ", arq, "::", m.name)
	print("%d testes, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 or total == 0 else 0)
```

- [ ] **Step 4:** Escrever os testes.

`testes/test_progressao.gd`
```gdscript
extends RefCounted
func test_curva_total() -> bool:
	var soma := 0
	for n in range(1, 10): soma += Progressao.xp_para_subir(n)
	return soma == 2250 and Progressao.xp_para_subir(10) == 0
func test_sobe_varios_niveis_e_guarda_a_sobra() -> bool:
	var p := Progressao.new()
	return p.ganhar(160) == 2 and p.nivel == 3 and p.xp == 10
func test_para_no_nivel_10() -> bool:
	var p := Progressao.new()
	return p.ganhar(99999) == 9 and p.nivel == 10 and p.xp == 0 and p.ganhar(50) == 0
func test_vida() -> bool:
	return Progressao.vida_max(1) == 100 and Progressao.vida_max(10) == 235
```
`testes/test_combate.gd`
```gdscript
extends RefCounted
func test_dano() -> bool:
	return Combate.dano(12, 1, 1.0) == 12 and Combate.dano(26, 8, 1.4) == 49
func test_quatro_esquivas_seguidas() -> bool:
	var f := Recurso.new(100.0, 25.0)
	for i in 4:
		if not f.gastar(25.0): return false
	var quinta := f.gastar(25.0)
	f.avancar(1.0)
	return not quinta and f.gastar(25.0)
func test_nao_passa_do_maximo() -> bool:
	var e := Recurso.new(100.0, 5.0)
	e.avancar(60.0)
	return e.atual == 100.0
```

- [ ] **Step 5:** Rodar. Esperado: os dois arquivos falham, saída 1.
- [ ] **Step 6:** Implementar as três classes. No nível 10, `xp` fica em 0.
- [ ] **Step 7:** Rodar. Esperado: `7 testes, 0 falhas`, saída 0. Commit `feat: regras de progressao e combate`.

### Task 2: Personagem andando na arena

**Files:** Create `atores/jogador.tscn`, `atores/jogador.gd`, `mundo/arena.tscn`, `modelos/personagens/Rogue_Hooded.glb`, `CREDITOS.md`. Test: `testes/test_jogador.gd`.

**Interfaces — Produces:** `Jogador` (`CharacterBody3D`, grupo `jogador`): `vida: int`, `folego: Recurso`, `energia: Recurso`, `invulneravel: bool`, `estado: String` (`livre`, `atacando`, `esquivando`, `usando`, `ferido`, `caido`), `esquivar(direcao: Vector3) -> bool`, `receber_golpe(dano: int, origem: Node3D) -> void`, sinais `vida_mudou(vida: int, maxima: int)` e `caiu`.

- [ ] **Step 1:** Copiar só `Rogue_Hooded.glb` de `KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0` e registrar em `CREDITOS.md`.
- [ ] **Step 2:** Escrever os testes de cena, que instanciam a arena e avançam com `await physics_frame`:

| Teste | Verifica |
|---|---|
| `test_esquiva_gasta_folego` | Após `esquivar`, `folego.atual` é 75 e `estado` é `esquivando` |
| `test_quinta_esquiva_falha` | Com fôlego 0, `esquivar` devolve `false` e `estado` não muda |
| `test_invulneravel_na_esquiva` | Golpe a 0,1 s da esquiva não tira vida; a 0,35 s tira |
| `test_cair_uma_vez` | Dois golpes letais emitem `caiu` uma só vez, e `vida` não fica negativa |

- [ ] **Step 3:** Rodar e ver falhar.
- [ ] **Step 4:** Implementar. Câmera em `SpringArm3D` com mouse. Andar 3,5 m/s, correr 6 m/s gastando 10 de fôlego por segundo. Animações: `Idle`, `Walking_A`, `Running_A`, `Dodge_Forward/Backward/Left/Right`, `Hit_A`, `Death_A`.
- [ ] **Step 5:** Rodar (`13 testes, 0 falhas`), abrir a arena, conferir na tela que a câmera não atravessa parede. Commit.

### Task 3: Golpes, travar mira e o primeiro goblin

**Files:** Create `modelos/personagens/heroi.glb`, `modelos/animacoes/heroi.res`, `ferramentas/transferir_animacoes.gd`, `modelos/personagens/Rogue.glb`, `atores/monstro.gd`, `atores/monstro.tscn`, `dados/monstros.json`, `mundo/numero_dano.tscn`. Modify `atores/jogador.gd`, `mundo/arena.tscn`. Test: `testes/test_golpes.gd`.

**Interfaces:**
- Consumes: `Jogador`, `Combate`, `Recurso`.
- Produces: `Monstro` (`CharacterBody3D`, grupo `monstros`): `id: String`, `vida: int`, `estado: String` (`parado`, `perseguindo`, `preparando`, `atacando`, `ferido`, `morto`), `receber_golpe(dano: int, origem: Node3D, interrompe: bool)`, `paralisar(segundos: float)`, `desacelerar(fator: float, segundos: float)`, `puxar(ponto: Vector3)`, sinal `morreu(monstro: Monstro)`. Em `Jogador`: `atacar(tipo: String) -> bool`, `alvo: Monstro`, `dano_base: int`.
- `dados/monstros.json`: por id, `nome, vida, dano, xp, ouro, velocidade, alcance, preparacao, intervalo, interrompivel`.

- [ ] **Step 1:** Escrever os testes:

| Teste | Verifica |
|---|---|
| `test_heroi_tem_as_animacoes` | `heroi.res` contém `Sword_Idle, Walk, Jog_Fwd, Sprint, Roll, Hit_Chest, Death01, Sword_Regular_A, Sword_Regular_B, Sword_Regular_C, Sword_Attack`, e cada uma move o braço direito |
| `test_sequencia_de_tres` | Três leves no goblin (vida 55) causam 12, 12 e 17; vida final 14 |
| `test_um_acerto_por_golpe` | Um golpe não atinge o mesmo inimigo duas vezes |
| `test_preparacao_antes_do_dano` | O goblin passa por `preparando` por pelo menos 0,4 s antes de ferir |
| `test_esquiva_perfeita` | Golpe nos primeiros 0,15 s dá +20 de energia e deixa o goblin a 30% por 1 s |
| `test_morto_nao_ataca` | Goblin morto durante `preparando` não causa dano e emite `morreu` uma vez |

- [ ] **Step 2:** Rodar e ver falhar.
- [ ] **Step 3:** Trocar o personagem. `transferir_animacoes.gd` grava as 11 animações em `heroi.res` no esqueleto do herói, a 30 quadros por segundo, com a conta já testada em `transferencia_exemplo.gd`: rotação global da origem em relação ao repouso, girada 180° em Y (o herói olha para −Z), aplicada ao repouso do herói; o quadril também recebe a posição, na proporção da altura. Ajustar a cápsula de colisão à altura do modelo. Esquiva: `Roll` acelerado para caber em 0,45 s de deslocamento, com a saída misturada ao andar. Espada longa simples na mão direita. Apagar `Rogue_Hooded.glb` e atualizar `CREDITOS.md`. Os 13 testes anteriores continuam passando.
- [ ] **Step 4:** Implementar os golpes com a tabela "Tempos dos golpes". Clique durante um golpe fica guardado por 0,2 s. Goblin: `Rogue.glb` a 75% da altura, pele verde e orelhas de cone. Perseguição por `NavigationAgent3D`.
- [ ] **Step 5:** Impacto: congelar os dois por 0,06 s (0,1 s no pesado), tremor leve de câmera, clarão branco no alvo e número de dano.
- [ ] **Step 6:** Rodar (`19 testes, 0 falhas`), jogar uma luta na arena. Commit.

### Task 4: Respiração da Água, aparência de anime e primeiro `.exe`

**Files:** Create `habilidades/habilidade.gd`, `habilidades/respiracao_agua.gd/.tscn`, `mundo/aparencia/desenho.gdshader`, `interface/hud.tscn/.gd`, `export_presets.cfg`. Modify `atores/jogador.gd`. Test: `testes/test_habilidades.gd`.

**Interfaces — Produces:** `Habilidade` (`Node3D`): `id: String`, `custo_energia: float`, `recarga: float`, `restante: float`, `usar(jogador: Jogador) -> bool` (falso se em recarga, sem energia ou jogador fora de `livre`), método a sobrescrever `_executar(jogador: Jogador) -> void`. HUD: vida, fôlego, energia, 4 casas e suprema.

- [ ] **Step 1:** Testes: `test_gasta_energia_e_entra_em_recarga` (100 → 80, `restante` 3), `test_sem_energia_nao_usa` (nada muda), `test_agua_atinge_varios` (3 goblins à frente feridos, 1 atrás ileso).
- [ ] **Step 2:** Rodar e ver falhar. Implementar base e habilidade: 3 cortes em arco de 180°, alcance 3 m, ×1,2 cada.
- [ ] **Step 3:** Shader em faixas (3 tons) com contorno escuro, aplicado a personagem e goblin. Efeito da Água: fita azul e branca com espuma desenhada, seguindo a lâmina.
- [ ] **Step 4:** Arena com 1 goblin, depois 3, e tecla F5 para recomeçar.
- [ ] **Step 5:** Instalar os modelos de exportação 4.8 (download de 1.288 MB), exportar com `godot --headless --path . --export-release "Windows Desktop" build/Fronteira.exe` e abrir o `.exe`.
- [ ] **Step 6:** Rodar (`22 testes, 0 falhas`). Commit.

> **PORTÃO: o autor joga a arena.** Parar aqui e entregar o `.exe`. Perguntar se bater e desviar está gostoso e se a aparência agrada. Ajustar até o autor aprovar. Nenhuma tarefa seguinte começa antes disso.

### Task 5: Feitos, árvore e condições das supremas

**Files:** Create `dados/habilidades.json`, `nucleo/feitos.gd`, `nucleo/arvore.gd`, `nucleo/luta_chefe.gd`, `nucleo/encontro_lycaon.gd`. Test: `testes/test_arvore.gd`, `test_luta_chefe.gd`, `test_encontro_lycaon.gd`.

**Interfaces — Produces:**
- `Feitos`: `lista: Array`, `registrar(tipo: String, alvo: String, local: String, dia: int)`, `contar(tipo: String, alvo: String) -> int`
- `Arvore.new(defs: Dictionary)`: `compradas: Array`, `gastos() -> int`, `pontos_livres(nivel: int) -> int`, `comprar(id: String, nivel: int) -> bool`, `devolver()`, `supremas_liberadas(f: Feitos) -> Array`
- `LutaChefe`: `iniciar()`, `pocao_usada()`, `abandonar()`, `vencer() -> Array` (tipos de feito a registrar)
- `EncontroLycaon`: `estado: String`, `tempo: float`, `avancar(delta: float, dentro: bool, vivo: bool) -> String` (`ativo`, `encerrado`, `sobreviveu`)

- [ ] **Step 1:** Criar `dados/habilidades.json`:

```json
{"comuns":{
"respiracao_agua":{"nome":"Respiração da Água","custo":1,"exige":0},
"shunpo":{"nome":"Shunpo","custo":1,"exige":0},
"chidori":{"nome":"Chidori","custo":2,"exige":1},
"getsuga":{"nome":"Getsuga Tenshō","custo":2,"exige":1},
"azul":{"nome":"Azul","custo":2,"exige":1},
"segunda_marcha":{"nome":"Segunda Marcha","custo":3,"exige":3}},
"supremas":{
"vazio_ilimitado":{"nome":"Vazio Ilimitado","feito":["sobreviveu","lycaon"],"pista":"A noite respeita quem não cai."},
"kamehameha":{"nome":"Kamehameha","feito":["venceu_sem_pocao","rei_goblin"],"pista":"O rei só se curva a quem não bebe."}}}
```

- [ ] **Step 2:** Escrever os testes.

`testes/test_arvore.gd`
```gdscript
extends RefCounted
func _nova() -> Arvore:
	return Arvore.new(JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json")))
func test_exige_pontos_gastos() -> bool:
	var a := _nova()
	return not a.comprar("chidori", 10) and a.comprar("shunpo", 10) and a.comprar("chidori", 10) and a.comprar("segunda_marcha", 10)
func test_nao_compra_sem_ponto_nem_repetida() -> bool:
	var a := _nova()
	return not a.comprar("shunpo", 1) and a.comprar("shunpo", 2) and not a.comprar("shunpo", 10)
func test_nivel_10_nao_compra_todas() -> bool:
	var a := _nova()
	for id in a.defs.comuns: a.comprar(id, 10)
	return a.compradas.size() == 5 and a.pontos_livres(10) == 1
func test_devolver() -> bool:
	var a := _nova()
	a.comprar("shunpo", 10)
	a.devolver()
	return a.pontos_livres(10) == 9
func test_suprema_nao_se_compra_e_sai_so_pelo_feito() -> bool:
	var a := _nova()
	var f := Feitos.new()
	f.registrar("matou", "rei_goblin", "clareira", 1)
	var antes := a.supremas_liberadas(f)
	f.registrar("venceu_sem_pocao", "rei_goblin", "clareira", 2)
	return not a.comprar("kamehameha", 10) and antes.is_empty() and a.supremas_liberadas(f) == ["kamehameha"]
```
`testes/test_luta_chefe.gd`
```gdscript
extends RefCounted
func test_pocao_antes_da_luta_nao_conta() -> bool:
	var l := LutaChefe.new()
	l.pocao_usada()
	l.iniciar()
	return l.vencer() == ["matou", "venceu_sem_pocao"]
func test_pocao_durante_a_luta_conta() -> bool:
	var l := LutaChefe.new()
	l.iniciar()
	l.pocao_usada()
	return l.vencer() == ["matou"]
func test_nova_tentativa_zera() -> bool:
	var l := LutaChefe.new()
	l.iniciar()
	l.pocao_usada()
	l.abandonar()
	var fora := l.vencer()
	l.iniciar()
	return fora.is_empty() and l.vencer().size() == 2
```
`testes/test_encontro_lycaon.gd`
```gdscript
extends RefCounted
func test_sobrevive_em_180s() -> bool:
	var e := EncontroLycaon.new()
	return e.avancar(179.0, true, true) == "ativo" and e.avancar(1.0, true, true) == "sobreviveu"
func test_sair_ou_morrer_encerra() -> bool:
	var a := EncontroLycaon.new()
	var b := EncontroLycaon.new()
	return a.avancar(200.0, false, true) == "encerrado" and a.avancar(200.0, true, true) == "encerrado" and b.avancar(200.0, true, false) == "encerrado"
```

- [ ] **Step 3:** Rodar e ver falhar. Implementar as quatro classes.
- [ ] **Step 4:** Rodar (`32 testes, 0 falhas`). Commit.

### Task 6: Inventário, missões e relógio

**Files:** Create `dados/missoes.json`, `dados/itens.json` (preços e danos de "Valores iniciais"), `nucleo/inventario.gd`, `nucleo/missoes.gd`, `nucleo/relogio.gd`. Test: `testes/test_inventario.gd`, `test_missoes.gd`, `test_relogio.gd`.

**Interfaces:**
- Consumes: `Feitos`.
- Produces: `Inventario`: `ouro: int`, `espada: int`, `itens: Dictionary`, `adicionar(id: String, q: int) -> int`, `remover(id: String, q: int) -> bool`, `gastar(q: int) -> bool`, `penalidade_derrota()`. `Missoes.new(defs: Array)`: `indice: int`, `atual() -> Dictionary`, `pronta(f: Feitos) -> bool`, `entregar(f: Feitos) -> Dictionary`. `Relogio`: `dia: int`, `segundos: float`, `avancar(delta: float)`, `eh_noite() -> bool`, `dormir_ate(periodo: String)` (`manha` ou `noite`).
- Missões contam tudo que já foi feito, mesmo antes de aceitas. Assim, achar a carroça cedo não trava a sequência.

- [ ] **Step 1:** Criar `dados/missoes.json`:

```json
[{"id":"coelhos","nome":"Praga de coelhos","feito":["matou","coelho"],"quantidade":5,"xp":60,"ouro":30},
{"id":"trilha","nome":"Ronda na trilha","feito":["venceu_grupo","trilha"],"quantidade":1,"xp":120,"ouro":60},
{"id":"carroca","nome":"A carroça perdida","feito":["achou","carroca"],"quantidade":1,"xp":200,"ouro":100}]
```

- [ ] **Step 2:** Escrever os testes.

`testes/test_inventario.gd`
```gdscript
extends RefCounted
func test_ate_5_pocoes() -> bool:
	var i := Inventario.new()
	return i.adicionar("pocao", 3) == 3 and i.adicionar("pocao", 4) == 2 and i.itens.pocao == 5
func test_nao_gasta_nem_remove_o_que_nao_tem() -> bool:
	var i := Inventario.new()
	i.ouro = 50
	return not i.gastar(51) and not i.gastar(-10) and i.gastar(50) and i.ouro == 0 and not i.remover("pocao", 1)
func test_derrota_custa_10_por_cento() -> bool:
	var i := Inventario.new()
	i.ouro = 255
	i.penalidade_derrota()
	return i.ouro == 230
```
`testes/test_missoes.gd`
```gdscript
extends RefCounted
func _novas() -> Missoes:
	return Missoes.new(JSON.parse_string(FileAccess.get_file_as_string("res://dados/missoes.json")))
func test_so_entrega_quando_pronta() -> bool:
	var m := _novas()
	var f := Feitos.new()
	for i in 4: f.registrar("matou", "coelho", "borda", 1)
	var cedo := m.entregar(f)
	f.registrar("matou", "coelho", "borda", 1)
	return cedo.is_empty() and int(m.entregar(f).xp) == 60 and m.atual().id == "trilha"
func test_carroca_achada_antes_da_missao_conta() -> bool:
	var m := _novas()
	var f := Feitos.new()
	f.registrar("achou", "carroca", "fundo", 1)
	for i in 5: f.registrar("matou", "coelho", "borda", 1)
	f.registrar("venceu_grupo", "trilha", "borda", 1)
	for i in 3:
		if m.entregar(f).is_empty(): return false
	return m.atual().is_empty() and m.entregar(f).is_empty()
```
`testes/test_relogio.gd`
```gdscript
extends RefCounted
func test_ciclo() -> bool:
	var r := Relogio.new()
	r.avancar(719.0)
	var claro := not r.eh_noite()
	r.avancar(1.0)
	var escuro := r.eh_noite()
	r.avancar(480.0)
	return claro and escuro and r.dia == 2 and not r.eh_noite()
func test_dormir() -> bool:
	var r := Relogio.new()
	r.dormir_ate("noite")
	var hoje := r.eh_noite() and r.dia == 1
	r.dormir_ate("noite")
	var amanha := r.eh_noite() and r.dia == 2
	r.dormir_ate("manha")
	return hoje and amanha and r.dia == 3 and not r.eh_noite()
```

- [ ] **Step 3:** Rodar e ver falhar. Implementar.
- [ ] **Step 4:** Rodar (`39 testes, 0 falhas`). Commit.

### Task 7: Partida e salvamento

**Files:** Create `nucleo/partida.gd`, `nucleo/salvamento.gd`, `jogo/jogo.gd`. Modify `project.godot` (autoload `Jogo`), `atores/jogador.gd`. Test: `testes/test_partida.gd`, `test_salvamento.gd`.

**Interfaces — Produces:**
- `Partida.new(habilidades: Dictionary, missoes: Array)`: `progressao`, `arvore`, `feitos`, `inventario`, `missoes`, `relogio`, `equipadas: Array` (4), `suprema: String`, `equipar(casa: int, id: String) -> bool`, `equipar_suprema(id: String) -> bool`, `devolver_pontos(preco: int) -> bool`, `exportar() -> Dictionary`, `importar(d: Dictionary)`
- `Salvamento`: `static gravar(caminho: String, dados: Dictionary) -> bool`, `static carregar(caminho: String) -> Dictionary` (vazio se não houver nada legível)
- `Jogo`: `partida: Partida`, `espaco: int`, `nova(espaco: int)`, `carregar(espaco: int) -> bool`, `salvar() -> bool`. Caminho `user://espaco_%d.json`, de 1 a 3.

- [ ] **Step 1:** Escrever os testes.

`testes/test_salvamento.gd`
```gdscript
extends RefCounted
const C := "user://teste_salvamento.json"
func _limpar() -> void:
	for s in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(C + s): DirAccess.remove_absolute(C + s)
func _estragar(t: String) -> void:
	var f := FileAccess.open(C, FileAccess.WRITE)
	f.store_string(t)
	f.close()
func test_ida_e_volta() -> bool:
	_limpar()
	return Salvamento.gravar(C, {"nivel": 3, "nome": "Tenshō"}) and int(Salvamento.carregar(C).nivel) == 3 and Salvamento.carregar(C).nome == "Tenshō"
func test_arquivo_cortado_usa_a_copia() -> bool:
	_limpar()
	Salvamento.gravar(C, {"nivel": 3})
	Salvamento.gravar(C, {"nivel": 4})
	_estragar("{\"nivel\": 4")
	return int(Salvamento.carregar(C).nivel) == 3
func test_gravar_por_cima_de_estragado_preserva_a_copia() -> bool:
	_limpar()
	Salvamento.gravar(C, {"nivel": 3})
	Salvamento.gravar(C, {"nivel": 4})
	_estragar("")
	Salvamento.gravar(C, {"nivel": 5})
	_estragar("lixo")
	return int(Salvamento.carregar(C).nivel) == 3
func test_sem_arquivo() -> bool:
	_limpar()
	return Salvamento.carregar(C).is_empty()
```
`testes/test_partida.gd`
```gdscript
extends RefCounted
const C := "user://teste_partida.json"
func _nova() -> Partida:
	return Partida.new(JSON.parse_string(FileAccess.get_file_as_string("res://dados/habilidades.json")), JSON.parse_string(FileAccess.get_file_as_string("res://dados/missoes.json")))
func test_salva_e_volta_igual() -> bool:
	var p := _nova()
	p.progressao.ganhar(700)
	p.arvore.comprar("shunpo", 5)
	p.equipar(2, "shunpo")
	p.feitos.registrar("sobreviveu", "lycaon", "fundo", 3)
	p.equipar_suprema("vazio_ilimitado")
	p.inventario.ouro = 77
	p.inventario.adicionar("pocao", 2)
	p.missoes.indice = 1
	p.relogio.avancar(800.0)
	Salvamento.gravar(C, p.exportar())
	var q := _nova()
	q.importar(Salvamento.carregar(C))
	return q.exportar() == p.exportar() and q.suprema == "vazio_ilimitado" and q.equipadas == ["", "", "shunpo", ""]
func test_equipar() -> bool:
	var p := _nova()
	p.arvore.comprar("shunpo", 5)
	return not p.equipar(0, "chidori") and p.equipar(0, "shunpo") and p.equipar(3, "shunpo") and p.equipadas == ["", "", "", "shunpo"] and not p.equipar_suprema("kamehameha")
func test_devolver_pontos_cobra_e_desequipa() -> bool:
	var p := _nova()
	p.arvore.comprar("shunpo", 5)
	p.equipar(0, "shunpo")
	var sem_ouro := p.devolver_pontos(100)
	p.inventario.ouro = 100
	return not sem_ouro and p.devolver_pontos(100) and p.inventario.ouro == 0 and p.equipadas == ["", "", "", ""] and p.arvore.pontos_livres(5) == 4
```

- [ ] **Step 2:** Rodar e ver falhar.
- [ ] **Step 3:** Implementar. `gravar` escreve em `.tmp`, move o arquivo atual para `.bak` **só se ele for legível**, e renomeia o `.tmp`. `carregar` usa o `.bak` quando o principal não abre. JSON devolve números com vírgula: converter para `int` ao importar.
- [ ] **Step 4:** Ligar `Jogador` à `Partida`: vida máxima, nível e dano da espada. Matar dá experiência, ouro e o feito `matou`. Chamar `Jogo.salvar()` ao subir de nível, liberar suprema e entregar missão; dormir e entrar na cidade salvam nas Tarefas 10 e 11. Carregar sempre põe o jogador na pousada.
- [ ] **Step 5:** Rodar (`46 testes, 0 falhas`). Commit.

### Task 8: As outras cinco habilidades comuns

**Files:** Create `habilidades/{shunpo,chidori,getsuga,azul,segunda_marcha}.gd/.tscn`. Modify `atores/jogador.gd` (usa `partida.equipadas`). Test: `testes/test_habilidades.gd`.

**Interfaces:** Consumes `Habilidade`, `Monstro.puxar`, `Jogo.partida`. Produces `Jogador.mover_ate(destino: Vector3) -> Vector3`: teste de colisão com o corpo inteiro, devolve onde parou.

| Habilidade | Regra | Efeito visual |
|---|---|---|
| Shunpo | 6 m na direção do movimento, invulnerável | Some em riscos pretos e reaparece |
| Chidori | Investida de 8 m, ×3,0 no primeiro alvo | Raios azul-claros na mão, trilha no chão |
| Getsuga Tenshō | Projétil em lua crescente, 15 m, atravessa inimigos, ×2,0 | Lua azul e branca com borda escura |
| Azul | Puxa inimigos em 7 m por 1,5 s, ×1,0 no fim. Chefe não é puxado | Esfera azul que entorta o ar |
| Segunda Marcha | 8 s: +30% de velocidade e de dano, gasta 15% da vida atual | Vapor e pele avermelhada |

- [ ] **Step 1:** Testes: `test_shunpo_para_na_parede`, `test_chidori_para_na_parede`, `test_getsuga_atravessa` (2 goblins em fila feridos), `test_azul_junta` (3 goblins terminam a até 1,5 m do ponto), `test_segunda_marcha_nao_mata` (com 1 de vida, continua com 1), `test_so_usa_equipada`.
- [ ] **Step 2:** Rodar e ver falhar. Implementar as cinco.
- [ ] **Step 3:** Rodar (`52 testes, 0 falhas`), ver cada uma na arena, gravar uma imagem de cada para o autor. Commit.

### Task 9: Coelho Vorpal, bruto, grupos e reaparecimento

**Files:** Create `atores/coelho.gd/.tscn`, `atores/bruto.tscn`, `mundo/grupo.gd`. Test: `testes/test_monstros.gd`.

**Interfaces — Produces:** `Grupo` (`Node3D`): `ids: Array[String]`, `nome_grupo: String`, sinal `vencido(nome_grupo: String)`, reaparece 180 s após a última morte se o jogador estiver a mais de 40 m e fora da vista. Um `Grupo` vencido registra o feito `venceu_grupo`.

- [ ] **Step 1:** Testes: `test_grupo_reaparece_longe` e `test_grupo_nao_reaparece_na_vista` (com relógio acelerado), `test_bruto_nao_e_interrompido`, `test_so_dois_atacam_juntos` (de 4 goblins, no máximo 2 em `preparando` ou `atacando`), `test_grupo_da_trilha_registra_feito`.
- [ ] **Step 2:** Rodar e ver falhar. Implementar. Coelho: esferas, cápsulas, orelhas longas e lâmina, com salto animado por `Tween`. Bruto: `Barbarian.glb` a 130%, pele verde.
- [ ] **Step 3:** Rodar (`57 testes, 0 falhas`), lutar contra cada um. Commit.

### Task 10: Mundo contínuo, dia e noite

**Files:** Create `mundo/mundo.tscn/.gd`, `mundo/firstia.tscn`, `mundo/floresta.tscn`, `mundo/ceu.gd`, `mundo/bau.tscn/.gd`. Test: `testes/test_mundo.gd`.

**Interfaces — Produces:** `Mundo.local_de(ponto: Vector3) -> String` (`firstia`, `borda`, `fundo`, `clareira`), `Mundo.levar_para_pousada()`, sinal `local_mudou(local: String)`. Entrar em `firstia` salva.

- [ ] **Step 1:** Testes: `test_caminho_ate_a_clareira` (navegação ligada do portão à clareira, de 280 a 330 m em linha reta), `test_monstro_nao_entra_na_cidade`, `test_queda_volta_ao_chao` (abaixo de −20 m, volta ao último chão firme sem perder vida), `test_bau_abre_uma_vez` (o feito `abriu` impede repetir após carregar), `test_derrota_volta_a_pousada` (100 de ouro vira 90, vida cheia).
- [ ] **Step 2:** Rodar e ver falhar. Montar o terreno. Casas, muralha e portão: KayKit Medieval Hexagon 1.0 (CC0), ampliados. Árvores, plantas e pedras: Stylized Nature MegaKit Standard, de Quaternius (CC0, em glTF, baixado do OpenGameArt). Copiar só os arquivos usados: clonar o pacote KayKit inteiro falha no Windows por caminho longo.
- [ ] **Step 3:** Três pontos fora da trilha com baú, um deles com vista para a clareira. Árvores em `MultiMeshInstance3D`.
- [ ] **Step 4:** Sol, céu e neblina seguindo `Relogio`. A noite fica azulada, mas legível.
- [ ] **Step 5:** Rodar (`62 testes, 0 falhas`), andar da pousada à clareira de dia e de noite. Commit.

### Task 11: Vida em Firstia

**Files:** Create `dados/moradores.json`, `atores/morador.tscn/.gd`, `interface/conversa.tscn/.gd`, `interface/loja.tscn/.gd`, `mundo/quadro_missoes.gd`, `mundo/pousada.gd`. Test: `testes/test_cidade.gd`.

**Interfaces:** Consumes `Inventario`, `Missoes`, `Relogio`, `Partida.devolver_pontos`. Produces `Loja.comprar(id: String) -> bool`, `Pousada.dormir(periodo: String)`: cura, avança o relógio, renova o chefe e salva.

- [ ] **Step 1:** Testes: `test_sexta_pocao_nao_cobra`, `test_espada_nao_regride` (com a espada 3, a 2 não é vendida), `test_vender_item`, `test_entregar_missao_paga_uma_vez`, `test_dormir_cura_e_salva`.
- [ ] **Step 2:** Rodar e ver falhar. Implementar com 8 moradores, 2 ou 3 falas cada, usando outros modelos VRoid CC0 e as mesmas animações do herói. Pelo menos um insinua Lycaon e outro o Rei Goblin, sem entregar a condição.
- [ ] **Step 3:** Rodar (`67 testes, 0 falhas`), fazer a primeira missão do início ao fim. Commit.

### Task 12: Árvore, inventário e menu

**Files:** Create `DIRECAO.md`, `interface/tema.tres`, `interface/arvore.tscn/.gd`, `interface/inventario.tscn/.gd`, `interface/menu.tscn/.gd`. Modify `interface/hud.tscn`. Test: `testes/test_interface.gd`.

- [ ] **Step 1:** Buscar no Refero e no 21st.dev referências de interface de jogo e abrir as imagens. Registrar em `DIRECAO.md` paleta, tipografia e layout com a origem de cada um. Sem serifa decorativa e sem roxo com degradê.
- [ ] **Step 2:** Testes: `test_suprema_bloqueada_mostra_pista` ("???" e a pista, nunca o nome), `test_comprar_atualiza_pontos`, `test_menu_pausa_o_mundo`, `test_espaco_vazio_nao_carrega`, `test_nova_partida_pede_confirmacao` (em espaço ocupado).
- [ ] **Step 3:** Rodar e ver falhar. Implementar. Menu com 3 espaços, volume, sensibilidade do mouse e tela cheia. Tudo navegável por teclado, com foco visível.
- [ ] **Step 4:** Rodar (`72 testes, 0 falhas`), conferir em 1920x1080 e 1280x720. Commit.

### Task 13: Rei Goblin e Kamehameha

**Files:** Create `atores/rei_goblin.gd/.tscn`, `habilidades/kamehameha.gd/.tscn`. Modify `mundo/floresta.tscn`. Test: `testes/test_rei_goblin.gd`.

**Interfaces:** Consumes `LutaChefe`, `Feitos`, `Monstro`. A luta começa ao entrar na clareira. Sair ou cair chama `abandonar()` e devolve a vida ao chefe.

- [ ] **Step 1:** Testes: `test_segunda_fase_em_metade_da_vida` (em 450, chama 2 goblins uma vez), `test_vitoria_sem_pocao_libera`, `test_vitoria_com_pocao_nao_libera`, `test_fugir_recomeca_a_luta`, `test_volta_ao_dormir`, `test_kamehameha_recarga` (180 s, ×1,5 a cada 0,25 s por 3 s, 20 m).
- [ ] **Step 2:** Rodar e ver falhar. Implementar. Rei: `Barbarian.glb` a 170%, coroa e capa. Três ataques com preparação distinta: machadada, giro e investida. Na segunda fase, 25% mais rápido.
- [ ] **Step 3:** Kamehameha: 1,2 s de carga com luz crescente nas mãos, feixe azul com núcleo branco. Aviso grande ao liberar a suprema.
- [ ] **Step 4:** Rodar (`78 testes, 0 falhas`), vencer com e sem poção. Commit.

### Task 14: Lycaon e Vazio Ilimitado

**Files:** Create `atores/lycaon.gd/.tscn`, `mundo/nevoa.tscn/.gd`, `habilidades/vazio_ilimitado.gd/.tscn`. Test: `testes/test_lycaon.gd`.

**Interfaces:** Consumes `EncontroLycaon`, `Relogio.eh_noite()`. Área circular de 25 m de raio no fundo da floresta. Atravessar a névoa é possível e encerra o encontro.

- [ ] **Step 1:** Testes: `test_so_aparece_a_noite`, `test_pausa_nao_conta_tempo`, `test_sobreviver_registra_e_libera` (tempo acelerado), `test_nao_morre` (10.000 de dano, continua em pé), `test_alcanca_parado_em_qualquer_ponto` (jogador imóvel em 8 pontos da área é ferido em até 10 s), `test_amanhecer_nao_interrompe`, `test_vazio_paralisa` (goblin 6 s, Rei Goblin 2 s, Lycaon 0 s).
- [ ] **Step 2:** Rodar e ver falhar. Implementar. `Wolf.fbx` a 300%, preto-azulado, olhos acesos e fumaça. Mordida, salto e sumiço nas sombras, movidos por `Tween`, cada um com aviso visível.
- [ ] **Step 3:** Vazio Ilimitado: raio de 12 m, o mundo vira espaço escuro com riscos de luz por 6 s. Transição de 0,4 s, sem piscar em sequência.
- [ ] **Step 4:** Rodar (`85 testes, 0 falhas`), sobreviver uma vez de verdade. Commit.

### Task 15: Som, desempenho e entrega

**Files:** Create `sons/`, `testes/medir_quadros.gd`. Modify `CREDITOS.md`, `README.md`.

- [ ] **Step 1:** Sons gratuitos para golpes, esquiva, passos, monstros, menus e cada uma das 8 habilidades. Música para cidade, floresta, noite e chefe.
- [ ] **Step 2:** `medir_quadros.gd`: fundo da floresta, 8 monstros ativos, 60 s em 1920x1080 na RTX 3050. Esperado: 99% dos quadros em até 16,7 ms, com a sincronização vertical desligada na medição.
- [ ] **Step 3:** Se não atingir: reduzir, nesta ordem, sombras distantes, densidade da vegetação e neblina volumétrica. Medir de novo.
- [ ] **Step 4:** Exportar e, no `.exe`, jogar do nível 1 ao Rei Goblin. Fechar e abrir no meio e conferir os 5 itens de "Pronto quando" da spec, um por um.
- [ ] **Step 5:** Rodar toda a suíte (`85 testes, 0 falhas`). Commit.
