# Parte 1: Lutar e evoluir

RPG de ação 3D em mundo aberto, solo e offline, para PC. "Fronteira" é nome provisório.

Itens marcados **[autor]** foram decididos por quem pediu o jogo. **[proposta]** são escolhas de quem escreveu este documento, abertas a correção. As propostas mostradas na conversa e não contestadas continuam marcadas como proposta.

## Intenção

- **[autor]** Um RPG de mundo aberto com escolhas livres do que fazer, mais próximo de Shangri-La Frontier, com a liberdade de Baldur's Gate 3.
- **[autor]** Começar pela primeira cidade e uma floresta com monstros, para matar, subir de nível e ganhar habilidades inspiradas em animes.
- O motivo por trás do pedido não foi dito. Este documento supõe que o jogo é para uso próprio, por gosto pelo gênero. **[proposta]**

## Onde esta parte se encaixa

Ordem aprovada **[autor]**. Cada parte é jogável e as partes 2 e 3 terão desenho próprio.

1. **Lutar e evoluir** (este documento): cidade pequena, floresta, combate, níveis, árvore, 8 habilidades, chefe.
2. **Trabalhar:** cavernas, minérios, profissões (minerador, ferreiro, alquimista).
3. **Ser lembrado:** moradores com memória, reputação, roubo, crimes, missões com consequência.

## Objetivos

- Bater, desviar e usar habilidades é gostoso por si só, antes de qualquer recompensa.
- Dois jogadores no nível 10 podem ter combinações de habilidades diferentes.
- Conseguir uma suprema é uma façanha lembrada, não uma compra.
- O jogo abre por um `.exe` no Windows, sem instalar nada.

## Fora desta parte

Online, dois jogadores, cavernas, profissões, reputação, roubo, ataque a moradores, dublagem, criador de personagem, controle (gamepad), outros idiomas além de português do Brasil.

## O que seria fracasso mesmo funcionando

- Combate em que ficar parado clicando resolve.
- Suprema que transforma toda luta em um botão.
- Subir de nível só por repetição, sem nada a descobrir na floresta.
- Efeitos de habilidade genéricos, que não lembram o anime de origem.

## Formas consideradas

| Forma | Ganha | Perde |
|---|---|---|
| **Godot, 3D estilo anime (escolhida) [autor]** | Gratuito, leve, já traz física, animação e navegação; cenas e código em texto, testáveis por linha de comando | Menos modelos prontos; visual depende de boa seleção |
| Unreal, 3D realista | Melhor teto visual | Pesado no PC do autor; muito trabalho manual no editor |
| Navegador, 3D simples | Abre num link; início rápido | Muito a montar à mão; piora conforme o mundo cresce |

## Restrições

- PC de referência: RTX 3050 de notebook, i5-11400H, 24 GB de RAM, Windows 11. Meta: 60 quadros por segundo em 1920x1080. **[proposta]**
- Versão estável mais recente do Godot 4 na data da instalação, fixada no README. GDScript. **[proposta]**
- Modelos, animações e sons gratuitos, de preferência CC0, com origem e licença listadas em `CREDITOS.md`. Nada extraído de jogos ou animes. **[proposta]**
- **[autor]** Nomes e referências dos animes podem ser usados. Todos os nomes exibidos ficam em arquivos de dados, para poderem ser trocados antes de uma eventual publicação. **[proposta]**

## O mundo

```
[ Firstia ] ── portão ── [ Borda da floresta ] ── [ Fundo da floresta ] ── [ Clareira do chefe ]
  sem luta                coelhos, goblins         goblins, brutos          Rei Goblin
                          níveis 1 a 5             níveis 5 a 8             à noite, no fundo: Lycaon
```

Tudo em **[proposta]**, salvo a existência da cidade e da floresta:

- Um mapa contínuo, sem tela de carregamento entre cidade e floresta. A floresta tem cerca de 300 m do portão à clareira, 50 segundos correndo a 6 m/s sem parar.
- **Firstia:** praça, ferreiro, loja, pousada, quadro de missões e cerca de 8 moradores. Cada morador tem 2 ou 3 falas fixas, e algumas dão pistas das supremas.
- **Descoberta:** três pontos fora da trilha com baú, um deles com vista para a clareira.
- **Dia e noite:** ciclo de 20 minutos, 12 de dia e 8 de noite. Dormir na pousada leva à próxima manhã ou à próxima noite, à escolha.
- Monstros comuns reaparecem 3 minutos depois de mortos, só longe da vista do jogador. O chefe volta ao dormir.

## Combate

Tempo real, câmera atrás do personagem, teclado e mouse. **[autor: tempo real e estilo; proposta: detalhes]**

| Ação | Tecla padrão |
|---|---|
| Mover, correr | WASD, Shift |
| Ataque leve (sequência de 3), ataque pesado | Botão esquerdo, botão direito |
| Pulo | Espaço **[autor]** |
| Esquiva | Ctrl **[autor]** |
| Travar mira | Tab |
| Habilidades comuns equipadas (até 4) | 1 a 4 |
| Suprema equipada (até 1) | R |
| Poção, interagir | Q, E |
| Árvore, inventário, pausa | K, I, Esc |

- **Vida:** 100 no nível 1, mais 15 por nível.
- **Fôlego:** 100. Esquiva custa 25 e correr gasta aos poucos; recupera 25 por segundo. Permite 4 esquivas seguidas.
- **Energia:** 100. Paga as habilidades; recupera 5 por segundo e um pouco a cada golpe acertado.
- **[autor]** O herói pula, e o combate também acontece no ar: pulo duplo, pairar e ataque aéreo entram como habilidades, inspiradas em Shangri-La Frontier. O pulo simples sobe 2 m e tira o herói do alcance do goblin.
- **[autor]** Tomar dano pisca as bordas da tela em vermelho e treme a câmera.
- A esquiva tem um instante de invulnerabilidade. Esquivar no último momento desacelera o inimigo e devolve energia.
- Todo ataque inimigo tem preparação visível. Golpes fortes interrompem inimigos comuns.
- Acertos têm pausa curta, som, reação do inimigo e número de dano.

**Monstros**

| Monstro | Comportamento | Experiência |
|---|---|---|
| Coelho Vorpal | Rápido, salta mirando o pescoço, frágil | 10 |
| Goblin | Anda em grupo de 2 a 4, cerca o jogador | 20 |
| Goblin bruto | Lento, golpe pesado que não é interrompido | 45 |
| Rei Goblin (chefe) | Duas fases; na segunda chama goblins e fica mais rápido | 300 |
| Lycaon, o Caçador da Noite | Só à noite, no fundo da floresta. Não pode ser morto nesta parte | 0 |

**Lycaon:** ao encontrá-lo, uma névoa fecha a área. Sair dela encerra o encontro. Sobreviver 3 minutos faz com que ele reconheça o jogador e vá embora. Suas defesas impedem passar o tempo parado ou fora de alcance: ele alcança qualquer ponto da área.

**Derrota:** o jogador acorda na pousada com 10% menos ouro. Não perde nível, item nem habilidade.

## Evolução

- Nível máximo 10. Do nível N ao seguinte são `50 × N` de experiência, 2.250 no total.
- Rota de referência: cerca de 61 monstros comuns, as 3 missões (60, 120 e 200) e uma vitória sobre o chefe.
- Cada nível dá 1 ponto: 9 no nível 10. As comuns custam 11 no total, então não dá para ter todas.
- Na pousada, os pontos podem ser devolvidos por ouro.

**[autor]** Árvore livre, misturando animes, com as supremas por conquista.

| Comum | Origem | Efeito | Custo | Exige pontos já gastos |
|---|---|---|---|---|
| Respiração da Água | Demon Slayer | Sequência de cortes em arco, atinge vários | 1 | 0 |
| Shunpo | Bleach | Deslocamento instantâneo curto | 1 | 0 |
| Chidori | Naruto | Investida elétrica, dano alto em um alvo | 2 | 1 |
| Getsuga Tenshō | Bleach | Corte de energia à distância | 2 | 1 |
| Azul | Jujutsu Kaisen | Puxa inimigos para um ponto | 2 | 1 |
| Segunda Marcha | One Piece | Mais velocidade e dano por alguns segundos, gastando vida | 3 | 3 |

| Suprema | Efeito | Feito | Pista na árvore |
|---|---|---|---|
| Vazio Ilimitado (Jujutsu Kaisen) | Domínio em volta do jogador; paralisa inimigos por 6 s | Sobreviver 3 minutos contra Lycaon | "A noite respeita quem não cai." |
| Kamehameha (Dragon Ball) | Carrega e dispara um feixe contínuo | Vencer o Rei Goblin sem usar poção | "O rei só se curva a quem não bebe." |

- Supremas aparecem como "???" com a pista. Pontos não as compram. Só 1 equipada; recarga de 180 segundos.
- Vazio Ilimitado paralisa o chefe por 2 s em vez de 6 e não afeta Lycaon.
- Cada habilidade tem efeito visual e som próprios, reconhecíveis por quem viu o anime.

```
┌ ÁRVORE ───────────────────── Pontos: 2 ┐
│ [Água ✔]  [Shunpo]                     │
│ [Chidori ✔]  [Getsuga]  [Azul]         │
│ [Segunda Marcha: gaste 3 pontos]       │
│ SUPREMAS                               │
│ [???] "A noite respeita quem não cai." │
│ [???] "O rei só se curva..."           │
└────────────────────────────────────────┘
```

## Cidade, itens e missões

**[proposta]**

- **Ferreiro:** 3 espadas, de dano crescente. **Loja:** poções de vida, até 5 carregadas, e venda de itens dos monstros.
- **Missões, em sequência:** caçar 5 coelhos (60 de experiência); derrotar um grupo de goblins que ronda a trilha (120); achar uma carroça perdida no fundo da floresta (200). Também dão ouro.

## Registro de feitos

O jogo guarda uma lista do que o jogador fez: tipo, alvo, local e dia do jogo. Nesta parte ela libera as supremas e conta as missões. Na parte 3, alimenta a memória dos moradores. Nada além da lista é construído agora para isso.

## Salvamento

Um arquivo por jogo, 3 espaços. Salva sozinho ao dormir, entrar na cidade, subir de nível, liberar suprema e concluir missão. Carregar coloca o jogador na pousada. A gravação não pode corromper o arquivo anterior se o jogo fechar no meio.

## Aparência

3D colorido com contorno e sombra em faixas, como desenho animado. Modelos de um mesmo conjunto visual sempre que possível. Lycaon é um lobo adaptado com escala, cor e efeitos. Interface discreta: vida, fôlego, energia, habilidades e recargas. Título e textos sem fonte serifada decorativa.

## Primeiro risco a derrubar

Antes do mundo, montar uma arena vazia com o personagem, um goblin, ataque, esquiva e uma habilidade. O autor joga e diz se está gostoso. Só depois se constrói a floresta. A mesma etapa prova que os modelos e animações gratuitos escolhidos funcionam juntos.

## Pronto quando

1. O autor abre o `.exe`, sai de Firstia, chega ao nível 10 e derrota o Rei Goblin sem travar o jogo.
2. As 8 habilidades funcionam e as duas supremas saem pelos feitos descritos, e só por eles.
3. Fechar e abrir o jogo preserva nível, pontos, habilidades, itens, ouro, missões e feitos.
4. A meta de 60 quadros se mantém no fundo da floresta com 8 monstros na tela, no PC de referência.
5. Testes automáticos cobrem experiência, compra na árvore, feitos, dano e salvamento.

## Decisões de quem constrói

Organização do código, escolha dos modelos e sons, dano e vida de monstros, custo de energia e recargas das comuns, preços, textos das falas e disposição exata do mapa. Os números deste documento são ponto de partida e ficam em arquivos de dados, para ajuste depois que o autor jogar.
