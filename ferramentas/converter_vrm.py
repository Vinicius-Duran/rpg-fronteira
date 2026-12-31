"""Converte os personagens VRoid (.vrm, CC0) em corpos e cabelos leves para os moradores.

Uso: python -I ferramentas/converter_vrm.py <pasta dos .vrm> <pasta de saída>

De cada arquivo saem `corpo_<id>.glb` (rosto, pele e roupa, uma malha por material, com o esqueleto)
e `cabelo_<id>.glb` (rígido, já no espaço do osso da cabeça), mais as texturas em PNG. Separar os
dois permite trocar o cabelo entre corpos e não repetir gente. As dez texturas do rosto viram uma só
folha, e o cabelo vira cinza claro para receber qualquer cor. Relevo, brilho e miniatura ficam de
fora: mundo/aparencia/desenho.gd só usa a cor.
"""
import io
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

EXPRESSOES = {"blink": "piscar", "a": "falar", "joy": "sorrir"}
# id de saída -> (arquivo, trechos de material de cabelo que são orelha de gato ou chifre: fora)
FONTES = {
    "dama": ("HairSample_Female", ["HAIR_02"]),
    "rapaz": ("Sakurada_Fumiriya", []),
    "moca": ("Sendagaya_Shibu", []),
    "longa": ("Sendagaya_Shino", []),
    "nobre": ("Victoria_Rubin", []),
    "agil": ("Vita", ["HAIR_03"]),
    "criada": ("Vivi", []),
    "capuz": ("heroi", []),
}
# Materiais de cabelo que são fita ou presilha: mantêm a cor original.
ENFEITES = {"moca": "HAIR_02", "longa": "HAIR_02", "nobre": "HAIR_03", "criada": "HAIR_03"}
# Folha do rosto, 1024x2048: nome da textura -> (x, y, largura, altura).
FOLHA = {
    "Face_00": (0, 0, 1024, 1024), "EyeWhite": (0, 1024, 512, 256), "EyeIris": (512, 1024, 512, 256),
    "EyeHighlight": (0, 1280, 512, 256), "FaceMouth": (512, 1280, 256, 256), "EyeExtra": (768, 1280, 256, 256),
    "FaceEyeline": (0, 1536, 1024, 128), "FaceEyelash": (0, 1664, 1024, 128), "FaceBrow": (0, 1792, 1024, 128),
}
TIPOS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
COMPONENTES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Vrm:
    def __init__(self, caminho):
        dados = caminho.read_bytes()
        tamanho = struct.unpack("<I", dados[12:16])[0]
        self.j = json.loads(dados[20:20 + tamanho])
        self.bin = dados[28 + tamanho:]
        licenca = self.j["extensions"]["VRM"]["meta"]["licenseName"]
        if licenca != "CC0":
            raise SystemExit(f"{caminho.name}: licença {licenca}, não CC0")

    def acesso(self, i):
        a = self.j["accessors"][i]
        n = COMPONENTES[a["type"]]
        tipo = np.dtype(TIPOS[a["componentType"]])
        saida = np.zeros((a["count"], n), tipo)
        if "bufferView" in a:
            v = self.j["bufferViews"][a["bufferView"]]
            passo = v.get("byteStride", tipo.itemsize * n)
            inicio = v.get("byteOffset", 0) + a.get("byteOffset", 0)
            cru = np.frombuffer(self.bin, np.uint8, passo * (a["count"] - 1) + tipo.itemsize * n, inicio)
            linhas = np.lib.stride_tricks.as_strided(cru, (a["count"], tipo.itemsize * n), (passo, 1))
            saida = np.ascontiguousarray(linhas).view(tipo).reshape(a["count"], n).copy()
        if "sparse" in a:
            raise SystemExit("accessor esparso não tratado")
        return saida

    def imagem(self, material):
        t = material["pbrMetallicRoughness"].get("baseColorTexture")
        im = self.j["images"][self.j["textures"][t["index"]]["source"]]
        v = self.j["bufferViews"][im["bufferView"]]
        o = v.get("byteOffset", 0)
        return im["name"], Image.open(io.BytesIO(self.bin[o:o + v["byteLength"]])).convert("RGBA")


def tingir(imagem, fator):
    """Aplica o baseColorFactor (linear) na textura (sRGB)."""
    a = np.asarray(imagem, np.float32) / 255.0
    rgb = np.where(a[..., :3] <= 0.04045, a[..., :3] / 12.92, ((a[..., :3] + 0.055) / 1.055) ** 2.4)
    rgb = rgb * np.array(fator[:3], np.float32)
    rgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * np.clip(rgb, 0, 1) ** (1 / 2.4) - 0.055)
    return Image.fromarray((np.concatenate([rgb, a[..., 3:]], -1).clip(0, 1) * 255).astype(np.uint8), "RGBA")


def cinza(imagem):
    """Tons de cinza com o ponto claro em branco: a cor vem de fora."""
    a = np.asarray(imagem, np.float32)
    lum = a[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
    opaco = lum[a[..., 3] > 128]
    baixo, alto = np.percentile(opaco, 2), np.percentile(opaco, 90)
    lum = 0.45 + 0.55 * np.clip((lum - baixo) / max(alto - baixo, 1), 0, 1)
    return Image.fromarray(np.dstack([lum * 255] * 3 + [a[..., 3]]).astype(np.uint8), "RGBA")


class Glb:
    def __init__(self):
        self.j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [],
                  "accessors": [], "bufferViews": [], "materials": [], "buffers": [{}]}
        self.bin = bytearray()

    def acesso(self, dados, tipo, alvo=None, limites=False):
        while len(self.bin) % 4:
            self.bin.append(0)
        vista = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": dados.nbytes}
        if alvo:
            vista["target"] = alvo
        self.j["bufferViews"].append(vista)
        self.bin += dados.tobytes()
        a = {"bufferView": len(self.j["bufferViews"]) - 1, "count": len(dados), "type": tipo,
             "componentType": next(k for k, v in TIPOS.items() if np.dtype(v) == dados.dtype)}
        if limites:
            a["min"], a["max"] = dados.min(0).tolist(), dados.max(0).tolist()
        self.j["accessors"].append(a)
        return len(self.j["accessors"]) - 1

    def malha(self, nome, peca, recorta, skin=None):
        self.j["materials"].append({"name": nome, "doubleSided": True, "alphaMode": "MASK" if recorta else "OPAQUE"})
        atributos = {"POSITION": self.acesso(peca["pos"], "VEC3", 34962, True),
                     "NORMAL": self.acesso(peca["nor"], "VEC3", 34962),
                     "TEXCOORD_0": self.acesso(peca["uv"], "VEC2", 34962)}
        if skin is not None:
            atributos["JOINTS_0"] = self.acesso(peca["jun"].astype(np.uint16), "VEC4", 34962)
            atributos["WEIGHTS_0"] = self.acesso(peca["pes"], "VEC4", 34962)
        prim = {"attributes": atributos, "material": len(self.j["materials"]) - 1,
                "indices": self.acesso(peca["ind"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)}
        m = {"name": nome, "primitives": [prim]}
        if peca.get("alvos"):
            prim["targets"] = [{"POSITION": self.acesso(d, "VEC3", 34962, True)} for d in peca["alvos"].values()]
            m["weights"] = [0.0] * len(prim["targets"])
            m["extras"] = {"targetNames": list(peca["alvos"])}
        self.j["meshes"].append(m)
        no = {"name": nome, "mesh": len(self.j["meshes"]) - 1}
        if skin is not None:
            no["skin"] = skin
        self.j["nodes"].append(no)
        self.j["scenes"][0]["nodes"].append(len(self.j["nodes"]) - 1)

    def gravar(self, caminho):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j["buffers"][0]["byteLength"] = len(self.bin)
        texto = json.dumps(self.j, separators=(",", ":")).encode()
        texto += b" " * (-len(texto) % 4)
        total = 28 + len(texto) + len(self.bin)
        caminho.write_bytes(struct.pack("<4sIIII", b"glTF", 2, total, len(texto), 0x4E4F534A) + texto
                            + struct.pack("<II", len(self.bin), 0x004E4942) + self.bin)


def juntar(vrm, primitivas, uv_de=None, alvos=None):
    """Une primitivas numa peça só, com apenas os vértices usados."""
    partes, base = {k: [] for k in ("pos", "nor", "uv", "jun", "pes", "ind")}, 0
    deltas = {nome: [] for nome in (alvos or {})}
    for p in primitivas:
        ind = vrm.acesso(p["indices"]).ravel().astype(np.int64)
        usados, novo = np.unique(ind, return_inverse=True)
        at = p["attributes"]
        uv = vrm.acesso(at["TEXCOORD_0"])[usados].astype(np.float32)
        if uv_de:
            uv = uv_de(p, uv)
        for chave, valor in (("pos", vrm.acesso(at["POSITION"])[usados]), ("nor", vrm.acesso(at["NORMAL"])[usados]),
                             ("uv", uv), ("jun", vrm.acesso(at["JOINTS_0"])[usados]),
                             ("pes", vrm.acesso(at["WEIGHTS_0"])[usados]), ("ind", novo + base)):
            partes[chave].append(valor)
        for nome, i in (alvos or {}).items():
            deltas[nome].append(vrm.acesso(p["targets"][i]["POSITION"])[usados].astype(np.float32))
        base += len(usados)
    peca = {k: np.concatenate(v) for k, v in partes.items()}
    peca["alvos"] = {k: np.concatenate(v) for k, v in deltas.items()}
    return peca


def converter(vrm, ident, fora, saida):
    j = vrm.j
    material = lambda p: j["materials"][p["material"]]
    malhas = {m["name"].split(".")[0]: m["primitives"] for m in j["meshes"]}
    cabelo_prims = next(v for k, v in malhas.items() if k.startswith("Hair"))
    nuca = [p for p in malhas["Body"] if "HairBack" in material(p)["name"]]
    corpo = [p for p in malhas["Body"] if p not in nuca]

    # Esqueleto: tudo menos os ossos de cabelo.
    nos, pai = j["nodes"], {}
    for i, n in enumerate(nos):
        for f in n.get("children", []):
            pai[f] = i
    raiz = next(i for i, n in enumerate(nos) if n["name"] == "Root")
    ordem, pilha = [], [raiz]
    while pilha:
        i = pilha.pop(0)
        if "Hair" in nos[i]["name"]:
            continue
        ordem.append(i)
        pilha += nos[i].get("children", [])
    novo = {i: k for k, i in enumerate(ordem)}
    mundo = {}
    for i in ordem:
        mundo[i] = np.array(nos[i].get("translation", [0, 0, 0]), np.float64) + mundo.get(pai.get(i), 0)

    g = Glb()
    for i in ordem:
        g.j["nodes"].append({"name": nos[i]["name"], "translation": nos[i].get("translation", [0, 0, 0]),
                             **({"children": f} if (f := [novo[c] for c in nos[i].get("children", []) if c in novo]) else {})})
    g.j["scenes"][0]["nodes"].append(0)
    juntas = ordem # com a raiz, para o caminho das animações (Skeleton3D:osso) ser o mesmo do herói
    inversas = np.tile(np.eye(4, dtype=np.float32), (len(juntas), 1, 1))
    for k, i in enumerate(juntas):
        inversas[k, 3, :3] = -mundo[i]
    g.j["skins"] = [{"joints": [novo[i] for i in juntas], "skeleton": 0,
                     "inverseBindMatrices": g.acesso(inversas.reshape(-1, 16), "MAT4")}]
    posicao = {i: k for k, i in enumerate(juntas)}
    cabeca = next(i for i in ordem if nos[i]["name"] == "J_Bip_C_Head")

    def reindexar(peca, malha):
        no = next(n for n in nos if "mesh" in n and j["meshes"][n["mesh"]]["name"].split(".")[0] == malha)
        originais = j["skins"][no["skin"]]["joints"]
        tabela = np.array([posicao.get(i, posicao[cabeca]) for i in originais])
        peca["jun"] = tabela[peca["jun"].astype(np.int64)]
        return peca

    # Rosto numa folha só.
    folha = Image.new("RGBA", (1024, 2048), (0, 0, 0, 0))
    lugar = {}
    for p in malhas["Face"]:
        nome, imagem = vrm.imagem(material(p))
        chave = next(k for k in FOLHA if k in nome)
        x, y, w, h = lugar[p["material"]] = FOLHA[chave]
        folha.paste(tingir(imagem, material(p)["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1])).resize((w, h), Image.LANCZOS), (x, y))
    def uv_rosto(p, uv):
        x, y, w, h = lugar[p["material"]]
        return ((np.clip(uv, 0.002, 0.998) * [w, h] + [x, y]) / [1024, 2048]).astype(np.float32)
    grupos = j["extensions"]["VRM"]["blendShapeMaster"]["blendShapeGroups"]
    alvos = {EXPRESSOES[b["presetName"]]: b["binds"][0]["index"] for b in grupos if b["presetName"] in EXPRESSOES}
    g.malha("rosto", reindexar(juntar(vrm, malhas["Face"], uv_rosto, alvos), "Face"), True, 0)
    folha.save(saida / f"rosto_{ident}.png", optimize=True)

    por_nome = {}
    for p in corpo:
        nome = material(p)["name"]
        peca = next(v for k, v in {"Body": "pele", "Tops": "roupa", "Onepiece": "roupa", "Bottoms": "baixo", "Shoes": "sapato", "Accessory": "gola"}.items() if k in nome)
        por_nome.setdefault(peca, []).append(p)
    for peca, prims in por_nome.items():
        g.malha(peca, reindexar(juntar(vrm, prims), "Body"), material(prims[0])["alphaMode"] != "OPAQUE", 0)
        _, imagem = vrm.imagem(material(prims[0]))
        imagem = tingir(imagem, material(prims[0])["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1]))
        imagem.thumbnail((1024, 1024), Image.LANCZOS)
        imagem.save(saida / f"{peca}_{ident}.png", optimize=True)
    g.gravar(saida / f"corpo_{ident}.glb")

    if ident == "capuz":
        return # o cabelo do herói é só dele
    c = Glb()
    grupos_cabelo = {"cabelo": [], "enfeite": [], "nuca": nuca}
    for p in cabelo_prims:
        nome = material(p)["name"]
        if any(f in nome for f in fora):
            continue
        if ident == "dama" and juntar(vrm, [p])["pos"][:, 1].max() > 1.64:
            continue # orelhas de gato
        grupos_cabelo["enfeite" if ident in ENFEITES and ENFEITES[ident] in nome else "cabelo"].append(p)
    for nome, prims in grupos_cabelo.items():
        if not prims:
            continue
        peca = juntar(vrm, prims)
        peca["pos"] = (peca["pos"] - mundo[cabeca]).astype(np.float32)
        c.malha(nome, peca, True)
        _, imagem = vrm.imagem(material(prims[0]))
        imagem = tingir(imagem, material(prims[0])["pbrMetallicRoughness"].get("baseColorFactor", [1, 1, 1, 1])) if nome == "enfeite" else cinza(imagem)
        imagem.thumbnail((512, 512), Image.LANCZOS)
        imagem.save(saida / f"{nome}_{ident}.png", optimize=True)
    c.gravar(saida / f"cabelo_{ident}.glb")


if __name__ == "__main__":
    origem, saida = Path(sys.argv[1]), Path(sys.argv[2])
    for ident, (arquivo, fora) in FONTES.items():
        caminho = origem / f"{arquivo}.vrm"
        if arquivo == "heroi":
            caminho = Path(__file__).parent.parent / "modelos/personagens/heroi.glb"
        converter(Vrm(caminho), ident, fora, saida)
        print(ident, "ok")
