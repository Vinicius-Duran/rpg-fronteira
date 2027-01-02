"""Mede um corpo VRoid (.glb) para vestir nele: pele, ossos, pesos e cortes em volta de cada osso."""
import json
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent.parent))
from converter_vrm import Vrm  # noqa: E402

E, D = "J_Bip_L_", "J_Bip_R_"
C = "J_Bip_C_"


def _do_corpo(nome):
    return nome.startswith("J_Bip") and "_Pano" not in nome


def _abrir(caminho):
    dados = Path(caminho).read_bytes()
    n = struct.unpack_from("<I", dados, 12)[0]
    v = object.__new__(Vrm) # os corpos já convertidos não trazem mais os metadados do .vrm
    v.j, v.bin = json.loads(dados[20:20 + n]), dados[28 + n:]
    return v


class Corpo:
    def __init__(self, caminho):
        v = _abrir(caminho)
        nos = v.j["nodes"]
        pai = {f: i for i, n in enumerate(nos) for f in n.get("children", [])}
        skin = v.j["skins"][next(n["skin"] for n in nos if "skin" in n and v.j["meshes"][n["mesh"]]["name"].split(".")[0] in ("Body", "pele"))]
        # Só os ossos de corpo e as raízes deles: o que pende de cabelo, busto e saia fica no osso de cima.
        ossos, vistos = [], set()

        def subir(i):
            if i in vistos:
                return
            if i in pai:
                subir(pai[i])
            vistos.add(i)
            ossos.append(i)
        for i in skin["joints"]:
            if _do_corpo(nos[i]["name"]):
                subir(i)
        self.nomes = [nos[i]["name"] for i in ossos]
        self.pais = [ossos.index(pai[i]) if i in pai else -1 for i in ossos]
        self.locais = [np.array(nos[i].get("translation", [0, 0, 0]), float) for i in ossos]
        # O pano tem os ossos dele, no lugar dos da perna, mas presos ao quadril (ferramentas/aparencia/trajes.py).
        for lado in (E, D):
            coxa, canela = self.nomes.index(lado + "UpperLeg"), self.nomes.index(lado + "LowerLeg")
            for parte in ("PanoFrente", "PanoAtras"):
                self.pais += [self.pais[coxa], len(self.nomes)]
                self.nomes += [lado + parte, lado + parte + "2"]
                self.locais += [self.locais[coxa], self.locais[canela]]
        mundo = []
        for k, p in enumerate(self.pais):
            mundo.append(self.locais[k] + (mundo[p] if p >= 0 else 0))
        self.mundo = np.array(mundo)
        self.indice = {n: k for k, n in enumerate(self.nomes)}
        pos, tri, pes, sapato = [], [], [], []
        base = 0
        for no in nos:
            if "skin" not in no:
                continue
            malha = v.j["meshes"][no["mesh"]]
            juntas = v.j["skins"][no["skin"]]["joints"]
            tabela = []
            for i in juntas:
                while i not in vistos or not _do_corpo(nos[i]["name"]):
                    if i not in pai:
                        break
                    i = pai[i]
                tabela.append(ossos.index(i) if i in vistos else 0)
            tabela = np.array(tabela)
            for p in malha["primitives"]:
                material = v.j["materials"][p["material"]]["name"]
                if "Shoes" in material or material in ("sapato", "calcado_sapato__cor"):
                    sapato.append(v.acesso(p["attributes"]["POSITION"])[np.unique(v.acesso(p["indices"]))])
                if not (material == "pele" or ("Body" in material and "SKIN" in material)):
                    continue
                ind = v.acesso(p["indices"]).ravel().astype(np.int64)
                usados, novo = np.unique(ind, return_inverse=True)
                q = v.acesso(p["attributes"]["POSITION"])[usados].astype(float)
                w = np.zeros((len(q), len(self.nomes)))
                jj, ww = tabela[v.acesso(p["attributes"]["JOINTS_0"])[usados].astype(int)], v.acesso(p["attributes"]["WEIGHTS_0"])[usados]
                for k in range(4):
                    np.add.at(w, (np.arange(len(q)), jj[:, k]), ww[:, k])
                pos.append(q)
                pes.append(w / w.sum(1, keepdims=True))
                tri.append(novo.reshape(-1, 3) + base)
                base += len(q)
        self.pos, self.pes, self.tri = np.concatenate(pos), np.concatenate(pes), np.concatenate(tri)
        self.sapato = np.concatenate(sapato) if sapato else self.pos[self.pos[:, 1] < 0.12]
        self.dono = self.pes.argmax(1)
        self.meio = self.osso(C + "Hips")[0]

    def osso(self, nome):
        return self.mundo[self.indice[nome]].copy()

    def triangulos(self, *trechos, menos=()):
        """Triângulos cujo osso dominante tem algum dos trechos no nome."""
        bom = np.array([any(t in n for t in trechos) and not any(m in n for m in menos) for n in self.nomes])
        return self.tri[bom[self.dono[self.tri]].sum(1) >= 2]

    def raio(self, origem, direcao, tri, limite=0.6):
        """Distância do ponto mais externo da pele em cada raio; nan onde não há pele."""
        forma = direcao.shape[:-1]
        o = np.broadcast_to(origem, direcao.shape).reshape(-1, 3)
        d = direcao.reshape(-1, 3)
        a, b, c = (self.pos[tri[:, k]] for k in range(3))
        e1, e2 = b - a, c - a
        saida = np.full(len(o), np.nan)
        for i in range(0, len(o), 256):
            oo, dd = o[i:i + 256, None], d[i:i + 256, None]
            h = np.cross(dd, e2[None])
            det = (e1[None] * h).sum(-1)
            det = np.where(np.abs(det) < 1e-12, 1e-12, det)
            s = oo - a[None]
            u = (s * h).sum(-1) / det
            q = np.cross(s, e1[None])
            w = (dd * q).sum(-1) / det
            t = (e2[None] * q).sum(-1) / det
            t = np.where((u >= -1e-4) & (w >= -1e-4) & (u + w <= 1.0001) & (t > 0.004) & (t < limite), t, -1)
            m = t.max(1)
            saida[i:i + 256] = np.where(m > 0, m, np.nan)
        return saida.reshape(forma)

    def pesos(self, pontos, *trechos, menos=(), k=8):
        """Pesos da pele mais próxima, só dos ossos pedidos."""
        bom = np.array([any(t in n for t in trechos) and not any(m in n for m in menos) for n in self.nomes])
        w = self.pes * bom
        soma = w.sum(1)
        fica = soma > 0.3
        p, w = self.pos[fica], w[fica] / soma[fica, None]
        q = pontos.reshape(-1, 3)
        saida = np.zeros((len(q), len(self.nomes)))
        for i in range(0, len(q), 512):
            dist = ((q[i:i + 512, None] - p[None]) ** 2).sum(-1)
            perto = np.argpartition(dist, k, 1)[:, :k]
            peso = 1.0 / (np.take_along_axis(dist, perto, 1) + 1e-5)
            peso /= peso.sum(1, keepdims=True)
            saida[i:i + 512] = (w[perto] * peso[..., None]).sum(1)
        return saida.reshape(*pontos.shape[:-1], -1)


def preencher(r, fechado=True, suave=2):
    """Tapa buracos (nan) espalhando os vizinhos e alisa. Linhas ao longo do osso, colunas em volta."""
    buraco = np.isnan(r)
    r = np.where(buraco, np.nanmean(r), r)

    def vizinhos(x):
        g = np.pad(x, ((1, 1), (0, 0)), mode="edge")
        h = np.pad(x, ((0, 0), (1, 1)), mode="wrap" if fechado else "edge")
        return (g[:-2] + g[2:] + h[:, :-2] + h[:, 2:]) / 4
    for _ in range(600 if buraco.any() else 0):
        r = np.where(buraco, vizinhos(r), r)
    for _ in range(suave):
        r = 0.5 * r + 0.5 * vizinhos(r)
    return r
