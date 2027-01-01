# Nascer, viver na cidade e viajar

Complementa os desenhos anteriores. Onde discordarem, vale este. Pedido do autor em 01/01/2027, depois de jogar a 0.2.0. **[autor]** é decisão dele; **[proposta]** é de quem escreveu, porque ele pediu para não receber perguntas.

## O que o autor pediu

1. **[autor]** Movimento mais fluido, no combate e ao andar.
2. **[autor]** Mapa do mundo na tecla M, fiel ao anime.
3. **[autor]** Um começo com história e motivo. Casas em que se entra. Entrar na guilda e pegar missões lá dentro.
4. **[autor]** Criar o personagem antes de nascer, como no anime, com classes e subclasses de pontos fortes e fracos.
5. **[autor]** Arma inicial que combine com a classe: espada, arco, cajado de mago ou as mãos.
6. **[autor]** Depois disso tudo, o mapa geral: biomas, monstros, chefes de área e cidades, na lista dele (abaixo).

## Duas entregas

- **Parte 2, versão 0.3.0:** itens 1 a 5.
- **Parte 3, a partir da 0.4.0:** item 6, uma região por PR, na ordem da viagem. Só começa com a Parte 2 mesclada, porque o autor pediu nessa ordem.

Cada região da Parte 3 é uma cena própria, carregada ao cruzar a fronteira. Alternativas descartadas: um terreno contínuo só (a grade atual já leva 300 por 640 m; nove biomas não cabem em memória nem nos 60 quadros do PC alvo) e fases escolhidas em menu (quebra a viagem a pé, que é o que o anime mostra).

## Base comum, já pronta

- `dados/classes.json`: classes, subclasses, origens, armas e opções de aparência. Todo número e texto sai dali.
- `Personagem` (`nucleo/personagem.gd`): `atributos(p)`, `armas(p)`, `arma(p)`, `valido(p)`.
- `Partida.personagem`: `{nome, classe, subclasse, origem, arma, aparencia}`. Vazio nas partidas antigas: herói de espada, sem ajuste nenhum.
- `Partida.descobertos`: ids de cidades e regiões visitadas.
- `aparencia`: `{cabelo, pele, olhos, roupa}` em cor `#rrggbb`, `altura` em número, `penteado` e `mascara` em texto.

## 1. Movimento [proposta]

- Aceleração e freada curtas no lugar de velocidade instantânea; giro do corpo suave; menos controle no ar.
- Mistura entre animações, com a passada no ritmo da velocidade real, para o pé não patinar. Corrida usa `Sprint` quando couber.
- Câmera acompanha com leve atraso e abre um pouco o campo ao correr. Nada que enjoe.
- Pulo aceita o botão um instante antes de tocar o chão e um instante depois de sair da borda.
- No combate: depois da janela de acerto, andar, esquivar ou pular encurta a recuperação do golpe; os golpes se misturam em vez de cortar.
- O combate estava "quase perfeito": dano, janelas de acerto e de aparo não mudam.
- Interpolação de física ligada se medir melhor: com tela acima de 60 Hz o corpo anda aos trancos sem ela.

## 2. Mapa do mundo [proposta]

- Tecla M abre o Velho Continente: desenho próprio, cidades numeradas, regiões e caminhos entre elas. `dados/continente.json` guarda tudo.
- Lugar não visitado aparece encoberto; o atual é marcado com a posição e a direção do herói.
- Segundo nível: a região onde se está, com Firstia, campos, floresta e clareira em escala real.

## 3. Começo, casas e guilda [proposta]

- **História:** o herói é um desbravador. O povo dele chegou ao Velho Continente há muito tempo e perdeu quase tudo o que sabia. A guilda manda gente para além da muralha para recuperar o que ficou para trás. O uivo de Lycaon, à noite, é o que ninguém explica. Texto original, nada copiado do anime.
- Abertura curta, que dá para pular, seguida do nascimento conforme a origem: o **Andarilho** acorda na floresta, como no anime; os demais chegam pela estrada, diante do portão.
- Primeiro objetivo: apresentar-se na guilda. Só depois a primeira missão da caça aparece.
- **Guilda dos Caçadores:** interior completo, recepcionista no balcão e quadro de missões. O quadro da praça vira aviso que manda para a guilda. O capitão continua conversando, e quem entrega e paga é a guilda.
- **Casas:** toda construção com porta para a rua tem interior de verdade, na mesma cena, sem tela de carregamento. Andar de cima só onde fizer diferença.

## 4. Criação do personagem [proposta]

Ordem do anime: classe e subclasse, origem, arma inicial, aparência e nome. O herói aparece ao lado, já com a arma e as cores. Forças e fraquezas em texto e em barras. Serve só para partida nova.

### Acréscimo do autor, depois de ver a tela em teste

- **[autor]** Homem ou mulher, altura, peso, roupa (algumas prontas no início), cores e o que outro RPG permitiria.
- **[autor]** Pelo menos dez classes.
- **[autor]** Armadura equipada aparece no corpo.

Como fica [proposta]:
- `aparencia.corpo`: `homem` ou `mulher`, com rosto, corpo, penteados e roupas próprios. Nenhum atributo muda com o corpo.
- Altura, peso e músculos em controle contínuo, só no visual: cápsula e alcance são iguais para todos.
- Trocar de roupa troca a peça, não só a tinta: cima, baixo e calçado, cada um com cor própria. Roupas de mundo medieval; o moletom do modelo de origem sai das opções.
- Rosto, olhos, sobrancelha, barba, pintura de rosto e cicatriz, acessório de cabeça, e sorteio de tudo.
- Dez classes, vinte subclasses, em `dados/classes.json`.
- Armadura em quatro lugares: cabeça, tronco, braços e pernas. Cobre a roupa, serve nos dois corpos e em qualquer peso, aparece no mundo, no inventário e no menu, e soma defesa. Dá para esconder o elmo.

### Raças e pontos de atributo

- **[autor]** Raças com corpo pré-definido: altura, força e o resto.
- **[autor]** Pontos de atributo como no anime: força, agilidade, vitalidade, armadura.
- **[autor]** Trocar a roupa toda, e não só a peça de cima.

Como fica [proposta]:
- Seis raças em `dados/classes.json`: Humano, Elfo, Anão, Povo-Fera, Meio-Gigante e Draconiano. Escolher a raça põe altura, peso, músculos e traços (orelhas, cauda, chifres, escamas, barba); o jogador ajusta a partir daí.
- Nove atributos, com as siglas do anime: HP, MP, STM, STR, DEX, AGI, TEC, VIT e LUC. São 10 pontos ao nascer (15 para Humano) e 5 por nível, até 30 em cada.
- Cada arma tem o seu atributo; os outros ajudam um terço no dano. Técnica aumenta as habilidades.
- Armadura é a soma de vitalidade, classe, raça e peças equipadas, e aparece como número na ficha.
- Ficha do herói na tecla C. Quem paga para devolver pontos na pousada recebe também os de atributo.
- Partida antiga recebe os 5 pontos de cada nível que já subiu e não muda até gastá-los.
- A ordem da criação passa a ser: raça e corpo, classe, origem, atributos, arma, aparência e nome.

## 5. Armas [proposta]

| Arma | Como luta |
|---|---|
| Espada | A de hoje, sem mudança |
| Lâminas gêmeas | Uma em cada mão, sequência mais longa e rápida |
| Espada longa | Golpes lentos, arco e alcance maiores |
| Arco | Flecha com trajetória; segurar carrega; recua enquanto atira |
| Cajado | Projétil mágico; segurar concentra uma explosão em área |
| Machado de guerra | Pancadas lentas em arco largo, que quebram a postura do alvo |
| Lança | Estocadas de alcance longo; segurar avança atravessando |
| Punhos | Jab, direto, gancho e chute em sequência muito rápida, alcance curto |

- Todas mantêm clique, segurar, aparar, esquiva, combo no ar e habilidades.
- `atributos` muda vida, energia, fôlego, dano, velocidade e defesa. Sorte é a chance de crítico, que fere 1,8 vez.
- Loja e ferreiro vendem e reforçam a arma do herói, com os mesmos três níveis da espada.

## 6. O Velho Continente [autor]

| Região | Liga | Monstros | Chefe de área |
|---|---|---|---|
| Floresta Desenfreada | arredores de Firstia, caminho para Secondil | Vorpal Bunny, Goblin, Goblin Berserker, Redcap Goblin, Packhound, Executor Panther, Twinhead Tiger, Mimic Mantis, Blue Bunny-Eating Serpent | nenhum fixo; Lycagon ronda à noite |
| Deserto do Pântano Sombrio | Secondil e Thirdrema | Mud Frog, Toxic Eagle, Armored Larva | Mud Digger |
| Gruta da Floresta Prismática | Thirdrema e Fourfolkshire | Empire Bee, Quad Beetle | Clown Spider |
| Jardim Oculto (secreta) | dentro da Gruta | nenhum | Wezaemon, só na lua cheia |
| Ruína de Ferro da Divindade | Thirdrema e Sixenveldt | Suppression Drone; no Tearlight Lake, Lifestide Salmon e Lifestide Destrobster | Livestide Lake Serpent |
| Desfiladeiro das Almas Antigas | Fourfolkshire e Eighthold | Wyvern Zombie, General Dullahan | Humming Lich |
| Penhasco do Ninho de Cristal (secreta) | ligada ao Desfiladeiro | Crystal Scorpion | Golden Scorpion |
| Ruínas de Glórias Passadas | Eighthold e Eleventar | Worker, Cannonball e Sword Golem, Bug Bomb, Time Earner, Aegaeo | Overdress Golem |
| Ruína Sombria Estéril | Eleventar e Fifticia | Black Dragon, Hodragon, Contour Knight | Usurper Dragon |

- O Rei Goblin continua na clareira como chefe de missão, não como chefe de área.
- Cidades da lista: Firstia 1, Secondil 2, Thirdrema 3, Fourfolkshire 4, Sixenveldt 6, Eighthold 8, Eleventar 11, Fifticia 15. As de número 5, 7, 9, 10, 12, 13 e 14 não estão na lista do autor e ficam como marcas sem nome no mapa.

## Fora desta entrega

Jogar com outras pessoas, clãs, novo continente.
