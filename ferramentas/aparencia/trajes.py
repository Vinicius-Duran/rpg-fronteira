"""Gera as roupas do herói a partir da pele dos dois corpos VRoid (CC0) já usados nos moradores.

Uso: python ferramentas/aparencia/trajes.py

Saem `modelos/personagens/aparencia/traje_{homem,mulher}.glb`, com a pele e todas as peças no mesmo
esqueleto, e as texturas cinza que recebem cor no jogo. Cada malha se chama `lugar_peca__material`, e com
`__so_X` ou `__sem_X` no fim só aparece se a peça X estiver, ou não, no traje.
A roupa justa é a própria pele, recortada e afastada do corpo; saia, cinto, capa e sola são
construídos em volta dele. Todas herdam os pesos dos ossos, então dobram com o corpo e engordam com ele.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "ferramentas"))
from converter_vrm import COMPONENTES, TIPOS, Glb  # noqa: E402

MORADORES = RAIZ / "modelos/moradores"
SAIDA = RAIZ / "modelos/personagens/aparencia"
CORPOS = {"homem": ("capuz", "capuz"), "mulher": ("nobre", "moca")}  # corpo, sapato


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


COLUNA = ("C_Hips", "C_Spine", "C_Chest", "C_UpperChest")


class Corpo:
    def __init__(self, nome):
        d = (MORADORES / f"corpo_{nome}.glb").read_bytes()
        n = struct.unpack("<I", d[12:16])[0]
        self.j, self.bin = json.loads(d[20:20 + n]), d[28 + n:]
        self.juntas = self.j["skins"][0]["joints"]
        nos, pai = self.j["nodes"], {}
        for i, no in enumerate(nos):
            for f in no.get("children", []):
                pai[f] = i
        self.osso, self.onde = {}, {}
        for k, i in enumerate(self.juntas):
            p, a = np.zeros(3), i
            while a is not None:
                p, a = p + nos[a].get("translation", [0, 0, 0]), pai.get(a)
            self.osso[nos[i]["name"]], self.onde[nos[i]["name"]] = k, p

    def ler(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        n = COMPONENTES[a["type"]]
        return np.frombuffer(self.bin, TIPOS[a["componentType"]], a["count"] * n, v["byteOffset"]).reshape(-1, n).copy()

    def malha(self, nome):
        m = next(m for m in self.j["meshes"] if m["name"] == nome)["primitives"][0]
        at = m["attributes"]
        pesos = np.zeros((self.j["accessors"][at["POSITION"]]["count"], len(self.juntas)))
        jun, pes = self.ler(at["JOINTS_0"]).astype(int), self.ler(at["WEIGHTS_0"])
        for c in range(4):
            np.add.at(pesos, (np.arange(len(pesos)), jun[:, c]), pes[:, c])
        # Busto, saia e manga têm ossos soltos só em alguns corpos: o peso volta ao osso do corpo.
        nos, nomes = self.j["nodes"], {k: n for n, k in self.osso.items()}
        for n, k in self.osso.items():
            if n.startswith(("J_Sec", "J_Adj")):
                dono = "J_Bip_C_Head" if "Adj" in n else "J_Bip_C_UpperChest" if "Bust" in n else ("J_Bip_%s_LowerArm" % n[6] if "Sleeve" in n else "J_Bip_C_Hips")
                pesos[:, self.osso[dono]] += pesos[:, k]
                pesos[:, k] = 0
        return Malha(self.ler(at["POSITION"]).astype(float), self.ler(at["NORMAL"]).astype(float),
                     self.ler(at["TEXCOORD_0"]).astype(float), pesos, self.ler(m["indices"]).reshape(-1, 3).astype(int))


def contorno(pontos, ang, eixo=None):
    """Casca convexa de uma fatia do corpo, por ângulo: centro, raio e direções."""
    eixo = (pontos.max(0) + pontos.min(0)) / 2 if eixo is None else np.array(eixo)
    d = np.stack([np.sin(ang), np.cos(ang)], 1)
    todos = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    e = np.stack([np.sin(todos), np.cos(todos)], 1)
    apoio = ((pontos - eixo) @ e.T).max(0)
    return eixo, np.min(apoio[None, :] / np.clip(d @ e.T, 1e-3, None) + (d @ e.T < 0.05) * 9, axis=1), d


def brilho(nor):
    """Onde a normal cai na bola de metal pintada em metal.png."""
    return np.stack([0.5 + 0.47 * nor[:, 0], 0.5 - 0.47 * nor[:, 1]], 1)


class Malha:
    def __init__(self, pos, nor, uv, pes, tri):
        self.pos, self.nor, self.uv, self.pes, self.tri = pos, nor, uv, pes, tri

    def copia(self):
        return Malha(self.pos.copy(), self.nor.copy(), self.uv.copy(), self.pes.copy(), self.tri.copy())

    def recortar(self, f):
        """Fica com a parte em que f > 0, cortando os triângulos na linha exata."""
        f = np.where(np.abs(f) < 1e-6, 1e-6, f)
        novos, extra, usados = [], {}, [self.pos, self.nor, self.uv, self.pes]
        linhas = [[], [], [], []]

        def meio(a, b):
            chave = (min(a, b), max(a, b))
            if chave not in extra:
                t = f[a] / (f[a] - f[b])
                for l, u in zip(linhas, usados):
                    l.append(u[a] * (1 - t) + u[b] * t)
                extra[chave] = len(self.pos) + len(extra)
            return extra[chave]
        for t in self.tri:
            dentro = [f[v] > 0 for v in t]
            if all(dentro):
                novos.append(list(t))
            elif any(dentro):
                poli = []
                for k in range(3):
                    a, b = t[k], t[(k + 1) % 3]
                    if dentro[k]:
                        poli.append(a)
                    if dentro[k] != dentro[(k + 1) % 3]:
                        poli.append(meio(a, b))
                novos += [[poli[0], poli[k], poli[k + 1]] for k in range(1, len(poli) - 1)]
        m = Malha(*[np.concatenate([u, np.array(l)]) if l else u for l, u in zip(linhas, usados)], np.array(novos, int).reshape(-1, 3))
        ids, volta = np.unique(m.tri, return_inverse=True)
        return Malha(m.pos[ids], m.nor[ids], m.uv[ids], m.pes[ids], volta.reshape(-1, 3))

    def solda(self):
        _, grupo = np.unique(np.round(self.pos, 5), axis=0, return_inverse=True)
        return grupo.ravel()

    def afastar(self, folga, alisar=0):
        """Casca a `folga` da pele. Alisada, ela passa por cima das reentrâncias em vez de colar nelas."""
        g = self.solda()
        n = g.max() + 1
        nor = np.zeros((n, 3))
        np.add.at(nor, g, self.nor)
        nor /= np.linalg.norm(nor, axis=1, keepdims=True) + 1e-9
        pos = np.zeros((n, 3))
        pos[g] = self.pos
        liso = pos.copy()
        ar = np.unique(np.sort(np.concatenate([g[self.tri[:, [0, 1]]], g[self.tri[:, [1, 2]]], g[self.tri[:, [2, 0]]]]), axis=1), axis=0)
        grau = np.bincount(ar.ravel(), minlength=n)[:, None]
        for _ in range(alisar):
            soma = np.zeros((n, 3))
            np.add.at(soma, ar[:, 0], liso[ar[:, 1]])
            np.add.at(soma, ar[:, 1], liso[ar[:, 0]])
            liso = liso * 0.4 + soma / np.maximum(grau, 1) * 0.6
        d = np.maximum((liso - pos)[g] * nor[g], 0).sum(1)
        folga = folga if np.isscalar(folga) else np.asarray(folga)
        m = self.copia()
        m.pos = self.pos + nor[g] * (np.minimum(d, 0.03) + folga)[:, None] if np.ndim(folga) else self.pos + nor[g] * (np.minimum(d, 0.03)[:, None] + folga)
        m.nor = nor[g]
        return m.normais()

    def normais(self):
        g = self.solda()
        a, b, c = (self.pos[self.tri[:, k]] for k in range(3))
        face = np.cross(b - a, c - a)
        nor = np.zeros((g.max() + 1, 3))
        for k in range(3):
            np.add.at(nor, g[self.tri[:, k]], face)
        nor = nor[g]
        self.nor = nor / (np.linalg.norm(nor, axis=1, keepdims=True) + 1e-9)
        return self

    def alisar_normais(self, voltas):
        """Média com as vizinhas: a luz em faixas desenha cada triângulo de uma normal que muda de repente."""
        g = self.solda()
        n = g.max() + 1
        ar = np.concatenate([g[self.tri[:, [0, 1]]], g[self.tri[:, [1, 2]]], g[self.tri[:, [2, 0]]]])
        nor = np.zeros((n, 3))
        np.add.at(nor, g, self.nor)
        for _ in range(voltas):
            nor /= np.linalg.norm(nor, axis=1, keepdims=True) + 1e-9
            soma = nor.copy()
            np.add.at(soma, ar[:, 0], nor[ar[:, 1]])
            np.add.at(soma, ar[:, 1], nor[ar[:, 0]])
            nor = soma
        self.nor = (nor / (np.linalg.norm(nor, axis=1, keepdims=True) + 1e-9))[g]
        return self


def juntar(*ms):
    base, tri = 0, []
    for m in ms:
        tri.append(m.tri + base)
        base += len(m.pos)
    return Malha(*[np.concatenate([getattr(m, k) for m in ms]) for k in ("pos", "nor", "uv", "pes")], np.concatenate(tri))


class Alfaiate:
    """Medidas de um corpo e as peças cortadas nele."""

    def __init__(self, sexo):
        self.sexo = sexo
        self.c = Corpo(CORPOS[sexo][0])
        self._por_ossos_de_pano()
        self.sapato = Corpo(CORPOS[sexo][1])
        self.pele = self.c.malha("pele")
        o = self.c.onde
        self.y_quadril, self.y_cintura = o["J_Bip_C_Hips"][1], o["J_Bip_C_Spine"][1] + (0.05 if sexo == "homem" else 0.09)  # onde o corpo é mais fino
        self.y_peito, self.y_pescoco = o["J_Bip_C_UpperChest"][1], o["J_Bip_C_Neck"][1]
        self.ombro, self.cotovelo = abs(o["J_Bip_L_UpperArm"][0]), abs(o["J_Bip_L_LowerArm"][0])
        self.pulso, self.y_braco = abs(o["J_Bip_L_Hand"][0]), o["J_Bip_L_LowerArm"][1]
        self.y_joelho, self.y_tornozelo = o["J_Bip_L_LowerLeg"][1], o["J_Bip_L_Foot"][1]
        self.x_perna = abs(o["J_Bip_L_LowerLeg"][0])
        f = self.corte([0, 1, 0], self.y_pescoco + 0.03)
        self.pescoco = f[:, 0].max(), (f[:, 2].max() + f[:, 2].min()) / 2  # meia largura e onde fica o meio dele
        self.pecas = {}
        # O modelo passa de um osso da coluna ao outro em degraus, e cada degrau rasga a roupa na guarda e no golpe.
        coluna = [self.c.osso[f"J_Bip_{k}"] for k in COLUNA]
        parte = self.pele.pes[:, coluna].sum(1)
        for k, v in zip(coluna, self.tronco(self.pele.pos[:, 1]).values()):
            self.pele.pes[:, k] = parte * v

    def tronco(self, y):
        """Quanto cada osso da coluna leva nesta altura. Pele, roupa e cinto usam a mesma conta: na mesma altura
        andam juntos, e um não atravessa o outro quando o corpo se curva."""
        peito = self.c.onde["J_Bip_C_Chest"][1]
        # As animações dobram a coluna inteira no osso do peito, até 66 graus: a curva só não vira do avesso na
        # frente se for repartida por igual do quadril ao ombro.
        c = np.clip((y - self.y_quadril - 0.05) / (self.y_peito - self.y_quadril + 0.025), 0, 1)
        a, b = suave(self.y_quadril, self.y_cintura + 0.02, y), suave(peito - 0.11, peito + 0.06, y)
        return dict(zip(COLUNA, ((1 - c) * (1 - a), (1 - c) * a * (1 - b), (1 - c) * a * b, c)))

    def _por_ossos_de_pano(self):
        """Saia e capa pendem do quadril, não da perna: dois panos de cada lado, um na frente e um atrás,
        com dobra no joelho. atores/panos.gd os empurra quando a perna encosta."""
        nos = self.c.j["nodes"]
        for lado in "LR":
            for parte in ("PanoFrente", "PanoAtras"):
                pai = "J_Bip_C_Hips"
                for dono, nome in (("UpperLeg", parte), ("LowerLeg", parte + "2")):
                    de, nome = self.c.osso[f"J_Bip_{lado}_{dono}"], f"J_Bip_{lado}_{nome}"
                    nos.append({"name": nome, "translation": nos[self.c.juntas[de]]["translation"]})
                    nos[self.c.juntas[self.c.osso[pai]]].setdefault("children", []).append(len(nos) - 1)
                    self.c.osso[nome], self.c.onde[nome] = len(self.c.juntas), self.c.onde[f"J_Bip_{lado}_{dono}"]
                    self.c.juntas.append(len(nos) - 1)
                    pai = nome
        nos.append({"name": "Cauda", "translation": [0, 0, 0.1]})
        nos[self.c.juntas[self.c.osso["J_Bip_C_Hips"]]]["children"].append(len(nos) - 1)
        self.c.osso["Cauda"], self.c.onde["Cauda"] = len(self.c.juntas), self.c.onde["J_Bip_C_Hips"] + [0, 0, 0.1]
        self.c.juntas.append(len(nos) - 1)

    def pendurar(self, pts, atras, cima):
        """Pesos de um pano que cai do quadril. `atras` vai de 0, na frente, a 1; `cima` é o osso de onde ele vem."""
        x, y = pts[..., 0].ravel(), pts[..., 1].ravel()
        solto = suave(self.y_quadril, self.y_quadril - 0.13, y)
        dobra = suave(self.y_joelho + 0.09, self.y_joelho - 0.09, y)
        esq = suave(0.085, -0.085, x)
        alto = suave(self.y_cintura, self.y_peito, y)
        ossos = self.tronco(y) if cima == "C_Spine" else {"C_Hips": 1 - alto, cima: alto}
        ossos = {k: (1 - solto) * v for k, v in ossos.items()}
        for lado, l in (("L", esq), ("R", 1 - esq)):
            for parte, q in (("PanoFrente", 1 - atras), ("PanoAtras", atras)):
                ossos[f"{lado}_{parte}"] = solto * l * q * (1 - dobra)
                ossos[f"{lado}_{parte}2"] = solto * l * q * dobra
        return self.pesos(len(x), **ossos)

    def por(self, nome, material, *malhas):
        self.pecas[f"{nome}__{material}"] = juntar(*malhas)

    def por_manga(self, nome, material, *malhas):
        """A manga do cotovelo para baixo vai à parte: com braçadeira, ela acaba dentro do couro."""
        m, x = juntar(*malhas), self.cotovelo + 0.035
        dentro, fora = m.recortar(x - np.abs(m.pos[:, 0])), m.recortar(np.abs(m.pos[:, 0]) - x)
        if len(dentro.tri):
            self.por(nome, material, dentro)
        self.por(nome, material + "__sem_bracadeira", fora)

    def por_perna(self, nome, material, *malhas):
        """O mesmo do joelho para baixo: com perneira, a canela da calça sairia entre as voltas da faixa."""
        m, y = juntar(*malhas), self.y_joelho - (0.042 if material == "couro" else 0.065)
        canela = m.recortar(y - m.pos[:, 1])
        self.por(nome, material, m.recortar(m.pos[:, 1] - y))
        if len(canela.tri):
            self.por(nome, material + "__sem_perneira", canela)

    def por_tira(self, nome, largura):
        """A correia passa por cima do que houver no peito: uma altura para cada roupa grossa."""
        for quando, folga in (("sem_manto_casaco", 0.03), ("so_casaco", 0.042), ("so_manto", 0.05)):
            self.por(nome, "couro__" + quando, self.tira(folga, largura))

    # --- cascas ---

    def casca(self, folga, alisar=6, **corte):
        """Corte por altura (de, ate), manga até |x|, decote em V (fundura, largura) e abertura na frente."""
        return self.aparar(self.pele.afastar(folga, alisar), **corte)

    def aparar(self, m, de=None, ate=None, manga=None, manga_de=None, decote=0.0, largura=0.09, frente=None, tronco=False):
        x, y, z = m.pos.T
        if de is not None:
            m = m.recortar(m.pos[:, 1] - de)
        if manga is not None:
            # Abaixo da axila não há braço: ali é o lado do tronco, que na mulher passa da linha da cava.
            m = m.recortar(np.maximum(manga - np.abs(m.pos[:, 0]), self.y_braco - 0.07 - m.pos[:, 1]))
        if manga_de is not None:
            m = m.recortar(np.abs(m.pos[:, 0]) - manga_de)
        if ate is not None:
            if decote:  # com uma linha de pontos no meio, a ponta do V sai exata
                m = juntar(m.recortar(m.pos[:, 0]), m.recortar(-m.pos[:, 0]))
            x, y, z = m.pos.T
            v = decote * np.clip(1 - np.abs(x) / largura, 0, 1) * suave(0.02, -0.01, z)
            m = m.recortar(self.beira_de_cima(m.pos, ate) - v - y)
        if frente:
            x, y, z = m.pos.T
            topo, baixo = frente
            meia = baixo + (topo - baixo) * suave(self.y_quadril, self.y_peito + 0.06, y)
            m = m.recortar(np.where(z < 0.0, np.abs(x) - meia, 1.0))
        return m

    def beira_de_cima(self, pos, ate):
        """A gola é um cone em volta do pescoço. Cortada por um plano, ela furaria o alto do ombro."""
        if ate < self.y_peito + 0.05:
            return ate
        meia, eixo = self.pescoco
        longe = np.linalg.norm((pos[:, [0, 2]] - [0.0, eixo]) / [1.0, 1.25], axis=1)
        return np.minimum(ate + 1.6 * (longe - meia - 0.02), self.y_pescoco + 0.055)

    def alargar_manga(self, m, de, ate, quanto, cai=0.0):
        x = np.abs(m.pos[:, 0])
        t = suave(de, ate, x)
        m.pos[:, 1] = self.y_braco + (m.pos[:, 1] - self.y_braco) * (1 + quanto * t) - cai * t * (m.pos[:, 1] < self.y_braco)
        m.pos[:, 2] *= 1 + quanto * 0.7 * t
        return m.normais()

    def alargar_perna(self, m, alto, baixo, quanto, franzir=None):
        y = m.pos[:, 1]
        t = suave(alto, (alto + baixo) / 2, y)
        if franzir:
            t = t * suave(franzir, franzir + 0.13, y)
        lado = np.sign(m.pos[:, 0]) * self.x_perna
        m.pos[:, 0] = lado + (m.pos[:, 0] - lado) * (1 + quanto * t)
        m.pos[:, 0] = np.where(np.sign(lado) * m.pos[:, 0] < 0.004, np.sign(lado) * 0.004, m.pos[:, 0])
        m.pos[:, 2] *= 1 + quanto * t
        return m.normais()

    # --- peças em volta do corpo ---

    def raio(self, y, n, meia=0.03, fonte=None):
        """Contorno do tronco (ou da roupa `fonte`) nesta altura, por ângulo, já sem as reentrâncias."""
        p = (fonte or self.pele).pos
        faixa = p[(np.abs(p[:, 1] - y) < meia) & (np.abs(p[:, 0]) < self.ombro + 0.06)]
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        eixo = np.array([0.0, faixa[:, 2].mean()])
        d = np.stack([np.sin(ang), np.cos(ang)], 1)
        apoio = ((faixa[:, [0, 2]] - eixo) @ d.T).max(0)
        # Da função de apoio para o raio da casca convexa.
        r = np.min(apoio[None, :] / np.clip(d @ d.T, 1e-3, None) + (d @ d.T < 0.05) * 9, axis=1)
        return ang, eixo, d, r

    def pesos(self, n, **ossos):
        p = np.zeros((n, len(self.c.juntas)))
        for nome, v in ossos.items():
            p[:, self.c.osso["J_Bip_" + nome]] = v
        return p / p.sum(1, keepdims=True)

    def grade(self, pts, pes, uvs, fecha=False, pular=None, virar=False):
        l, c = pts.shape[:2]
        tri = []
        for i in range(l - 1):
            for k in range(c if fecha else c - 1):
                if pular is not None and pular[k]:
                    continue
                a, b, e, f = i * c + k, i * c + (k + 1) % c, (i + 1) * c + k, (i + 1) * c + (k + 1) % c
                tri += [[a, e, b], [b, e, f]] if not virar else [[a, b, e], [b, f, e]]
        m = Malha(pts.reshape(-1, 3), np.zeros((l * c, 3)), uvs.reshape(-1, 2), pes, np.array(tri))
        return m.normais()

    def saia(self, y0, y1, folga=0.012, abre=0.1, dobras=0, funda=0.012, fenda=0.0, linhas=9, n=72, curva=1.0, atras=0.0):
        """Anel que desce da cintura. `fenda` é o meio ângulo aberto na frente; `atras` alonga as costas."""
        ang, eixo, d, r = self.raio(y0, n)
        rq = np.max([self.raio(self.y_quadril - b, n)[3] for b in (0.03, 0.07, 0.11)], axis=0) + (0.022 if self.sexo == "mulher" else 0.01)  # nádegas e coxas
        s = np.linspace(0, 1, linhas)[:, None]
        y = y0 + (y1 - y0) * s - atras * s * suave(-0.2, 1.0, d[:, 1])[None, :]
        base = r + (np.maximum(rq, r) - r) * suave(y0, self.y_quadril - 0.02, y)
        for k, h in enumerate(np.linspace(y0, y1, linhas)):  # entre a cintura e o quadril, a volta do próprio corpo ali
            if h > self.y_quadril - 0.11:
                base[k] = np.maximum(base[k], self.raio(h, n)[3] + 0.012 * suave(y0, y0 - 0.06, h))
        raio = base + folga + abre * s ** curva + funda * s * np.cos(ang * dobras)[None, :]
        pts = np.stack([d[:, 0] * raio, y, eixo[1] + d[:, 1] * raio], -1)
        pes = self.pendurar(pts, np.tile(suave(-0.35, 0.35, d[:, 1]), linhas), "C_Spine")
        u = np.abs(np.linspace(-1, 1, n)) * 0.2 + 0.015
        uvs = np.stack([np.tile(u, (linhas, 1)), np.tile(0.53 + 0.42 * s, (1, n))], -1)
        # A frente fica em -Z, o meio da grade.
        pular = np.abs(ang + np.pi / n - np.pi) < fenda if fenda else None
        return self.grade(pts, pes, uvs, True, pular)

    def barra(self, peca, de, ate, folga=0.004, eixo=1, sinal=1):
        """Faixa de outra cor sobre uma peça, entre duas alturas (ou distâncias do meio, com eixo 0)."""
        m = peca.copia()
        v = (lambda q: np.abs(q.pos[:, 0])) if eixo == 0 else (lambda q: q.pos[:, 1])
        m = m.recortar(v(m) - de)
        m = m.recortar(ate - v(m))
        m.pos += m.nor * folga
        return m

    def correia(self, roupa, y, altura=0.022):
        """Cinto fino sobre o colete: segue o contorno dele."""
        ang, eixo, d, r = self.raio(y, 48, 0.02, roupa)
        pts = np.stack([np.stack([d[:, 0] * (r + g), np.full(48, y + altura / 2 * h), eixo[1] + d[:, 1] * (r + g)], -1) for g, h in ((0, 1), (0.009, 0.8), (0.009, -0.8), (0, -1))])
        return self.grade(pts, self.pesos(4 * 48, **self.tronco(pts[..., 1].ravel())), np.full((4, 48, 2), 0.12), True)

    def cinto(self, y, altura=0.045, folga=0.012, grossura=0.008, n=48, torto=0.0):
        ang, eixo, d, _ = self.raio(y, n)
        r = np.maximum(self.raio(y + altura / 2, n)[3], self.raio(y - altura / 2, n)[3]) + folga
        perfil = [(0, 1), (grossura, 0.8), (grossura, -0.8), (0, -1)]
        pts = np.stack([np.stack([d[:, 0] * (r + g), y + altura / 2 * h + torto * d[:, 0], eixo[1] + d[:, 1] * (r + g)], -1) for g, h in perfil])
        q = len(perfil) * n
        return self.grade(pts, self.pesos(q, **self.tronco(pts[..., 1].ravel())), np.full((len(perfil), n, 2), 0.12), True)

    def caixa(self, centro, meia, osso, giro=0.0):
        """Fivela, bolsa: caixa de cantos chanfrados presa a um osso, ou com os pesos dados."""
        q = []
        for z, k in ((-1, 0.86), (-0.6, 1), (0.6, 1), (1, 0.86)):
            canto = 0.72
            forma = [(-canto, -1), (canto, -1), (1, -canto), (1, canto), (canto, 1), (-canto, 1), (-1, canto), (-1, -canto)]
            q.append([[x * k * meia[0], y * k * meia[1], z * meia[2]] for x, y in forma])
        q = [[[0, 0, -meia[2]]] * 8] + q + [[[0, 0, meia[2]]] * 8]
        pts = np.array(q)
        s, c = np.sin(giro), np.cos(giro)
        pts = np.stack([pts[..., 0] * c + pts[..., 2] * s, pts[..., 1], -pts[..., 0] * s + pts[..., 2] * c], -1) + centro
        pes = self.pesos(len(pts) * 8, **{osso: 1.0}) if isinstance(osso, str) else np.tile(osso, (len(pts) * 8, 1))
        return self.grade(pts, pes, np.full(pts.shape[:2] + (2,), 0.12), True, virar=True)

    def tocar(self, m, x, y):
        """Onde quem vem da frente encosta na roupa: o z e os pesos desse ponto."""
        p = m.pos[m.tri]
        a, u, v = p[:, 0, :2], p[:, 1, :2] - p[:, 0, :2], p[:, 2, :2] - p[:, 0, :2]
        det = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)
        q = [x, y] - a
        s, t = (q[:, 0] * v[:, 1] - q[:, 1] * v[:, 0]) / det, (u[:, 0] * q[:, 1] - u[:, 1] * q[:, 0]) / det
        z = np.where((s >= -1e-6) & (t >= -1e-6) & (s + t <= 1 + 1e-6), p[:, 0, 2] * (1 - s - t) + p[:, 1, 2] * s + p[:, 2, 2] * t, 9.0)
        k = z.argmin()
        if z[k] >= 0:
            raise ValueError(f"não há roupa na frente em x {x:.3f}, y {y:.3f}")
        return z[k], m.pes[m.tri[k]].T @ [1 - s[k] - t[k], s[k], t[k]]

    def aro(self, caminho, perfil):
        """Barra que dá a volta em `caminho` (pontos no plano xy) com a seção `perfil` (para fora, para a frente)."""
        c = np.array(caminho, float)
        v = np.roll(c, -1, 0) - np.roll(c, 1, 0)
        fora = np.stack([v[:, 1], -v[:, 0]], 1) / np.linalg.norm(v, axis=1, keepdims=True)
        fora *= np.sign((fora * c).sum())
        return np.array([np.concatenate([c + fora * a, np.full((len(c), 1), -b)], 1) for a, b in list(perfil) + [perfil[0]]])

    def metal(self, formas, centro, pes, giro=0.0):
        """Peças de metal desenhadas de frente para -Z e postas no lugar. O brilho é pintado: a textura é lida pela normal."""
        ms = []
        for pts in formas:
            m = self.grade(pts, np.zeros((pts.shape[0] * pts.shape[1], len(self.c.juntas))), np.zeros(pts.shape[:2] + (2,)), True)
            if (m.nor * (m.pos - m.pos.mean(0))).sum() < 0:
                m.tri = m.tri[:, ::-1]
                m.normais()
            ms.append(m)
        m = juntar(*ms)
        m.uv = brilho(m.nor)
        s, c = np.sin(giro), np.cos(giro)
        for q in (m.pos, m.nor):
            q[:] = np.stack([q[:, 0] * c + q[:, 2] * s, q[:, 1], -q[:, 0] * s + q[:, 2] * c], 1)
        m.pos += centro
        m.pes[:] = self.pesos(1, **{pes: 1.0})[0] if isinstance(pes, str) else pes
        return m

    def forma_de_fivela(self, tam):
        """Aro de cantos redondos, com o pino deitado de um lado ao outro. O couro aparece no meio."""
        a, b, r = tam, tam * 0.86, tam * 0.3
        caminho = [(sx * (a - r) + r * np.cos(w), sy * (b - r) + r * np.sin(w)) for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))) for w in np.pi / 2 * (k + np.linspace(0, 1, 5))]
        g, f = tam * 0.2, max(tam * 0.13, 0.0035)
        quadro = self.aro(caminho, [(-g, 0), (-g, f * 0.6), (-g * 0.45, f), (g * 0.45, f), (g, f * 0.6), (g, 0)])
        w = np.linspace(0, 2 * np.pi, 8, endpoint=False)
        pino = np.array([np.stack([np.full(8, x), np.cos(w) * e, -f * 0.9 + np.sin(w) * e - h], 1) for x, e, h in ((-a * 1.06, 1e-5, 0), (-a * 1.06, g * 0.5, 0), (-a * 0.6, g * 0.55, f * 0.25), (a * 0.8, g * 0.42, f * 0.25), (a * 1.12, g * 0.3, 0), (a * 1.12, 1e-5, 0))])
        return [quadro, pino]

    def forma_de_broche(self, raio):
        """Disco com borda alta, sulco e cúpula no meio."""
        w = np.linspace(0, 2 * np.pi, 24, endpoint=False)
        perfil = [(1e-4, 0), (1, 0), (1, 0.16), (0.92, 0.27), (0.8, 0.27), (0.7, 0.14), (0.6, 0.12), (0.54, 0.22), (0.4, 0.36), (0.2, 0.44), (1e-4, 0.46)]
        return [np.array([np.stack([np.sin(w) * r * raio, np.cos(w) * r * raio, np.full(24, -h * raio)], 1) for r, h in perfil])]

    def encostar(self, m, x, y, meia):
        """Ponto da roupa `m` onde uma peça de meia largura `meia` assenta sem afundar, e os pesos dele."""
        z, pes = self.tocar(m, x, y)
        return np.array([x, y, min(z, *[self.tocar(m, x + l * meia, y)[0] for l in (-1, 1)])]), pes

    def fivela(self, cinto, y, tam):
        m = self.metal(self.forma_de_fivela(tam), *self.encostar(cinto, 0, y, tam * 0.8))
        m.pes = self.pesos(len(m.pos), **self.tronco(m.pos[:, 1]))  # inclina junto com o cinto
        return m

    def broche(self, m, x, y, raio):
        return self.metal(self.forma_de_broche(raio), *self.encostar(m, x, y, raio * 0.6))

    # --- torneadas: voltas de pontos em torno do corpo, sem o recorte da pele na beira ---

    def corte(self, normal, onde):
        """Pontos em que as arestas da pele cruzam o plano `normal` . p = `onde`."""
        t, p = self.pele.tri, self.pele.pos
        ar = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        f = p @ np.array(normal, float) - onde
        a, b = ar[f[ar[:, 0]] * f[ar[:, 1]] < 0].T
        k = (f[a] / (f[a] - f[b]))[:, None]
        return p[a] * (1 - k) + p[b] * k

    def pesos_perto(self, pts, raio=0.03, lado=0):
        """Pesos da pele em volta de cada ponto, misturados para o pano não dobrar em degraus."""
        p = np.asarray(pts).reshape(-1, 3)
        d = ((p[:, None] - self.pele.pos[None]) ** 2).sum(-1)
        if lado:  # as canelas se encostam: a faixa de uma não pode andar com a outra
            d[:, self.pele.pos[:, 0] * lado < 0] = 9.0
        w = np.exp(-(d - d.min(1, keepdims=True)) / (2 * raio ** 2 / 4))
        w = w @ self.pele.pes
        return w / w.sum(1, keepdims=True)

    def torno(self, perfil, material_de_metal=False, n=28, perna=False, torto=0.0):
        """Peça em volta dos dois antebraços ou das duas pernas. `perfil`: (distância do meio do corpo, ou altura;
        folga da pele); fechado, tem grossura. `torto` inclina as voltas, como faixa enrolada."""
        ao_longo, outros = (1, [0, 2]) if perna else (0, [1, 2])
        ms = []
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        for lado in (-1, 1):
            voltas = []
            for x, folga in perfil:
                f = self.corte([0, 1, 0], max(x, self.y_tornozelo + 0.05)) if perna else self.corte([lado, 0, 0], x)
                eixo, r, d = contorno(f[f[:, 0] * lado > 0][:, outros], ang)
                r = (r + np.roll(r, 1) + np.roll(r, -1)) / 3
                r = (r * 0.6 + r.mean() * 0.4 if perna else r) + folga
                volta = np.zeros((n, 3))
                volta[:, ao_longo] = x + torto * d[:, 1] if perna else lado * x
                volta[:, outros] = eixo + d * r[:, None]
                if perna:  # uma perna não entra na outra
                    volta[:, 0] = lado * np.maximum(lado * volta[:, 0], 0.005)
                voltas.append(volta)
            pts = np.array(voltas)
            # A fibra corre em volta da perna e ao longo do braço.
            volta, comprido = np.meshgrid(np.abs(np.linspace(-1, 1, n)) * 0.15 + 0.5, np.linspace(0.1, 0.45, len(perfil)))
            # Junto do sapato a faixa fica com a canela, em vez de torcer com o pé.
            onde = np.maximum(pts, [-9, self.y_tornozelo + 0.06, -9]) if perna else pts
            m = self.grade(pts, self.pesos_perto(onde, lado=lado), np.stack([comprido, volta] if perna else [volta, comprido], -1), True)
            # Para fora: a seção cheia fica do lado de dentro da normal.
            k = len(perfil) // 2 * n
            if (m.nor[k:k + n] * (m.pos[k:k + n] - m.pos[k:k + n].mean(0))).sum() < 0:
                m.tri = m.tri[:, ::-1]
                m.normais()
            if material_de_metal:
                m.uv = brilho(m.nor)
            else:  # a luz segue o membro, não o degrau de cada volta
                fora = pts - pts.mean(1, keepdims=True)
                m.nor = m.nor * 0.35 + (fora / np.linalg.norm(fora, axis=2, keepdims=True)).reshape(-1, 3) * 0.65
            ms.append(m)
        return juntar(*ms)

    def gola(self, y, altura=0.05, abre=0.02, folga=0.016, n=40, fenda=0.5):
        p = self.pele.pos
        f = p[(np.abs(p[:, 1] - self.y_pescoco - 0.02) < 0.02) & (np.abs(p[:, 0]) < 0.08)]
        eixo = f[:, [0, 2]].mean(0)
        base = np.linalg.norm(f[:, [0, 2]] - eixo, axis=1).max()
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        pts = []
        sobe = np.r_[-1.8, np.linspace(0, 1, 5)]  # a primeira volta entra fundo no casaco: na corrida ele desce da nuca
        for s in sobe:
            r = base + folga + (0.022 * (1 - s) ** 2 + abre * s ** 2 if s >= 0 else -0.008)
            pts.append(np.stack([eixo[0] + np.sin(ang) * r, np.full(n, y + altura * s) + 0.018 * np.cos(ang) * (1 - s * 0.3), eixo[1] + np.cos(ang) * r * 1.02], -1))
        pts = np.array(pts)
        alto = np.clip(sobe, 0, 1)[:, None, None]
        pes = np.stack([self.pesos_perto(v, 0.05) for v in pts]) * (1 - alto) + self.pesos(n, C_UpperChest=0.7, C_Neck=0.3) * alto
        pular = np.abs(ang + np.pi / n - np.pi) < fenda if fenda else None
        return self.grade(pts, pes.reshape(-1, pes.shape[-1]), np.full(pts.shape[:2] + (2,), 0.12), True, pular, virar=True)

    def capa(self, comprimento=0.36, larga=0.3, folga=0.046):
        """Manta que passa por cima dos ombros, da clavícula às costas, e cai até `comprimento` do chão."""
        col, sobre, cai = 33, 9, 14
        t = np.linspace(-1, 1, col)
        p = self.pele.pos[self.pele.pos[:, 1] < self.y_pescoco + 0.005]
        cy, x0 = self.y_braco - 0.035, self.ombro * 0.98
        ang = np.linspace(-1.75, 1.75, 41)
        d = np.stack([np.sin(ang), np.cos(ang)], 1)  # z e y: 0 é o alto, negativo é a frente
        alto = np.zeros((col, 41))
        for k, x in enumerate(t * x0):
            f = p[np.abs(p[:, 0] - x) < 0.025][:, [2, 1]] - [0.0, cy]
            apoio = (f @ d.T).max(0)
            alto[k] = np.min(apoio[None, :] / np.clip(d @ d.T, 1e-3, None) + (d @ d.T < 0.05) * 9, axis=1)
        for _ in range(3):  # uma linha só de um ombro ao outro
            alto[1:-1] = (alto[:-2] + 2 * alto[1:-1] + alto[2:]) / 4
        alto += folga
        costas = self.raio(self.y_peito, 48)
        rz = costas[3][0] + costas[1][1]
        pts = np.zeros((sobre + cai, col, 3))
        # No meio a beira da frente fica debaixo do capuz; nos ombros ela desce até a clavícula.
        frente = -0.75 - 0.5 * suave(0.3, 0.8, np.abs(t))
        for i, q in enumerate(np.linspace(0, 1, sobre)):
            w = frente + (1.3 - frente) * q
            r = np.array([np.interp(w[k], ang, alto[k]) for k in range(col)])
            pts[i] = np.stack([t * x0, cy + r * np.cos(w), r * np.sin(w)], 1)
        fim = pts[sobre - 1]
        for i, s in enumerate(np.linspace(0, 1, cai + 1)[1:]):
            fundo = rz + 0.062 + 0.11 * s + 0.07 * np.sin(np.pi * s) ** 2  # por fora da saia
            frente = 0.02 + 0.03 * s
            z = fundo - (fundo - frente) * np.abs(t) ** 5 + 0.016 * s * np.cos(t * np.pi * 4)
            z = fim[:, 2] + (z - fim[:, 2]) * suave(0, 0.3, s)
            pts[sobre + i - 0] = np.stack([t * (x0 + (larga - x0) * s), fim[:, 1] + (comprimento - fim[:, 1]) * s, z], 1)
        solto = self.pendurar(pts, np.ones(len(pts) * col), "C_Spine")  # dobra na coluna junto com a roupa de baixo
        preso = self.pesos_perto(pts[:sobre + 3], 0.05)
        q = suave(cy - 0.12, cy + 0.03, pts[:sobre + 3, :, 1].ravel())[:, None]
        solto[:len(preso)] = preso * q + solto[:len(preso)] * (1 - q)
        uvs = np.stack(np.meshgrid(np.abs(t) * 0.2 + 0.015, np.linspace(0.42, 0.97, len(pts))), -1)
        return self.grade(pts, solto, uvs)

    def rolo(self, perto=0.045, grosso=0.03, alto=0.034, sobe=0.0, n=48):
        """Capuz arriado: um rolo de pano que assenta nos ombros em volta do pescoço, mais alto atrás."""
        p = self.pele.pos
        f = p[(np.abs(p[:, 1] - self.y_pescoco - 0.02) < 0.02) & (np.abs(p[:, 0]) < 0.08)]
        eixo = (f[:, [0, 2]].max(0) + f[:, [0, 2]].min(0)) / 2
        meia = (f[:, [0, 2]].max(0) - f[:, [0, 2]].min(0)) / 2 + perto
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)  # 0 atrás
        c = np.stack([eixo[0] + np.sin(ang) * meia[0] * 1.12, eixo[1] + np.cos(ang) * meia[1]], 1)
        baixo = p[(p[:, 1] < self.y_pescoco + 0.03)]
        y = np.array([baixo[((baixo[:, [0, 2]] - q) ** 2).sum(1) < 0.022 ** 2][:, 1].max(initial=self.y_pescoco - 0.07) for q in c])
        y = np.maximum(y, self.y_pescoco - 0.045)
        for _ in range(8):
            y = (np.roll(y, 1) + 2 * y + np.roll(y, -1)) / 4
        y = y + alto * 0.55 + sobe + 0.018 * suave(0.2, 1.0, np.cos(ang))
        fora = np.stack([np.sin(ang), np.cos(ang)], 1)
        pts = []
        for w in np.linspace(0, 2 * np.pi, 13):
            g = 1 + 0.1 * np.sin(ang * 5 + 2 * w) * np.sin(ang * 2)  # dobras largas do pano
            a, b = np.cos(w) * grosso * g, np.sin(w) * alto * g
            pts.append(np.stack([c[:, 0] + fora[:, 0] * (a - b * 0.25), y + b, c[:, 1] + fora[:, 1] * (a - b * 0.25)], 1))
        pts = np.array(pts)
        u = np.abs(np.linspace(-1, 1, n)) * 0.5
        m = self.grade(pts, self.pesos(13 * n, C_UpperChest=0.75, C_Neck=0.25), np.stack([np.tile(np.linspace(0.1, 0.3, 13)[:, None], (1, n)), np.tile(u, (13, 1))], -1), True)
        if (m.nor[3 * n:4 * n, 1]).sum() < 0:
            m.tri = m.tri[:, ::-1]
            m.normais()
        return m

    def cabecao(self, cai=0.1, folga=0.03, cava=0.0):
        """Pano sobre os ombros, que prende a capa ou o manto. `cava` sobe a barra na frente da axila: com o braço
        à frente do peito, a manga larga a atravessaria."""
        m = self.casca(folga, 16, ate=self.y_pescoco + 0.012, de=self.y_peito - cai, manga=self.ombro + 0.075)
        x, y, z = m.pos.T
        sobe = cava * suave(0.06, 0.1, np.abs(x)) * suave(0.03, -0.01, z)
        return m.recortar(y - (self.y_pescoco - cai + sobe - 0.35 * np.clip(0.05 - np.abs(x), 0, 1)))

    def tira(self, folga=0.03, largura=0.022, n=56):
        """Correia esticada do ombro direito ao quadril esquerdo, que dá a volta inteira no tronco."""
        a, b = np.array([self.ombro * 0.55, self.y_pescoco - 0.03]), np.array([-self.ombro * 0.95, self.y_cintura - 0.02])
        v = (b - a) / np.linalg.norm(b - a)
        nor = np.array([-v[1], v[0]])
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        voltas = []
        for onde, sobe in ((-1, 0.0), (-1, 0.005), (-0.8, 0.007), (0.8, 0.007), (1, 0.005), (1, 0.0)):
            f = self.corte([*nor, 0], nor @ a + onde * largura)
            f = f[(f[:, 0] < self.ombro * 1.05) & (f[:, 0] > -self.ombro * 1.25)]
            p = np.stack([(f[:, :2] - a) @ v, f[:, 2]], 1)
            eixo, r, d = contorno(p, ang)
            # A casca convexa passaria longe da curva das costas: a correia acompanha o corpo, em média larga.
            perto = np.cos(np.arctan2(*(p - eixo).T)[None] - ang[:, None]) > np.cos(0.3)
            r = np.minimum(r, np.where(perto, np.linalg.norm(p - eixo, axis=1), 0).max(1))
            r = np.mean([np.roll(r, k) for k in range(-2, 3)], axis=0)
            q = eixo + d * r[:, None]
            # Nas costas, abaixo do pano dos ombros, não há o que saltar: folga ali seria correia no ar.
            costas = suave(0.0, 0.06, q[:, 1]) * suave(self.y_pescoco - 0.06, self.y_pescoco - 0.13, (a + v * q[:, :1])[:, 1])
            q += d * (folga + (min(folga, 0.032) - folga) * costas + sobe)[:, None]
            voltas.append(np.concatenate([a + nor * onde * largura + v * q[:, :1], q[:, 1:]], 1))
        pts = np.array(voltas)
        return self.por_fora(self.grade(pts, self.pesos_perto(pts, 0.05), np.full(pts.shape[:2] + (2,), 0.12), True))

    def por_fora(self, m):
        """Vira a malha que saiu do avesso: o contorno preto é a parte de dentro."""
        if (m.nor * (m.pos - m.pos.mean(0))).sum() < 0:
            m.tri = m.tri[:, ::-1]
            m.normais()
        return m

    def ombreira(self, lado, n=21):
        """Três lâminas em telha, do ombro para o braço, com a beira de baixo enrolada e um vinco no alto."""
        s = -1 if lado == "L" else 1
        placas = []
        for de, ate, folga in ((-0.042, 0.03, 0.052), (0.012, 0.068, 0.042), (0.05, 0.108, 0.032)):
            voltas = []
            for t, sobe in ((0, -0.012), (0, 0), (0.3, 0.005), (0.7, 0.006), (0.86, 0.006), (0.9, 0.011), (0.97, 0.011), (1, 0.005), (1, -0.004)):
                x = self.ombro + de + (ate - de) * t
                ang = np.linspace(-1.25, 1.25, n) * (0.78 + 0.22 * np.sin(np.pi / 2 * min(1, t * 1.25)))  # cantos redondos
                f = self.corte([s, 0, 0], x)
                f = f[(f[:, 1] > self.y_braco - 0.06) & (f[:, 1] < self.y_pescoco + 0.03)][:, [2, 1]]
                eixo, r, d = contorno(f, ang, [f[:, 0].mean(), self.y_braco - 0.03])
                vinco = 0.007 * np.clip(1 - np.abs(ang) / 0.5, 0, 1)
                q = eixo + d * (r + folga + sobe + vinco)[:, None]
                voltas.append(np.stack([np.full(n, s * x), q[:, 1], q[:, 0]], 1))
            pts = np.array(voltas)
            m = self.grade(pts, self.pesos_perto(pts, 0.06), np.zeros(pts.shape[:2] + (2,)))
            if m.nor[3 * n + n // 2, 1] < 0:
                m.tri = m.tri[:, ::-1]
                m.normais()
            m.uv = brilho(m.nor)
            placas.append(m)
        return juntar(*placas)

    def cadarco(self, m, y0, y1, meia, voltas=3):
        """Cordão cruzado em X sobre a abertura da roupa."""
        ms = []
        for s in (-1, 1):
            t = np.linspace(0, voltas, voltas * 6 + 1)
            x = s * meia * (1 - 2 * np.abs((t % 2) - 1)) * 0.98
            y = y0 + (y1 - y0) * t / voltas
            linha, pes = [], []
            for a, b, k in zip(x, y, t):
                z, p = self.tocar(m, a, b)
                linha.append([a, b, z - 0.0025 - 0.0015 * s * np.cos(np.pi * (k + 0.5)) ** 2])
                pes.append(p)
            linha = np.array(linha)
            v = np.gradient(linha, axis=0)
            v /= np.linalg.norm(v, axis=1, keepdims=True)
            lado = np.cross(v, [0, 0, 1.0])
            alto = np.cross(lado, v)
            w = np.linspace(0, 2 * np.pi, 6, endpoint=False)
            pts = linha[:, None] + (lado[:, None] * np.cos(w)[None, :, None] + alto[:, None] * np.sin(w)[None, :, None]) * 0.0028
            g = self.grade(pts, np.repeat(np.array(pes), 6, 0), np.full(pts.shape[:2] + (2,), 0.12), True)
            if (g.nor.reshape(len(t), 6, 3) * (pts - linha[:, None])).sum() < 0:
                g.tri = g.tri[:, ::-1]
                g.normais()
            ms.append(g)
        return juntar(*ms)

    def pe(self, folga=0.0):
        """O calçado do corpo de origem, levado para o pé deste."""
        m = self.sapato.malha("sapato")
        pes = np.zeros((len(m.pos), len(self.c.juntas)))
        for n, k in self.sapato.osso.items():
            if n in self.c.osso:
                pes[:, self.c.osso[n]] += m.pes[:, k]
        m.pes = pes
        m.pos += self.c.onde["J_Bip_L_Foot"] * [0, 1, 1] - self.sapato.onde["J_Bip_L_Foot"] * [0, 1, 1]
        m.uv[:] = 0.12
        nor = m.copia().normais().nor  # soldada: nas emendas do mapa as normais de origem abririam frestas
        boca = 0.005 * suave(self.y_tornozelo - 0.075, self.y_tornozelo - 0.04, m.pos[:, 1])[:, None]  # folgada: a meia entra nela
        m.pos += nor * np.sign((nor * m.nor).sum()) * (0.004 + folga + boca)
        return m

    def cano(self, topo, folga=0.014, alarga=0.0):
        m = self.casca(folga, 10, ate=topo, de=self.y_tornozelo - 0.045)
        m.pos -= m.nor * (0.5 * folga * suave(self.y_tornozelo - 0.01, self.y_tornozelo - 0.045, m.pos[:, 1]))[:, None]  # a barra entra no pé do calçado
        m.pos -= m.nor * (0.008 * suave(self.y_tornozelo + 0.01, self.y_tornozelo + 0.02, m.pos[:, 1]) * suave(self.y_tornozelo + 0.046, self.y_tornozelo + 0.04, m.pos[:, 1]))[:, None]  # cinge sob a tira do tornozelo
        return self.alargar_perna(m, self.y_tornozelo + 0.05, topo, alarga) if not alarga else self._boca(m, topo, alarga)

    def _meia(self, folga, alisar, ate):
        """Pano justo na perna que entra no calçado: abaixo da boca dele, recolhe para dentro do pé."""
        y = self.y_tornozelo
        m = self.casca(folga, alisar, ate=ate, de=y - 0.065)
        m.pos -= m.nor * ((folga + 0.006) * suave(y - 0.035, y - 0.055, m.pos[:, 1]))[:, None]
        return m

    def _boca(self, m, topo, alarga):
        t = suave(topo - 0.16, topo, m.pos[:, 1])
        lado = np.sign(m.pos[:, 0]) * self.x_perna
        m.pos[:, 0] = lado + (m.pos[:, 0] - lado) * (1 + alarga * t)
        m.pos[:, 2] *= 1 + alarga * t
        return m.normais()

    # --- o guarda-roupa ---

    def cortar(self):
        s, q, cin = self, self.y_quadril, self.y_cintura
        mulher = self.sexo == "mulher"
        aberto = self.y_pescoco - (0.0 if mulher else -0.004)
        longa, meia = self.pulso - 0.015, self.ombro + 0.1

        rasgo = 0.065 if mulher else 0.1
        # Camisa de linho com cordão e mangas folgadas.
        camisa = self.alargar_manga(self.casca(0.012, 10, de=cin - 0.045, ate=aberto, decote=rasgo, largura=0.055, manga=longa), self.ombro, self.cotovelo + 0.08, 0.42, 0.012)
        self.por_manga("cima_camisa", "cor", camisa)
        cinto = self.cinto(cin - 0.03, 0.04, 0.024)
        alto = aberto - rasgo - 0.015
        self.por("cima_camisa", "couro", cinto, self.cadarco(camisa, alto + 0.008, alto - 0.05, 0.02))
        self.por_manga("cima_camisa", "detalhe", self.barra(camisa, self.pulso - 0.05, self.pulso, 0.003, 0))
        self.por("cima_camisa", "metal", self.fivela(cinto, cin - 0.03, 0.036))

        # Gibão de couro sem mangas sobre camisa, com aba e duas correias.
        baixo = self.alargar_manga(self.casca(0.01, 10, de=cin, ate=aberto, decote=0.035 if mulher else 0.07, largura=0.05, manga=longa), self.ombro + 0.04, self.cotovelo + 0.05, 0.3)
        # Sob o colete só fica a camisa que se vê: a manga e o decote.
        x, y, z = baixo.pos.T
        baixo = baixo.recortar(y - np.where((np.abs(x) < 0.085) & (z < 0), aberto - 0.17, self.y_braco - 0.085))
        gib = self.casca(0.02, 14, de=q - 0.01, ate=aberto - 0.012, decote=0.13, largura=0.075, manga=self.ombro + 0.012)
        aba = self.saia(cin - 0.03, q - 0.13, 0.022, 0.035, fenda=0.22)
        self.por_manga("cima_gibao", "linho", baixo)
        self.por("cima_gibao", "cor", gib, aba)
        cava = self.barra(gib, self.ombro - 0.014, self.ombro + 0.012, 0.004, 0)
        self.por("cima_gibao", "detalhe", cava.recortar(np.abs(cava.pos[:, 0]) - self.ombro - 0.011 + 0.025 * suave(self.y_braco - 0.07, self.y_braco + 0.02, cava.pos[:, 1])), self.barra(aba, q - 0.13, q - 0.108, 0.003))
        alturas = (0.045, 0.077) if mulher else (0.048, 0.084)
        cinto, correias = self.cinto(cin - 0.03, 0.05, 0.03), [self.correia(gib, cin + y) for y in alturas]
        self.por("cima_gibao", "couro", cinto, *correias)
        self.por("cima_gibao", "metal", self.fivela(cinto, cin - 0.03, 0.042), *[self.fivela(c, cin + y, 0.016) for c, y in zip(correias, alturas)])

        # Túnica até o meio da coxa, com barra bordada.
        tun = self.alargar_manga(self.casca(0.016, 14, de=cin - 0.05, ate=aberto, decote=0.055, largura=0.05, manga=self.cotovelo + 0.02), self.ombro, self.cotovelo, 0.35, 0.01)
        sai = self.saia(cin - 0.02, q - 0.27, 0.026, 0.1, 10, 0.012, 0.0)
        self.por("cima_tunica", "cor", tun, sai)
        self.por_manga("cima_tunica", "linho", self.casca(0.007, 4, ate=self.y_braco + 0.2, de=self.y_braco - 0.2, manga_de=self.cotovelo - 0.03, manga=longa))
        self.por("cima_tunica", "detalhe", self.barra(sai, q - 0.27, q - 0.232), self.barra(tun, self.cotovelo - 0.012, self.cotovelo + 0.02, 0.004, 0), self._decote(tun, aberto, 0.055, 0.05))
        cinto = self.cinto(cin - 0.02, 0.05, 0.03)
        self.por("cima_tunica", "couro", cinto)
        self.por("cima_tunica", "metal", self.fivela(cinto, cin - 0.02, 0.042))

        # Casaco longo aberto na frente, de gola alta.
        cam = self.casca(0.009, 10, de=cin - 0.03, ate=aberto, decote=0.05, largura=0.045, manga=self.ombro + 0.03)
        cam = cam.recortar(np.where(cam.pos[:, 2] < 0, 0.085, 0.0) - np.abs(cam.pos[:, 0]))  # só o que o casaco aberto mostra
        cas = self.alargar_manga(self.casca(0.026, 14, de=cin - 0.05, ate=aberto + 0.01, manga=longa, frente=(0.03, 0.05)), self.ombro + 0.05, self.pulso, 0.25)
        fra = self.saia(cin - 0.02, self.y_joelho - 0.02, 0.028, 0.12, 8, 0.012, 0.36, 12, atras=0.05)
        self.por("cima_casaco", "linho", cam)
        self.por_manga("cima_casaco", "cor", cas, fra, self.gola(self.y_pescoco - 0.022, 0.075, 0.03, 0.02, fenda=0.55))
        self.por_manga("cima_casaco", "detalhe", self.barra(cas, self.pulso - 0.085, self.pulso, 0.006, 0), self._beira(cas, (0.03, 0.05), 0.022), self.barra(fra, self.y_joelho - 0.09, self.y_joelho + 0.03))
        cinto = self.cinto(cin - 0.03, 0.05, 0.038)
        self.por("cima_casaco", "couro", cinto)
        self.por("cima_casaco", "metal", self.fivela(cinto, cin - 0.03, 0.042), *[self.broche(cas, l * 0.064, y, 0.0095) for l in (-1, 1) for y in np.linspace(cin + 0.07, self.y_peito + 0.03, 3)])

        # Manto de quem usa magia: mangas de sino, faixa e estola.
        man = self.alargar_manga(self.casca(0.018, 16, de=cin - 0.05, ate=aberto + 0.006, decote=0.05, largura=0.05, manga=self.pulso - 0.03), self.ombro + 0.03, self.pulso, 1.1, 0.06)
        barra = self.y_tornozelo + 0.06
        rob = self.saia(cin - 0.02, barra, 0.022, 0.13, 12, 0.014, 0.0, 16)
        self.por("cima_manto", "cor", man, rob)
        est = self.casca(0.027, 16, de=cin - 0.05, ate=aberto + 0.01)
        est = est.recortar(0.085 - np.abs(est.pos[:, 0]))
        est = est.recortar(np.abs(est.pos[:, 0]) - np.where(est.pos[:, 2] < 0, 0.03, -1))
        self.por("cima_manto", "detalhe", est, self.barra(rob, barra, barra + 0.05), self.barra(man, self.pulso - 0.075, self.pulso - 0.03, 0.004, 0), self._tiras(rob, 0.03, 0.085, barra + 0.2), self.cabecao(0.07, 0.034, 0.05), self.rolo(0.026, 0.02, 0.026, 0.004))
        cinto = self.cinto(cin - 0.02, 0.06, 0.036)
        self.por("cima_manto", "couro", cinto)
        self.por("cima_manto", "metal", self.fivela(cinto, cin - 0.02, 0.042))

        # Traje de monge: pano cruzado sem mangas e faixa larga.
        v = 0.1 if mulher else 0.17  # na mulher acaba acima do vão dos seios, onde o debrum dobraria
        gi = self.casca(0.019 if mulher else 0.014, 14, de=cin - 0.05, ate=aberto, decote=v, largura=0.085, manga=self.ombro + 0.03)
        self.por("cima_cruzado", "linho", self.casca(0.007, 8, de=aberto - (0.21 if mulher else 0.172), ate=aberto - 0.01, decote=v - 0.07 if mulher else 0.09, largura=0.07, manga=self.ombro + (0.055 if mulher else 0)))  # na cava larga da mulher se veria o avesso do pano
        cava = self.barra(gi, self.ombro + 0.012, self.ombro + 0.03, 0.005, 0)
        ab = self.saia(cin - 0.02, q - 0.2, 0.027, 0.05, 6, 0.008, 0.3)
        self.por("cima_cruzado", "cor", self._decote(gi, aberto, v, 0.085, 0.03, True), ab)
        self.por("cima_cruzado", "detalhe", self._decote(gi, aberto, v, 0.085, 0.03), cava.recortar(cava.pos[:, 1] - self.y_braco + (0.015 if mulher else 0.035)), self.cinto(cin, 0.11, 0.024, 0.008), self.barra(ab, q - 0.2, q - 0.175), self._pontas(ab, cin - 0.055, q - 0.19))

        if mulher:
            # Corpete sobre blusa de ombro de fora.
            blu = self.alargar_manga(self._ombro_nu(self.casca(0.012, 12, de=cin, manga=longa)), self.ombro, self.cotovelo + 0.1, 0.7, 0.02)
            cor = self.casca(0.02, 16, de=q + 0.01, ate=self.y_peito + 0.0, decote=-0.02, largura=0.06, manga=self.ombro - 0.005)
            self.por_manga("cima_corpete", "linho", blu)
            self.por("cima_corpete", "cor", cor, self.saia(cin - 0.04, q - 0.12, 0.022, 0.05, fenda=0.35))
            self.por_manga("cima_corpete", "detalhe", self.barra(blu, self.pulso - 0.05, self.pulso, 0.003, 0), self.barra(cor, self.y_peito - 0.022, self.y_peito + 0.03))
            self.por("cima_corpete", "couro", self.cinto(cin - 0.045, 0.035, 0.03), self.cadarco(cor, self.y_peito - 0.035, cin + 0.005, 0.028, 5))
            # Vestido rodado.
            ves = self.alargar_manga(self.casca(0.015, 14, de=cin - 0.05, ate=aberto, decote=0.075, largura=0.1, manga=meia), self.ombro - 0.02, meia - 0.03, 0.5)
            rod = self.saia(cin - 0.01, self.y_joelho - 0.02, 0.016, 0.24, 12, 0.02, 0.0, 12, curva=0.8)
            self.por("cima_vestido", "cor", ves, rod)
            # As mesmas voltas da saia, por dentro, e mais uma embaixo: com outra malha, a dobra do joelho a punha para fora.
            volta, mais = (cin - 0.01 - self.y_joelho + 0.02) / 11, 12 / 11
            anagua = self.saia(cin - 0.01, self.y_joelho - 0.02 - volta, 0.004, 0.24 * mais ** 0.8, 12, 0.02 * mais, 0.0, 13, curva=0.8)
            self.por("cima_vestido", "linho", anagua.recortar(q - 0.16 - anagua.pos[:, 1]), self.barra(ves, meia - 0.025, meia, 0.004, 0))
            self.por("cima_vestido", "detalhe", self._decote(ves, aberto, 0.075, 0.1), self.barra(rod, self.y_joelho + 0.02, self.y_joelho + 0.055), self.cinto(cin - 0.01, 0.07, 0.024))

        # Baixo.
        cos = cin - 0.02
        self.por_perna("baixo_justa", "cor", self._meia(0.007, 8, cos))
        larga = self.alargar_perna(self.casca(0.012, 10, ate=cos, de=self.y_tornozelo + 0.02), q - 0.06, self.y_joelho - 0.1, 0.38, self.y_tornozelo + 0.03)
        self.por("baixo_larga", "cor__sem_perneira_bota_alta", larga)
        self.por("baixo_larga", "detalhe__sem_perneira_bota_alta_bota_curta", self.casca(0.016, 6, ate=self.y_tornozelo + 0.07, de=self.y_tornozelo + 0.015))
        # Com a canela coberta, a calça franze no joelho e acaba dentro da perneira ou do cano.
        self.por("baixo_larga", "cor__so_perneira_bota_alta", self.alargar_perna(self.casca(0.009, 10, ate=cos, de=self.y_joelho - 0.045), q - 0.06, self.y_joelho + 0.05, 0.38, self.y_joelho - 0.045))
        ref = self._meia(0.009, 8, cos)
        self.por_perna("baixo_reforcada", "cor", ref)
        jo = self.casca(0.017, 12, ate=self.y_joelho + 0.1, de=self.y_joelho - 0.09)
        self.por_perna("baixo_reforcada", "couro", jo.recortar(-jo.pos[:, 2] + 0.01), *[self.barra(ref, y, y + 0.018, 0.006) for y in (self.y_joelho + 0.16, self.y_joelho + 0.1, self.y_joelho - 0.11)])
        curto = self.alargar_perna(self.casca(0.012, 8, ate=cos, de=self.y_joelho + 0.06), q - 0.06, self.y_joelho, 0.16)
        self.por_perna("baixo_curta", "cor", curto)
        self.por_perna("baixo_curta", "detalhe", self.barra(curto, self.y_joelho + 0.06, self.y_joelho + 0.09), self._meia(0.005, 4, self.y_joelho - 0.02))
        sai = self.saia(cos, self.y_joelho + (0.14 if mulher else 0.04), 0.003, 0.05 if mulher else 0.07, 18, 0.008, 0.0, 12, curva=2.6)  # justa no alto: cabe sob a aba da túnica
        fim = self.y_joelho + (0.14 if mulher else 0.04)
        self.por_perna("baixo_saia", "cor", sai)
        self.por_perna("baixo_saia", "detalhe", self.barra(sai, fim, fim + 0.035), self._meia(0.005, 4, q - 0.05))

        # Calçado.
        pe = self.pe()
        alta = self.cano(self.y_joelho - 0.03, 0.016, 0.16)
        y = self.y_tornozelo  # a pele de origem tem ali uma emenda, que abriria um fio na bota: a tira passa por cima
        tira = self.torno([(y + 0.018, 0.01), (y + 0.018, 0.026), (y + 0.046, 0.022), (y + 0.046, 0.01)], perna=True)
        fora = max(tira.pos[np.abs(tira.pos[:, 1] - y - 0.03) < 0.02], key=lambda v: v[0])  # onde a fivela encosta
        self.por("calcado_bota_alta", "cor", pe, alta)
        self.por("calcado_bota_alta", "detalhe", self.barra(alta, self.y_joelho - 0.1, self.y_joelho - 0.03, 0.007), tira)
        self.por("calcado_bota_alta", "metal", *[self.metal(self.forma_de_fivela(0.017), [l * (fora[0] + 0.003), y + 0.03, fora[2]], f"{n}_LowerLeg", l * -np.pi / 2) for l, n in ((-1, "L"), (1, "R"))])
        curta = self.cano(self.y_tornozelo + 0.13, 0.018, 0.22)
        self.por("calcado_bota_curta", "cor", pe, curta, tira)
        self.por("calcado_bota_curta", "detalhe", self.barra(curta, self.y_tornozelo + 0.095, self.y_tornozelo + 0.13, 0.006))
        # A lingueta do sapato de origem tem a ponta irregular: um corte só, mais alto no calcanhar.
        raso = pe.recortar(self.y_tornozelo - 0.03 + 0.15 * pe.pos[:, 2] - pe.pos[:, 1])
        self.por("calcado_sapato", "cor", raso)
        self.por("calcado_perneira", "cor", raso)
        # Faixa enrolada do tornozelo ao joelho: cada volta cobre a beira da de baixo.
        alto, voltas = self.y_joelho - 0.035, 6
        passo = (alto - self.y_tornozelo - 0.01) / voltas
        faixa = [(self.y_tornozelo - 0.03, 0.003), (self.y_tornozelo, 0.008)]
        for k in range(voltas):
            y = self.y_tornozelo + 0.01 + passo * k
            faixa += [(y - 0.004, 0.0135), (y, 0.0165), (y + passo * 0.5, 0.0155), (y + passo * 0.94, 0.0125)]
        faixa += [(alto - 0.002, 0.017), (alto + 0.001, 0.0145), (alto - 0.01, 0.008)]
        self.por("calcado_perneira", "linho", self.torno(faixa, perna=True, torto=0.012), self._meia(0.006, 6, self.y_tornozelo + 0.03))  # a meia da pele não aparece no peito do pé

        # Mãos.
        mao = self.casca(0.0035, 0, manga_de=self.pulso - 0.03)
        punho = self.alargar_manga(self.casca(0.012, 6, manga_de=self.pulso - 0.11, manga=self.pulso - 0.005), self.pulso, self.pulso - 0.12, 0.3)
        self.por("maos_luva", "couro", mao, punho)
        self.por("maos_luva", "detalhe", self.barra(punho, self.pulso - 0.11, self.pulso - 0.095, 0.004, 0))
        # A boca da braçadeira abre para engolir a manga, que acaba dentro dela (por_manga). Sob a manga larga
        # do manto, que fica por fora, ela é justa.
        for quando, abre, aros in (("sem_manto", 0.55, 3), ("so_manto", 0.0, 2)):
            boca, fim = self.cotovelo + 0.02 + (3 - aros) * 0.06, self.pulso - 0.012
            solta = lambda x: 0.011 + abre * 0.042 * suave(self.cotovelo + 0.11, self.cotovelo + 0.02, x)
            self.por("maos_bracadeira", "couro__" + quando, self.torno([(boca + 0.02, solta(boca) - 0.005), (boca, solta(boca) - 0.004)] + [(x, solta(x)) for x in np.linspace(boca, fim, 9)] + [(fim, 0.004)]))
            self.por("maos_bracadeira", "metal__" + quando, *[self.torno([(x + a * 0.009, solta(x + a * 0.009) + b) for a, b in ((-1, -0.003), (-1, 0.003), (-0.6, 0.006), (0.6, 0.006), (1, 0.003), (1, -0.003), (-1, -0.003))], True) for x in np.linspace(self.cotovelo + 0.028, fim - 0.008, 3)[-aros:]])
        de, passo = self.cotovelo + 0.04, (self.pulso - self.cotovelo - 0.03) / 6
        faixa = [(de + 0.012, 0.003), (de, 0.006)]
        for k in range(6):
            x = de + passo * k
            faixa += [(x + 0.002, 0.009), (x + passo * 0.5, 0.0095), (x + passo * 0.95, 0.0105), (x + passo * 0.98, 0.0065)]
        fai = self.casca(0.0045, 2, manga_de=de + passo * 6 - 0.012, manga=self.pulso + 0.055)
        self.por("maos_faixa", "linho", self.torno(faixa), fai)

        # Acessórios.
        capuz = [self.rolo(0.05, 0.034, 0.034), self.rolo(0.036, 0.024, 0.028, 0.032)]
        self.por("extra_capa", "cor", self.capa(self.y_joelho - 0.22), *capuz)
        self.por("extra_capa", "metal", self.broche(capuz[0], 0, capuz[0].pos[capuz[0].pos[:, 2].argmin(), 1], 0.024))
        self.por("extra_cachecol", "cor", self.rolo(0.036, 0.025, 0.03), self.rolo(0.026, 0.019, 0.026, 0.032), self._ponta_cachecol())
        self.por_tira("extra_bolsa", 0.022)
        self.por("extra_bolsa", "couro", self.caixa([-self._lado(q) - 0.035, q - 0.03, 0.02], (0.075, 0.07, 0.035), "C_Hips", np.pi / 2))
        self.por("extra_bolsa", "metal", self.metal(self.forma_de_fivela(0.02), [-self._lado(q) - 0.07, q - 0.035, 0.02], "C_Hips", np.pi / 2))
        self.por("extra_ombreira", "metal", self.ombreira("R"))
        self.por_tira("extra_ombreira", 0.016)
        return self

    def _ombro_nu(self, m):
        """Blusa que deixa o colo e o alto do ombro de fora; a manga começa logo abaixo dele."""
        x = np.abs(m.pos[:, 0])
        return m.recortar(self.y_peito + 0.06 + 3.0 * np.clip(x - self.ombro - 0.015, 0, 1) - m.pos[:, 1])

    def _lado(self, y):
        p = self.pele.pos
        return np.abs(p[np.abs(p[:, 1] - y) < 0.03][:, 0])[np.abs(p[np.abs(p[:, 1] - y) < 0.03][:, 0]) < 0.3].max()

    def _decote(self, m, ate, decote, largura, grossa=0.018, resto=False):
        """Debrum na beira do decote, ou o `resto` da roupa: entre os seios um cobriria o outro."""
        x, y, z = m.pos.T
        f = y - (self.beira_de_cima(m.pos, ate) - decote * np.clip(1 - np.abs(x) / largura, 0, 1) * suave(0.02, -0.01, z)) + grossa * (1 + decote * 4)
        d = m.recortar(0.014 - f if resto else f)
        d.pos += d.nor * (0.0 if resto else 0.005)
        return d

    def _beira(self, m, frente, grossa):
        x, y, z = m.pos.T
        meia = frente[1] + (frente[0] - frente[1]) * suave(self.y_quadril, self.y_peito + 0.06, y) + grossa
        d = m.recortar(np.where(z < 0.0, meia - np.abs(x), -1.0))
        d.pos += d.nor * 0.005
        return d

    def _tiras(self, m, de, ate, y):
        """As pontas da estola, sobre a saia do manto."""
        d = m.recortar(np.where(m.pos[:, 2] < 0, np.abs(m.pos[:, 0]) - de, -1.0))
        d = d.recortar(ate - np.abs(d.pos[:, 0]))
        d = d.recortar(d.pos[:, 1] - y)
        d.pos += d.nor * 0.008
        return d

    def _pontas(self, aba, y0, y1):
        """As pontas da faixa, deitadas na aba da frente."""
        ms = []
        for x0, fim in ((-0.066, y1), (-0.098, y1 + 0.05)):
            pts = np.zeros((7, 5, 3))
            for i, s in enumerate(np.linspace(0, 1, 7)):
                y = y0 + (fim - y0) * s
                x = x0 - 0.02 * s + np.linspace(-1, 1, 5) * 0.018 * (1 + 0.3 * s)
                z = [self.tocar(aba, k, min(y, aba.pos[:, 1].max() - 0.004))[0] for k in x]
                pts[i] = np.stack([x, np.full(5, y), np.array(z) - 0.008 - 0.012 * (1 - s)], -1)
            ms.append(self.grade(pts, self.pendurar(pts, np.zeros(35), "C_Spine"), np.full((7, 5, 2), 0.12), virar=True))
        return juntar(*ms)

    def _ponta_cachecol(self):
        t = np.linspace(-1, 1, 6)
        y0 = self.y_pescoco - 0.01
        z = self.raio(self.y_peito, 48)
        z = z[3][0] + z[1][1]
        pts = np.array([[[0.05 + k * 0.04 * (1 + 0.5 * s), y0 - 0.48 * s, 0.07 + (z - 0.02) * min(1, s * 3) * 0.55 + 0.05 * s + 0.008 * np.cos(k * 5)] for k in t] for s in np.linspace(0, 1, 10)])
        d = np.repeat(np.linspace(0, 1, 10), 6)
        return self.grade(pts, self.pesos(60, C_UpperChest=1 - d * 0.5, C_Spine=d * 0.5), np.stack(np.meshgrid(np.abs(t) * 0.2, np.linspace(0.52, 0.9, 10)), -1))

    def gravar(self):
        g = Glb()
        # Sem os ossos soltos do corpo de origem, que o esqueleto do herói não tem.
        nos = self.c.j["nodes"]
        fica = [i for i, k in enumerate(self.c.juntas) if not nos[k]["name"].startswith(("J_Sec", "J_Adj"))]
        novo = {self.c.juntas[i]: n for n, i in enumerate(fica)}
        g.j["nodes"] = [{"name": nos[self.c.juntas[i]]["name"], "translation": nos[self.c.juntas[i]].get("translation", [0, 0, 0]),
                         **({"children": f} if (f := [novo[c] for c in nos[self.c.juntas[i]].get("children", []) if c in novo]) else {})} for i in fica]
        g.j["scenes"][0]["nodes"].append(0)
        inversas = np.tile(np.eye(4, dtype=np.float32), (len(fica), 1, 1))
        for n, i in enumerate(fica):
            inversas[n, 3, :3] = -self.c.onde[nos[self.c.juntas[i]]["name"]]
        g.j["skins"] = [{"joints": list(range(len(fica))), "skeleton": 0, "inverseBindMatrices": g.acesso(inversas.reshape(-1, 16), "MAT4")}]
        for nome, m in {"pele": self.pele, **self.pecas}.items():
            if "metal" not in nome:
                m.alisar_normais(1 if nome == "calcado_sapato__cor" or nome == "calcado_perneira__cor" else 10)
            pes = m.pes[:, fica]
            ordem = np.argsort(-pes, axis=1)[:, :4]
            w = np.take_along_axis(pes, ordem, 1)
            g.malha(nome, {"pos": m.pos.astype(np.float32), "nor": m.nor.astype(np.float32), "uv": m.uv.astype(np.float32), "jun": ordem,
                           "pes": (w / w.sum(1, keepdims=True)).astype(np.float32), "ind": m.tri.ravel()}, False, 0)
        g.gravar(SAIDA / f"traje_{self.sexo}.glb")
        print(self.sexo, len(self.pecas), "malhas", sum(len(m.pos) for m in self.pecas.values()), "vértices")


# --- texturas ---

def ruido(largura, altura, escala_x, escala_y, semente):
    r = np.random.default_rng(semente).random((max(2, altura // escala_y), max(2, largura // escala_x))).astype(np.float32)
    return np.asarray(Image.fromarray(r).resize((largura, altura), Image.BICUBIC))


def texturas():
    n = 1024
    dobra = ruido(n, n, 26, 300, 1) * 0.6 + ruido(n, n, 11, 160, 2) * 0.4
    y, x = np.mgrid[0:n, 0:n]
    trama = ((x // 2 + y // 2) % 2) * 0.03
    pano = 0.8 + 0.3 * (dobra - 0.5) + trama
    vinco = np.clip(1 - np.abs(dobra - 0.42) * 26, 0, 1) * 0.16
    couro = 0.82 + 0.24 * (ruido(n, n, 60, 60, 3) - 0.5) + 0.1 * (ruido(n, n, 7, 7, 4) - 0.5)
    for nome, v in (("pano", pano - vinco), ("couro", couro)):
        Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8)).convert("RGB").save(SAIDA / f"{nome}.png", optimize=True)
    # Bola de metal polido: céu claro em cima, risco de luz, horizonte escuro e o reflexo do chão.
    y, x = np.mgrid[-1:1:128j, -1:1:128j]
    d = y * 0.9 + x * 0.35
    aco = 0.62 - 0.16 * d + 0.38 * suave(0.16, 0.1, np.abs(d + 0.42)) - 0.24 * suave(0.2, 0.08, np.abs(d - 0.3)) + 0.14 * suave(0.5, 0.75, d)
    Image.fromarray((np.clip(aco, 0, 1) * 255).astype(np.uint8)).convert("RGB").save(SAIDA / "metal.png", optimize=True)
    # Pele: só a roupa de baixo fica. A da mulher usa o tronco dela e as pernas do outro corpo, no mesmo mapa.
    Image.open(MORADORES / "pele_capuz.png").convert("RGB").save(SAIDA / "pele_homem.png", optimize=True)
    a = np.asarray(Image.open(MORADORES / "pele_capuz.png").convert("RGB"), np.float32).copy()
    b = np.asarray(Image.open(MORADORES / "pele_criada.png").convert("RGB"), np.float32)
    baixo = slice(int(0.49 * n), n)
    for lado in (slice(0, int(0.238 * n)), slice(int(0.762 * n), n)):
        claro = b[int(0.1 * n):int(0.4 * n), lado].mean((0, 1)) / a[int(0.6 * n):int(0.85 * n), lado].mean((0, 1))
        a[baixo, lado] *= claro
    a[:int(0.47 * n)] = b[:int(0.47 * n)]
    a[int(0.7 * n):, int(0.24 * n):int(0.76 * n)] = np.where((a[int(0.7 * n):, int(0.24 * n):int(0.76 * n)].mean(-1) < 90)[..., None], a[int(0.7 * n):, int(0.24 * n):int(0.76 * n)], b[int(0.7 * n):, int(0.24 * n):int(0.76 * n)])
    a[:int(0.49 * n), :int(0.238 * n)] = b[:int(0.49 * n), :int(0.238 * n)]
    a[:int(0.49 * n), int(0.762 * n):] = b[:int(0.49 * n), int(0.762 * n):]
    top = (slice(int(0.178 * n), int(0.30 * n)), slice(int(0.242 * n), int(0.758 * n)))
    faixa = np.ones(a[top].shape[:2], bool)  # no busto, do tom do calção
    y, x = np.mgrid[top]
    faixa[(y < 0.206 * n) & (np.abs(np.abs(x / n - 0.5) - 0.145) < 0.057)] = False  # ali o mapa traz a palma das mãos
    a[top][faixa] = [52, 46, 48]
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(SAIDA / "pele_mulher.png", optimize=True)


if __name__ == "__main__":
    texturas()
    for sexo in CORPOS:
        Alfaiate(sexo).cortar().gravar()
