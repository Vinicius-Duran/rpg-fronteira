"""Pinta as texturas do chão de fora (mundo/terreno/*.png), que se repetem sem emenda.
Uso: python ferramentas/mundo/texturas.py"""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
rng = np.random.default_rng(21)


def ruido(celulas, oitavas=4):
    """Ruído de valor que fecha nas bordas, de 0 a 1."""
    soma, peso, total = np.zeros((N, N)), 1.0, 0.0
    for _ in range(oitavas):
        grade = rng.random((celulas, celulas))
        grade = np.pad(grade, ((0, 1), (0, 1)), mode="wrap")
        p = np.linspace(0, celulas, N, endpoint=False)
        i, f = p.astype(int), p - p.astype(int)
        f = f * f * (3 - 2 * f)
        a = grade[i][:, i] * (1 - f) + grade[i][:, i + 1] * f
        b = grade[i + 1][:, i] * (1 - f) + grade[i + 1][:, i + 1] * f
        soma += peso * (a * (1 - f[:, None]) + b * f[:, None])
        total += peso
        peso *= 0.5
        celulas *= 2
    return soma / total


def degrade(valor, cores):
    v = np.clip(valor, 0, 1) * (len(cores) - 1)
    i = np.minimum(v.astype(int), len(cores) - 2)
    f = (v - i)[..., None]
    c = np.array(cores, float)
    return Image.fromarray((c[i] * (1 - f) + c[i + 1] * f).astype("uint8"))


def repetido(desenhar, x, y, raio):
    """Desenha também do outro lado quando a forma passa da borda."""
    for dx in (-N, 0, N):
        for dy in (-N, 0, N):
            if -raio < x + dx < N + raio and -raio < y + dy < N + raio:
                desenhar(x + dx, y + dy)


def cor(base, variacao):
    k = 1 + rng.uniform(-variacao, variacao)
    return tuple(int(np.clip(c * k, 0, 255)) for c in base)


def grama():
    im = degrade(ruido(6), [(58, 104, 34), (84, 138, 44), (112, 160, 56)])
    d = ImageDraw.Draw(im)
    tons = [(66, 118, 36), (92, 150, 48), (122, 176, 62), (78, 132, 44), (146, 186, 76)]
    for n in range(26000):
        x, y = rng.uniform(0, N, 2)
        ang = rng.normal(-math.pi / 2, 0.55)
        t = rng.uniform(9, 24)
        c = cor(tons[rng.integers(len(tons))], 0.12)
        if n < 9000:
            c = tuple(int(v * 0.72) for v in c)
        def folha(px, py):
            qx, qy = px + math.cos(ang) * t, py + math.sin(ang) * t
            nx, ny = -math.sin(ang) * 1.7, math.cos(ang) * 1.7
            d.polygon([(px - nx, py - ny), (px + nx, py + ny), (qx, qy)], fill=c)
        repetido(folha, x, y, 26)
    return im


def pedrinhas(d, quantas, tons, menor, maior):
    for _ in range(quantas):
        x, y = rng.uniform(0, N, 2)
        r = rng.uniform(menor, maior)
        lados = rng.integers(5, 9)
        angs = np.sort(rng.uniform(0, 2 * math.pi, lados))
        raios = rng.uniform(0.7, 1.1, lados) * r
        c = cor(tons[rng.integers(len(tons))], 0.1)
        escuro, claro = tuple(int(v * 0.55) for v in c), tuple(min(255, int(v * 1.2)) for v in c)
        def pedra(px, py):
            def pts(k, ox, oy):
                return [(px + ox + math.cos(a) * q * k, py + oy + math.sin(a) * q * k * 0.8) for a, q in zip(angs, raios)]
            d.polygon(pts(1.15, r * 0.12, r * 0.22), fill=escuro)
            d.polygon(pts(1.0, 0, 0), fill=c)
            d.polygon(pts(0.6, -r * 0.12, -r * 0.14), fill=claro)
        repetido(pedra, x, y, maior * 1.4)


def terra():
    im = degrade(ruido(5, 5), [(98, 70, 44), (132, 98, 62), (160, 124, 82), (178, 142, 98)])
    d = ImageDraw.Draw(im)
    for _ in range(5000):
        x, y = rng.uniform(0, N, 2)
        t, ang = rng.uniform(6, 26), rng.uniform(-0.5, 0.5)
        c = cor([(116, 84, 54), (150, 114, 74), (172, 136, 94)][rng.integers(3)], 0.08)
        repetido(lambda px, py: d.line([(px, py), (px + math.cos(ang) * t, py + math.sin(ang) * t)], fill=c, width=2), x, y, 30)
    pedrinhas(d, 900, [(150, 132, 108), (128, 112, 94), (176, 158, 130)], 2, 6)
    pedrinhas(d, 60, [(150, 140, 124), (134, 126, 114)], 8, 15)
    return im.filter(ImageFilter.GaussianBlur(0.6))


def mata():
    im = degrade(ruido(6, 5), [(44, 40, 24), (66, 62, 34), (82, 86, 42), (74, 98, 44)])
    d = ImageDraw.Draw(im)
    tons = [(96, 84, 40), (118, 92, 44), (82, 104, 44), (68, 92, 40), (132, 102, 52), (60, 72, 34)]
    for _ in range(7000):
        x, y = rng.uniform(0, N, 2)
        ang, t = rng.uniform(0, 2 * math.pi), rng.uniform(6, 15)
        c = cor(tons[rng.integers(len(tons))], 0.18)
        def folha(px, py):
            ux, uy = math.cos(ang), math.sin(ang)
            largo = t * 0.34
            def p(a, b):
                return (px + ux * a - uy * b, py + uy * a + ux * b)
            d.polygon([p(-t, 1), p(0, largo + 1), p(t, 1), p(0, -largo + 1)], fill=tuple(int(v * 0.5) for v in c))
            d.polygon([p(-t, 0), p(0, largo), p(t, 0), p(0, -largo)], fill=c)
        repetido(folha, x, y, 20)
    return im.filter(ImageFilter.GaussianBlur(0.5))


def rocha():
    """Facetas de luz chapada, como rocha pintada à mão, com frestas escuras."""
    def facetas(k, alonga):
        p = rng.random((k, 2)) * N
        yy, xx = np.mgrid[0:N, 0:N]
        d1, d2, dono = np.full((N, N), 1e9), np.full((N, N), 1e9), np.zeros((N, N), int)
        for i, (px, py) in enumerate(p):
            dx = np.abs(xx - px); dx = np.minimum(dx, N - dx)
            dy = np.abs(yy - py); dy = np.minimum(dy, N - dy)
            dist = np.hypot(dx * alonga, dy)
            perto = dist < d1
            d2 = np.where(perto, d1, np.minimum(d2, dist))
            dono = np.where(perto, i, dono)
            d1 = np.where(perto, dist, d1)
        return rng.random(k)[dono], np.clip((d2 - d1) / 9.0, 0, 1)
    g, fg = facetas(46, 1.7)
    p, fp = facetas(260, 1.4)
    v = 0.42 * g + 0.22 * p + 0.36 * ruido(8, 5)
    v = v * (0.45 + 0.55 * fg) * (0.78 + 0.22 * fp)
    im = degrade(v * 1.25, [(48, 50, 58), (92, 94, 102), (128, 128, 130), (166, 162, 154), (196, 190, 176)])
    return im.filter(ImageFilter.GaussianBlur(0.8))


def palha():
    im = degrade(ruido(5), [(150, 112, 40), (190, 148, 60)])
    d = ImageDraw.Draw(im)
    for _ in range(9000):
        x, y = rng.uniform(0, N, 2)
        t, ang = rng.uniform(30, 90), rng.normal(0, 0.35)
        c = cor([(214, 176, 84), (176, 132, 52), (232, 200, 112), (136, 98, 38)][rng.integers(4)], 0.1)
        repetido(lambda px, py: d.line([(px, py), (px + math.cos(ang) * t, py + math.sin(ang) * t)], fill=c, width=3), x, y, 95)
    return im


for nome, funcao in {"palha": palha, "grama": grama, "terra": terra, "mata": mata, "rocha": rocha}.items():
    funcao().save(f"mundo/terreno/{nome}.png")
canais = [ruido(c, 5) for c in (4, 9)]
canais = [(c - c.min()) / (c.max() - c.min()) for c in canais]
Image.fromarray((np.dstack([*canais, ruido(32, 3)]) * 255).astype("uint8")).resize((512, 512)).save("mundo/terreno/ruido.png")
