"""Superfícies em volta do corpo: tronco, braço, perna, pé, cabeça, saia, ombreira e enfeites.

O lado desenhado é sempre o esquerdo (-X); o direito sai por espelho. Ângulos em graus. Tronco: 0 é a
frente e cresce para a direita do herói. Braço: 0 é em cima e cresce para a frente. Perna: 0 é a frente
e cresce para fora.
"""
import numpy as np

from corpo import C, D, E, preencher
from peca import borrar, suave

TRONCO = ("_C_", "Shoulder")


def grade(linhas, colunas):
    a, b = np.meshgrid(linhas, colunas, indexing="ij")
    return a.astype(float), b.astype(float)


class Molde:
    def __init__(self, corpo):
        c = self.c = corpo
        self.meio = c.meio
        b = c.osso
        self.ombro, self.cotovelo, self.punho = b(E + "UpperArm"), b(E + "LowerArm"), b(E + "Hand")
        self.coxa, self.joelho, self.tornozelo, self.dedos = b(E + "UpperLeg"), b(E + "LowerLeg"), b(E + "Foot"), b(E + "ToeBase")
        self.pescoco, self.cabeca = b(C + "Neck"), b(C + "Head")
        self._tronco()
        self._membros()
        self._pe()

    # --- Tronco ---
    def _tronco(self):
        c = self.c
        tri = c.triangulos("_C_", "Shoulder", "UpperLeg", menos=("Head",))
        self.y0, self.y1 = self.coxa[1] - 0.03, self.ombro[1] - 0.075
        th = np.radians(np.arange(0, 360, 5))
        d = np.stack([np.sin(th), 0 * th, -np.cos(th)], -1)
        ys = np.linspace(self.y0, self.y1, 34)
        self.zc = -0.005
        r1 = np.array([c.raio(np.array([self.meio, y, self.zc]), d, tri, 0.3) for y in ys])
        alto = self.pescoco[1] + 0.012
        rn = np.nan_to_num(c.raio(np.array([self.meio, alto, self.zc]), d, tri, 0.12), nan=0.055)
        fim = np.arctan2(alto - self.y1, np.maximum(rn, 0.03) + 0.012)
        self.fim = fim
        k = np.linspace(0, 1, 26)[1:, None]
        el = k * fim[None]
        d2 = np.stack([np.cos(el) * np.sin(th), np.sin(el), -np.cos(el) * np.cos(th)], -1)
        r2 = c.raio(np.array([self.meio, self.y1, self.zc]), d2, tri, 0.3)
        # Onde o braço sai não há pele de tronco: o buraco se fecha com a curva dos vizinhos.
        lado = np.abs(np.abs(np.degrees(th) - 180) - 90) < 38
        r2[:20][:, lado] = np.where(r2[:20][:, lado] > 0.165, np.nan, r2[:20][:, lado])
        self.r = preencher(np.concatenate([r1, r2]), True, 2)
        largo = self.r.copy() # para chapa rija: passa por cima das curvas em vez de segui-las
        for _ in range(14):
            g = np.pad(largo, ((1, 1), (0, 0)), mode="edge")
            h = np.pad(largo, ((0, 0), (1, 1)), mode="wrap")
            largo = np.maximum(largo, (g[:-2] + g[2:] + h[:, :-2] + h[:, 2:]) / 4)
        self.r_rijo = preencher(largo, True, 6)
        self.linhas = np.concatenate([np.linspace(0, 1, 34), 1 + np.linspace(0, 1, 26)[1:]])

    def ty(self, y):
        """Linha do tronco (0 a 1) na altura `y`."""
        return (y - self.y0) / (self.y1 - self.y0)

    def tronco(self, t, th, folga=0.0, rijo=0.0):
        r = self.r * (1 - rijo) + self.r_rijo * rijo
        i = np.interp(t, self.linhas, np.arange(len(self.linhas)))
        j = (np.asarray(th) % 360) / 5.0
        i0, j0 = np.minimum(i.astype(int), len(r) - 2), j.astype(int) % 72
        fi, fj = i - i0, j - np.floor(j)
        j1 = (j0 + 1) % 72
        v = (r[i0, j0] * (1 - fj) + r[i0, j1] * fj) * (1 - fi) + (r[i0 + 1, j0] * (1 - fj) + r[i0 + 1, j1] * fj) * fi
        v = v + folga
        a = np.radians(th)
        fim = self.fim[j0] * (1 - fj) + self.fim[j1] * fj
        el = np.clip(t - 1, 0, 1) * fim
        y = self.y0 + np.clip(t, None, 1) * (self.y1 - self.y0)
        return np.stack([self.meio + v * np.cos(el) * np.sin(a), y + v * np.sin(el), self.zc - v * np.cos(el) * np.cos(a)], -1)

    def w_coluna(self, P):
        """Pesos da coluna pela altura. A pele dobra num osso só, o do peito, e chapa nenhuma aguenta o
        vinco: aqui a dobra se espalha por um palmo."""
        y = P[..., 1]
        q, e, t, u = (self.c.osso(C + n)[1] for n in ("Hips", "Spine", "Chest", "UpperChest"))
        baixo = suave(e + 0.03, q - 0.03, y)
        cima = suave(t - 0.05, u + 0.07, y)
        meio = (1 - baixo) * (1 - cima)
        divide = suave(e + 0.01, t + 0.03, y)
        w = np.zeros((*P.shape[:2], len(self.c.nomes)))
        for osso, v in (("Hips", baixo), ("Spine", meio * (1 - divide)), ("Chest", meio * divide), ("UpperChest", cima * (1 - baixo))):
            w[..., self.c.indice[C + osso]] = v
        return w

    def w_tronco(self, P):
        k = suave(self.y1, self.y1 + 0.07, P[..., 1])[..., None] # dos ombros para cima, a pele manda
        return self.w_coluna(P) * (1 - k) + self.c.pesos(P, C + "UpperChest", C + "Neck", "Shoulder") * k

    def w_alturas(self, P, *pares):
        """Peso que passa de um osso a outro conforme a altura: [(y, osso), ...] de baixo para cima."""
        ys = [p[0] for p in pares]
        saida = np.zeros((*P.shape[:2], len(self.c.nomes)))
        for k, (_, osso) in enumerate(pares):
            um = np.zeros(len(pares))
            um[k] = 1
            saida[..., self.c.indice[osso]] += np.interp(P[..., 1], ys, um)
        return saida

    # --- Braço e perna ---
    def _membros(self):
        c = self.c
        fi = np.radians(np.arange(0, 360, 10))
        s = np.linspace(-0.1, 2.0, 64)
        self.s_membro = s
        tri = c.triangulos(E + "UpperArm", E + "LowerArm", E + "Hand", E + "Shoulder")
        d = np.stack([0 * fi, np.cos(fi), -np.sin(fi)], -1)
        r = np.array([c.raio(self._eixo(self.ombro, self.cotovelo, self.punho, q), d, tri, 0.09) for q in s])
        self.r_braco = preencher(r, True, 2)
        tri = c.triangulos(E + "UpperLeg", E + "LowerLeg", E + "Foot")
        d = np.stack([-np.sin(fi), 0 * fi, -np.cos(fi)], -1)
        r = np.array([c.raio(self._eixo(self.coxa, self.joelho, self.tornozelo, q), d, tri, 0.13) for q in s])
        self.r_perna = preencher(r, True, 2)

    @staticmethod
    def _eixo(a, b, c, s):
        s = np.asarray(s, float)[..., None]
        return np.where(s < 1, a + (b - a) * s, b + (c - b) * (s - 1))

    def _membro(self, tabela, s, fi, folga, redondo):
        i = np.interp(s, self.s_membro, np.arange(len(self.s_membro)))
        j = (np.asarray(fi) % 360) / 10.0
        i0, j0 = np.minimum(i.astype(int), len(tabela) - 2), j.astype(int) % 36
        a, b, j1 = i - i0, j - np.floor(j), (j0 + 1) % 36
        v = (tabela[i0, j0] * (1 - b) + tabela[i0, j1] * b) * (1 - a) + (tabela[i0 + 1, j0] * (1 - b) + tabela[i0 + 1, j1] * b) * a
        if redondo: # chapa rija: entre a pele e um cilindro com a folga do ponto mais saliente
            cheio = tabela.max(1)
            v = v * (1 - redondo) + redondo * (cheio[i0] * (1 - a) + cheio[i0 + 1] * a)
        return v + folga

    def braco(self, s, fi, folga=0.0, redondo=0.0):
        v, a = self._membro(self.r_braco, s, fi, folga, redondo), np.radians(fi)
        return self._eixo(self.ombro, self.cotovelo, self.punho, s) + np.stack([0 * v, v * np.cos(a), -v * np.sin(a)], -1)

    def perna(self, s, fi, folga=0.0, redondo=0.0):
        v, a = self._membro(self.r_perna, s, fi, folga, redondo), np.radians(fi)
        return self._eixo(self.coxa, self.joelho, self.tornozelo, s) + np.stack([-v * np.sin(a), 0 * v, -v * np.cos(a)], -1)

    def w_braco(self, P):
        return self.c.pesos(P, E + "UpperArm", E + "LowerArm", E + "Hand", E + "Shoulder")

    def w_perna(self, P):
        return self.c.pesos(P, E + "UpperLeg", E + "LowerLeg", E + "Foot", C + "Hips")

    # --- Pé ---
    def _pe(self):
        p = self.c.sapato
        p = p[p[:, 0] < self.meio]
        zs = np.linspace(p[:, 2].min() + 0.003, p[:, 2].max() - 0.003, 15)
        fatias = []
        for z in zs:
            q = p[np.abs(p[:, 2] - z) < 0.014]
            fatias.append((q[:, 0].min(), q[:, 0].max(), q[:, 1].max()))
        f = np.array(fatias)
        for _ in range(2):
            g = np.pad(f, ((1, 1), (0, 0)), mode="edge")
            f = (g[:-2] + 2 * f + g[2:]) / 4
        self.pe_z, self.pe_f = zs, f

    def pe(self, folga=0.006, n=25, bico=0.0, a0=0.0, a1=1.0, k0=-90, k1=270, alto=0.94):
        """Casca do pé, da ponta (0) ao calcanhar (1). `k0` a `k1`: volta da seção; 90 é o peito do pé e -90 a sola."""
        z0, z1 = self.pe_z[0] - folga - bico, self.pe_z[-1] + folga
        v, k = grade(np.linspace(a0, a1, 18), np.linspace(k0, k1, n))
        z = z0 + (z1 - z0) * v
        xa, xb, h = (np.interp(z, self.pe_z, self.pe_f[:, i]) for i in range(3))
        ponta = np.sqrt(np.clip(1 - np.clip(1 - v / 0.22, 0, 1) ** 2, 0.02, 1)) * np.sqrt(np.clip(1 - np.clip((v - 0.86) / 0.14, 0, 1) ** 2, 0.03, 1))
        w = ((xb - xa) / 2 + folga) * ponta
        h = (np.minimum(h, 0.125) * alto + folga) * (0.45 + 0.55 * ponta)
        a = np.radians(k)
        x = (xa + xb) / 2 - w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.7
        y = 0.002 + h * np.clip(np.sin(a), 0, 1) ** 0.85
        P = np.stack([x, y, z], -1)
        if k1 - k0 == 360: # casca inteira: bico e calcanhar se fecham
            P = np.concatenate([np.broadcast_to(P[:1].mean(1, keepdims=True), P[:1].shape), P, np.broadcast_to(P[-1:].mean(1, keepdims=True), P[:1].shape)])
        return P

    def w_pe(self, P):
        t = suave(self.dedos[2] - 0.015, self.dedos[2] + 0.03, P[..., 2])
        w = np.zeros((*P.shape[:2], len(self.c.nomes)))
        w[..., self.c.indice[E + "Foot"]] = t
        w[..., self.c.indice[E + "ToeBase"]] = 1 - t
        return w

    # --- Panos pendurados e chapas soltas ---
    def saia(self, y0, y1, th0, th1, folga, aba, linhas=16, colunas=24, barra=None, segue=0.9):
        """Pano que cai do tronco, de `y0` até `y1`. `aba`: quanto abre embaixo. `barra(th)` sobe a bainha."""
        v, th = grade(np.linspace(0, 1, linhas), np.linspace(th0, th1, colunas))
        fim = y1 + (barra(th) if barra else 0)
        topo = self.tronco(np.full_like(th, max(self.ty(y0), 0)), th, folga, 1.0)
        y = y0 + (fim - y0) * v
        fora = topo - np.array([self.meio, 0, self.zc])
        fora[..., 1] = 0
        raio = np.linalg.norm(fora, axis=-1, keepdims=True)
        # Embaixo a seção fica mais redonda: pano não guarda a forma do quadril.
        cheio = raio.max()
        alvo = raio * (1 - 0.45 * v[..., None]) + 0.45 * v[..., None] * cheio
        # Nunca mais justa que o quadril por baixo dela, com uma folga que cresce.
        quadril = self.tronco(np.clip(self.ty(y), 0, None), th, folga + 0.012 * suave(0, 0.3, v), 0.5) - [self.meio, 0, self.zc]
        alvo = np.maximum(alvo + (aba * v ** 0.85)[..., None], np.hypot(quadril[..., 0], quadril[..., 2])[..., None])
        P = np.array([self.meio, 0, self.zc]) + fora / raio * alvo
        P[..., 1] = y
        return P, self.w_saia(P, segue)

    def w_saia(self, P, segue=0.9):
        w = np.zeros((*P.shape[:2], len(self.c.nomes)))
        x, y, z = P[..., 0] - self.meio, P[..., 1], P[..., 2]
        perna = segue * suave(self.coxa[1] + 0.07, self.coxa[1] - 0.10, y)
        esq = 1 - suave(-0.06, 0.06, x)
        atras = suave(-0.05, 0.05, z)
        baixo = suave(self.joelho[1] + 0.05, self.joelho[1] - 0.10, y) * (0.25 + 0.60 * atras)
        i = self.c.indice
        w[..., i[C + "Hips"]] = 1 - perna
        for lado, q in ((E, esq), (D, 1 - esq)):
            w[..., i[lado + "UpperLeg"]] = perna * q * (1 - baixo)
            w[..., i[lado + "LowerLeg"]] = perna * q * baixo
        return w

    def w_pano(self, P, abaixo_do_joelho=True, atras=None):
        """Pano comprido pende do quadril, nos ossos que atores/panos.gd empurra quando a perna encosta. Preso
        direto na coxa, a perna de trás atravessava o que a da frente puxava. `atras`: 0 ou 1 quando a peça é só da frente ou só de
        trás; sem isso, a costura do lado esticava entre os dois ossos em vez de abrir."""
        w = np.zeros((*P.shape[:2], len(self.c.nomes)))
        x, y, z = P[..., 0] - self.meio, P[..., 1], P[..., 2] - self.zc
        solto = suave(self.coxa[1], self.coxa[1] - 0.13, y)
        dobra = suave(self.joelho[1] + 0.09, self.joelho[1] - 0.09, y) * abaixo_do_joelho
        esq = suave(0.085, -0.085, x)
        if atras is None:
            atras = suave(-0.35, 0.35, z / np.maximum(np.hypot(x, z), 1e-6))
        i = self.c.indice
        w[..., i[C + "Hips"]] = 1 - solto
        for lado, l in ((E, esq), (D, 1 - esq)):
            for parte, q in (("PanoFrente", 1 - atras), ("PanoAtras", atras)):
                w[..., i[lado + parte]] = solto * l * q * (1 - dobra)
                w[..., i[lado + parte + "2"]] = solto * l * q * dobra
        return w

    def anel_braco(self, x0, x1, r0, r1, fi0, fi1, linhas=5, colunas=18, sobe=0.0, perfil=None, oval=1.0):
        """Lâmina em volta do braço: `x0` a `x1` metros para fora do ombro, raios `r0` a `r1`."""
        v, fi = grade(np.linspace(0, 1, linhas), np.linspace(fi0, fi1, colunas))
        r = r0 + (r1 - r0) * (perfil(v) if perfil else v)
        a = np.radians(fi)
        eixo = self._eixo(self.ombro, self.cotovelo, self.punho, (x0 + (x1 - x0) * v) / (self.ombro[0] - self.cotovelo[0]))
        return eixo + np.stack([0 * r, r * np.cos(a) * oval + sobe, -r * np.sin(a)], -1)

    def cabeca_casca(self, el, th, folga=0.0, eixos=(0.108, 0.112, 0.124)):
        """Ponto em volta do crânio: `el` é a altura em graus (90 é o topo) e `th` a volta, 0 na frente."""
        e, a = np.radians(el), np.radians(th)
        x, y, z = eixos
        c = self.centro
        return np.stack([c[0] + (x + folga) * np.cos(e) * np.sin(a), c[1] + (y + folga) * np.sin(e), c[2] - (z + folga) * np.cos(e) * np.cos(a)], -1)

    @property
    def centro(self):
        return self.cabeca + np.array([0, 0.100, -0.006])


def tubo(eixo, raios, lados=8, torce=0.0):
    """Tubo ou cone ao longo de `eixo`; `raios` são pares (largura, grossura)."""
    eixo, raios = np.asarray(eixo, float), np.asarray(raios, float)
    d = np.gradient(eixo, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
    ref = np.array([0, 1, 0]) if abs(d[:, 1]).mean() < 0.8 else np.array([0, 0, 1])
    a = np.cross(d, ref)
    a /= np.linalg.norm(a, axis=1, keepdims=True) + 1e-9
    b = np.cross(a, d)
    k = np.radians(np.linspace(0, 360, lados + 1) + torce)
    return eixo[:, None] + a[:, None] * (np.cos(k)[None, :, None] * raios[:, None, :1]) + b[:, None] * (np.sin(k)[None, :, None] * raios[:, None, 1:])


def curva(*pontos, n=8):
    """Linha macia por três ou mais pontos."""
    p = np.asarray(pontos, float)
    t = np.linspace(0, len(p) - 1, n)
    q = np.pad(p, ((1, 1), (0, 0)), mode="edge")
    q[0], q[-1] = 2 * p[0] - p[1], 2 * p[-1] - p[-2]
    i = np.minimum(t.astype(int), len(p) - 2)
    f = (t - i)[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)


def placa(centro, x, y, meio_x, meio_y, alto, canto=0.3, lados=20):
    """Bloco baixo de quatro cantos macios, de pé sobre o plano `x`, `y`: fivela, medalha, algibeira."""
    x, y = np.asarray(x, float) / np.linalg.norm(x), np.asarray(y, float) / np.linalg.norm(y)
    z = np.cross(x, y)
    a = np.radians(np.linspace(0, 360, lados + 1))
    e = 0.25 + 0.75 * canto
    cx, cy = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e
    return np.array([np.asarray(centro) + np.outer(cx * meio_x * k, x) + np.outer(cy * meio_y * k, y) + h * alto * z
                     for k, h in ((1, 0), (1, 0.7), (0.84, 1), (0.02, 1))])
