"""Gera as armaduras: uma malha por conjunto e corpo, com uma folha de pintura por peça.

Uso: python -I ferramentas/armaduras/gerar.py [conjunto ...]
Saída: modelos/armaduras/<conjunto>_<corpo>.glb (quatro malhas com o esqueleto do corpo) e
<conjunto>_<peça>.png, a mesma para os dois corpos.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(Path(__file__).parent))
from conjuntos import CONJUNTOS  # noqa: E402
from corpo import Corpo  # noqa: E402
from converter_vrm import Glb  # noqa: E402
from molde import Molde  # noqa: E402
from peca import Peca  # noqa: E402

# O corpo de mulher do herói chega com a PR da criação (#56).
CORPOS = {"homem": "modelos/personagens/heroi.glb", "mulher": "modelos/personagens/aparencia/traje_mulher.glb"}


def esqueleto(c):
    g = Glb()
    for k, nome in enumerate(c.nomes):
        filhos = [i for i, p in enumerate(c.pais) if p == k]
        g.j["nodes"].append({"name": nome, "translation": c.locais[k].tolist(), **({"children": filhos} if filhos else {})})
    g.j["scenes"][0]["nodes"] = [k for k, p in enumerate(c.pais) if p < 0]
    inversas = np.tile(np.eye(4, dtype=np.float32), (len(c.nomes), 1, 1))
    inversas[:, 3, :3] = -c.mundo
    g.j["skins"] = [{"joints": list(range(len(c.nomes))), "inverseBindMatrices": g.acesso(inversas.reshape(-1, 16), "MAT4")}]
    return g


if __name__ == "__main__":
    saida = RAIZ / "modelos/armaduras"
    moldes = {k: Molde(Corpo(RAIZ / v)) for k, v in CORPOS.items()}
    for conjunto in sys.argv[1:] or CONJUNTOS:
        folhas = {}
        for corpo, molde in moldes.items():
            g = esqueleto(molde.c)
            for lugar, desenho in CONJUNTOS[conjunto].items():
                p = Peca(molde.c)
                desenho(p, molde)
                malha, folhas[lugar], imagem = p.montar(folhas.get(lugar))
                g.malha(lugar, malha, False, 0)
                if imagem is not None:
                    Image.fromarray(imagem, "RGBA").save(saida / f"{conjunto}_{lugar}.png", optimize=True)
                print(conjunto, corpo, lugar, len(malha["pos"]), "vértices", len(malha["ind"]) // 3, "triângulos", flush=True)
            g.gravar(saida / f"{conjunto}_{corpo}.glb")
