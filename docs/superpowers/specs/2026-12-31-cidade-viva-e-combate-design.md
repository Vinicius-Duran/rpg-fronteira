# Cidade viva, mundo de verdade e combate com contra-ataque

Complementa o desenho da parte 1. Onde os dois discordarem, vale este. Pedido do autor em 31/12/2026, depois de jogar o mundo. **[autor]** é decisão dele; **[proposta]** é de quem escreveu.

## O que o autor pediu

- **[autor]** Shangri-La Frontier é a inspiração base e máxima do jogo todo.
- **[autor]** Firstia precisa parecer uma cidade de verdade. Não precisa ser enorme, mas cheia de prédios, no tamanho certo em relação ao herói. Dá para entrar em alguns: taberna, loja de armas, ferreiro, loja de poções.
- **[autor]** Moradores são donos das lojas; o jogador fala com eles e compra.
- **[autor]** O mundo do lado de fora está simples demais.
- **[autor]** Goblins colados na cidade não fazem sentido. Uma vila teria guarda.
- **[autor]** O ataque normal precisa de combo.
- **[autor]** Botão esquerdo: clique dá ataque normal, segurar dá ataque pesado. Botão direito: defesa, com esquiva; dá para parar o ataque, devolver o dano e atordoar o inimigo.
- **[autor]** Terminar todas as issues sem parar, em cinco frentes, com PR mesclada na `main` quando estiver certa.

## Combate [proposta]

- **Esquerdo:** soltar antes de 0,25 s é golpe leve; passar disso carrega e solta o pesado.
- **Combo leve de 5 golpes**, cada um com movimento diferente e um passo à frente; o último joga o inimigo para trás. Segurar no meio da sequência troca o próximo golpe por um finalizador pesado, diferente conforme o ponto do combo. A sequência zera depois de 0,8 s sem atacar. Contador de golpes na tela.
- **Direito:** passo rápido na direção do movimento; parado, firma a guarda no lugar. Os primeiros 0,20 s são a janela de aparar: o golpe recebido nela não fere, devolve o dano ao atacante e o atordoa (2 s; bruto 1,2 s; Rei Goblin 0,8 s; Lycaon não atordoa, mas o golpe é aparado). Faísca, som e pausa curta. Errar a janela custa fôlego e deixa um instante vulnerável, para não virar botão de apertar sem parar.
- Inimigo atordoado recebe dano dobrado do primeiro golpe pesado.
- **Ctrl** continua sendo a rolagem longa.
- Pulo duplo no nível 3, ataque aéreo no nível 4, pairar no nível 6: vêm com o nível, sem gastar pontos.

## O mundo [proposta]

| Região | `local_de` | z | O que há |
|---|---|---|---|
| Firstia | `firstia` | -60 a 40 | Cidade murada, x de -48 a 48. Portão em (0, 0, 40) |
| Campos | `campos` | 40 a 160 | Plantações, cercas, moinho ou celeiro, estrada, posto da guarda. Só coelhos, a partir de z 100 |
| Borda da floresta | `borda` | 160 a 270 | Goblins a partir de z 200, a 160 m do portão |
| Fundo da floresta | `fundo` | 270 a 400 | Goblins, brutos, carroça. Área de Lycaon: raio de 25 m em volta de `PontoLycaon` |
| Clareira | `clareira` | 400 a 470 | Rei Goblin, em `PontoRei` |

A floresta deixa de ser um corredor de 16 m: é aberta, com pelo menos 100 m de largura, relevo, clareiras, riacho, ruínas e trilhas. O limite do mapa é natural (penhasco, mata fechada, água), não parede invisível no meio do nada.

## Combinado entre as frentes

| Frente | Dona de | Issues |
|---|---|---|
| A. Cidade | `mundo/firstia.*`, prédios e interiores | nova |
| B. Mundo de fora | `mundo/floresta.*`, `mundo/ceu.gd`, `mundo/mundo.gd`, `mundo/grupo.gd` | nova |
| C. Combate | `atores/jogador.*`, `habilidades/` comuns, atordoar em `monstro.gd` | nova, 9, 19 |
| D. Moradores e telas | `atores/morador.*`, `interface/`, lojas, missões, `jogo/jogo.gd` | 12, 13 |
| E. Chefes | `atores/rei_goblin.*`, `atores/lycaon.*`, `mundo/nevoa.*`, supremas, o resto de `monstro.gd` | 14, 15 |

- **Pontos da cidade:** `Firstia/Postos/<nome>` (`taverneira`, `armeiro`, `ferreiro`, `alquimista`, `capitao`, `guarda_portao_1`, `guarda_portao_2`, `camponesa`, `anciao`, `viajante`), `Firstia/PontoPousada` e `Firstia/QuadroDeMissoes`. A os põe no lugar certo, com -Z apontando para onde o morador olha; D lê a posição e nunca escreve coordenada.
- **Pontos de fora:** `Floresta/PontoRei` e `Floresta/PontoLycaon`. B os posiciona em chão plano; E instancia chefe e névoa neles.
- **Altura do chão:** `Mundo.altura_em(x, z)`, de B. Zero na cidade, na área de Lycaon e na clareira.
- **Habilidades:** `Jogador.habilidades: Array` de 4 casas e `Jogador.suprema_equipada`, cada uma `Habilidade` ou `null`. `Jogador.reequipar()` relê `Partida.equipadas` e `Partida.suprema` e carrega `res://habilidades/<id>.tscn`. D chama `reequipar()` depois de mudar equipamento.
- **Poção:** tecla Q em `Jogador.usar_pocao()`, que emite o sinal `pocao_usada`. E escuta para o feito do Kamehameha.
- **Atordoar:** `Monstro.atordoar(segundos)`, de C. Chefes sobrescrevem. Quem está paralisado ou atordoado libera a vaga de ataque.
- **Telas:** enquanto uma tela está aberta, `Jogo.tela_aberta` é verdadeiro e o jogador ignora comandos.
