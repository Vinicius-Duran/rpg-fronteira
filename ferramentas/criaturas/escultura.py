"""Corpos esculpidos por código: volumes de anatomia (cones e ovos) fundidos como barro, a pele tirada da
fusão e cada ponto dela preso aos ossos dos volumes mais próximos. Serve a quem não tem modelo que preste."""
import math

import bpy
import numpy as np
from mathutils import Euler

from comum import *


class Barro:
    def __init__(self):
        self.p = []

    def cone(self, osso, a, b, ra, rb, k=0.10, larg=1.0, espelho=False, tira=False):
        """Membro: de `a` (raio ra) a `b` (raio rb). `larg` alarga ou afina só no eixo X."""
        for s in ((1, -1) if espelho else (1,)):
            A, B = np.array(a, float) * (s, 1, 1), np.array(b, float) * (s, 1, 1)
            meio = (A[0] + B[0]) / 2
            alcance = max(ra, rb) * max(larg, 1)

            def d(p, A=A, B=B, ra=ra, rb=rb, larg=larg, meio=meio):
                e = np.array([1 / larg, 1, 1]); o = np.array([meio, 0, 0])
                q, a_, b_ = (p - o) * e, (A - o) * e, (B - o) * e
                ab = b_ - a_
                t = np.clip(((q - a_) @ ab) / max(ab @ ab, 1e-9), 0, 1)
                return (np.linalg.norm(q - a_ - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)) * min(larg, 1)
            self._por(d, self._osso(osso, s), k, np.minimum(A, B) - alcance, np.maximum(A, B) + alcance, tira)
        return self

    def ovo(self, osso, c, raios, giro=(0, 0, 0), k=0.10, espelho=False, tira=False):
        for s in ((1, -1) if espelho else (1,)):
            C = np.array(c, float) * (s, 1, 1)
            R = np.array(Euler([math.radians(g) for g in (giro[0], giro[1] * s, giro[2] * s)]).to_matrix())
            r = np.array(raios, float)

            def d(p, C=C, R=R, r=r):
                q = (p - C) @ R
                k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
                return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -r.min())
            self._por(d, self._osso(osso, s), k, C - r.max(), C + r.max(), tira)
        return self

    @staticmethod
    def _osso(osso, s):
        """Os nomes vêm do lado esquerdo (+X)."""
        troca = lambda n: n if s > 0 else n.replace("Left", "Right").replace("_L", "_R")
        return {troca(n): w for n, w in osso.items()} if isinstance(osso, dict) else {troca(osso): 1.0}

    def _por(self, d, osso, k, de, ate, tira):
        self.p.append((d, osso, k, de, ate, tira))

    def _juntar(self, d, novo, k, tira):
        if tira:
            h = np.maximum(k - np.abs(-novo - d), 0) / k
            return np.maximum(d, -novo) + h * h * k * 0.25
        h = np.maximum(k - np.abs(novo - d), 0) / k
        return np.minimum(d, novo) - h * h * k * 0.25

    def em(self, p):
        d = np.full(len(p), 9.0)
        for f, _, k, _, _, tira in self.p:
            d = self._juntar(d, f(p), k, tira)
        return d

    def pele(self, passo, faces, detalhe=None, mistura=0.07):
        """Devolve (vértices, faces, pesos). `detalhe(p)`, de 0 a 1, diz onde poupar triângulos."""
        de = np.min([x[3] for x in self.p if not x[5]], 0) - 3 * passo
        ate = np.max([x[4] for x in self.p if not x[5]], 0) + 3 * passo
        n = np.ceil((ate - de) / passo).astype(int) + 1
        eixos = [de[i] + np.arange(n[i]) * passo for i in range(3)]
        campo = np.full(n, 9.0)
        for f, _, k, a, b, tira in self.p:
            i0 = np.clip(np.floor((a - k - de) / passo).astype(int) - 2, 0, n); i1 = np.clip(np.ceil((b + k - de) / passo).astype(int) + 3, 0, n)
            fatia = tuple(slice(x, y) for x, y in zip(i0, i1))
            G = np.stack(np.meshgrid(*[e[s] for e, s in zip(eixos, fatia)], indexing="ij"), -1)
            sub = campo[fatia]
            campo[fatia] = self._juntar(sub.ravel(), f(G.reshape(-1, 3)), k, tira).reshape(sub.shape)
        v, fs = _rede(campo, de, passo)
        for _ in range(3):  # encosta cada ponto na superfície de verdade
            e = 1e-3
            d = self.em(v)
            g = np.stack([(self.em(v + np.eye(3)[i] * e) - self.em(v - np.eye(3)[i] * e)) / (2 * e) for i in range(3)], 1)
            g2 = np.maximum((g * g).sum(1), 0.25)
            v = v - g * np.clip(d / g2, -passo, passo)[:, None]
        v, fs = _enxugar(v, fs, faces, detalhe)
        ds = np.stack([f(v) for f, _, _, _, _, tira in self.p if not tira], 1)
        ossos = [o for _, o, _, _, _, tira in self.p if not tira]
        w = np.exp(-(np.maximum(ds, 0) - np.maximum(ds.min(1), 0)[:, None]) / mistura) * (ds < ds.min(1)[:, None] + mistura * 4)
        pesos = []
        for linha in w:
            p = {}
            for peso, o in zip(linha, ossos):
                if peso > 0.02:
                    for nome, parte in o.items():
                        p[nome] = max(p.get(nome, 0), peso * parte)
            pesos.append(p)
        return v, fs, pesos


def _rede(c, de, passo):
    """Superfície do zero do campo, um ponto por célula cortada."""
    dentro = c < 0
    cantos = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    n = np.array(c.shape) - 1
    fatia = lambda o: tuple(slice(x, x + m) for x, m in zip(o, n))
    conta = sum(dentro[fatia(o)].astype(int) for o in cantos)
    ativa = (conta > 0) & (conta < 8)
    ids = np.full(n, -1); ids[ativa] = np.arange(ativa.sum())
    cel = np.argwhere(ativa)
    soma = np.zeros((len(cel), 3)); vezes = np.zeros(len(cel))
    for a in cantos:
        for eixo in range(3):
            if a[eixo]:
                continue
            b = list(a); b[eixo] = 1
            va, vb = c[tuple((cel + a).T)], c[tuple((cel + b).T)]
            corta = (va < 0) != (vb < 0)
            t = np.where(corta, va / np.where(corta, va - vb, 1), 0)
            p = np.array(a, float) + np.eye(3)[eixo] * t[:, None]
            soma[corta] += p[corta]; vezes[corta] += 1
    v = de + (cel + soma / vezes[:, None]) * passo
    faces = []
    for eixo in range(3):
        u, w = (eixo + 1) % 3, (eixo + 2) % 3
        a = [slice(1, -1)] * 3; b = list(a)
        a[eixo] = slice(0, -1); b[eixo] = slice(1, None)
        A, B = dentro[tuple(a)], dentro[tuple(b)]
        for muda, vira in ((A & ~B, False), (~A & B, True)):
            p = np.argwhere(muda); p[:, u] += 1; p[:, w] += 1
            eu, ew = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[w]
            q = [ids[tuple((p - d).T)] for d in (eu * 0, eu, eu + ew, ew)]
            # A ordem acima olha para +eixo quando o lado de dentro está antes.
            faces.append(np.stack(q if not vira else q[::-1], 1))
    return v, np.concatenate(faces)


def _enxugar(v, fs, alvo, detalhe):
    me = bpy.data.meshes.new("barro"); me.from_pydata(v.tolist(), [], fs.tolist()); me.update()
    o = bpy.data.objects.new("barro", me); bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, alvo / (len(fs) * 2)); m.use_symmetry = True; m.symmetry_axis = "X"
    if detalhe:
        g = o.vertex_groups.new(name="d")
        for i, w in enumerate(detalhe(v)):
            g.add([i], 1.0 - 0.88 * float(w), "REPLACE")  # peso zero travaria o ponto
        m.vertex_group = "d"; m.vertex_group_factor = 1.0
    for _ in range(6):  # os pesos fazem o modificador errar a conta: corrige até caber
        bpy.context.view_layer.update()
        pronto = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        tri = sum(len(p.vertices) - 2 for p in pronto.polygons)
        if tri <= alvo * 1.03:
            break
        m.ratio *= alvo / tri; o.update_tag()
    nv = np.array([x.co[:] for x in pronto.vertices]); nf = [list(p.vertices) for p in pronto.polygons]
    bpy.data.objects.remove(o)
    # Solta quem ficou sem face.
    usados = sorted({i for f in nf for i in f}); novo = {a: b for b, a in enumerate(usados)}
    return nv[usados], [[novo[i] for i in f] for f in nf]


def por_na_malha(m, v, fs, pesos, escala):
    base = len(m.v)
    m.v += [np.array(p) * escala for p in v]; m.pesos += [dict(p) for p in pesos]
    for f in fs:
        m.f.append([base + i for i in f]); m.uv.append([(0, 0)] * len(f)); m.mat.append(0)
    return len(m.f)
