"""Os quatro conjuntos. Cada função monta uma peça sobre o molde do corpo; medidas em metros."""
import numpy as np

from corpo import C, D, E
from molde import curva, grade, placa, tubo
from peca import Tinta, suave

OURO, LATAO, ACO, FERRO = "#d9a845", "#c8974a", "#9ba6b4", "#7f8996"
PEITO, OMBRO, BRACO, ANTE, MAO = C + "UpperChest", E + "Shoulder", E + "UpperArm", E + "LowerArm", E + "Hand"
COXA, CANELA, PE, QUADRIL, CABECA = E + "UpperLeg", E + "LowerLeg", E + "Foot", C + "Hips", C + "Head"


def volta(a, b, n):
    return np.linspace(a, b, n)


# --- Camada de baixo: o que aparece nas juntas, colado ao corpo ---
def forro_tronco(p, m, pinta, folga=0.006, manga=0.52):
    t, th = grade(np.concatenate([volta(0, 1, 22), volta(1.06, 2, 14)]), volta(0, 360, 49))
    P = m.tronco(t, th, folga)
    p.chapa(P, m.w_tronco(P), pinta, True, 0.004, 0.55)
    s, fi = grade(volta(-0.1, manga, 9), volta(0, 360, 21))
    P = m.braco(s, fi, folga)
    p.chapa(P, m.w_braco(P), pinta, True, 0.004, 0.7, True)


def forro_bracos(p, m, pinta, folga=0.005, de=0.40):
    s, fi = grade(volta(de, 1.97, 26), volta(0, 360, 21))
    P = m.braco(s, fi, folga)
    p.chapa(P, m.w_braco(P), pinta, True, 0.004, 0.7, True)


def forro_pernas(p, m, pinta, folga=0.005, ate=1.9):
    t, th = grade(volta(0, m.ty(m.c.osso(C + "Spine")[1] + 0.035), 9), volta(0, 360, 49))
    P = m.tronco(t, th, folga)
    p.chapa(P, m.w_tronco(P), pinta, True, 0.004, 0.6)
    s, fi = grade(volta(-0.1, ate, 34), volta(0, 360, 25))
    P = m.perna(s, fi, folga)
    p.chapa(P, m.w_perna(P), pinta, True, 0.004, 0.7, True)


def luva(p, m, pinta, folga=0.0035):
    """A própria mão, um dedo de couro mais larga."""
    c = m.c
    tri = c.triangulos(MAO, *[E + d for d in ("Index", "Middle", "Ring", "Little", "Thumb")])
    usados, novo = np.unique(tri, return_inverse=True)
    f, q = novo.reshape(-1, 3), c.pos[usados]
    n = np.zeros_like(q)
    geo = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], geo)
    _, igual = np.unique(q.round(5), axis=0, return_inverse=True) # costuras de textura repetem o ponto
    soma = np.zeros((igual.max() + 1, 3))
    np.add.at(soma, igual.ravel(), n)
    n = soma[igual.ravel()]
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    p.solta(q + n * folga, n, c.pes[usados], f, pinta)


# --- Peças repetidas ---
def cinto(p, m, y, alto, folga, pinta, th0=0, th1=360, inclina=0.0, pesos=None, rijo=1.0, n=49):
    v, th = grade(volta(0, 1, 4), volta(th0, th1, n))
    t = m.ty(y + alto * v + inclina * np.sin(np.radians(th)))
    P = m.tronco(t, th, folga + 0.002 * np.sin(np.pi * v), rijo)
    p.chapa(P, pesos or m.w_tronco(P), pinta, abs(th1 - th0) == 360, 0.008, 1.0)
    return P


def na_superficie(m, t, th, folga, rijo=1.0):
    """Ponto do tronco e dois eixos da superfície ali, com o produto deles para fora."""
    a = np.array([[t]]), np.array([[th]])
    P = m.tronco(a[0], a[1], folga, rijo)[0, 0]
    x = m.tronco(a[0], a[1] - 3.0, folga, rijo)[0, 0] - m.tronco(a[0], a[1] + 3.0, folga, rijo)[0, 0]
    y = m.tronco(a[0] + 0.03, a[1], folga, rijo)[0, 0] - m.tronco(a[0] - 0.03, a[1], folga, rijo)[0, 0]
    x /= np.linalg.norm(x)
    y -= x * (x @ y)
    return P, x, y / np.linalg.norm(y)


def enfeite(p, centro, x, y, mx, my, alto, pesos, pinta, canto=0.3, espelha=False, escala=1.3):
    P = placa(centro, x, y, mx, my, alto, canto)
    p.chapa(P, pesos, pinta, True, 0.0, escala, espelha, fora=np.asarray(centro) - np.cross(x, y) * 0.05)


def fivela(p, m, y, th, folga, tam=0.026, cor=OURO, pesos=None):
    P, x, c = na_superficie(m, m.ty(y), th, folga)
    enfeite(p, P, x, c, tam, tam * 0.85, 0.009, pesos or {C + "Spine": 1, QUADRIL: 1},
            lambda t: t.aco(cor).sulco(t.lf - 0.014, 0.003, 0.001), 0.25)


def metal_liso(cor, friso=None, largura=0.009):
    def f(t):
        t.aco(cor)
        if friso:
            t.friso(largura, friso)
    return f


def joelheira(p, m, pinta, raio=0.060, folga=0.016, alto=0.11, bico=0.018, ponta=0.35):
    """Concha sobre o joelho, com quina no meio."""
    v, fi = grade(volta(-1, 1, 11), volta(-100, 100, 19))
    s = 1 + v * alto / 2 / np.linalg.norm(m.coxa - m.joelho) * -1
    forma = np.sqrt(np.clip(1 - (np.abs(v) * 0.86) ** 2.4, 0, 1))
    P = m.perna(s, fi * (0.62 + 0.38 * forma), folga * (0.35 + 0.65 * forma), 0.55)
    P[..., 2] -= bico * np.exp(-(fi / 26.0) ** 2) * forma
    P[..., 1] += ponta * 0.05 * np.exp(-(fi / 30.0) ** 2) * v
    p.chapa(P, {COXA: 0.5, CANELA: 0.5}, pinta, False, 0.007, 1.3, True)


def bota(p, m, pinta_pe, pinta_cano, topo=1.30, folga=0.011, bico=0.012, aba=0.0):
    P = m.pe(0.007, bico=bico)
    p.chapa(P, m.w_pe(P), pinta_pe, True, 0.0, 1.0, True)
    s, fi = grade(volta(2.10, topo, 20), volta(0, 360, 25))
    k = suave(1.55, topo, s)
    P = m.perna(s, fi, folga + aba * k, 0.25)
    p.chapa(P, m.w_perna(P), pinta_cano, True, 0.006, 1.0, True)


def sola(t, cor="#2c221c"):
    d = np.minimum(t.u, 1 - t.u) * 360 - 92 # de baixo até um dedo acima do chão
    t.por(t.m(d * 0.0008), cor, 0.002).sulco(d * 0.0008, 0.003)


def pelagem(p, m, pontos, pesos, comprido, claro, escuro, semente=3, cai=0.6, grosso=0.020):
    """Tufos de pelo ao longo de uma linha: cada um é um cone curvo."""
    r = np.random.default_rng(semente)
    eixo = np.array([m.meio, 0, m.zc])
    for k, q in enumerate(pontos):
        fora = q - eixo
        fora[1] = 0
        fora /= np.linalg.norm(fora)
        L = comprido * r.uniform(0.75, 1.2)
        fora = fora + np.cross([0, 1, 0], fora) * r.uniform(-0.35, 0.35)
        baixo = np.array([0, -cai * r.uniform(0.7, 1.3), 0])
        eix = [q - fora * 0.012, q + fora * L * 0.42 + np.array([0, 0.010, 0]), q + fora * L * 0.75 + baixo * L * 0.5, q + (fora * 0.9 + baixo) * L]
        g = grosso * r.uniform(0.85, 1.2)
        w = pesos(q) if callable(pesos) else pesos
        p.chapa(tubo(eix, [(g, g * 0.7), (g * 1.05, g * 0.75), (g * 0.6, g * 0.45), (0.001, 0.001)], 6), w, lambda t: t.pelo(claro, escuro), True, 0.0, 0.8, mesma="pelo")


# ====================== COURO: o batedor ======================
COURO, COURO_E, COURO_C, VERDE, VERDE_E = "#7a4a29", "#4a2c1a", "#9a6538", "#4d6b4c", "#2f4534"


def _camisa(t):
    t.pano(VERDE_E, dobras=0.004)


def _tira(t):
    t.couro(COURO_E).costura(t.l - 0.006).costura(t.lf - 0.006)


def couro_tronco(p, m):
    forro_tronco(p, m, _camisa, 0.008)
    base = m.ty(m.coxa[1] + 0.055)

    def gibao(t):
        t.couro(COURO)
        gomo = ((t.u * 12) % 1 - 0.5) * t.largo / 12
        t.sulco(gomo, 0.003, 0.002).costura(np.abs(gomo) - 0.006, ao_longo=t.l)
        t.friso(0.020, COURO_E, 0.0, 0.003, 0.0).costura(t.borda - 0.015)
        for k in range(7): # ilhós do cordão, dos dois lados da abertura
            y = t.alto * (0.10 + 0.115 * k)
            for lado in (t.c, t.cf):
                r = np.hypot(lado - 0.011, t.l - y)
                t.por(t.m(r - 0.0052), LATAO, 0.003, 1.0).por(t.m(r - 0.0024), "#1a120c")
    v, th = grade(volta(0, 1, 30), volta(6, 354, 61))
    abre = suave(1.0, 1.9, base + (1.90 - base) * v) * 26 # decote
    th = np.where(th < 180, np.maximum(th, abre + 5 * (1 - v)), np.minimum(th, 360 - abre - 5 * (1 - v)))
    P = m.tronco(base + (1.90 - base) * v, th, 0.016, 0.55)
    p.chapa(P, m.w_tronco(P), gibao, False, 0.009)
    # Cordão da abertura
    for k in range(6):
        t0 = 0.10 + 0.115 * k
        for a, b in ((5.5, -5.5), (-5.5, 5.5)):
            q = [m.tronco(np.array([[base + (1.9 - base) * (t0 + d * 0.115)]]), np.array([[g]]), 0.021, 0.55)[0, 0] for d, g in ((0, a), (0.5, 0), (1, b))]
            P = tubo(curva(*q, n=5), [(0.0032, 0.0032)] * 5, 5)
            p.chapa(P, m.w_tronco(P), lambda t: t.couro("#d8bf94"), True, 0.0, 0.5, mesma="cordao")
    # Abas de couro, em duas fileiras desencontradas
    def aba_couro(t):
        t.couro(COURO_C if t.semente % 2 else COURO).friso(0.008, COURO_E, 0, 0.002, 0.0).costura(t.borda - 0.013)
        t.rebites(t.l - 0.030, 0.034, 0.005, LATAO)
    for fila, (queda, folga, giro, quantos) in enumerate(((0.235, 0.018, 0.0, 9), (0.165, 0.028, 20.0, 9))):
        for k in range(quantos):
            c0 = giro + 40.0 * k
            P, w = m.saia(m.coxa[1] + 0.085, m.coxa[1] + 0.085 - queda, c0 - 21, c0 + 21, folga, 0.050, 8, 7,
                          lambda th, c0=c0: 0.055 * (np.abs(th - c0) / 21) ** 1.5)
            p.chapa(P, w, aba_couro, False, 0.007, 0.9, mesma="aba%d" % fila, fora=[m.meio, m.coxa[1], m.zc])
    y = m.c.osso(C + "Spine")[1]
    cinto(p, m, y - 0.045, 0.046, 0.028, lambda t: t.couro(COURO_E).costura(t.l - 0.007).costura(t.lf - 0.007).rebites(t.l - 0.023, 0.045, 0.005, LATAO))
    fivela(p, m, y - 0.022, 0, 0.032, 0.032, LATAO)
    cinto(p, m, y - 0.085, 0.032, 0.036, _tira, inclina=0.030)
    # Algibeiras e faca
    for th, mx, my in ((62, 0.040, 0.044), (98, 0.032, 0.038), (-118, 0.045, 0.040)):
        q, x, c = na_superficie(m, m.ty(y - 0.085), th, 0.040)
        def bolsa(t):
            t.couro(COURO_C).sulco(t.lf - 0.014, 0.004)
        enfeite(p, q, x, c, mx, my, 0.036, {QUADRIL: 1, C + "Spine": 0.3}, bolsa, 0.5)
        enfeite(p, q + np.cross(x, c) * 0.030 + c * my * 0.35, x, c, mx * 0.98, my * 0.62, 0.012, {QUADRIL: 1, C + "Spine": 0.3}, lambda t: t.couro(COURO_E), 0.4)
    # Bandoleira, do ombro esquerdo ao quadril direito, e a volta por trás
    for lado in (0, 1):
        k, lar = grade(volta(0, 1, 26), volta(-1, 1, 4))
        th = -38 + 84 * k if lado == 0 else 218 - 92 * k
        t0 = 1.84 - 1.50 * k ** 0.92
        P = m.tronco(t0 + lar * 0.030, th + lar * (7.5 if lado == 0 else -7.5), 0.031, 0.9)
        p.chapa(P, m.w_tronco(P), lambda t: t.couro(COURO_E).costura(t.c - 0.006, ao_longo=t.l).costura(t.cf - 0.006, ao_longo=t.l).rebites(t.x, 0.05, 0.0055, LATAO, ao_longo=t.l), False, 0.007, mesma="bandoleira")
    q, x, c = na_superficie(m, 1.15, 2, 0.036)
    enfeite(p, q, x + c * 0.8, c - x * 0.8, 0.026, 0.026, 0.010, {PEITO: 1}, lambda t: t.aco(LATAO).sulco(t.lf - 0.008, 0.004, 0.003), 0.3)
    # Ombreiras: a esquerda em três lâminas grossas, a direita menor
    def lamina(t):
        t.couro(COURO_C if t.semente % 2 else COURO).friso(0.011, COURO_E, 0, 0.003, 0.0).costura(t.borda - 0.017).rebites(t.l - 0.030, 0.045, 0.006, LATAO)
    for k, (x0, x1, r0, r1, w) in enumerate(((0.150, 0.215, 0.066, 0.088, 0.92), (0.085, 0.165, 0.070, 0.098, 0.80), (-0.045, 0.100, 0.050, 0.106, 0.55))):
        P = m.anel_braco(x0, x1, r0, r1, -112, 112, 8, 23, 0.010, lambda v: np.sin(v * np.pi / 2) ** 0.8)
        p.chapa(P, {BRACO: w, OMBRO: 1 - w}, lamina, False, 0.009, mesma="lamina%d" % k)
        if k != 1:
            P = P.copy()
            P[..., 0] = 2 * m.meio - P[..., 0]
            centro = np.array([m.meio * 2 - m.ombro[0], m.ombro[1], m.ombro[2]])
            P = centro + (P - centro) * [1, 0.90, 0.90]
            p.chapa(P, {D + "UpperArm": w, D + "Shoulder": 1 - w}, lamina, False, 0.009, mesma="lamina%d" % k)
    # Gola de pelo
    for fila, (t0, L, n, cai) in enumerate(((1.66, 0.085, 26, 0.55), (1.80, 0.080, 24, 0.25))):
        th = volta(0, 360, n + 1)[:-1] + 7 * fila
        th = th[(th > 24) & (th < 336)]
        pts = m.tronco(np.full((1, len(th)), t0), th[None], 0.022, 0.6)[0]
        pelagem(p, m, pts, {PEITO: 0.75, C + "Neck": 0.25}, L, "#e2d2b0", "#7b6444", 5 + fila, cai, 0.022)


def couro_bracos(p, m):
    forro_bracos(p, m, _camisa, 0.007)
    luva(p, m, lambda t: t.couro(COURO_E))

    def bracal(t):
        t.couro(COURO).friso(0.013, COURO_E, 0, 0.003, 0.0).costura(t.borda - 0.019)
        for k in (0.22, 0.5, 0.78):
            d = np.abs(t.l - t.alto * k) - 0.009
            t.por(t.m(d), COURO_E, 0.003, 0.0, 2).costura(np.abs(t.l - t.alto * k) - 0.006)
            r = np.maximum(np.abs(t.x - t.largo * 0.22) - 0.012, np.abs(t.l - t.alto * k) - 0.013)
            t.por(t.m(r), LATAO, 0.004, 1.0, 2).por(t.m(r + 0.007), COURO_E, -0.003)
    s, fi = grade(volta(1.18, 1.93, 14), volta(0, 360, 25))
    P = m.braco(s, fi, 0.012 + 0.014 * suave(1.45, 1.18, s), 0.5)
    p.chapa(P, {ANTE: 1}, bracal, True, 0.008, 1.2, True)
    # Chapa do antebraço: bico de couro cru até o cotovelo
    v, fi = grade(volta(0, 1, 9), volta(-1, 1, 11))
    P = m.braco(1.80 - 0.92 * v, fi * 62 * np.sqrt(np.clip(1 - v ** 2.2 * 0.98, 0, 1)), 0.026 + 0.012 * v, 0.7)
    p.chapa(P, {ANTE: 1}, lambda t: t.couro(COURO_C).friso(0.009, COURO_E, 0, 0.003, 0.0).costura(t.borda - 0.014).rebites(t.x, 0.040, 0.006, LATAO, ao_longo=t.l), False, 0.008, 1.2, True)
    s, fi = grade(volta(0.55, 0.68, 4), volta(0, 360, 21))
    P = m.braco(s, fi, 0.014, 0.5)
    p.chapa(P, {BRACO: 1}, _tira, True, 0.006, 1.0, True)


def couro_pernas(p, m):
    forro_pernas(p, m, lambda t: t.pano("#5b5040", dobras=0.004).sulco(((t.u * 2) % 1 - 0.5) * t.largo / 2, 0.003))

    def cano(t):
        t.couro(COURO).costura(np.abs(t.x) - 0.010, ao_longo=t.l).sulco(t.x, 0.003)
        for k in (0.20, 0.42, 0.64):
            d = np.abs(t.l - t.alto * k + 0.008 * np.sin(t.u * 6.28)) - 0.011
            t.por(t.m(d), COURO_E, 0.0035, 0.0, 2)
            r = np.maximum(np.abs(t.c - t.largo * 0.24) - 0.013, np.abs(t.l - t.alto * k) - 0.015)
            t.por(t.m(r), LATAO, 0.004, 1.0, 2).por(t.m(r + 0.008), COURO_E, -0.003)
    bota(p, m, lambda t: (t.couro(COURO), sola(t), t.costura(t.l - 0.055)), cano, 1.26, 0.012)
    # Dobra do cano, aberta para fora
    s, fi = grade(volta(1.17, 1.40, 8), volta(0, 360, 31))
    P = m.perna(s + 0.03 * np.cos(np.radians(fi)) * (s - 1.17) / 0.23, fi, 0.018 + 0.026 * suave(1.15, 1.40, s), 0.5)
    p.chapa(P, {CANELA: 1}, lambda t: t.couro(COURO_C).friso(0.010, COURO_E, 0, 0.003, 0.0).costura(t.borda - 0.016), True, 0.008, 1.0, True)
    joelheira(p, m, lambda t: t.couro(COURO_C).friso(0.011, COURO_E, 0, 0.003, 0.0).costura(t.borda - 0.017).sulco(t.x, 0.003), folga=0.014, bico=0.010)
    # Guarda da coxa, presa por duas correias
    v, fi = grade(volta(0, 1, 12), volta(-1, 1, 13))
    larg = 68 * (1 - 0.35 * v ** 2)
    P = m.perna(0.20 + 0.52 * v, 42 + fi * larg, 0.018, 0.7)
    p.chapa(P, {COXA: 1}, lambda t: t.couro(COURO).friso(0.011, COURO_E, 0, 0.003, 0.0).costura(t.borda - 0.017).rebites(t.borda - 0.026, 0.05, 0.0055, LATAO, ao_longo=t.c + t.l), False, 0.008, 1.0, True)
    for s0 in (0.34, 0.56):
        s, fi = grade(volta(s0, s0 + 0.065, 3), volta(0, 360, 25))
        P = m.perna(s, fi, 0.011, 0.35)
        p.chapa(P, {COXA: 1}, _tira, True, 0.005, 0.8, True)


def _rosto_aberto(th, testa, nuca, abre=52.0, macio=20.0):
    """Altura em graus da borda de baixo: sobe na testa e desce na nuca."""
    a = np.abs((np.asarray(th) + 180) % 360 - 180)
    return testa + (nuca - testa) * suave(abre, abre + macio, a)


def casca_aberta(m, folga, testa, nuca, abre=52, macio=20, linhas=22, colunas=61, forma=None, eixos=None, topo=90.0):
    v, th = grade(volta(0, 1, linhas), volta(0, 360, colunas))
    el = _rosto_aberto(th, testa, nuca, abre, macio)
    el = el + (topo - el) * v
    P = m.cabeca_casca(el, th, folga, eixos or (0.108, 0.112, 0.124))
    return (forma(P, el, th) if forma else P), th


def capuz_forma(m, bico, tras, alto=0.0):
    """Pano não faz bola: quina no alto e uma ponta que cai para trás."""
    def f(P, el, th):
        c = m.centro
        a = np.radians(th)
        atras = np.clip(-np.cos(a), 0, 1)
        k = suave(15, 75, el)
        P = P.copy()
        P[..., 1] += alto * k + bico * np.exp(-((P[..., 0] - c[0]) / 0.035) ** 2) * k
        P[..., 2] += tras * np.exp(-((el - 48) / 26) ** 2) * atras ** 1.5
        P[..., 1] += tras * 0.25 * np.exp(-((el - 55) / 20) ** 2) * atras ** 2
        P[..., 2] -= 0.022 * np.exp(-(((th + 180) % 360 - 180) / 62.0) ** 2) * suave(90, 30, el) # beira à frente do rosto
        return P
    return f


def gola_de_capuz(p, m, pinta, folga, t0=1.45, sobe=0.045, abre=0.0, colunas=49, pesos=None):
    """O pano que desce do capuz aos ombros."""
    v, th = grade(volta(0, 1, 12), volta(0, 360, colunas))
    baixo = m.tronco(np.full_like(th, t0), th, folga, 0.8)
    alto = m.cabeca_casca(np.full_like(th, -42.0), th, 0.012)
    alto[..., 1] = m.pescoco[1] + sobe + 0.030 * suave(70, 150, np.abs((th + 180) % 360 - 180))
    k = suave(0, 1, v)[..., None]
    P = baixo * (1 - k) + alto * k
    meio = np.array([m.meio, 0, m.zc])
    P[..., [0, 2]] += ((P - meio)[..., [0, 2]]) * (-0.10 * np.sin(np.pi * v))[..., None]
    p.chapa(P, pesos if pesos is not None else m.w_alturas(P, (m.pescoco[1] - 0.02, PEITO), (m.pescoco[1] + 0.05, C + "Neck")), pinta, True, 0.006)


def couro_cabeca(p, m):
    def capuz(t):
        t.couro(COURO)
        t.friso(0.016, COURO_E, 0, 0.003, 0.0, d=t.l).costura(t.l - 0.021)
        t.sulco(t.u * t.largo - t.largo * 0.5, 0.003)
        for lado in (0.25, 0.75):
            t.sulco((t.u - lado) * t.largo, 0.003).costura(np.abs((t.u - lado) * t.largo) - 0.007, ao_longo=t.l)
    P, _ = casca_aberta(m, 0.014, 30, -50, 50, 24, forma=capuz_forma(m, 0.020, 0.030, 0.006), eixos=(0.120, 0.112, 0.124))
    p.chapa(P, {CABECA: 1}, capuz, True, 0.008)
    gola_de_capuz(p, m, lambda t: t.pano(VERDE, dobras=0.007, quantas=7).friso(0.012, "#c9b27a", 0.006, 0.001, 0.0, d=t.l), 0.032, 1.62, 0.055)
    # Testeira de ferro batido
    v, th = grade(volta(0, 1, 6), volta(-58, 58, 25))
    P = m.cabeca_casca(33 + 20 * v + 5 * np.exp(-(th / 14.0) ** 2) * v, th, 0.024)
    P[..., 2] -= 0.022 * np.exp(-(th / 62.0) ** 2) * suave(90, 30, 33 + 20 * v)
    P[..., 1] += 0.010
    def testeira(t):
        t.aco(FERRO).friso(0.006, LATAO).rebites(t.l - t.alto * 0.5, 0.055, 0.0055, LATAO)
        d = np.abs(t.x) * 1.3 + np.abs(t.l - t.alto * 0.52) - 0.014
        t.forma(d, LATAO, 0.003).forma(d + 0.007, "#2f8f86", 0.002, 0.3)
    p.chapa(P, {CABECA: 1}, testeira, False, 0.006, 1.5)
    # Duas penas presas do lado
    for giro, L, cor in ((0.0, 0.25, "#3f8a78"), (0.28, 0.20, "#d9d2bd")):
        base = m.centro + np.array([-0.118, 0.045, -0.020])
        s, k = grade(volta(0, 1, 12), volta(-1, 1, 5))
        larg = 0.024 * np.sin(np.pi * np.clip(s * 0.93 + 0.05, 0, 1)) ** 0.7
        dir_ = np.array([-0.55 - giro * 0.5, 0.66 - giro, 0.62])
        dir_ /= np.linalg.norm(dir_)
        eixo = base + dir_ * (s * L)[..., None] + np.array([0, -0.05, 0.03]) * (s ** 2)[..., None]
        P = eixo + np.array([-0.15, 0.75, -0.62]) * (k * larg)[..., None]
        P[..., 0] -= 0.006 * (1 - k ** 2)
        p.chapa(P, {CABECA: 1}, lambda t, cor=cor: t.pano(cor).sulco(t.x, 0.003, 0.002, "#efe6cc").sulco(((t.l - np.abs(t.x) * 1.2) / 0.016 % 1 - 0.5) * 0.016, 0.0016, 0.001), False, 0.003, 1.3, fora=m.centro)


# ====================== MALHA: a guarda ======================
AZUL, AZUL_E = "#2f5687", "#1d3557"


def _aneis(t):
    t.malha("#a9b3bf")


def _brasao(t, x, y, r):
    """Torre sob um sol: o sinal da fronteira."""
    dx, dy = t.x - x, y - t.l
    torre = np.maximum(np.abs(dx) - r * 0.34, np.abs(dy + r * 0.25) - r * 0.55)
    dente = np.maximum(np.maximum(np.abs(dx) - r * 0.48, np.abs(dy - r * 0.32) - r * 0.16), -np.maximum(np.abs(np.abs(dx) - r * 0.19) - r * 0.07, r * 0.30 - dy))
    porta = np.maximum(np.abs(dx) - r * 0.11, np.abs(dy + r * 0.55) - r * 0.25)
    d = np.maximum(np.minimum(torre, dente), -porta)
    ang = np.arctan2(dx, dy - r * 0.75)
    sol = np.hypot(dx, dy - r * 0.95) - r * (0.20 + 0.10 * np.abs(np.cos(ang * 4)))
    return t.forma(np.minimum(d, sol), OURO, 0.0015, 0.8)


def malha_tronco(p, m):
    forro_tronco(p, m, _aneis, 0.011, 0.60)
    def barra_malha(t):
        _aneis(t)
        t.friso(0.008, LATAO, 0.0, 0.001, 1.0, d=t.lf)
    y = m.c.osso(C + "Spine")[1]
    P, w = m.saia(y - 0.02, m.coxa[1] - 0.190, 0, 360, 0.013, 0.050, 18, 61, lambda th: 0.016 * np.abs(((np.asarray(th) / 15) % 1) * 2 - 1))
    p.chapa(P, w, barra_malha, True, 0.005, 0.8)
    # Tabardo: peito e costas, descendo abaixo da saia
    def tabardo(t):
        t.pano(AZUL, dobras=0.003, quantas=5).friso(0.012, OURO, 0.006, 0.0015, 0.7)
        t.grega(t.borda - 0.026, 0.010, 0.018, OURO, 0.6)
    def frente(t):
        tabardo(t)
        _brasao(t, 0.0, t.alto * 0.56, 0.056)
    for c0, pinta in ((0.0, frente), (180.0, tabardo)):
        v, th = grade(volta(1.90, m.ty(y), 22), volta(-1, 1, 15))
        larg = 34 + 8 * suave(1.0, 1.8, v) - 6 * np.clip(1 - v, 0, 1)
        P = m.tronco(v, c0 + th * larg, 0.021, 0.9)
        p.chapa(P, m.w_tronco(P), pinta, False, 0.005)
        P, w = m.saia(y + 0.005, m.joelho[1] + 0.045, c0 - 28, c0 + 28, 0.023, 0.075, 16, 15, lambda th, c0=c0: 0.050 * (np.abs(th - c0) / 28) ** 1.3)
        p.chapa(P, w, tabardo, False, 0.005, fora=[m.meio, m.coxa[1], m.zc])
    cinto(p, m, y - 0.022, 0.044, 0.033, lambda t: t.couro(COURO_E).costura(t.l - 0.006).costura(t.lf - 0.006).rebites(t.l - 0.022, 0.05, 0.007, OURO))
    fivela(p, m, y, 0, 0.037, 0.034, OURO)
    # Ponta do cinto, pendurada
    P, w = m.saia(y + 0.0, y - 0.20, 9, 16, 0.046, 0.045, 8, 4)
    p.chapa(P, w, lambda t: t.couro(COURO_E).friso(0.006, OURO, 0, 0.002, 1.0, d=t.lf), False, 0.005, fora=[m.meio, m.coxa[1], m.zc])
    # Ombreiras de aço: disco e duas lâminas
    def chapa_aco(t):
        t.aco(ACO).friso(0.008, OURO).rebites(t.lf - 0.020, 0.040, 0.0045, OURO).sulco(t.l - t.alto * 0.45, 0.003)
    for x0, x1, r0, r1, w in ((0.120, 0.185, 0.064, 0.084, 0.90), (0.060, 0.135, 0.066, 0.092, 0.78), (-0.040, 0.078, 0.034, 0.096, 0.52)):
        P = m.anel_braco(x0, x1, r0, r1, -105, 105, 9, 25, 0.010, lambda v: np.sin(v * np.pi / 2) ** 0.7)
        p.chapa(P, {BRACO: w, OMBRO: 1 - w}, chapa_aco, False, 0.007, 1.0, True)
    # Gorjal de aço sobre a malha
    v, th = grade(volta(0, 1, 9), volta(0, 360, 49))
    P = m.tronco(1.62 + 0.38 * v - 0.16 * np.exp(-(((th + 180) % 360 - 180) / 30.0) ** 2) * (1 - v), th, 0.026 - 0.006 * v, 0.7)
    P[..., 1] += 0.028 * v ** 2
    p.chapa(P, {PEITO: 0.85, C + "Neck": 0.15}, lambda t: t.aco(ACO).friso(0.008, OURO, d=t.l).friso(0.008, OURO, d=t.lf).rebites(t.l - 0.020, 0.038, 0.0045, OURO), True, 0.006)


def malha_bracos(p, m):
    forro_bracos(p, m, _aneis, 0.009, 0.36)
    luva(p, m, lambda t: t.couro("#5b3a24"))
    def talas(t):
        t.couro(COURO_E)
        g = ((t.u * 9) % 1 - 0.5) * t.largo / 9
        t.por(t.m(np.abs(g) - t.largo / 9 * 0.36), ACO, 0.004, 1.0, 3)
        for k in (0.12, 0.88):
            t.por(t.m(np.abs(t.l - t.alto * k) - 0.011), COURO, 0.005, 0.0, 2).rebites(t.l - t.alto * k, t.largo / 9, 0.0052, OURO)
        t.friso(0.005, OURO)
    s, fi = grade(volta(1.16, 1.90, 14), volta(0, 360, 31))
    P = m.braco(s, fi, 0.015 + 0.012 * suave(1.4, 1.16, s), 0.5)
    p.chapa(P, {ANTE: 1}, talas, True, 0.007, 1.2, True)
    _cotoveleira(p, m, metal_liso(ACO, OURO), 0.010, 0.0)
    _costas_da_mao(p, m, metal_liso(ACO, OURO, 0.006))


def _cotoveleira(p, m, pinta, folga=0.014, leque=0.05):
    """Concha no cotovelo, voltada para trás e para fora, com um leque opcional."""
    v, fi = grade(volta(-1, 1, 9), volta(-95, 95, 17))
    forma = np.sqrt(np.clip(1 - (np.abs(v) * 0.85) ** 2.5, 0, 1))
    P = m.braco(1 + v * 0.23, -45 + fi * (0.6 + 0.4 * forma), folga * (0.5 + 0.6 * forma), 0.8)
    bico = 0.014 * np.exp(-(fi / 28.0) ** 2) * forma
    P[..., 1] += bico * 0.7
    P[..., 2] += bico * 0.7
    p.chapa(P, {BRACO: 0.5, ANTE: 0.5}, pinta, False, 0.006, 1.3, True)
    if leque:
        a, r = grade(volta(-80, 80, 11), volta(0, 1, 5))
        g = np.radians(a)
        onda = 1 + 0.10 * np.cos(g * 9)
        c = m.cotovelo + np.array([0, 0.046, -0.006])
        raio = 0.020 + leque * r * onda * (0.75 + 0.25 * np.cos(g))
        P = c + np.stack([-np.sin(g) * raio * 1.05, 0.006 + 0.022 * r ** 1.5, np.cos(g) * raio], -1)
        p.chapa(P, {BRACO: 0.5, ANTE: 0.5}, lambda t: t.aco(ACO).sulco(((t.v * 7) % 1 - 0.5) * t.alto / 7, 0.003).friso(0.006, OURO, d=t.cf), False, 0.005, 1.3, True, fora=c - [0, 0.1, 0])


def _costas_da_mao(p, m, pinta, folga=0.011):
    """Placa sobre as costas da mão, até a raiz dos dedos."""
    c = m.c
    fim = c.osso(E + "Middle1")
    tri = c.triangulos(MAO, E + "Index", E + "Middle", E + "Ring", E + "Little")
    v, k = grade(volta(0.02, 1.02, 9), volta(-1, 1, 9))
    q = m.punho + (fim - m.punho) * v[..., None]
    larg = 0.030 + 0.010 * v
    q[..., 2] += k * larg + 0.002
    o = q - [0, 0.10, 0]
    r = c.raio(o, np.broadcast_to([0.0, 1.0, 0.0], o.shape), tri, 0.2)
    r = np.where(np.isnan(r), np.nanmean(r), r)
    P = o + [0, 1.0, 0] * r[..., None]
    liso = P[..., 1].mean(1, keepdims=True) * 0.5 + P[..., 1] * 0.5
    P[..., 1] = np.maximum(liso, P[..., 1]) + folga - 0.010 * np.abs(k) ** 2.5
    p.chapa(P, {MAO: 1}, pinta, False, 0.005, 1.4, True, fora=m.punho - [0, 0.1, 0])
    for nome in ("Index", "Middle", "Ring", "Little"): # falange de cada dedo
        a, b = c.osso(E + nome + "1"), c.osso(E + nome + "2")
        v, fi = grade(volta(-0.05, 0.92, 4), volta(-85, 85, 7))
        g = np.radians(fi)
        R = 0.0135
        P = a + (b - a) * v[..., None] + np.stack([0 * g, R * np.cos(g) * 1.05 + 0.001, -R * np.sin(g)], -1)
        p.chapa(P, {E + nome + "1": 1}, pinta, False, 0.003, 1.0, True, fora=(a + b) / 2, mesma="falange")


def malha_pernas(p, m):
    forro_pernas(p, m, _aneis, 0.009, 1.5)
    bota(p, m, lambda t: (t.couro("#5b3a24"), sola(t)), lambda t: t.couro("#5b3a24").friso(0.012, COURO_E, 0, 0.003, 0.0, d=t.lf).costura(t.lf - 0.017), 1.28, 0.012)
    _greva(p, m, lambda t: t.aco(ACO).friso(0.009, OURO).rebites(t.borda - 0.018, 0.05, 0.0045, OURO, ao_longo=t.l + t.c).sulco(np.abs(t.x) - 0.016, 0.0025), 0.020, 74)
    for s0 in (1.42, 1.72):
        s, fi = grade(volta(s0, s0 + 0.06, 3), volta(0, 360, 21))
        P = m.perna(s, fi, 0.017, 0.3)
        p.chapa(P, {CANELA: 1}, _tira, True, 0.005, 0.8, True)
    joelheira(p, m, lambda t: t.aco(ACO).friso(0.009, OURO).sulco(t.x, 0.003).rebites(t.l - t.alto / 2, 0.07, 0.006, OURO), folga=0.020, bico=0.014)


def _greva(p, m, pinta, folga, abre, quina=0.012, topo=1.16, fim=1.93):
    """Chapa da canela, com quina na frente."""
    v, fi = grade(volta(0, 1, 16), volta(-1, 1, 19))
    P = m.perna(fim + (topo - fim) * v, fi * abre * (0.88 + 0.12 * v), folga, 0.55)
    P[..., 2] -= quina * np.exp(-(fi * abre / 20.0) ** 2)
    P[..., 1] += 0.030 * np.exp(-(fi * 1.6) ** 2) * v ** 4
    p.chapa(P, {CANELA: 1}, pinta, False, 0.007, 1.1, True)


def malha_cabeca(p, m):
    # Elmo cônico com nasal, e a malha que cai dele até os ombros
    def cone(P, el, th):
        c = m.centro
        P = P.copy()
        k = suave(20, 90, el)
        P[..., 1] += 0.050 * k ** 1.6
        return P
    v, th = grade(volta(0, 1, 18), volta(0, 360, 49))
    el = 22 + 68 * v
    P = cone(m.cabeca_casca(el, th, 0.022), el, th)
    def elmo(t):
        t.aco(ACO)
        g = ((t.u * 4 + 0.5) % 1 - 0.5) * t.largo / 4
        t.por(t.m(np.abs(g) - 0.010), OURO, 0.004, 1.0, 2).rebites(g, 0.030, 0.0042, "#f4dc9a", ao_longo=t.l)
        t.sulco(((t.u * 4) % 1 - 0.5) * t.largo / 4, 0.003)
    p.chapa(P, {CABECA: 1}, elmo, True, 0.007, 1.2)
    v, th = grade(volta(0, 1, 5), volta(0, 360, 49))
    P = m.cabeca_casca(16 + 15 * v, th, 0.027 + 0.003 * np.sin(np.pi * v))
    p.chapa(P, {CABECA: 1}, lambda t: t.aco(OURO).sulco(t.l - 0.006, 0.0025).sulco(t.lf - 0.006, 0.0025).grega(t.l - t.alto / 2, 0.015, 0.024, "#7d5a20", 1.0), True, 0.008, 1.3)
    v, k = grade(volta(0, 1, 9), volta(-1, 1, 7)) # nasal
    P = m.cabeca_casca(20 - 36 * v, k * (8.5 - 1.5 * np.sin(np.pi * v)), 0.030)
    P[..., 2] -= 0.006 * (1 - k ** 2) + 0.004 * v
    p.chapa(P, {CABECA: 1}, lambda t: t.aco(ACO).friso(0.004, OURO).sulco(t.x, 0.002), False, 0.006, 1.6, fora=m.centro)
    # Ponta do elmo e crina azul
    topo = m.centro + [0, 0.112 + 0.022 + 0.046, 0]
    P = tubo([topo - [0, 0.012, 0], topo + [0, 0.006, 0], topo + [0, 0.022, 0], topo + [0, 0.060, 0]], [(0.020, 0.020), (0.015, 0.015), (0.009, 0.009), (0.002, 0.002)], 10)
    p.chapa(P, {CABECA: 1}, metal_liso(OURO), True, 0.0, 1.3)
    # Aventail: rosto livre
    v, th = grade(volta(0, 1, 20), volta(50, 310, 47))
    abre = np.abs(th - 180)
    el = 20 - 66 * v
    P = m.cabeca_casca(el, th, 0.018)
    sai = m.tronco(np.full_like(th, 1.70), 180 + (th - 180) * 1.12, 0.036, 0.8)
    k = suave(0.42, 1.0, v)[..., None]
    P = P * (1 - k) + sai * k
    P[..., 2] -= 0.012 * suave(95, 130, abre) * (1 - k[..., 0])
    w = m.w_alturas(P, (m.pescoco[1] - 0.005, PEITO), (m.pescoco[1] + 0.045, C + "Neck"), (m.cabeca[1] + 0.03, CABECA))
    p.chapa(P, w, lambda t: (_aneis(t), t.friso(0.008, LATAO, 0, 0.001)), False, 0.005)


# ====================== PLACAS: o cavaleiro ======================
PRATA, CARMIM, CARMIM_E, FORRO = "#b3bdcb", "#9c2230", "#5f121f", "#30323f"


def _acolchoado(t):
    t.pano(FORRO)
    for s in (-1, 1):
        t.sulco((((t.c + s * t.l) / 0.030) % 1 - 0.5) * 0.030 * 0.7, 0.003, 0.0025)


def _placa(gravura=None, friso=0.010):
    def f(t):
        t.aco(PRATA).friso(friso, OURO, 0, 0.0035).sulco(t.borda - friso - 0.004, 0.0022)
        if gravura:
            gravura(t)
    return f


def _flor(t, x, y, r, cor=OURO):
    """Lis estilizada, gravada no aço, de pé qualquer que seja o sentido das linhas."""
    sobe = np.sign(t.pt[-1, :, 1].mean() - t.pt[0, :, 1].mean())
    dx, dy = np.abs(t.x - x), (t.l - y) * sobe
    meio = np.maximum(dx * 2.6 + np.abs(dy - r * 0.15) * 0.8 - r * 0.62, -r)
    lado = np.maximum(np.abs(np.hypot(dx - r * 0.50, dy + r * 0.02) - r * 0.34) - r * 0.085, -(dy + r * 0.30))
    faixa = np.maximum(dx - r * 0.42, np.abs(dy + r * 0.34) - r * 0.07)
    pe = np.maximum(dx * 1.6 + np.abs(dy + r * 0.60) - r * 0.34, -r)
    return t.forma(np.minimum(np.minimum(meio, lado), np.minimum(faixa, pe)), cor, 0.0022, 1.0)


def placas_tronco(p, m):
    forro_tronco(p, m, _acolchoado, 0.008)
    y = m.c.osso(C + "Spine")[1]
    cintura = m.ty(y + 0.060)
    # Peitoral com quilha, decotado nas cavas
    v, th = grade(volta(0, 1, 30), volta(0, 360, 73))
    a = (th + 180) % 360 - 180
    bico = 0.10 * np.exp(-(a / 30.0) ** 2)
    t0 = cintura - bico + (1.80 - cintura + bico) * v
    P = m.tronco(t0, th, 0.024 + 0.010 * suave(0.25, 0.6, v) * suave(1, 0.7, v), 1.0)
    P[..., 2] -= 0.020 * np.exp(-(a / 15.0) ** 2) * np.sin(np.pi * np.clip(v * 0.92 + 0.10, 0, 1)) ** 0.7
    def peitoral(t):
        t.aco(PRATA)
        ang = (t.u * 360 + 180) % 360 - 180
        d = np.abs(ang) / 360 * t.largo
        asa = t.l - t.alto * 0.20 - 0.62 * d # nervuras que abrem da quilha para os ombros
        for k in range(3):
            t.sulco(np.where(d < 0.15, asa - 0.040 * k, 1), 0.0030, 0.003)
        t.friso(0.013, OURO, 0, 0.0035, d=t.l).friso(0.012, OURO, 0, 0.0035, d=t.lf)
        t.por(t.m(np.maximum(d - 0.0065, -(t.l - 0.012))), OURO, 0.003, 1.0, 2)
        t.x = ang / 360 * t.largo
        _flor(t, 0.0, t.alto * 0.62, 0.058)
        for lado in (-1, 1): # rosetas das costas
            t.por(t.m(np.hypot(t.x - lado * t.largo * 0.40, t.l - t.alto * 0.62) - 0.012), OURO, 0.003, 1.0, 2)
    p.chapa(P, m.w_coluna(P), peitoral, True, 0.009, 1.15)
    # Barriga em três lâminas que correm uma sobre a outra
    for k in range(3):
        y1 = y + 0.072 - 0.034 * k
        v, th = grade(volta(0, 1, 5), volta(0, 360, 61))
        a = (th + 180) % 360 - 180
        P = m.tronco(m.ty(y1 - 0.046 * v - 0.014 * np.exp(-(a / 32.0) ** 2)), th, 0.013 + 0.010 * v + 0.003 * k, 1.0)
        P[..., 2] -= 0.008 * np.exp(-(a / 14.0) ** 2)
        p.chapa(P, m.w_coluna(P), lambda t: t.aco(PRATA).friso(0.006, OURO, d=t.lf), True, 0.006, 0.9)
    # Saiote: duas lâminas e quatro escarcelas
    for k in range(2):
        P, w = m.saia(y - 0.030 - 0.034 * k, y - 0.092 - 0.040 * k, 0, 360, 0.022 + 0.006 * k, 0.018, 5, 61)
        p.chapa(P, m.w_saia(P, 0.35), lambda t: t.aco(PRATA).friso(0.007, OURO, d=t.lf).rebites(t.lf - 0.017, 0.05, 0.0045, OURO), True, 0.007, 0.9)
    def escarcela(t):
        t.aco(PRATA).friso(0.010, OURO, 0, 0.0035).sulco(t.borda - 0.015, 0.0022).sulco(t.x, 0.003)
        _flor(t, 0.0, t.alto * 0.50, 0.034)
    for c0, meia, fim in ((-34.0, 27, 0.175), (-90.0, 25, 0.150), (-146.0, 26, 0.165)):
        P, w = m.saia(y - 0.105, m.coxa[1] - fim, c0 - meia, c0 + meia, 0.036, 0.040, 11, 11, lambda th, c0=c0, meia=meia: 0.060 * (np.abs(th - c0) / meia) ** 1.8)
        fora = np.array([m.meio, 0, m.zc])
        d = P - fora
        d[..., 1] = 0
        u = (np.linspace(-1, 1, 11))[None, :]
        P = P + d / np.linalg.norm(d, axis=-1, keepdims=True) * (0.012 * np.exp(-(u / 0.30) ** 2))[..., None]
        p.chapa(P, {COXA: 0.72, QUADRIL: 0.28}, escarcela, False, 0.008, 1.0, True, fora=[m.meio, m.coxa[1], m.zc])
    cinto(p, m, y - 0.040, 0.034, 0.034, lambda t: t.couro("#3a2018").friso(0.005, OURO, 0, 0.002, 1.0).rebites(t.l - 0.017, 0.045, 0.0055, OURO))
    fivela(p, m, y - 0.023, 0, 0.040, 0.030, OURO)
    # Gorjal alto
    v, th = grade(volta(0, 1, 11), volta(0, 360, 49))
    a = np.abs((th + 180) % 360 - 180)
    P = m.tronco(1.56 + 0.44 * np.minimum(v * 1.6, 1), th, 0.034 - 0.012 * np.minimum(v * 1.6, 1), 0.9)
    k = np.clip(v * 1.6 - 1, 0, None) / 0.6
    P[..., 1] += k * (0.050 + 0.020 * suave(60, 150, a)) + 0.010 * v
    P[..., [0, 2]] += (P - [m.meio, 0, m.zc])[..., [0, 2]] * (0.24 * k ** 1.3)[..., None]
    p.chapa(P, {PEITO: 0.8, C + "Neck": 0.2}, lambda t: t.aco(PRATA).friso(0.009, OURO, d=t.lf).friso(0.010, OURO, d=t.l).sulco(t.l - t.alto * 0.55, 0.003).rebites(t.l - 0.022, 0.040, 0.005, OURO), True, 0.007)
    # Ombreiras grandes, com crista
    def asa(t):
        t.aco(PRATA).friso(0.012, OURO, 0, 0.004).sulco(t.borda - 0.018, 0.0024).sulco(t.x, 0.003)
    lam = ((0.165, 0.235, 0.070, 0.098, 0.95), (0.105, 0.185, 0.076, 0.108, 0.84), (0.045, 0.128, 0.082, 0.118, 0.70))
    for x0, x1, r0, r1, w in lam:
        P = m.anel_braco(x0, x1, r0, r1, -108, 108, 7, 27, 0.012, lambda v: np.sin(v * np.pi / 2) ** 0.8)
        P[..., 1] += 0.012 * np.exp(-(np.linspace(-108, 108, 27)[None] / 18.0) ** 2)
        p.chapa(P, {BRACO: w, OMBRO: 1 - w}, asa, False, 0.009, 1.0, True)
    v, fi = grade(volta(0, 1, 15), volta(-118, 118, 31))
    P = m.anel_braco(-0.062, 0.085, 0.040, 0.134, -118, 118, 15, 31, 0.014, lambda v: np.sin(v * np.pi / 2) ** 0.75)
    P[..., 1] += 0.016 * np.exp(-(fi / 16.0) ** 2) * np.sin(np.pi * v) ** 0.5
    def domo(t):
        asa(t)
        t.por(t.m(np.abs(t.x) - 0.006), OURO, 0.004, 1.0, 2)
        for lado in (-1, 1):
            _flor(t, lado * t.largo * 0.21, t.alto * 0.60, 0.036)
    p.chapa(P, {BRACO: 0.42, OMBRO: 0.58}, domo, False, 0.010, 1.1, True)
    # Capa pela metade, presa nos dois ombros
    capa(p, m, CARMIM, CARMIM_E, m.joelho[1] - 0.02)
    for lado in (-1, 1):
        q = m.tronco(np.array([[1.50]]), np.array([[lado * 47.0]]), 0.046, 1.0)[0, 0]
        n = np.array([lado * 0.55, 0.45, -0.70])
        x = np.cross([0, 1, 0], n)
        enfeite(p, q, x, np.cross(n, x), 0.024, 0.024, 0.014, {PEITO: 1}, lambda t: t.aco(OURO).sulco(t.lf - 0.012, 0.004, 0.003).por(t.m(t.lf - 0.010), "#b3202f", 0.003, 0.4), 1.0)


def capa(p, m, cor, escura, fim, abre=0.10, th0=112, th1=248, pinta=None):
    """Capa nas costas: presa nos ombros, dobras fundas, a barra mais larga que as costas."""
    v, k = grade(volta(0, 1, 30), volta(-1, 1, 41))
    topo = m.tronco(np.full_like(k[:1], 1.62), 180 + k[:1] * 62, 0.050, 1.0)
    ombro_y = m.ombro[1]
    y = topo[..., 1] + (fim - topo[..., 1]) * v
    meia = 0.155 + 0.115 * v ** 0.8
    dobra = np.cos(k * np.pi * 4.5) * (0.006 + 0.026 * v)
    costas = m.tronco(np.full((1, 1), 1.0), np.full((1, 1), 180.0), 0.0, 1.0)[0, 0, 2]
    z = costas + 0.050 + 0.030 * suave(0, 0.35, v) + (0.085 + abre) * v ** 1.3 - 0.050 * k ** 2 * (1 - 0.5 * v) + dobra
    x = m.meio + k * meia
    P = np.stack([x, y, z], -1)
    f = suave(0, 0.16, v)[..., None]
    P = np.broadcast_to(topo, P.shape) * (1 - f) + P * f
    P[..., 1] = y
    q = m.coxa[1]
    alto = suave(q + 0.10, m.y1 + 0.05, P[..., 1])
    w = m.w_pano(P, False) * (1 - alto)[..., None]
    w[..., m.c.indice[PEITO]] = alto
    def pano(t):
        t.pano(cor, dobras=0.0).por(t.m(t.lf - 0.055) * 0.75, escura)
        t.friso(0.010, OURO, 0.010, 0.0015, 0.7).grega(t.lf - 0.040, 0.020, 0.030, OURO, 0.7)
        t.fosco *= 1 - 0.20 * (0.5 + 0.5 * np.cos(t.u * 2 * np.pi * 4.5)) * t.v
    p.chapa(P, w, pinta or pano, False, 0.004, 0.9, fora=[m.meio, q, m.zc])


def placas_bracos(p, m):
    forro_bracos(p, m, _acolchoado, 0.006)
    luva(p, m, lambda t: t.couro("#2f2622"))
    s, fi = grade(volta(0.44, 0.86, 8), volta(0, 360, 25))
    P = m.braco(s, fi, 0.014, 0.6)
    p.chapa(P, {BRACO: 1}, _placa(None, 0.007), True, 0.007, 1.0, True)
    s, fi = grade(volta(1.16, 1.80, 12), volta(0, 360, 25))
    P = m.braco(s, fi, 0.015 + 0.008 * suave(1.45, 1.16, s), 0.6)
    a = (fi + 180) % 360 - 180
    P[..., 1] += 0.008 * np.exp(-(a / 20.0) ** 2)
    p.chapa(P, {ANTE: 1}, _placa(lambda t: t.sulco(np.abs(t.x) - t.largo * 0.18, 0.0025)), True, 0.007, 1.1, True)
    _cotoveleira(p, m, _placa(None, 0.007), 0.020, 0.066)
    # Punho aberto em sino
    s, fi = grade(volta(1.97, 1.56, 10), volta(0, 360, 29))
    a = (fi + 180) % 360 - 180
    k = suave(1.97, 1.56, s)
    P = m.braco(s, fi, 0.011 + 0.030 * k ** 1.4, 0.7)
    P[..., 0] += 0.022 * np.exp(-(a / 40.0) ** 2) * k
    p.chapa(P, {ANTE: 0.75, MAO: 0.25}, _placa(lambda t: t.rebites(t.l - 0.012, 0.03, 0.0045, OURO)), True, 0.007, 1.1, True)
    _costas_da_mao(p, m, _placa(None, 0.005), 0.013)


def placas_pernas(p, m):
    forro_pernas(p, m, _acolchoado, 0.006, 1.6)
    # Coxote
    v, fi = grade(volta(0, 1, 14), volta(-118, 118, 27))
    P = m.perna(0.20 + 0.60 * v, 10 + fi * (1 - 0.10 * v), 0.017, 0.5)
    P[..., 2] -= 0.008 * np.exp(-(fi / 18.0) ** 2)
    p.chapa(P, {COXA: 1}, _placa(lambda t: t.sulco(np.abs(t.x) - 0.030 - 0.03 * t.v, 0.0025)), False, 0.008, 1.0, True)
    # Canela inteira, duas metades
    s, fi = grade(volta(2.06, 1.17, 20), volta(0, 360, 29))
    a = (fi + 180) % 360 - 180
    P = m.perna(s, fi, 0.016, 0.45)
    P[..., 2] -= 0.014 * np.exp(-(a / 18.0) ** 2)
    def greva(t):
        t.aco(PRATA).friso(0.009, OURO, 0, 0.0035, d=t.l).friso(0.010, OURO, 0, 0.0035, d=t.lf)
        t.x = ((t.u + 0.5) % 1 - 0.5) * t.largo
        t.sulco(np.abs(t.x) - 0.022, 0.0025).sulco(np.abs(t.x) - t.largo * 0.26, 0.003)
        _flor(t, 0.0, t.alto * 0.62, 0.030)
    p.chapa(P, {CANELA: 1}, greva, True, 0.007, 1.1, True)
    joelheira(p, m, _placa(lambda t: t.por(t.m(np.abs(t.x) - 0.004), OURO, 0.003, 1.0, 2), 0.009), folga=0.026, alto=0.135, bico=0.026, ponta=0.9)
    # Leque do lado de fora do joelho
    a, r = grade(volta(-95, 95, 13), volta(0, 1, 5))
    g = np.radians(a)
    c = m.joelho + np.array([-0.058, 0.005, -0.010])
    raio = 0.018 + 0.056 * r * (1 + 0.10 * np.cos(g * 7))
    P = c + np.stack([-0.004 - 0.026 * r ** 1.4, np.sin(g) * raio, np.cos(g) * raio * 0.95], -1)
    p.chapa(P, {COXA: 0.5, CANELA: 0.5}, lambda t: t.aco(PRATA).sulco(((t.v * 7) % 1 - 0.5) * t.alto / 7, 0.003).friso(0.007, OURO, d=t.cf), False, 0.006, 1.2, True, fora=c + [0.1, 0, 0])
    # Escarpe: o pé e cinco lâminas
    P = m.pe(0.006, bico=0.018)
    p.chapa(P, m.w_pe(P), lambda t: (t.aco(PRATA), sola(t, "#2a2420")), True, 0.0, 0.9, True)
    for k in range(5):
        a0 = 0.16 + 0.115 * k
        P = m.pe(0.012 + 0.0015 * k, 15, 0.018, a0, a0 + 0.15, 12, 168)
        p.chapa(P, m.w_pe(P), lambda t: t.aco(PRATA).friso(0.005, OURO, d=t.l), False, 0.005, 1.0, True, mesma="escarpe")


def placas_cabeca(p, m):
    """Elmo fechado: fenda em T, asas de aço e crina."""
    def viseira(P, el, th):
        P = P.copy()
        a = (th + 180) % 360 - 180
        frente = np.exp(-(a / 46.0) ** 2)
        P[..., 2] -= (0.034 * np.exp(-((el + 12) / 24.0) ** 2) + 0.010) * np.exp(-(a / 24.0) ** 2) + 0.010 * frente
        P[..., 1] += 0.012 * np.exp(-(a / 200.0) ** 2) * suave(40, 90, el)
        return P
    v, th = grade(volta(0, 1, 40), volta(0, 360, 81))
    el = -56 + 146 * v
    eixos = (0.108, 0.112, 0.124)
    P = viseira(m.cabeca_casca(el, th, 0.026, eixos), el, th)
    fecha = suave(-34, -56, el)[..., None] # o queixo estreita para o pescoço
    meio = m.centro + [0, 0, 0.004]
    P[..., [0, 2]] = (P * (1 - 0.10 * fecha) + meio * 0.10 * fecha)[..., [0, 2]]
    def elmo(t):
        t.aco(PRATA)
        ang = (t.u * 360 + 180) % 360 - 180
        e = -56 + 146 * t.v
        x = ang / 360 * t.largo
        y = (e - 2) / 146 * t.alto
        # A borda da viseira desce da têmpora ao queixo
        borda = np.abs(ang) - 66 + 0.35 * np.clip(-e, 0, 60)
        t.sulco(np.where(e < 30, borda / 360 * t.largo, 1), 0.0035, 0.003)
        t.sulco(np.where(np.abs(ang) < 66, (e - 30) / 146 * t.alto, 1), 0.0035, 0.003)
        # Fenda dos olhos, em asa
        fenda = np.maximum(np.abs(y - np.abs(x) * 0.16) - 0.0075, np.abs(x) - 0.072)
        haste = np.maximum(np.abs(x) - 0.0048, np.maximum(y - 0.002, -(y + 0.060)))
        corte = np.minimum(fenda, haste)
        t.por(t.m(corte - 0.0065), OURO, 0.0040, 1.0, 2).por(t.m(corte), "#07080b", -0.006, 0.0)
        for k in range(4): # respiros
            for lado in (-1, 1):
                r = np.maximum(np.abs(x - lado * (0.030 + 0.012 * k) - 0.25 * lado * (y + 0.05)) - 0.0026, np.abs(y + 0.050) - 0.012)
                t.por(t.m(r), "#0b0c10", -0.003, 0.0)
        t.por(t.m(np.maximum(np.abs(x) - 0.009, -(e - 34))), OURO, 0.004, 1.0, 2)
        t.por(t.m(np.maximum(np.abs(np.abs(ang) - 180) / 360 * t.largo - 0.009, -(e - 0))), OURO, 0.004, 1.0, 2)
        t.friso(0.010, OURO, 0, 0.0035, d=t.l)
        for k in (0, 1):
            t.sulco(np.where(e > 34, np.abs(x) - 0.026 - 0.022 * k, 1), 0.0024)
        t.por(t.m(np.hypot(np.abs(x) - 82 / 360 * t.largo, (e - 8) / 146 * t.alto) - 0.014), OURO, 0.005, 1.0, 2)
    p.chapa(P, {CABECA: 1}, elmo, True, 0.008, 1.6)
    # Colar do elmo, duas lâminas
    for k in range(2):
        v, th = grade(volta(0, 1, 5), volta(0, 360, 41))
        P = m.cabeca_casca(-50 - 12 * v - 9 * k, th, 0.024 + 0.022 * v + 0.006 * k)
        P[..., 1] = m.centro[1] - 0.098 - 0.026 * v - 0.020 * k
        p.chapa(P, {CABECA: 0.55 - 0.25 * k, C + "Neck": 0.45 + 0.25 * k}, lambda t: t.aco(PRATA).friso(0.006, OURO, d=t.lf), True, 0.006, 0.8)
    # Asas: três penas de aço de cada lado
    for k, (L, sobe, larg) in enumerate(((0.215, 0.62, 0.034), (0.175, 0.30, 0.030), (0.130, 0.02, 0.025))):
        s, j = grade(volta(0, 1, 10), volta(-1, 1, 5))
        base = m.centro + np.array([-0.137 - 0.004 * (2 - k), 0.012 + 0.016 * (1 - k), -0.014])
        d = np.array([-0.52, sobe, 0.66])
        d /= np.linalg.norm(d)
        cima = np.array([0.0, 0.66, -sobe]) / np.hypot(0.66, sobe)
        w = larg * (1 - s ** 2.2) * (0.62 + 0.38 * np.sin(np.pi * np.minimum(s * 1.4, 1)))
        P = base + d * (s * L)[..., None] + cima * (j * w + 0.040 * s ** 2)[..., None]
        P[..., 0] -= 0.010 * (1 - j ** 2) * (1 - s)
        p.chapa(P, {CABECA: 1}, lambda t: t.aco(PRATA).friso(0.006, OURO).sulco(t.x, 0.003), False, 0.006, 1.2, True, fora=m.centro)
    # Crista e crina carmim
    topo = m.centro + [0, 0.150, 0.010]
    for k in range(7):
        a = k / 6
        lado = (k % 2 - 0.5) * 0.018
        q = m.centro + [lado, 0.140 - 0.10 * a ** 2, -0.030 + 0.150 * a]
        L = 0.15 + 0.09 * np.sin(np.pi * (0.25 + 0.6 * a))
        d = np.array([lado * 1.5, 0.80 - 0.9 * a, 0.65 + 0.35 * a])
        eixo = curva(q - d * 0.02, q + d * L * 0.45, q + d * L * 0.8 + [0, -0.03, 0.04], q + d * L + [lado, -0.11, 0.07], n=9)
        g = 0.030
        P = tubo(eixo, [(g * np.sin(np.pi * (0.16 + 0.80 * i / 8)) ** 0.8 * 0.72 + 0.001, g * np.sin(np.pi * (0.16 + 0.80 * i / 8)) ** 0.8 + 0.001) for i in range(9)], 8)
        p.chapa(P, {CABECA: 1}, lambda t: t.pelo("#d8404c", "#7a1422"), True, 0.0, 0.9, mesma="crina")


# ====================== MANTO: o arcanista ======================
NOITE, NOITE_E, MARFIM, JADE = "#234a63", "#142c3e", "#ece4d2", "#7be6dc"


def _estrelas(t, d, passo=0.075):
    """Estrelas de quatro pontas bordadas, em fileira na linha `d` = 0."""
    n = max(round(float(np.max(t.c)) / passo), 1)
    s = ((t.u * n) % 1 - 0.5) * t.largo / n
    r = np.sqrt(np.abs(s) + 1e-6) + np.sqrt(np.abs(d) + 1e-6)
    t.por(t.m((r - 0.128) * 0.05), OURO, 0.001, 0.8)
    s2 = ((t.u * n + 0.5) % 1 - 0.5) * t.largo / n
    return t.por(t.m(np.hypot(s2, d) - 0.0035), OURO, 0.001, 0.8)


def _barra(t, d, cor=MARFIM):
    """Barra clara com fio de ouro, a partir da borda `d` = 0."""
    t.por(t.m(d - 0.040), cor, 0.0015, 0.0, 2).por(t.m(np.abs(d - 0.040) - 0.0035), OURO, 0.002, 0.9, 2).por(t.m(d - 0.006), OURO, 0.002, 0.9, 2)
    return _estrelas(t, d - 0.023)


def _gema(t):
    t.por(1.0, JADE, metal=0.9)
    t.cor = t.cor * (0.72 + 0.55 * np.clip(t.lf / max(t.alto, 1e-6), 0, 1))[..., None]


def manto_tronco(p, m):
    def forro(t): # claro só no decote: na cava, com o braço erguido, seria uma faixa branca entre a pala e a manga
        t.pano(MARFIM, dobras=0.003).sulco(((t.u * 16) % 1 - 0.5) * t.largo / 16, 0.003)
        no_braco = t.largo < 0.5
        t.por(1.0 if no_braco else t.m(0.13 - np.minimum(t.c, t.cf)), NOITE)
    forro_tronco(p, m, forro, 0.003)
    y = m.c.osso(C + "Spine")[1]
    def casaco(t):
        t.pano(NOITE, dobras=0.004, quantas=8)
        d = np.minimum(t.c, t.cf)
        t.por(t.m(d - 0.024), MARFIM, 0.0015, 0.0, 2).por(t.m(np.abs(d - 0.024) - 0.003), OURO, 0.002, 0.9, 2).por(t.m(d - 0.005), OURO, 0.002, 0.9, 2)
    v, th = grade(volta(m.ty(y - 0.01), 1.90, 28), volta(0, 1, 57))
    abre = 9 + 20 * suave(1.0, 1.8, v)
    P = m.tronco(v, abre + (360 - 2 * abre) * th, 0.022, 0.7)
    p.chapa(P, m.w_tronco(P), casaco, False, 0.006)
    # Abas compridas: duas na frente, abertas, e a de trás em dois panos
    def aba_longa(t):
        t.pano(NOITE, dobras=0.012, quantas=6)
        _barra(t, t.borda)
        t.fosco *= 1 - 0.10 * t.v
    chao = 0.16 * m.joelho[1] / 0.577 + 0.045
    for c0, c1, fim, n, par in ((13, 88, chao + 0.10, 26, True), (84, 276, chao, 51, False)):
        P, _ = m.saia(y + 0.015, fim, c0, c1, 0.022 + 0.006 * par, 0.185, 24, n, lambda th, c0=c0, c1=c1: 0.05 * np.abs((th - (c0 + c1) / 2) / (c1 - c0) * 2) ** 2)
        v, k = grade(volta(0, 1, 24), volta(0, 1, n))
        d = P - [m.meio, 0, m.zc]
        d[..., 1] = 0
        P = P + d / np.linalg.norm(d, axis=-1, keepdims=True) * (0.016 * v * np.cos(k * np.pi * 2 * (n // 10)))[..., None]
        p.chapa(P, m.w_pano(P, atras=0 if par else 1), aba_longa, False, 0.005, 1.0, par, fora=[m.meio, m.coxa[1], m.zc])
    # Túnica clara por dentro, na frente
    P, _ = m.saia(y, m.joelho[1] - 0.06, -24, 24, 0.014, 0.075, 16, 13, lambda th: 0.06 * (np.abs(th) / 24) ** 1.4)
    def tunica(t):
        t.pano(MARFIM, dobras=0.006, quantas=4).friso(0.006, OURO, 0.010, 0.0015, 0.8)
        for k in range(3):
            r = np.sqrt(np.abs(t.x) + 1e-6) + np.sqrt(np.abs(t.l - t.alto * (0.50 + 0.17 * k)) + 1e-6)
            t.por(t.m((r - 0.17 - 0.02 * k) * 0.05), OURO, 0.001, 0.8)
    p.chapa(P, m.w_pano(P), tunica, False, 0.005, fora=[m.meio, m.coxa[1], m.zc])
    # Faixa e corrente na cintura
    cinto(p, m, y - 0.030, 0.085, 0.030, lambda t: t.pano("#b7862f", dobras=0.0).sulco((((t.l + 0.006 * np.sin(t.u * 25)) / 0.017) % 1 - 0.5) * 0.017, 0.003, 0.002).friso(0.006, OURO, 0, 0.002, 1.0))
    q, x, c = na_superficie(m, m.ty(y + 0.012), 0, 0.036)
    enfeite(p, q, x, c, 0.036, 0.040, 0.012, {C + "Spine": 1}, lambda t: t.aco(OURO).sulco(t.lf - 0.012, 0.004), 1.0)
    enfeite(p, q + np.cross(x, c) * 0.010, x, c, 0.021, 0.025, 0.012, {C + "Spine": 1}, _gema, 1.0)
    for th, L in ((20, 0.27), (30, 0.21)): # pontas da faixa
        P, _ = m.saia(y + 0.0, y - L, th - 5, th + 5, 0.040, 0.060, 10, 5)
        p.chapa(P, m.w_pano(P), lambda t: t.pano("#c8973c", dobras=0.002).friso(0.010, OURO, 0.004, 0.002, 1.0, d=t.lf), False, 0.004, 0.9, fora=[m.meio, m.coxa[1], m.zc])
    _murca(p, m)
    # Gola alta aberta
    v, th = grade(volta(0, 1, 10), volta(34, 326, 45))
    a = np.abs(th - 180)
    P = m.tronco(np.full_like(th, 1.93), th, 0.020, 0.8)
    alto = 0.050 + 0.020 * suave(140, 60, a)
    P[..., 1] += alto * v
    P[..., [0, 2]] += (P - [m.meio, 0, m.zc])[..., [0, 2]] * (0.30 * v ** 1.5)[..., None]
    p.chapa(P, {PEITO: 0.8, C + "Neck": 0.2}, lambda t: t.pano(NOITE).friso(0.016, MARFIM, 0.005, 0.001, 0.0).friso(0.005, OURO, 0, 0.002, 1.0).friso(0.003, OURO, 0.021, 0.001, 1.0), False, 0.006, 1.1)
    q, x, c = na_superficie(m, 1.50, 0, 0.044)
    enfeite(p, q, x + c, c - x, 0.027, 0.027, 0.012, {PEITO: 1}, lambda t: t.aco(OURO).sulco(t.lf - 0.010, 0.004), 0.25)
    enfeite(p, q + np.cross(x, c) * 0.010, x + c, c - x, 0.015, 0.015, 0.010, {PEITO: 1}, _gema, 0.25)


def _murca(p, m):
    """Pala sobre os ombros, em duas camadas da mesma forma, com pontas nos lados."""
    for cor, ate, sobre in ((NOITE_E, 1.0, 0.0), (NOITE, 0.60, 0.016)):
        k, th = grade(volta(0, 1, 15), volta(14, 346, 73))
        v, a = k * ate, np.radians(th)
        lado = np.abs(np.sin(a))
        dentro = m.tronco(np.full_like(th, 1.92), th, 0.026, 0.8)
        # Em cima do braço a pala corre para fora; na frente e atrás, desce.
        borda = m.tronco(np.full_like(th, 1.20), th, 0.060, 1.0)
        ponta = np.stack([m.meio + np.sign(np.sin(a)) * (m.meio - m.ombro[0] + 0.150), np.full_like(th, m.ombro[1] + 0.040), m.zc - 0.100 * np.cos(a)], -1)
        q = (lado ** 2.2)[..., None]
        P = dentro * (1 - v[..., None]) + (borda * (1 - q) + ponta * q) * v[..., None]
        P[..., 1] += np.sin(np.pi * v) * (0.026 + 0.026 * lado ** 2) + sobre
        fora = (P - [m.meio, 0, m.zc])[..., [0, 2]]
        P[..., [0, 2]] += fora * (0.20 * np.sin(np.pi * v) * (1 - lado ** 2) + 0.012 * v * np.cos(a * 12))[..., None]
        P[..., [0, 2]] += fora / np.linalg.norm(fora, axis=-1, keepdims=True) * sobre * np.minimum(k * 3, 1)[..., None]

        def pano(t, cor=cor):
            t.pano(cor, dobras=0.005, quantas=14)
            if cor == NOITE_E:
                _barra(t, t.lf)
            else:
                t.friso(0.006, OURO, 0, 0.002, 0.9, d=t.lf).friso(0.012, MARFIM, 0.006, 0.001, 0.0, d=t.lf).friso(0.003, OURO, 0.018, 0.001, 0.9, d=t.lf)
        p.chapa(P, m.c.pesos(P, C + "UpperChest", "Shoulder", "UpperArm"), pano, False, 0.006, fora=[m.meio, m.ombro[1] - 0.15, m.zc])


def manto_bracos(p, m):
    forro_bracos(p, m, lambda t: t.pano(MARFIM, dobras=0.003).sulco(((t.v * 22) % 1 - 0.5) * t.alto / 22, 0.003).por(t.m(t.v * t.alto - 0.30 * t.alto), NOITE), 0.007)
    luva(p, m, lambda t: t.pano("#1b2b38"))
    # Manga em sino: justa no braço, larga do cotovelo para a mão, mais comprida embaixo
    v, fi = grade(volta(0, 1, 26), volta(0, 360, 37))
    a = np.radians(fi)
    s = 0.36 + (1.66 - 0.36) * v
    P = m.braco(s, fi, 0.013, 0.4)
    k = suave(0.42, 1.0, v)
    embaixo = np.clip(-np.cos(a + np.radians(35)), -0.25, 1)
    eixo = m._eixo(m.ombro, m.cotovelo, m.punho, s)
    d = P - eixo
    P = eixo + d + d / np.linalg.norm(d, axis=-1, keepdims=True) * ((0.030 + 0.105 * np.clip(embaixo, 0, 1)) * k ** 1.2 + 0.010 * k * np.cos(a * 5))[..., None]
    P[..., 0] -= 0.085 * k ** 2 * np.clip(embaixo, 0, 1)
    def manga(t):
        t.pano(NOITE, dobras=0.008, quantas=6)
        _barra(t, t.lf)
    w = m.w_braco(P)
    i = m.c.indice
    mao = [n for n, o in enumerate(m.c.nomes) if o not in (E + "UpperArm", ANTE, OMBRO)]
    w[..., i[ANTE]] += w[..., mao].sum(-1)
    w[..., mao] = 0
    p.chapa(P, w, manga, True, 0.005, 1.0, True)
    # Bracelete de ouro com gema, no punho
    s, fi = grade(volta(1.66, 1.94, 7), volta(0, 360, 25))
    P = m.braco(s, fi, 0.012 + 0.004 * np.cos((s - 1.80) / 0.14 * np.pi), 0.6)
    p.chapa(P, {ANTE: 0.8, MAO: 0.2}, lambda t: t.aco(OURO).sulco(t.l - 0.010, 0.003).sulco(t.lf - 0.010, 0.003).grega(t.l - t.alto / 2, 0.020, 0.026, MARFIM, 0.2), True, 0.006, 1.3, True)
    q = m.braco(np.array([[1.80]]), np.array([[0.0]]), 0.014, 0.6)[0, 0]
    enfeite(p, q, [0, 0, 1], [1, 0, 0], 0.013, 0.017, 0.010, {ANTE: 0.8, MAO: 0.2}, _gema, 1.0, True)


def manto_pernas(p, m):
    forro_pernas(p, m, lambda t: t.pano(NOITE_E, dobras=0.005))
    def cano(t):
        t.pano(MARFIM, dobras=0.004, quantas=5).por(t.m(t.lf - 0.040), NOITE, 0.002, 0.0, 2).friso(0.006, OURO, 0, 0.002, 0.9, d=t.lf).friso(0.004, OURO, 0.040, 0.002, 0.9, d=t.lf)
        t.x = ((t.u + 0.5) % 1 - 0.5) * t.largo
        t.por(t.m(np.abs(t.x) - 0.014), NOITE, 0.001, 0.0).por(t.m(np.abs(np.abs(t.x) - 0.014) - 0.002), OURO, 0.0015, 0.9)
        for k in range(5): # fecho em losangos na frente
            t.forma(np.abs(t.x) * 1.5 + np.abs(t.l - t.alto * (0.14 + 0.15 * k)) - 0.011, OURO, 0.002)
    bota(p, m, lambda t: (t.couro("#e4d9c2"), sola(t, "#3a2b20"), t.por(t.m(t.l - 0.050), NOITE, 0.001).sulco(t.l - 0.050, 0.004, 0.002, OURO)), cano, 1.14, 0.013, 0.012, 0.022)
    # Joia no peito do pé e pontas do cano sobre o joelho
    v, fi = grade(volta(0, 1, 7), volta(-1, 1, 11))
    P = m.perna(1.16 - 0.24 * v, fi * 52 * (1 - v ** 1.5 * 0.96), 0.034 - 0.006 * v, 0.6)
    p.chapa(P, {CANELA: 0.7, COXA: 0.3}, lambda t: (t.pano(NOITE).friso(0.006, OURO, 0, 0.002, 0.9), t.forma(np.abs(t.x) * 1.4 + np.abs(t.l - t.alto * 0.35) - 0.014, JADE, 0.003, 0.9)), False, 0.006, 1.2, True)
    s, fi = grade(volta(0.44, 0.52, 4), volta(0, 360, 25)) # liga
    P = m.perna(s, fi, 0.010, 0.35)
    p.chapa(P, {COXA: 1}, lambda t: t.pano("#b7862f").friso(0.004, OURO, 0, 0.002, 1.0), True, 0.005, 0.8, True)


def manto_cabeca(p, m):
    def capuz(t):
        t.pano(NOITE, dobras=0.006, quantas=5)
        _barra(t, t.l)
        t.sulco((t.u - 0.5) * t.largo, 0.003)
    P, _ = casca_aberta(m, 0.030, 36, -58, 50, 26, 28, 65, capuz_forma(m, 0.030, 0.075, 0.016))
    p.chapa(P, {CABECA: 1}, capuz, True, 0.008, 1.1)
    gola_de_capuz(p, m, lambda t: t.pano(NOITE_E, dobras=0.008, quantas=8).friso(0.006, OURO, 0, 0.002, 0.9, d=t.l), 0.040, 1.66, 0.050)
    # Diadema sob o capuz, com a gema na testa
    v, th = grade(volta(0, 1, 4), volta(-66, 66, 27))
    meio = np.exp(-(th / 12.0) ** 2)
    P = m.cabeca_casca(27 + (6 + 9 * meio) * v - 9 * meio * (1 - v), th, 0.022)
    P[..., 2] -= 0.018 * np.exp(-(th / 62.0) ** 2)
    p.chapa(P, {CABECA: 1}, lambda t: t.aco(OURO).sulco(t.l - t.alto / 2, 0.002), False, 0.005, 1.4, fora=m.centro)
    q = m.cabeca_casca(np.array(29.0), np.array(0.0), 0.026) + [0, 0, -0.018]
    enfeite(p, q, [-1, 0, 0], [0, 0.9, 0.35], 0.013, 0.019, 0.010, {CABECA: 1}, _gema, 0.9)


CONJUNTOS = {c: {l: globals()["%s_%s" % (c, l)] for l in ("cabeca", "tronco", "bracos", "pernas")} for c in ("couro", "malha", "placas", "manto")}
