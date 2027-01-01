"""Chapas e panos sobre um corpo: a malha com pesos e a pintura dela, numa folha por peça.

Cada `Peca.chapa` é uma grade de pontos (linhas ao longo, colunas em volta) com espessura na borda e
uma função que pinta camadas em metros: o mesmo desenho serve aos dois corpos.
"""
import numpy as np
from PIL import Image

LUZ = np.array([0.30, 0.72, -0.62]) / np.linalg.norm([0.30, 0.72, -0.62])


def hexa(c):
    return np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def borrar(x, n):
    for _ in range(n):
        g = np.pad(x, 1, mode="edge")
        x = (g[:-2, 1:-1] + g[2:, 1:-1] + g[1:-1, :-2] + g[1:-1, 2:] + 4 * x) / 8
    return x


def ruido(h, w, celulas, semente):
    """Ruído macio entre -1 e 1; `celulas` é (linhas, colunas)."""
    g = np.random.default_rng(semente).uniform(-1, 1, (max(int(celulas[0]), 2), max(int(celulas[1]), 2))).astype(np.float32)
    return np.asarray(Image.fromarray(g, "F").resize((w, h), Image.BICUBIC), float)


def ampliar(a, h, w):
    """Amostra a grade de pontos (m, n, k) em h por w pixels."""
    m, n = a.shape[:2]
    y, x = np.linspace(0, m - 1, h), np.linspace(0, n - 1, w)
    i, j = np.minimum(y.astype(int), m - 2), np.minimum(x.astype(int), n - 2)
    fy, fx = (y - i)[:, None, None], (x - j)[None, :, None]
    return (a[i][:, j] * (1 - fy) * (1 - fx) + a[i + 1][:, j] * fy * (1 - fx) + a[i][:, j + 1] * (1 - fy) * fx + a[i + 1][:, j + 1] * fy * fx)


class Tinta:
    """Pintura de uma chapa. `l` corre ao longo das linhas e `c` ao longo das colunas, em metros, do
    começo de cada uma; `lf` e `cf` são o que falta até o fim. `x` é `c` medido do meio."""

    def __init__(self, P, N, h, w, semente, fechado):
        self.h, self.w, self.fechado, self.semente = h, w, fechado, semente
        al = np.linalg.norm(np.diff(P, axis=0), axis=-1).sum(0).mean()
        la = np.linalg.norm(np.diff(P, axis=1), axis=-1).sum(1)
        self.alto, self.largo = al, la.mean()
        V, U = np.meshgrid(np.linspace(0, 1, h), np.linspace(0, 1, w), indexing="ij")
        larguras = np.interp(np.linspace(0, 1, h), np.linspace(0, 1, len(la)), la)[:, None]
        self.u, self.v = U, V
        self.l, self.lf = V * al, (1 - V) * al
        self.c, self.cf, self.x = U * larguras, (1 - U) * larguras, (U - 0.5) * larguras
        self.pt, self.n = ampliar(P, h, w), ampliar(N, h, w)
        self.n /= np.linalg.norm(self.n, axis=-1, keepdims=True) + 1e-9
        self.px = al / h
        self.cor = np.zeros((h, w, 3)) + 0.5
        self.metal = np.zeros((h, w))
        self.H = np.zeros((h, w))
        self.fosco = np.ones((h, w))

    @property
    def borda(self):
        """Distância até a borda mais próxima."""
        d = np.minimum(self.l, self.lf)
        return d if self.fechado else np.minimum(d, np.minimum(self.c, self.cf))

    def m(self, d):
        """Máscara de onde a distância `d` é negativa."""
        return np.clip(0.5 - d / self.px / 1.5, 0, 1)

    def por(self, mascara, cor, alto=0.0, metal=None, macio=1):
        mascara = np.broadcast_to(mascara, (self.h, self.w)).astype(float)
        cor = hexa(cor) if isinstance(cor, str) else cor
        self.cor = self.cor * (1 - mascara[..., None]) + cor * mascara[..., None]
        if metal is not None:
            self.metal = self.metal * (1 - mascara) + metal * mascara
        if alto:
            self.H = self.H + borrar(mascara, macio) * alto
        return self

    def relevo(self, h):
        self.H = self.H + h
        return self

    # --- Matérias ---
    def aco(self, cor="#aeb8c4", mascara=1.0):
        self.por(mascara, cor, metal=1.0)
        risco = ruido(self.h, self.w, (self.h / 3, 4), self.semente) * 0.5 + ruido(self.h, self.w, (7, 6), self.semente + 1)
        self.fosco *= 1 + 0.045 * risco * mascara
        return self

    def couro(self, cor="#6b4226", mascara=1.0):
        self.por(mascara, cor, metal=0.0)
        n = ruido(self.h, self.w, (self.alto / 0.05, self.largo / 0.05), self.semente) + 0.6 * ruido(self.h, self.w, (self.alto / 0.012, self.largo / 0.012), self.semente + 1)
        fino = ruido(self.h, self.w, (self.alto / 0.005, self.largo / 0.005), self.semente + 2)
        self.fosco *= 1 + (0.11 * n + 0.04 * fino) * mascara
        self.H = self.H + 0.0005 * fino * mascara
        return self

    def pano(self, cor="#3f5a45", mascara=1.0, dobras=0.0, quantas=9):
        self.por(mascara, cor, metal=0.0)
        n = ruido(self.h, self.w, (self.alto / 0.09, self.largo / 0.09), self.semente)
        self.fosco *= 1 + 0.06 * n * mascara
        if dobras:
            onda = ruido(self.h, self.w, (3, quantas * 2), self.semente + 3)
            self.H = self.H + dobras * onda * mascara
        return self

    def malha(self, cor="#98a2ae", mascara=1.0, passo=0.0105):
        """Anéis de ferro entrelaçados, em fileiras alternadas."""
        cols = max(round(self.largo / passo), 1)
        x = self.u * cols
        fil = self.l / (passo * 0.62)
        total = np.zeros((self.h, self.w))
        for k in (0, 1):
            linha = np.floor(fil + k * 0.5)
            fx = (x + 0.5 * k) % 1 - 0.5
            fy = (fil + k * 0.5) % 1 - 0.5
            lado = np.where(linha % 2 == 0, 1, -1)
            r = np.hypot((fx + 0.06 * lado * fy) / 0.46, fy / 0.62)
            anel = np.exp(-((r - 0.78) / 0.17) ** 2)
            total = np.maximum(total, anel * (0.72 + 0.5 * fy + 0.18 * k))
        fundo = hexa(cor) * 0.20
        tom = fundo + (hexa(cor) * 1.12 - fundo) * np.clip(total, 0, 1)[..., None]
        self.cor = self.cor * (1 - np.broadcast_to(mascara, (self.h, self.w))[..., None]) + tom * np.broadcast_to(mascara, (self.h, self.w))[..., None]
        self.metal = self.metal * (1 - mascara) + 0.35 * mascara
        return self

    def pelo(self, claro="#d8c6a2", escuro="#6f5a3f"):
        fio = ruido(self.h, self.w, (4, self.w / 2.5), self.semente) * 0.5 + 0.5
        t = np.clip(self.v * 0.9 + 0.35 * (fio - 0.5), 0, 1)[..., None]
        self.cor = hexa(escuro) * (1 - t) + hexa(claro) * t
        return self

    # --- Enfeites ---
    def friso(self, largura=0.011, cor="#d2a648", recuo=0.0, alto=0.0025, metal=1.0, d=None):
        d = self.borda if d is None else d
        faixa = np.maximum(recuo - d, d - recuo - largura)
        return self.por(self.m(faixa), cor, alto, metal, 2)

    def sulco(self, d, largura=0.0022, fundo=0.0018, cor=None):
        """Linha funda onde `d` cruza zero."""
        m = self.m(np.abs(d) - largura / 2)
        if cor:
            self.por(m, cor)
        self.H = self.H - borrar(m, 1) * fundo
        self.fosco *= 1 - 0.45 * m
        return self

    def costura(self, d, cor="#d9c194", ponto=0.010, ao_longo=None, largura=0.0024):
        """Pontos de linha grossa sobre a curva `d` = 0."""
        t = self.c + self.l if ao_longo is None else ao_longo
        traco = np.abs(((t / ponto) % 1) - 0.5) - 0.32
        self.sulco(d, largura * 1.9, 0.0009)
        return self.por(self.m(np.maximum(np.abs(d) - largura / 2, traco * ponto)), cor, 0.0011)

    def rebites(self, d, passo=0.030, raio=0.0042, cor="#e3c070", ao_longo=None):
        t = self.c if ao_longo is None else ao_longo
        total = max(round(float(np.max(t)) / passo), 1)
        p = float(np.max(t)) / total
        s = ((t / p) % 1 - 0.5) * p
        r = np.hypot(s, d)
        self.fosco *= 1 - 0.4 * self.m(np.abs(r - raio * 1.25) - raio * 0.25)
        return self.por(self.m(r - raio), cor, 0.0030, 1.0, 2)

    def grega(self, d, altura=0.014, passo=0.022, cor="#d2a648", metal=1.0):
        """Fileira de losangos com um ponto no meio de cada vão, em torno da linha `d` = 0."""
        t = (self.c / passo) % 1 - 0.5
        los = np.abs(t * passo) * (altura / passo) * 1.25 + np.abs(d) - altura / 2
        oco = los + altura * 0.24
        self.por(self.m(np.maximum(los, -oco)), cor, 0.0012, metal)
        t2 = (self.c / passo + 0.5) % 1 - 0.5
        return self.por(self.m(np.hypot(t2 * passo, d) - altura * 0.14), cor, 0.0012, metal)

    def forma(self, d, cor, alto=0.0015, metal=1.0, contorno=None):
        if contorno:
            self.por(self.m(d - 0.0035), contorno, 0.0, 0.0)
        return self.por(self.m(d), cor, alto, metal, 2)

    # --- Fecho ---
    def imagem(self):
        H = self.H
        gy, gx = np.gradient(H, self.px)
        tv = np.gradient(self.pt, axis=0)
        tu = np.gradient(self.pt, axis=1)
        gx = gx * self.px / (np.linalg.norm(tu, axis=-1) + 1e-6)
        tv /= np.linalg.norm(tv, axis=-1, keepdims=True) + 1e-9
        tu /= np.linalg.norm(tu, axis=-1, keepdims=True) + 1e-9
        n = self.n - 0.9 * (np.clip(gx, -2, 2)[..., None] * tu + np.clip(gy, -2, 2)[..., None] * tv)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        luz = n @ LUZ
        # Aço: claro onde olha o céu, uma faixa escura no horizonte e o brilho do chão embaixo.
        aco = np.interp(luz, [-1, -0.45, -0.08, 0.06, 0.34, 0.62, 0.84, 1], [0.50, 0.68, 0.46, 0.56, 0.86, 0.98, 1.22, 1.42])
        pano = np.interp(luz, [-1, 0, 0.6, 1], [0.70, 0.86, 1.02, 1.12])
        luz = pano * (1 - self.metal) + aco * self.metal
        # Aresta viva clareia, fresta escurece: é o que dá o ar de peça desenhada.
        curva = sum(borrar(H, k) for k in (1, 1)) / 2 - borrar(H, 10)
        luz = luz * (1 + np.clip(curva / 0.0012, -0.55, 0.45) * (0.55 + 0.35 * self.metal))
        rgb = np.clip(self.cor * (luz * self.fosco)[..., None], 0, 1)
        return np.dstack([rgb, self.metal])


def normais(P, fechado):
    a = np.gradient(P, axis=0)
    if fechado:
        q = np.concatenate([P[:, -2:-1], P, P[:, 1:2]], 1)
        b = (q[:, 2:] - q[:, :-2]) / 2
    else:
        b = np.gradient(P, axis=1)
    n = np.cross(a, b)
    t = np.linalg.norm(n, axis=-1, keepdims=True)
    n = n / np.where(t < 1e-12, 1, t)
    for i, perto in ((0, 1), (-1, -2)): # linha que fecha em ponta não tem normal própria
        ruim = t[i, :, 0] < 1e-9
        if ruim.any():
            n[i, ruim] = n[perto, ruim].mean(0)
    return n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-12)


class Peca:
    def __init__(self, corpo, lado=1024):
        self.corpo, self.lado = corpo, lado
        self.itens = [] # (P, N, pesos, fechado, espessura, pinta, escala, espelha, mesma)
        self.soltas = [] # malhas já prontas: (pontos, normais, pesos, triângulos, número do item que as pinta)
        nomes = corpo.nomes
        self.troca = [corpo.indice.get(n.replace("_L_", "_X_").replace("_R_", "_L_").replace("_X_", "_R_"), k) for k, n in enumerate(nomes)]

    def chapa(self, P, pesos, pinta, fechado=False, espessura=0.006, escala=1.0, espelha=False, fora=None, mesma=None):
        """`pesos` é uma grade (m, n, ossos) ou {osso: peso}. `fora`: ponto de dentro, para orientar.
        `mesma`: chapas com o mesmo nome dividem uma pintura só."""
        P = np.asarray(P, float)
        if isinstance(pesos, dict):
            w = np.zeros(len(self.corpo.nomes))
            for osso, q in pesos.items():
                w[self.corpo.indice[osso]] = q
            pesos = np.broadcast_to(w / w.sum(), (*P.shape[:2], len(w)))
        N = normais(P, fechado)
        centro = P.reshape(-1, 3).mean(0) if fora is None else np.asarray(fora)
        sentido = ((P - centro) * N).sum(-1).mean()
        if sentido < 0:
            N = -N
        self.itens.append((P, N, np.asarray(pesos), fechado, espessura, pinta, escala, espelha, mesma))
        return self

    def solta(self, pontos, normal, pesos, tri, pinta):
        """Malha pronta do lado esquerdo, vista de cima: o desenho é um plano só para a palma e as costas."""
        a, b = pontos.min(0), pontos.max(0)
        V, U = np.meshgrid(np.linspace(a[2], b[2], 8), np.linspace(a[0], b[0], 8), indexing="ij")
        P = np.stack([U, np.full_like(U, a[1]), V], -1)
        self.soltas.append((pontos, normal, pesos, tri, len(self.itens)))
        self.itens.append((P, np.broadcast_to([0.0, 1.0, 0.0], P.shape), None, False, 0, pinta, 0.8, False, None))

    def montar(self, folha=None):
        """Devolve a malha, os lugares na folha e a imagem dela. Com `folha`, reaproveita os lugares."""
        pintar = folha is None
        dono = {}
        for k, item in enumerate(self.itens):
            dono.setdefault(item[8] or k, k)
        donos = [dono[item[8] or k] for k, item in enumerate(self.itens)]
        imagem = None
        if pintar:
            unicos = sorted(set(donos))
            tam = []
            for k in unicos:
                P, escala = self.itens[k][0], self.itens[k][6]
                tam.append((np.linalg.norm(np.diff(P, axis=0), axis=-1).sum(0).mean() * escala,
                            np.linalg.norm(np.diff(P, axis=1), axis=-1).sum(1).max() * escala))
            folha = dict(zip(unicos, self._arrumar(tam)))
            imagem = np.zeros((self.lado, self.lado, 4))
            for k, (x, y, w, h) in folha.items():
                P, N, _w, fechado, _s, pinta, *_ = self.itens[k]
                t = Tinta(P, N, h, w, k * 17 + 5, fechado)
                pinta(t)
                im = np.pad(t.imagem(), ((6, 6), (6, 6), (0, 0)), mode="edge") # sobra para o filtro não puxar o vizinho
                imagem[y - 6:y + h + 6, x - 6:x + w + 6] = im
            vazio = imagem.sum(-1) == 0
            imagem[vazio, :3] = imagem[~vazio, :3].mean(0)
            imagem = (np.clip(imagem, 0, 1) * 255).round().astype(np.uint8)
        lugares = [folha[d] for d in donos]
        pos, nor, uv, pes, ind, base = [], [], [], [], [], 0
        for (P, N, W, fechado, esp, _p, _q, espelha, _m), (x, y, w, h) in zip(self.itens, lugares):
            if W is None:
                continue
            p, n, t, pw, f = self._grade(P, N, W, fechado, esp)
            t = (t * [w - 1, h - 1] + [x + 0.5, y + 0.5]) / self.lado
            pos.append(p), nor.append(n), uv.append(t), pes.append(pw), ind.append(f + base)
            base += len(p)
            if espelha:
                q, m = p.copy(), n.copy()
                q[:, 0] = 2 * self.corpo.meio - q[:, 0]
                m[:, 0] *= -1
                pos.append(q), nor.append(m), uv.append(t), pes.append(pw[:, self.troca]), ind.append(f[:, ::-1] + base)
                base += len(p)
        for q, m, pw, f, k in self.soltas:
            (x, y, w, h), a, b = lugares[k], q.min(0), q.max(0)
            t = ((q - a) / (b - a))[:, [0, 2]]
            t = (t * [w - 1, h - 1] + [x + 0.5, y + 0.5]) / self.lado
            geo = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])
            if (geo * m[f].sum(1)).sum() < 0:
                f = f[:, ::-1]
            for vira in (False, True):
                a = [2 * self.corpo.meio, 0, 0] + q * [-1, 1, 1] if vira else q
                pos.append(a), nor.append(m * [-1, 1, 1] if vira else m), uv.append(t)
                pes.append(pw[:, self.troca] if vira else pw), ind.append((f[:, ::-1] if vira else f) + base)
                base += len(q)
        W = np.concatenate(pes)
        quatro = np.argsort(-W, 1)[:, :4]
        w4 = np.take_along_axis(W, quatro, 1)
        w4 /= w4.sum(1, keepdims=True)
        malha = {"pos": np.concatenate(pos).astype(np.float32), "nor": np.concatenate(nor).astype(np.float32),
                 "uv": np.concatenate(uv).astype(np.float32), "jun": quatro, "pes": w4.astype(np.float32), "ind": np.concatenate(ind).ravel()}
        return malha, folha, imagem

    def _grade(self, P, N, W, fechado, esp):
        m, n = P.shape[:2]
        V, U = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, n), indexing="ij")
        uv = np.stack([U, V], -1)
        if esp > 0: # a borda vira para dentro: a chapa tem espessura sem dobrar os triângulos
            dentro = P - N * esp
            def aba(A, B, eixo):
                return np.concatenate([B[:1], A, B[-1:]], 0) if eixo == 0 else np.concatenate([B[:, :1], A, B[:, -1:]], 1)
            lado = lambda A, B: aba(A, B, 0) if fechado else aba(aba(A, B, 0), np.concatenate([B[:1], B, B[-1:]], 0), 1)
            P2, N2, W2, uv2 = lado(P, dentro), lado(N, N), lado(W, W), lado(uv, uv)
            P, N, W, uv = P2, N2, W2, uv2
            m, n = P.shape[:2]
        k = np.arange(m * n).reshape(m, n)
        a, b, c, d = k[:-1, :-1].ravel(), k[:-1, 1:].ravel(), k[1:, :-1].ravel(), k[1:, 1:].ravel()
        f = np.concatenate([np.stack([a, b, d], 1), np.stack([a, d, c], 1)])
        p, q = P.reshape(-1, 3), N.reshape(-1, 3)
        geo = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        if (geo * q[f].sum(1)).sum() < 0:
            f = f[:, ::-1]
        f = f[np.linalg.norm(geo, axis=-1) > 1e-10]
        return p, q, uv.reshape(-1, 2), W.reshape(m * n, -1), f

    def _arrumar(self, tam):
        """Prateleiras, da mais alta à mais baixa, na maior escala que couber na folha."""
        ordem = sorted(range(len(tam)), key=lambda i: -tam[i][0])
        baixo, cima = 50.0, 6000.0
        melhor = None
        for _ in range(22):
            e = (baixo + cima) / 2
            x = y = 7
            alto, cabe, lug = 0, True, [None] * len(tam)
            for i in ordem:
                h, w = max(int(tam[i][0] * e), 8), max(int(tam[i][1] * e), 8)
                w = min(w, self.lado - 14)
                if x + w + 7 > self.lado:
                    x, y, alto = 7, y + alto + 13, 0
                if y + h + 7 > self.lado:
                    cabe = False
                    break
                lug[i] = (x, y, w, h)
                x += w + 13
                alto = max(alto, h)
            if cabe:
                baixo, melhor = e, lug
            else:
                cima = e
        return melhor
