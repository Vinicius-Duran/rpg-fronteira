"""O cabelo do herói em cinza, para `AparenciaHeroi` tingir.
Rodar na raiz do projeto: python ferramentas/aparencia/texturas.py"""
import numpy as np
from PIL import Image

ORIGEM = "modelos/personagens/heroi_"
DESTINO = "modelos/personagens/aparencia/"


def cinza(entrada, saida, tamanho, gama, piso, topo=99.5):
    im = Image.open(ORIGEM + entrada + ".png").convert("RGBA").resize(tamanho, Image.LANCZOS)
    a = np.asarray(im).astype(float)
    luz = a[..., :3].max(axis=2)
    visivel = luz[a[..., 3] > 128]
    baixo, alto = np.percentile(visivel, 2), np.percentile(visivel, topo)
    luz = np.clip((luz - baixo) / (alto - baixo), 0, 1) ** gama * (1 - piso) + piso
    a[..., :3] = (luz * 255)[..., None]
    Image.fromarray(a.astype("uint8"), "RGBA").save(DESTINO + saida + ".png", optimize=True)


cinza("F00_000_Hair_00", "cabelo", (256, 512), 0.6, 0.42)
