# Créditos

Modelos, animações e sons usados no projeto, com origem e licença, conforme as Global Constraints
do plano.

## Modelos e animações

| Arquivo | Origem | Licença |
|---|---|---|
| `modelos/personagens/heroi.glb` | VRoid Project — `HairSample_Male` (decisão do autor, 29/12/2026). Obtido via hub.vroid.com, exportado de `.vrm` para `.glb` sem plugin. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/animacoes/heroi.res` | Animações transferidas (ver `ferramentas/transferir_animacoes.gd`) de Universal Animation Library 1 e 2, por Quaternius (quaternius.com), para o esqueleto de `heroi.glb`. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/personagens/Rogue.glb` | KayKit — Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Obtido via github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 (commit `672074b`), mirror oficial do pacote listado na Godot Asset Library. Recolorido e com cabeça, orelhas, nariz e presas montados por código (`mundo/aparencia/goblin.gd`), para servir de goblin. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/personagens/Barbarian.glb` | KayKit — Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Mesmo pacote e commit de `Rogue.glb` (`672074b`). Recolorido e transformado por código (`mundo/aparencia/goblin.gd`), para servir de bruto e de Rei Goblin (coroa, capa e ombreiras feitas em `atores/rei_goblin.gd`). | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/natureza/CommonTree_1.gltf`, `CommonTree_3.gltf`, `CommonTree_5.gltf`, `Pine_2.gltf`, `Pine_4.gltf`, `TwistedTree_2.gltf`, `DeadTree_3.gltf`, `Rock_Medium_1.gltf`, `Rock_Medium_2.gltf`, `Rock_Medium_3.gltf`, `Bush_Common.gltf`, `Fern_1.gltf`, `Grass_Common_Tall.gltf`, `Flower_3_Group.gltf`, `Clover_1.gltf`, `Pebble_Round_1.gltf` (com os `.bin` e as texturas correspondentes) | Stylized Nature MegaKit [Standard], por Quaternius (quaternius.com). Baixado via OpenGameArt (opengameart.org/content/stylized-nature-megakit); arquivo já estava em `.ferramentas/modelos-baixados/stylized_nature.zip`. Árvores, pedras e plantas espalhadas pela floresta em `MultiMeshInstance3D` (Tarefa 10). | CC0 1.0 Universal — domínio público, livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/vila/` (peças modulares de casas, telhados, escadas e cercas) | Medieval Village MegaKit [Standard], por Quaternius (quaternius.com). Baixado via opengameart.org/content/medieval-village-megakit. Texturas reduzidas para no máximo 1024 px. | CC0 1.0 Universal — domínio público. |
| `modelos/objetos/` (móveis, ferramentas, poções, barracas e decoração) | Fantasy Props MegaKit [Standard], por Quaternius (quaternius.com). Baixado via opengameart.org/content/fantasy-props-megakit. Texturas reduzidas para no máximo 1024 px. | CC0 1.0 Universal — domínio público. |
| `modelos/moradores/` (`corpo_*`, `cabelo_*` e as texturas `rosto_*`, `pele_*`, `roupa_*`, `sapato_*`, `baixo_*`, `gola_*`, `nuca_*`, `enfeite_*`) | VRoid Project: `HairSample_Female`, `Sakurada Fumiriya`, `Sendagaya Shibu`, `Sendagaya Shino`, `Victoria Rubin`, `Vita` e `Vivi`, mais o corpo de `heroi.glb`. Convertidos por `ferramentas/converter_vrm.py`; roupas repintadas por `ferramentas/trajes_moradores.py`. | CC0 (Creative Commons Zero), livre para uso pessoal, educacional e comercial, sem exigência de atribuição. Licença lida nos metadados de cada `.vrm` (`licenseName: CC0`); o conversor recusa arquivo com outra licença. |
| `modelos/moradores/elmo.glb`, `escudo.glb`, `espada.glb`, `chapeu.glb`, `cajado.glb` (com as texturas `*_knight.png` e `*_mage.png`) | KayKit, Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Mesmo pacote e commit de `Rogue.glb` (`672074b`), peças separadas de `Knight.glb` e `Mage.glb`. | CC0 (Creative Commons Zero), livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/moradores/barba_*.glb`, `capa_*.glb`, `saia_*.glb`, `lanca.glb`, `ombreira.glb` | Geradas neste projeto por `ferramentas/trajes_moradores.py`. | Do projeto. |
| `modelos/animacoes/moradores.res` | Animações transferidas (ver `ferramentas/transferir_animacoes_moradores.gd`) de Universal Animation Library 1 e 2, por Quaternius (quaternius.com). | CC0 (Creative Commons Zero), livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/armas/sword_1handed.gltf`, `sword_2handed_color.gltf` (com os `.bin` e `knight_texture.png` correspondentes) | KayKit — Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Mesmo pacote de `Rogue.glb`. Segunda e terceira espadas do herói; a primeira é `modelos/objetos/Sword_Bronze.gltf`. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |

## Interface

| Arquivo | Origem | Licença |
|---|---|---|
| `interface/fontes/ChakraPetch-SemiBold.ttf`, `interface/fontes/ChakraPetch-Bold.ttf` | Chakra Petch, por Cadson Demak. Obtida do repositório google/fonts. Licença em `interface/fontes/OFL-ChakraPetch.txt`. | SIL Open Font License 1.1 — livre para usar e distribuir junto do jogo. |
| `interface/fontes/Barlow-Medium.ttf`, `interface/fontes/Barlow-SemiBold.ttf` | Barlow, por Jeremy Tribby. Obtida do repositório google/fonts. Licença em `interface/fontes/OFL-Barlow.txt`. | SIL Open Font License 1.1 — livre para usar e distribuir junto do jogo. |
| `interface/icones/*.svg` | Desenhados para este projeto. | Do próprio projeto. |
| `interface/icones/*.png` | Fotos dos modelos já creditados acima, tiradas por `ferramentas/fotografar_itens.gd`. | A mesma dos modelos (CC0). |
