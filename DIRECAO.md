# Direção visual da interface

Vale para tudo que é tela: HUD, conversa, árvore, inventário, pausa e menu inicial.

## De onde veio

**Exceção registrada:** a pesquisa no Refero, normalmente obrigatória, não foi feita. A conta está sem
assinatura (`NO_SUBSCRIPTION`) e o autor decidiu seguir sem ele em 31/12/2026. A exceção vale só para a
issue #13. A pesquisa abaixo é toda do 21st.dev, mais a régua do projeto.

**Régua:** as janelas de sistema de Shangri-La Frontier. No anime, a interface é parte do mundo: um painel
que o jogo projeta na frente do jogador. Daí vêm a janela translúcida, a linha clara e o texto curto. Nenhuma
arte, ícone ou logotipo do anime foi copiado.

| Referência | O que veio dela |
| --- | --- |
| [HUD Area Chart](https://21st.dev/@isaiahbjork/components/hud-area-chart-1) (2546) | O canto cortado a 45 graus, em cantos opostos |
| [Energy Meter](https://21st.dev/@educalvolpz/components/energy-meter) (24473) | A barra dividida em segmentos |
| [Animated HUD Targeting UI](https://21st.dev/@isaiahbjork/components/animated-hud-targeting-ui) (7489) | Os colchetes em volta do inimigo travado na mira |
| [Hud Status](https://21st.dev/@isaiahbjork/components/hud-status-1) (2549) | Rótulo pequeno, número grande, sem caixa em volta |
| [8bit Enemy Health Display](https://21st.dev/@theorcdev/components/8bit-enemy-health-display) (13891) | Nome e barra juntos em cima do inimigo |
| [Command Menu](https://21st.dev/@victor-teles/components/command-menu) (38984) | A linha de teclas no rodapé e um único item aceso por vez |
| [Interactive Character Switcher Card](https://21st.dev/@laziekiki/components/interactive-character-switcher-card) (27690) | Criação: o personagem no centro, grande, e as fichas dos lados |
| [Stepper](https://21st.dev/@cnippet-dev/components/stepper) (47508) e [Vertical Titled Stepper](https://21st.dev/@sean0205/components/c-stepper-15) (29815) | Criação: os passos ligados por uma linha que acende |
| [ColorSwatchPicker](https://21st.dev/@hero_ui/components/heroui-color-swatch-picker) (13883) | Criação: amostra escolhida com moldura por fora, sem tapar a cor |
| [Skills Showcase](https://21st.dev/@jatin-yadav05/components/skills-showcase) (9606) | Lista à esquerda, detalhe do item focado à direita |
| [World Map](https://21st.dev/@manuarora700/components/world-map) (999) | Mapa: lugares como pontos ligados por rotas curvas |
| [Live Visitors Map](https://21st.dev/@lumesec/components/geo-visitors) (45742) | Mapa à esquerda, o que se sabe do lugar à direita |
| [Interactive Map](https://21st.dev/@lovesickfromthe6ix/components/interactive-map) (3898) | Roda do mouse aproxima no ponteiro, arrastar move |
| [Quantity Stepper](https://21st.dev/@arihantcodes_1f7b8c4d/components/quantity-stepper) (29940) | Tirar e pôr pontos de atributo: um botão de cada lado, e segurar repete |
| [Increment Slider](https://21st.dev/@coss.com/components/p-slider-14) (29208) | A barra do atributo também aceita clique e arrasto |
| [Radar Chart](https://21st.dev/@arihantcodes_1f7b8c4d/components/radar-chart) (29837) | O feitio do herói de agora e o novo, um por cima do outro |
| [Spec Sheet](https://21st.dev/@isaiahbjork/components/spec-sheet) (39793) | Comparar peças marcando só a diferença, sem repetir a ficha inteira |
| [The Item](https://21st.dev/@felipemenezes098/components/the-item-one) (13273) | O valor e a variação na mesma linha |

As armaduras (issue #62) também ficaram sem o Refero, pelo mesmo motivo.

A busca por árvore de habilidades e por inventário de jogo no 21st.dev só trouxe árvores de arquivo e grades
de loja. O desenho dessas duas telas vem da regra do próprio jogo, explicada em "Telas".

## Paleta

Cada cor tem um trabalho e não aparece fora dele.

| Nome | Cor | Trabalho | Origem |
| --- | --- | --- | --- |
| Tinta | `#0A1417`, 90% | Fundo de janela e texto sobre item aceso | Janela de sistema da régua, puxada para o verde-petróleo da floresta |
| Tinta clara | `#16282D` | Linha, casa e trilho de barra | Um passo acima da tinta |
| Holograma | `#A9F0E6` | Foco e contorno. Só o que está escolhido fica cheio desta cor | Régua; o item único aceso é do Command Menu |
| Texto | `#EAF4F1` | Texto principal | Contraste de 16 para 1 na tinta |
| Texto fraco | `#9DB5B3` | Texto de apoio | Contraste de 8 para 1 na tinta |
| Vida | `#E5484D` | Vida do herói e dos inimigos, e ação que apaga | Já era a cor da vida no jogo |
| Fôlego | `#6CCB5F` | Fôlego | Já era |
| Energia | `#4AA3F0` | Energia e recarga | Já era |
| Ouro | `#F5C04E` | Ouro, nível, ponto a gastar, recompensa e suprema | A mesma do contador de golpes |

Sem roxo nem índigo e sem degradê. O vermelho que escurece as bordas ao levar dano é o único degradê da
interface e tem função: avisar sem tapar o centro da luta.

## Tipografia

- **Chakra Petch** (600 e 700): títulos, números, botões e teclas. As pontas das letras são cortadas no mesmo
  ângulo dos painéis, então letra e janela parecem a mesma peça. É uma grotesca técnica pesada, a preferência
  registrada do autor.
- **Barlow** (500 e 600): falas e descrições. Vem do desenho das placas de estrada, lê bem pequena.

As duas têm licença aberta (SIL OFL 1.1), estão em `interface/fontes/` e registradas em `CREDITOS.md`. Sem
fonte serifada. Tamanhos em 1920x1080: 104, 44, 28, 22 e 18. Nada abaixo de 18, que vira 12 em 1280x720.

## Forma

- Janela com dois cantos cortados, superior direito e inferior esquerdo. Botão, casa e barra repetem o corte
  em tamanho menor. Nenhum canto arredondado.
- Linha fina de 2 px na cor holograma em volta da janela, sem brilho e sem sombra solta.
- Barras inclinadas, com segmentos. O dano recém-levado fica em branco por um instante antes de sumir.
- Ícone de habilidade: traço único, mesma espessura, desenhado neste projeto. Ícone de item: foto do próprio
  modelo 3D do jogo.

## Telas

- **Luta:** o centro fica livre. Vida, fôlego, energia e nível no alto à esquerda, missão no alto à direita,
  chefe no alto ao centro, casas e poções embaixo à direita.
- **Árvore:** a regra do jogo libera a habilidade pelo total de pontos já gastos, não por uma ligação entre
  duas delas. Então a tela mostra faixas separadas por portões ("1 ponto gasto", "3 pontos gastos") que
  acendem, em vez de fingir linhas que não existem. As supremas ficam à parte, seladas, com "???" e a pista.
- **Inventário:** o herói de corpo inteiro com a arma que está usando, e os itens ao lado. As oito armas usam o
  mesmo desenho de tela: mudam o ícone, tirado do próprio modelo 3D, o nome e a descrição. A câmera do herói
  recua só para o cajado, a espada longa, o machado e a lança, que não cabiam. A busca no 21st.dev (Filter Grid 23525, Inventory
  Table 29962, The Item one 13273) não trouxe nada melhor que a lista com detalhe já adotada.
- **Mapa:** a pintura ocupa a tela; painel, números e nomes são do sistema, por cima dela. Dois níveis com a
  mesma névoa: no continente o relevo se adivinha por baixo, porque todo mundo em Firstia sabe que ele existe;
  na região não se vê nada, porque ali a graça é andar. Caminho conhecido é linha, caminho de ouvir falar é
  pontilhado. O ouro marca só a missão. As pinturas são próprias, geradas por `ferramentas/mapa`, e a da região
  sai do terreno do jogo em escala real. Vale a mesma exceção do Refero (issue #57).
- **Ficha do herói:** quem ele é à esquerda, de corpo inteiro sobre anéis projetados no chão, e os pontos à
  direita. Os anéis giram devagar porque são o holograma ligado, não enfeite de canto.
- **Pontos de atributo:** nove linhas em trios, com a sigla do anime numa placa. O que já é do herói tem a cor
  do atributo; o que está entrando é ouro, até confirmar. Ao lado, cada valor de agora, o novo e a diferença,
  e o feitio do herói comparado ao de um herói comum, que é o anel claro. É um componente só
  (`interface/distribuidor.gd`), usado na ficha e na criação.
- **Armaduras:** os quatro lugares do corpo ficam ao lado do herói, que veste a peça na hora. O detalhe
  mostra a defesa e, em verde ou vermelho, a diferença para a peça em uso no mesmo lugar.
- **Menu inicial:** o herói parado diante da fronteira, com a floresta na frente. O mundo do jogo é o fundo.

- **Criação de personagem (#56):** uma pergunta por passo à esquerda, o herói sobre o disco do sistema no
  meio e a ficha à direita. A ficha só conta o que o jogador já escolheu. Cada barra vai do pior ao melhor
  valor que alguma combinação alcança, e o número diz a diferença real. Na aparência a ficha sai e a câmera
  chega perto; numa linha de cor, o lugar dela vira o ajuste livre de matiz, saturação e brilho. Barra
  contínua é `Seletor.criar_barra`; o botão que leva adiante é tingido de holograma, as opções não.
  O Refero continuou sem assinatura; a pesquisa foi toda no 21st.dev.
- **Roupa do herói:** nada moderno. Linho, couro, lã e metal, em peças separadas que qualquer corpo veste
  (`ferramentas/aparencia/trajes.py`). Duas cores por traje mais a do detalhe; couro e metal são fixos.
- **Abertura (#56):** faixas pretas, o mundo do jogo como cenário e até três linhas de texto. Segurar pula.

## Movimento

- O que o jogador abre pela tecla aparece na hora. Árvore, inventário e pausa são abertos centenas de vezes.
- Só o que o jogo anuncia tem entrada: nome da região, subida de nível, missão e suprema. A linha abre do
  centro para fora e o texto surge dentro dela.
- Casa que termina de recarregar dá um lampejo curto, porque isso é informação.

## No que difere dos anteriores

Não há outro `DIRECAO.md` nos repositórios vizinhos para comparar. Em relação à interface que o jogo tinha,
sai a aparência cinza padrão do Godot e entra um sistema só, usado por todas as telas.
