# Créditos

Modelos, animações e sons usados no projeto, com origem e licença, conforme as Global Constraints
do plano.

## Modelos e animações

| Arquivo | Origem | Licença |
|---|---|---|
| `modelos/personagens/heroi.glb` e as texturas `heroi_*.png`, que são as de dentro dele | VRoid Project — `HairSample_Male` (decisão do autor, 29/12/2026). Obtido via hub.vroid.com, exportado de `.vrm` para `.glb` sem plugin. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/animacoes/heroi.res` | Animações transferidas (ver `ferramentas/transferir_animacoes.gd`) de Universal Animation Library 1 e 2, por Quaternius (quaternius.com), e, nos golpes de duas mãos, de duas lâminas, no chute e na magia (`Duas_Maos_*`, `Laminas_*`, `Chute`, `Magia_*`), de KayKit, Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com), para o esqueleto de `heroi.glb`. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/personagens/Rogue.glb` e a textura dele, `Rogue_rogue_texture.png` | KayKit — Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Obtido via github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 (commit `672074b`), mirror oficial do pacote listado na Godot Asset Library. Recolorido e com cabeça, orelhas, nariz e presas montados por código (`mundo/aparencia/goblin.gd`), para servir de goblin. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/personagens/Barbarian.glb` e a textura dele, `Barbarian_barbarian_texture.png` | KayKit — Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Mesmo pacote e commit de `Rogue.glb` (`672074b`). Recolorido e transformado por código (`mundo/aparencia/goblin.gd`), para servir de bruto e de Rei Goblin (coroa, capa e ombreiras feitas em `atores/rei_goblin.gd`). | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/personagens/Wolf.fbx` | Animal Pack Vol.2, por Quaternius (quaternius.com). Obtido via opengameart.org/content/animated-animales-low-poly (publicado pelo próprio autor; arquivo idêntico ao do pacote, SHA-1 `cfd9393f`). Recolorido, ampliado e animado por código (`atores/corpo_lobo.gd`), para servir de Lycaon. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/natureza/CommonTree_1.gltf`, `CommonTree_3.gltf`, `CommonTree_5.gltf`, `Pine_2.gltf`, `Pine_4.gltf`, `TwistedTree_2.gltf`, `DeadTree_3.gltf`, `Rock_Medium_1.gltf`, `Rock_Medium_2.gltf`, `Rock_Medium_3.gltf`, `Bush_Common.gltf`, `Fern_1.gltf`, `Grass_Common_Tall.gltf`, `Flower_3_Group.gltf`, `Clover_1.gltf`, `Pebble_Round_1.gltf`, `CommonTree_2.gltf`, `CommonTree_4.gltf`, `Pine_1.gltf`, `Pine_3.gltf`, `Pine_5.gltf`, `TwistedTree_1.gltf`, `TwistedTree_4.gltf`, `DeadTree_1.gltf`, `DeadTree_5.gltf`, `Bush_Common_Flowers.gltf`, `Flower_4_Group.gltf`, `Grass_Common_Short.gltf`, `Grass_Wispy_Tall.gltf`, `Mushroom_Common.gltf`, `Mushroom_Laetiporus.gltf`, `Plant_1.gltf`, `Plant_1_Big.gltf`, `Plant_7_Big.gltf` (com os `.bin` correspondentes) e as texturas `modelos/natureza/*.png` | Stylized Nature MegaKit [Standard], por Quaternius (quaternius.com). Baixado via OpenGameArt (opengameart.org/content/stylized-nature-megakit); arquivo já estava em `.ferramentas/modelos-baixados/stylized_nature.zip`. Árvores, pedras e plantas espalhadas pela floresta em `MultiMeshInstance3D` (Tarefa 10). | CC0 1.0 Universal — domínio público, livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/vila/` (peças modulares de casas, telhados, escadas e cercas) | Medieval Village MegaKit [Standard], por Quaternius (quaternius.com). Baixado via opengameart.org/content/medieval-village-megakit. Texturas reduzidas para no máximo 1024 px. | CC0 1.0 Universal — domínio público. |
| `modelos/objetos/` (móveis, ferramentas, poções, barracas e decoração) | Fantasy Props MegaKit [Standard], por Quaternius (quaternius.com). Baixado via opengameart.org/content/fantasy-props-megakit. Texturas reduzidas para no máximo 1024 px. | CC0 1.0 Universal — domínio público. |
| `mundo/terreno/*.png` (grama, terra, mata, rocha, palha, ruído) | Geradas por `ferramentas/mundo/texturas.py`, deste repositório. | Próprias do projeto. |
| `mundo/terreno/alturas.res`, `cenario.scn`, `navegacao_*.res` | Gerados por `ferramentas/mundo/assar.gd`, deste repositório, com os modelos já creditados acima. | Próprios do projeto. |
| `modelos/moradores/` (`corpo_*`, `cabelo_*` e as texturas `rosto_*`, `pele_*`, `roupa_*`, `sapato_*`, `baixo_*`, `gola_*`, `nuca_*`, `enfeite_*`) | VRoid Project: `HairSample_Female`, `Sakurada Fumiriya`, `Sendagaya Shibu`, `Sendagaya Shino`, `Victoria Rubin`, `Vita` e `Vivi`, mais o corpo de `heroi.glb`. Convertidos por `ferramentas/converter_vrm.py`; roupas repintadas por `ferramentas/trajes_moradores.py`. | CC0 (Creative Commons Zero), livre para uso pessoal, educacional e comercial, sem exigência de atribuição. Licença lida nos metadados de cada `.vrm` (`licenseName: CC0`); o conversor recusa arquivo com outra licença. Confirmada também nas páginas oficiais da pixiv: `HairSample_Female` https://vroid.pixiv.help/hc/en-us/articles/4402614652569; `Sakurada Fumiriya` https://vroid.pixiv.help/hc/ja/articles/360014788554; `Vita` https://vroid.pixiv.help/hc/ja/articles/360014900113; `Sendagaya Shibu` https://vroid.pixiv.help/hc/ja/articles/360012381793; `Vivi` https://vroid.pixiv.help/hc/ja/articles/360014900273; `Victoria Rubin` https://vroid.pixiv.help/hc/ja/articles/360014900233; `Sendagaya Shino` https://vroid.pixiv.help/hc/ja/articles/360013482714. Cada página traz a renúncia da pixiv com o nome do modelo, mesmo onde o título hoje é `β Ver AvatarSample_2` (`Vivi`), `_3` (`Vita`) ou `_4` (`Victoria Rubin`); `HairSample_Female` está na lista de modelos CC0. Cópia dos arquivos, também como CC0: https://opengameart.org/content/vroid-studio-cc0-models. |
| `modelos/moradores/elmo.glb`, `escudo.glb`, `espada.glb`, `chapeu.glb` (com as texturas `*_knight.png` e `*_mage.png`) | KayKit, Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Mesmo pacote e commit de `Rogue.glb` (`672074b`), peças separadas de `Knight.glb` e `Mage.glb`; o chapéu foi recolorido. | CC0 (Creative Commons Zero), livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/moradores/barba_*.glb`, `capa_*.glb`, `saia_*.glb`, `lanca.glb`, `cajado.glb`, `ombreira.glb` | Geradas neste projeto por `ferramentas/trajes_moradores.py`. | Do projeto. |
| `modelos/armaduras/*` | Modelos e texturas gerados por `ferramentas/armaduras/gerar.py`, deste repositório, sobre as medidas dos corpos já creditados acima. | Próprios do projeto. |
| `modelos/animacoes/moradores.res` | Animações transferidas (ver `ferramentas/transferir_animacoes_moradores.gd`) de Universal Animation Library 1 e 2, por Quaternius (quaternius.com). | CC0 (Creative Commons Zero), livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |
| `modelos/armas/sword_1handed.gltf`, `sword_2handed_color.gltf` (com os `.bin` e `knight_texture.png` correspondentes) | KayKit — Character Pack: Adventurers 1.0, por Kay Lousberg (kaylousberg.com). Mesmo pacote de `Rogue.glb`. Segunda e terceira espadas do herói; a primeira é `modelos/objetos/Sword_Bronze.gltf`. | CC0 (Creative Commons Zero) — livre para uso pessoal, educacional e comercial, sem exigência de atribuição. |

## Interface

| Arquivo | Origem | Licença |
|---|---|---|
| `interface/fontes/ChakraPetch-SemiBold.ttf`, `interface/fontes/ChakraPetch-Bold.ttf` | Chakra Petch, por Cadson Demak. Obtida do repositório google/fonts. Licença em `interface/fontes/OFL-ChakraPetch.txt`. | SIL Open Font License 1.1 — livre para usar e distribuir junto do jogo. |
| `interface/fontes/Barlow-Medium.ttf`, `interface/fontes/Barlow-SemiBold.ttf` | Barlow, por Jeremy Tribby. Obtida do repositório google/fonts. Licença em `interface/fontes/OFL-Barlow.txt`. | SIL Open Font License 1.1 — livre para usar e distribuir junto do jogo. |
| `modelos/personagens/aparencia/mascara_*.glb` e `barba_*.glb` | Modelados e pintados neste projeto: raposa, cervo e vigia por `ferramentas/aparencia/mascaras.py`; chapéu, capuz, tiara e barbas por `ferramentas/aparencia/rostos.py`. Desenhos originais. | Do próprio projeto. |
| `modelos/personagens/aparencia/cabelo.png` | Versão em cinza do cabelo de `heroi.glb`, feita por `ferramentas/aparencia/texturas.py`. | A mesma de `heroi.glb`. |
| `modelos/personagens/aparencia/traje_*.glb`, `rostos.glb`, `rosto_*.png` e `pele_*.png` | Corpos e rostos VRoid de `modelos/moradores/`, com a pele igualada. As roupas foram feitas neste projeto sobre esses corpos, por `ferramentas/aparencia/trajes.py` e `rostos.py`. | A mesma dos corpos de `modelos/moradores/`; as roupas são do próprio projeto. |
| `modelos/personagens/aparencia/tracos.glb`, `pano.png`, `couro.png`, `metal.png`, `sobrancelhas.png`, `pintura_*.png`, `cicatriz_*.png`, `escamas_*.png` e `pedra_*.png` | Modelados e desenhados neste projeto por `ferramentas/aparencia/rostos.py` e `trajes.py`. Desenhos originais. | Do próprio projeto. |
| `interface/icones/*.svg`, `interface/icone.svg`, `interface/abertura.png` | Desenhados para este projeto. | Do próprio projeto. |
| `interface/icones/*.png` | Fotos dos modelos já creditados acima, tiradas por `ferramentas/fotografar_itens.gd` e `ferramentas/fotografar_armaduras.gd`. | A mesma dos modelos (CC0). |
| `modelos/cidade/aviso_*.png` (papéis do quadro de missões) | Desenhados por `ferramentas/gerar_avisos.py`, deste projeto. | Do projeto, sem material de terceiros. |
| `modelos/cidade/tapete_*.png`, `passadeira.png`, `estandarte_*.png`, `quadro_*.png`, `mapa_guilda.png`, `mostrador.png`, `vitral.png` | Desenhados por `ferramentas/gerar_tecidos.py`, deste projeto. | Do projeto, sem material de terceiros. |
| `modelos/cidade/grao_*.png`, `pele_*.png`, `rede.png`, `rachadura.png` | Desenhadas neste projeto por `ferramentas/gerar_tecidos.py`. | Do projeto. |
| `modelos/cidade/traje_*.scn` | Roupas e corpos dos moradores (VRoid Project, CC0, ver `modelos/moradores/`) parados num manequim por `ferramentas/gerar_manequins.gd`. | CC0 (Creative Commons Zero). |

## Sons e músicas

Tudo CC0 1.0 (domínio público), com a licença conferida na página de origem em 31/12/2026. Os efeitos
foram cortados, misturados, às vezes desacelerados ou acelerados, passados para mono e nivelados; as
músicas só foram niveladas e convertidas. Nomes separados por vírgula, sem `sons/efeitos/` nem `.ogg`.

| Arquivo | Origem | Licença |
|---|---|---|
| `sons/musica/cidade.ogg` | Town Theme RPG, por cynicmusic (opengameart.org/content/town-theme-rpg) | CC0 |
| `sons/musica/floresta.ogg` | Forest Exploration (versão em laço), por Tsorthan Grove (opengameart.org/content/forest-exploration) | CC0 |
| `sons/musica/noite.ogg` | Fantasy: Rising Moon, por RandomMind (opengameart.org/content/fantasy-rising-moon) | CC0 |
| `sons/musica/chefe.ogg` | Determined Pursuit, por Emma_MA (opengameart.org/content/determined-pursuit-epic-orchestra-loop) | CC0 |
| `passo_pedra`, `passo_terra` | Fantozzi's Footsteps, por Fantozzi, publicado por qubodup (opengameart.org/content/fantozzis-footsteps-grasssand-stone) | CC0 |
| `passo_madeira`, `porta_abrir`, `porta_fechar`, `menu_abrir`, `menu_fechar`, parte de `golpe_leve`, `golpe_pesado` e `acerto` | 50 RPG sound effects, por Kenney (opengameart.org/content/50-rpg-sound-effects) | CC0 |
| `menu_mover`, `menu_confirmar`, `menu_voltar`, `menu_erro` | Interface Sounds, por Kenney (opengameart.org/content/interface-sounds) | CC0 |
| `missao_cumprida`, `subir_nivel` | 85 Short music jingles, por Kenney (opengameart.org/content/85-short-music-jingles) | CC0 |
| `goblin_*`, `bruto_*`, `rei_goblin_*`, `lycaon_ataque`, `lycaon_dor`, `esquiva`, `pulo`, parte de `golpe_leve`, `golpe_pesado`, `aparo`, `getsuga` e `vazio_ilimitado` | RPG Sound Pack, por artisticdude (opengameart.org/content/rpg-sound-pack) | CC0 |
| `coelho_*`, parte de `lycaon_uivo` | 80 CC0 creature SFX, por rubberduck (opengameart.org/content/80-cc0-creature-sfx) | CC0 |
| parte de `lycaon_uivo` | Wolf Monster Sound, por CaveboyTup (opengameart.org/content/wolf-monster-sound) | CC0 |
| parte de `acerto`, `aparo`, `rei_goblin_rugido` e `rei_goblin_morte` | 80 CC0 RPG SFX, por rubberduck (opengameart.org/content/80-cc0-rpg-sfx) | CC0 |
| parte de `golpe_pesado`, `respiracao_agua`, `shunpo` e `getsuga` | Swishes Sound Pack, por artisticdude (opengameart.org/content/swishes-sound-pack) | CC0 |
| parte de `respiracao_agua` | 40 CC0 water / splash / slime SFX, por rubberduck (opengameart.org/content/40-cc0-water-splash-slime-sfx) | CC0 |
| `chidori`, parte de `azul`, `segunda_marcha`, `vazio_ilimitado`, `kamehameha` e `kamehameha_feixe` | Electricity Game Sound Pack, por faxcorp (opengameart.org/content/electricity-game-sound-pack) | CC0 |
| parte de `shunpo`, `azul` e `kamehameha_feixe` | 50 CC0 Sci-Fi SFX, por rubberduck (opengameart.org/content/50-cc0-sci-fi-sfx) | CC0 |
| parte de `getsuga` e `azul` | Muffled Distant Explosion, por NenadSimic (opengameart.org/content/muffled-distant-explosion) | CC0 |
| parte de `segunda_marcha` | Heartbeat (single sound), por Independent.nu (opengameart.org/content/heartbeat-single-sound); Steam release sounds, publicado por bart (opengameart.org/content/steam-release-sounds) | CC0 |
| `flecha`, `magia`, `magia_forte`, `magia_explosao` | Misturas de `golpe_leve_2`, `golpe_pesado_1`, `shunpo` e `getsuga` (origens acima) com tons gerados para o jogo | CC0 |
| `pocao` | Liquid, bottle, drink set, por qubodup (opengameart.org/content/liquid-bottle-drink-set) | CC0 |
