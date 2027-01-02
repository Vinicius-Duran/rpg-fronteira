"""Texturas claras do herói, para `AparenciaHeroi` tingir: cabelo, íris, blusa, calça e sapato em cinza.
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
cinza("M00_000_00_EyeIris_00", "iris", (512, 256), 0.85, 0.0)
cinza("M00_006_01_Tops_01", "blusa", (1024, 1024), 1.1, 0.25)
cinza("M00_001_01_Bottoms_01", "calca", (1024, 1024), 0.7, 0.3)
cinza("M00_001_01_Shoes_01", "sapato", (512, 512), 0.7, 0.25)
