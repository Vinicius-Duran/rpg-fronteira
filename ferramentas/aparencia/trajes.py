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
        self.y_quadril, self.y_cintura = o["J_Bip_C_Hips"][1], o["J_Bip_C_Spine"][1] + 0.05
        self.y_peito, self.y_pescoco = o["J_Bip_C_UpperChest"][1], o["J_Bip_C_Neck"][1]
        self.ombro, self.cotovelo = abs(o["J_Bip_L_UpperArm"][0]), abs(o["J_Bip_L_LowerArm"][0])
        self.pulso, self.y_braco = abs(o["J_Bip_L_Hand"][0]), o["J_Bip_L_LowerArm"][1]
        self.y_joelho, self.y_tornozelo = o["J_Bip_L_LowerLeg"][1], o["J_Bip_L_Foot"][1]
        self.x_perna = abs(o["J_Bip_L_LowerLeg"][0])
        self.pecas = {}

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
        alto = suave(self.y_quadril, self.y_cintura + 0.02, y) if cima == "C_Spine" else suave(self.y_cintura, self.y_peito, y)
        ossos = {"C_Hips": (1 - solto) * (1 - alto), cima: (1 - solto) * alto}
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
            m = m.recortar(np.maximum(manga - np.abs(m.pos[:, 0]), self.y_braco - 0.085 - m.pos[:, 1]))
        if manga_de is not None:
            m = m.recortar(np.abs(m.pos[:, 0]) - manga_de)
        if ate is not None:
            if decote:  # com uma linha de pontos no meio, a ponta do V sai exata
                m = juntar(m.recortar(m.pos[:, 0]), m.recortar(-m.pos[:, 0]))
            x, y, z = m.pos.T
            v = decote * np.clip(1 - np.abs(x) / largura, 0, 1) * suave(0.02, -0.01, z)
            m = m.recortar(ate - v - y)
        if frente:
            x, y, z = m.pos.T
            topo, baixo = frente
            meia = baixo + (topo - baixo) * suave(self.y_quadril, self.y_peito + 0.06, y)
            m = m.recortar(np.where(z < 0.0, np.abs(x) - meia, 1.0))
        return m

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
        """Cinto fino sobre o colete: segue o contorno e os ossos dele."""
        ang, eixo, d, r = self.raio(y, 48, 0.02, roupa)
        pts = np.stack([np.stack([d[:, 0] * (r + g), np.full(48, y + altura / 2 * h), eixo[1] + d[:, 1] * (r + g)], -1) for g, h in ((0, 1), (0.009, 0.8), (0.009, -0.8), (0, -1))])
        perto = ((pts[1][:, None] - roupa.pos[None]) ** 2).sum(-1).argmin(1)
        return self.grade(pts, np.tile(roupa.pes[perto], (4, 1)), np.full((4, 48, 2), 0.12), True)

    def cinto(self, y, altura=0.045, folga=0.012, grossura=0.008, n=48, torto=0.0):
        ang, eixo, d, _ = self.raio(y, n)
        r = np.maximum(self.raio(y + altura / 2, n)[3], self.raio(y - altura / 2, n)[3]) + folga
        perfil = [(0, 1), (grossura, 0.8), (grossura, -0.8), (0, -1)]
        pts = np.stack([np.stack([d[:, 0] * (r + g), y + altura / 2 * h + torto * d[:, 0], eixo[1] + d[:, 1] * (r + g)], -1) for g, h in perfil])
        q = len(perfil) * n
        sobe = suave(self.y_quadril, self.y_cintura + 0.02, np.full(q, y))
        return self.grade(pts, self.pesos(q, C_Hips=1 - sobe + 1e-6, C_Spine=sobe), np.full((len(perfil), n, 2), 0.12), True)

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
        z = np.where((s >= 0) & (t >= 0) & (s + t <= 1), p[:, 0, 2] * (1 - s - t) + p[:, 1, 2] * s + p[:, 2, 2] * t, 9.0)
        k = z.argmin()
        if z[k] >= 0:
            raise ValueError(f"não há roupa na frente em x {x:.3f}, y {y:.3f}")
        return z[k], m.pes[m.tri[k]].T @ [1 - s[k] - t[k], s[k], t[k]]

    def presa(self, m, x, y, meia):
        """Fivela, botão ou cordão sobre a roupa: encosta nela e engorda junto, sem afundar."""
        z, pes = self.tocar(m, x, y)
        z = min(z, *[self.tocar(m, x + l * meia[0], y)[0] for l in (-1, 1)])
        return self.caixa([x, y, z - meia[2] * 0.6], meia, pes)

    def fivela(self, cinto, y, tam):
        return self.presa(cinto, 0, y, (tam, tam * 0.9, 0.006))

    def gola(self, y, altura=0.05, abre=0.02, folga=0.016, n=40, fenda=0.5):
        p = self.pele.pos
        f = p[(np.abs(p[:, 1] - self.y_pescoco - 0.02) < 0.02) & (np.abs(p[:, 0]) < 0.08)]
        eixo = f[:, [0, 2]].mean(0)
        base = np.linalg.norm(f[:, [0, 2]] - eixo, axis=1).max()
        ang = np.linspace(0, 2 * np.pi, n, endpoint=False)
        pts = []
        for s in np.linspace(0, 1, 5):
            r = base + folga + 0.022 * (1 - s) ** 2 + abre * s ** 2
            pts.append(np.stack([eixo[0] + np.sin(ang) * r, np.full(n, y + altura * s) + 0.018 * np.cos(ang) * (1 - s * 0.3), eixo[1] + np.cos(ang) * r * 1.02], -1))
        pts = np.array(pts)
        pular = np.abs(ang + np.pi / n - np.pi) < fenda if fenda else None
        return self.grade(pts, self.pesos(pts.shape[0] * n, C_UpperChest=0.7, C_Neck=0.3), np.full(pts.shape[:2] + (2,), 0.12), True, pular, virar=True)

    def capa(self, comprimento=0.36, larga=0.3):
        """Cai dos ombros pelas costas até `comprimento` do chão."""
        col, lin = 25, 14
        t = np.linspace(-1, 1, col)
        y0, costas = self.y_pescoco - 0.005, self.raio(self.y_peito, 48)
        rz = costas[3][0] + costas[1][1]
        pts = np.zeros((lin, col, 3))
        for i, s in enumerate(np.linspace(0, 1, lin)):
            meia = (self.ombro * 0.95) + (larga - self.ombro * 0.95) * s
            ond = 0.016 * s * np.cos(t * np.pi * 4)
            pts[i, :, 0] = t * meia
            pts[i, :, 1] = y0 - 0.055 * np.abs(t) ** 2 * (1 - s) - (y0 - comprimento) * s
            fundo = rz + 0.045 + 0.12 * s + 0.07 * np.sin(np.pi * s) ** 2  # por fora da saia
            frente = 0.02 * (1 - s) + 0.05 * s
            pts[i, :, 2] = fundo - (fundo - frente) * np.abs(t) ** 5 + ond
        pts[0, :, 2] = 0.055 - 0.05 * np.abs(t) ** 2
        pes = self.pendurar(pts, np.ones(lin * col), "C_UpperChest")
        uvs = np.stack(np.meshgrid(np.abs(t) * 0.2 + 0.015, np.linspace(0.52, 0.97, lin)), -1)
        return self.grade(pts, pes, uvs)

    def cabecao(self, cai=0.1, folga=0.03):
        """Pano sobre os ombros, que prende a capa ou o manto."""
        m = self.casca(folga, 16, ate=self.y_pescoco + 0.012, de=self.y_peito - cai, manga=self.ombro + 0.075)
        x, y, z = m.pos.T
        return m.recortar(y - (self.y_pescoco - cai - 0.35 * np.clip(0.05 - np.abs(x), 0, 1)))

    def tira(self, folga=0.03, largura=0.022):
        """Correia do ombro direito ao quadril esquerdo."""
        m = self.casca(folga, 14, ate=self.y_pescoco - 0.01, de=self.y_cintura - 0.04, manga=self.ombro + 0.01)
        a, b = np.array([self.ombro * 0.55, self.y_pescoco - 0.03]), np.array([-self.ombro * 0.95, self.y_cintura - 0.02])
        v = (b - a) / np.linalg.norm(b - a)
        f = lambda q: (q.pos[:, :2] - a) @ np.array([-v[1], v[0]])
        m = m.recortar(f(m) + largura)
        m = m.recortar(largura - f(m))
        if self.sexo == "mulher":
            # Esticada de um seio ao outro: no vão entre eles ela dobraria, e cada lado seguiria o seu.
            x, y, z = m.pos.T
            frente = suave(0.0, -0.05, z)
            m.pos[:, 2] = z + (np.minimum(z, self.peito_esticado(x, y) - folga) - z) * frente
            perto = np.exp(-((m.pos[:, None] - m.pos[None]) ** 2).sum(-1) / (2 * 0.025 ** 2))
            m.pes = m.pes + (perto @ m.pes / perto.sum(1, keepdims=True) - m.pes) * frente[:, None]
            m.normais()
        return m

    def peito_esticado(self, x, y):
        """O z da frente do tronco em (x, y), como se um pano esticado o cobrisse."""
        ang = np.linspace(-1.3, 1.3, 53)
        d = np.stack([np.sin(ang), -np.cos(ang)], 1)
        ys = np.linspace(self.y_cintura - 0.06, self.y_pescoco, 24)
        p = self.pele.pos[np.abs(self.pele.pos[:, 0]) < self.ombro + 0.02]
        apoio = np.array([(p[np.abs(p[:, 1] - v) < 0.02][:, [0, 2]] @ d.T).max(0) for v in ys])
        h = np.stack([np.interp(y, ys, apoio[:, k]) for k in range(len(ang))], 1)
        return ((x[:, None] * d[:, 0] - h) / -d[:, 1]).max(1)

    def ombreira(self, lado):
        """Três placas que se sobrepõem do pescoço para o braço."""
        s = -1 if lado == "L" else 1
        placas = []
        for de, ate, folga in ((-0.045, 0.03, 0.04), (0.01, 0.065, 0.034), (0.048, 0.1, 0.028)):
            m = self.casca(folga, 16, de=self.y_braco - 0.01, ate=self.y_pescoco + 0.01, manga_de=self.ombro + de, manga=self.ombro + ate)
            m = m.recortar(s * m.pos[:, 0])
            m.pos += m.nor * (0.008 * suave(self.ombro + de, self.ombro + ate, np.abs(m.pos[:, 0])))[:, None]
            placas.append(m)
        return juntar(*placas)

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
        m.pos += m.nor * (0.004 + folga)
        return m

    def cano(self, topo, folga=0.014, alarga=0.0):
        m = self.casca(folga, 10, ate=topo, de=self.y_tornozelo - 0.045)
        return self.alargar_perna(m, self.y_tornozelo + 0.05, topo, alarga) if not alarga else self._boca(m, topo, alarga)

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

        # Camisa de linho com cordão e mangas folgadas.
        camisa = self.alargar_manga(self.casca(0.012, 10, de=cin - 0.045, ate=aberto, decote=0.1, largura=0.055, manga=longa), self.ombro, self.cotovelo + 0.08, 0.42, 0.012)
        self.por_manga("cima_camisa", "cor", camisa)
        cinto = self.cinto(cin - 0.03, 0.04, 0.024)
        alto = aberto - 0.115
        self.por("cima_camisa", "couro", cinto, *[self.presa(camisa, 0, alto - 0.022 * k, (0.03 - 0.004 * k, 0.003, 0.003)) for k in range(3)])
        self.por_manga("cima_camisa", "detalhe", self.barra(camisa, self.pulso - 0.05, self.pulso, 0.003, 0))
        self.por("cima_camisa", "metal", self.fivela(cinto, cin - 0.03, 0.036))

        # Gibão de couro sem mangas sobre camisa, com aba e duas correias.
        baixo = self.alargar_manga(self.casca(0.01, 10, de=cin, ate=aberto, decote=0.07, largura=0.05, manga=longa), self.ombro + 0.04, self.cotovelo + 0.05, 0.3)
        # Sob o colete só fica a camisa que se vê: a manga e o decote.
        x, y, z = baixo.pos.T
        baixo = baixo.recortar(y - np.where((np.abs(x) < 0.085) & (z < 0), aberto - 0.17, self.y_braco - 0.085))
        gib = self.casca(0.02, 14, de=q - 0.01, ate=aberto - 0.012, decote=0.13, largura=0.075, manga=self.ombro + 0.012)
        aba = self.saia(cin - 0.03, q - 0.13, 0.022, 0.035, fenda=0.22)
        self.por_manga("cima_gibao", "linho", baixo)
        self.por("cima_gibao", "cor", gib, aba)
        cava = self.barra(gib, self.ombro - 0.014, self.ombro + 0.012, 0.004, 0)
        self.por("cima_gibao", "detalhe", cava.recortar(cava.pos[:, 1] - self.y_braco + 0.085), self.barra(aba, q - 0.13, q - 0.108, 0.003))
        alturas = (0.045, 0.077) if mulher else (0.06, 0.1)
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
        self.por("cima_casaco", "metal", self.fivela(cinto, cin - 0.03, 0.042), *[self.presa(cas, l * 0.064, y, (0.008, 0.008, 0.007)) for l in (-1, 1) for y in np.linspace(cin + 0.07, self.y_peito + 0.03, 3)])

        # Manto de quem usa magia: mangas de sino, faixa e estola.
        man = self.alargar_manga(self.casca(0.018, 16, de=cin - 0.05, ate=aberto + 0.006, decote=0.05, largura=0.05, manga=self.pulso - 0.03), self.ombro + 0.08, self.pulso, 1.1, 0.06)
        barra = self.y_tornozelo + 0.06
        rob = self.saia(cin - 0.02, barra, 0.022, 0.13, 12, 0.014, 0.0, 16)
        self.por("cima_manto", "cor", man, rob)
        est = self.casca(0.027, 16, de=cin - 0.05, ate=aberto + 0.01)
        est = est.recortar(0.085 - np.abs(est.pos[:, 0]))
        est = est.recortar(np.abs(est.pos[:, 0]) - np.where(est.pos[:, 2] < 0, 0.03, -1))
        self.por("cima_manto", "detalhe", est, self.barra(rob, barra, barra + 0.05), self.barra(man, self.pulso - 0.075, self.pulso - 0.03, 0.004, 0), self._tiras(rob, 0.03, 0.085, barra + 0.2), self.cabecao(0.07, 0.034))
        cinto = self.cinto(cin - 0.02, 0.06, 0.036)
        self.por("cima_manto", "couro", cinto)
        self.por("cima_manto", "metal", self.fivela(cinto, cin - 0.02, 0.042))

        # Traje de monge: pano cruzado sem mangas e faixa larga.
        v = 0.1 if mulher else 0.17  # na mulher acaba acima do vão dos seios, onde o debrum dobraria
        gi = self.casca(0.014, 14, de=cin - 0.05, ate=aberto, decote=v, largura=0.085, manga=self.ombro + 0.03)
        self.por("cima_cruzado", "linho", self.casca(0.007, 8, de=cin, ate=aberto - 0.01, decote=v - 0.07 if mulher else 0.09, largura=0.07, manga=self.ombro))
        ab = self.saia(cin - 0.02, q - 0.2, 0.027, 0.05, 6, 0.008, 0.3)
        self.por("cima_cruzado", "cor", self._decote(gi, aberto, v, 0.085, 0.03, True), ab)
        self.por("cima_cruzado", "detalhe", self._decote(gi, aberto, v, 0.085, 0.03), self.cinto(cin, 0.11, 0.024, 0.008), self.barra(ab, q - 0.2, q - 0.175), self._pontas(ab, cin - 0.055, q - 0.19))

        if mulher:
            # Corpete sobre blusa de ombro de fora.
            blu = self.alargar_manga(self._ombro_nu(self.casca(0.012, 12, de=cin, manga=longa)), self.ombro, self.cotovelo + 0.1, 0.7, 0.02)
            cor = self.casca(0.02, 16, de=q + 0.01, ate=self.y_peito + 0.0, decote=-0.02, largura=0.06, manga=self.ombro - 0.005)
            self.por_manga("cima_corpete", "linho", blu)
            self.por("cima_corpete", "cor", cor, self.saia(cin - 0.04, q - 0.12, 0.022, 0.05, fenda=0.35))
            self.por_manga("cima_corpete", "detalhe", self.barra(blu, self.pulso - 0.05, self.pulso, 0.003, 0), self.barra(cor, self.y_peito - 0.022, self.y_peito + 0.03))
            self.por("cima_corpete", "couro", self.cinto(cin - 0.045, 0.035, 0.03), *[self.presa(cor, 0, y, (0.032, 0.0035, 0.003)) for y in np.linspace(cin + 0.02, self.y_peito - 0.05, 5)])
            # Vestido rodado.
            ves = self.alargar_manga(self.casca(0.015, 14, de=cin - 0.05, ate=aberto, decote=0.1, largura=0.1, manga=meia), self.ombro - 0.02, meia - 0.03, 0.5)
            rod = self.saia(cin - 0.01, self.y_joelho - 0.02, 0.016, 0.24, 12, 0.02, 0.0, 12, curva=0.8)
            self.por("cima_vestido", "cor", ves, rod)
            self.por("cima_vestido", "linho", self.saia(cin - 0.04, self.y_joelho - 0.06, 0.01, 0.21, 12, 0.018, 0.0, 10, curva=0.8), self.barra(ves, meia - 0.025, meia, 0.004, 0))
            self.por("cima_vestido", "detalhe", self._decote(ves, aberto, 0.1, 0.1), self.barra(rod, self.y_joelho + 0.02, self.y_joelho + 0.055), self.cinto(cin - 0.01, 0.07, 0.024))

        # Baixo.
        cos = cin - 0.02
        self.por("baixo_justa", "cor", self.casca(0.007, 8, ate=cos, de=self.y_tornozelo - 0.02))
        larga = self.alargar_perna(self.casca(0.012, 10, ate=cos, de=self.y_tornozelo + 0.02), q - 0.06, self.y_joelho - 0.1, 0.38, self.y_tornozelo + 0.03)
        self.por("baixo_larga", "cor", larga)
        self.por("baixo_larga", "detalhe", self.casca(0.016, 6, ate=self.y_tornozelo + 0.07, de=self.y_tornozelo + 0.015))
        ref = self.casca(0.009, 8, ate=cos, de=self.y_tornozelo)
        self.por("baixo_reforcada", "cor", ref)
        jo = self.casca(0.017, 12, ate=self.y_joelho + 0.1, de=self.y_joelho - 0.09)
        self.por("baixo_reforcada", "couro", jo.recortar(-jo.pos[:, 2] + 0.01), *[self.barra(ref, y, y + 0.018, 0.006) for y in (self.y_joelho + 0.16, self.y_joelho + 0.1, self.y_joelho - 0.11)])
        curto = self.alargar_perna(self.casca(0.012, 8, ate=cos, de=self.y_joelho + 0.06), q - 0.06, self.y_joelho, 0.16)
        self.por("baixo_curta", "cor", curto)
        self.por("baixo_curta", "detalhe", self.barra(curto, self.y_joelho + 0.06, self.y_joelho + 0.09), self.casca(0.005, 4, ate=self.y_joelho - 0.02, de=self.y_tornozelo))
        sai = self.saia(cos, self.y_joelho + (0.14 if mulher else 0.04), 0.003, 0.05 if mulher else 0.07, 18, 0.008, 0.0, 12, curva=2.6)  # justa no alto: cabe sob a aba da túnica
        fim = self.y_joelho + (0.14 if mulher else 0.04)
        self.por("baixo_saia", "cor", sai)
        self.por("baixo_saia", "detalhe", self.barra(sai, fim, fim + 0.035), self.casca(0.005, 4, ate=q - 0.05, de=self.y_tornozelo))

        # Calçado.
        pe = self.pe()
        alta = self.cano(self.y_joelho - 0.03, 0.016, 0.16)
        self.por("calcado_bota_alta", "cor", pe, alta)
        self.por("calcado_bota_alta", "detalhe", self.barra(alta, self.y_joelho - 0.1, self.y_joelho - 0.03, 0.007), self.barra(alta, self.y_tornozelo + 0.03, self.y_tornozelo + 0.055, 0.006))
        self.por("calcado_bota_alta", "metal", *[self.caixa([l * (self.x_perna + 0.052), self.y_tornozelo + 0.042, 0.03], (0.005, 0.016, 0.014), f"{n}_LowerLeg") for l, n in ((-1, "L"), (1, "R"))])
        curta = self.cano(self.y_tornozelo + 0.13, 0.014, 0.22)
        self.por("calcado_bota_curta", "cor", pe, curta)
        self.por("calcado_bota_curta", "detalhe", self.barra(curta, self.y_tornozelo + 0.095, self.y_tornozelo + 0.13, 0.006))
        self.por("calcado_sapato", "cor", pe)
        perneira = self.casca(0.011, 6, ate=self.y_joelho - 0.04, de=self.y_tornozelo - 0.03)
        self.por("calcado_perneira", "cor", pe)
        alturas = np.arange(self.y_tornozelo - 0.02, self.y_joelho - 0.07, 0.05)
        self.por("calcado_perneira", "linho", perneira, *[self.barra(perneira, y, y + 0.03, 0.005) for y in alturas])

        # Mãos.
        mao = self.casca(0.0035, 0, manga_de=self.pulso - 0.03)
        punho = self.alargar_manga(self.casca(0.012, 6, manga_de=self.pulso - 0.11, manga=self.pulso - 0.005), self.pulso, self.pulso - 0.12, 0.3)
        self.por("maos_luva", "couro", mao, punho)
        self.por("maos_luva", "detalhe", self.barra(punho, self.pulso - 0.11, self.pulso - 0.095, 0.004, 0))
        # A boca da braçadeira abre para engolir a manga, que acaba dentro dela (por_manga). Sob a manga larga
        # do manto, que fica por fora, ela é justa.
        for quando, abre, aros in (("sem_manto", 0.55, 3), ("so_manto", 0.0, 2)):
            bra = self.casca(0.013, 6, manga_de=self.cotovelo + 0.02 + (3 - aros) * 0.06, manga=self.pulso - 0.01)
            bra = self.alargar_manga(bra, self.cotovelo + 0.11, self.cotovelo + 0.02, abre)
            self.por("maos_bracadeira", "couro__" + quando, bra)
            self.por("maos_bracadeira", "metal__" + quando, *[self.barra(bra, x, x + 0.014, 0.005, 0) for x in np.linspace(self.cotovelo + 0.02, self.pulso - 0.026, 3)[-aros:]])
        fai = self.casca(0.006, 2, manga_de=self.cotovelo + 0.04, manga=self.pulso + 0.055)
        self.por("maos_faixa", "linho", fai, *[self.barra(fai, x, x + 0.022, 0.004, 0) for x in np.arange(self.cotovelo + 0.045, self.pulso + 0.03, 0.036)])

        # Acessórios.
        cab = self.cabecao(0.09, 0.042)
        self.por("extra_capa", "cor", self.capa(self.y_joelho - 0.22), cab)
        self.por("extra_capa", "detalhe", self.gola(self.y_pescoco - 0.02, 0.045, 0.03, 0.03, fenda=0.7))
        self.por("extra_capa", "metal", self.presa(cab, 0, self.y_pescoco - 0.045, (0.02, 0.02, 0.006)))
        self.por("extra_cachecol", "cor", *[self.gola(self.y_pescoco - 0.03 + 0.028 * k, 0.045, 0.012 - 0.006 * k, 0.034 - 0.006 * k, fenda=0.0) for k in range(2)], self._ponta_cachecol())
        self.por_tira("extra_bolsa", 0.022)
        self.por("extra_bolsa", "couro", self.caixa([-self._lado(q) - 0.035, q - 0.03, 0.02], (0.075, 0.07, 0.035), "C_Hips", np.pi / 2))
        self.por("extra_bolsa", "metal", self.caixa([-self._lado(q) - 0.073, q - 0.035, 0.02], (0.014, 0.014, 0.004), "C_Hips", np.pi / 2))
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
        f = y - (ate - decote * np.clip(1 - np.abs(x) / largura, 0, 1) * suave(0.02, -0.01, z)) + grossa * (1 + decote * 4)
        d = m.recortar(0.006 - f if resto else f)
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
    top = (slice(int(0.15 * n), int(0.30 * n)), slice(int(0.242 * n), int(0.758 * n)))
    a[top] = [52, 46, 48]  # faixa no busto, do tom do calção
    Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(SAIDA / "pele_mulher.png", optimize=True)


if __name__ == "__main__":
    texturas()
    for sexo in CORPOS:
        Alfaiate(sexo).cortar().gravar()
