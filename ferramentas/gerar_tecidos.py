"""Desenha tapetes, estandarte, mapa, vitral e mostrador em modelos/cidade/*.png, para o interior das casas.
Uso: python ferramentas/gerar_tecidos.py   Precisa de Pillow e numpy. Os nomes são usados em dados/firstia.json como "papel/<nome>"."""
import math, os, random
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

S = 2  # desenha maior e reduz, para a borda do traço ficar lisa
OURO, CREME, TINTA = (214, 166, 74), (232, 214, 176), (58, 38, 26)
TAPETES = {
    "vermelho": ((128, 30, 32), (74, 18, 26), (208, 152, 66), (36, 52, 84)),
    "azul": ((34, 58, 104), (20, 32, 62), (210, 170, 92), (142, 44, 40)),
    "verde": ((52, 88, 60), (28, 50, 38), (222, 198, 140), (156, 88, 40)),
    "ocre": ((178, 120, 52), (104, 58, 32), (238, 218, 172), (60, 84, 88)),
}


def ruido(w, h, celula, rng):
    grade = rng.random((h // celula + 2, w // celula + 2)) * 255
    return np.asarray(Image.fromarray(grade.astype("uint8")).resize((w, h), Image.BICUBIC), float) / 255 - 0.5


def tecer(img, rng, fio=3, forca=20):
    """Trama: fios alternados, desbotado e sujeira de uso."""
    w, h = img.size
    a = np.asarray(img.convert("RGBA"), float).copy()
    y, x = np.mgrid[0:h, 0:w]
    trama = (((x // fio) + (y // fio)) % 2 - 0.5) * forca + ruido(w, h, 2, rng) * forca
    a[..., :3] += (trama + ruido(w, h, 90, rng) * 34 + ruido(w, h, 24, rng) * 12)[..., None]
    return Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA")


def losango(d, x, y, rx, ry, cor):
    d.polygon([(x - rx, y), (x, y - ry), (x + rx, y), (x, y + ry)], fill=cor)


def flor(d, x, y, r, cor, miolo):
    for k in range(8):
        a = k * math.pi / 4
        losango(d, x + math.cos(a) * r * .58, y + math.sin(a) * r * .58, r * .3, r * .3, cor)
    d.ellipse([x - r * .26, y - r * .26, x + r * .26, y + r * .26], fill=miolo)


def tapete(nome, w, h, cores, semente):
    fundo, escuro, claro, outro = cores
    W, H, franja = w * S, h * S, int(w * .022) * S
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    random.seed(semente)
    for y in range(0, H, 5 * S):
        for x0, x1 in ((0, franja), (W - franja, W)):
            d.line([(x0, y + random.randint(-2, 2)), (x1, y)], fill=CREME + (255,), width=3 * S)
    d.rectangle([franja, 0, W - franja, H], fill=escuro)
    passo = min(W, H) * .034
    for i, cor in enumerate((escuro, claro, outro, outro, outro, claro, escuro)):
        m = i * passo * .8
        d.rectangle([franja + m, m, W - franja - m, H - m], fill=cor)
    m = passo * 7 * .8
    d.rectangle([franja + m, m, W - franja - m, H - m], fill=fundo)
    # barra: losangos e flores na faixa larga
    b = passo * 3.2
    for n, (ax, ay, bx, by) in ((int((W - 2 * b) / (passo * 2.4)), (franja + b, b, W - franja - b, b)), (int((W - 2 * b) / (passo * 2.4)), (franja + b, H - b, W - franja - b, H - b)),
                                (int((H - 2 * b) / (passo * 2.4)), (franja + b, b, franja + b, H - b)), (int((H - 2 * b) / (passo * 2.4)), (W - franja - b, b, W - franja - b, H - b))):
        for i in range(n + 1):
            x, y = ax + (bx - ax) * i / n, ay + (by - ay) * i / n
            losango(d, x, y, passo * .8, passo * .8, claro if i % 2 else fundo)
            losango(d, x, y, passo * .35, passo * .35, escuro)
    # campo: medalhões encadeados e flores miúdas
    campo = [franja + m, m, W - franja - m, H - m]
    lado = min(campo[2] - campo[0], campo[3] - campo[1])
    for gx in np.arange(campo[0] + lado * .12, campo[2] - lado * .05, lado * .155):
        for gy in np.arange(campo[1] + lado * .12, campo[3] - lado * .05, lado * .155):
            flor(d, gx, gy, lado * .034, claro, outro)
    deitado = W > H
    n = max(1, round((W if deitado else H) / lado - .6))
    for i in range(n):
        t = (i + .5) / n
        x = campo[0] + (campo[2] - campo[0]) * (t if deitado else .5)
        y = campo[1] + (campo[3] - campo[1]) * (.5 if deitado else t)
        for r, cor in ((.44, escuro), (.41, claro), (.375, outro), (.30, escuro), (.275, fundo)):
            losango(d, x, y, lado * r * (1.25 if deitado and n == 1 else 1), lado * r, cor)
        flor(d, x, y, lado * .16, claro, outro)
        flor(d, x, y, lado * .08, escuro, claro)
    img = img.resize((w, h), Image.LANCZOS)
    tecer(img, np.random.default_rng(semente)).save(f"modelos/cidade/{nome}.png")


def lobo(d, cx, cy, r, cor, olho):
    P = lambda pts: [(cx + x * r, cy + y * r) for x, y in pts]
    metade = [(0, -.34), (.2, -.5), (.34, -.62), (.52, -1.0), (.66, -.5), (.7, -.2), (.95, .1), (.7, .12), (.78, .36), (.5, .34), (.42, .56), (.2, .74), (.12, .96), (0, 1.02)]
    d.polygon(P(metade + [(-x, y) for x, y in reversed(metade)]), fill=cor)
    for s in (-1, 1):
        d.polygon(P([(s * .16, .02), (s * .46, -.16), (s * .4, .06), (s * .24, .12)]), fill=olho)
        d.polygon(P([(s * .44, -.56), (s * .52, -.82), (s * .58, -.48)]), fill=olho)
    d.polygon(P([(-.12, .66), (.12, .66), (.05, .8), (-.05, .8)]), fill=olho)
    d.line(P([(0, .14), (0, .6)]), fill=olho, width=max(2, int(r * .03)))


def lanca(d, x0, y0, x1, y1, g, cor):
    d.line([(x0, y0), (x1, y1)], fill=cor, width=int(g))
    a = math.atan2(y1 - y0, x1 - x0)
    p = lambda t, n: (x1 + math.cos(a) * t + math.cos(a + math.pi / 2) * n, y1 + math.sin(a) * t + math.sin(a + math.pi / 2) * n)
    d.polygon([p(-g, -g * 2), p(g * 3, -g * 1.8), p(g * 9, 0), p(g * 3, g * 1.8), p(-g, g * 2)], fill=cor)


def estandarte(nome, fundo, escuro, semente, w=460, h=1000):
    W, H = w * S, h * S
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    corte = lambda m: [(m, m * .4), (W - m, m * .4), (W - m, H * .84 - m * .2), (W / 2, H - m * 1.5), (m, H * .84 - m * .2)]
    for m, cor in ((0, OURO), (12, escuro), (34, OURO), (42, fundo)):
        d.polygon(corte(m * S), fill=cor)
    for k in range(7):
        losango(d, W * (k + .5) / 7, H * .055, 14 * S, 14 * S, OURO)
    d.line([(44 * S, H * .09), (W - 44 * S, H * .09)], fill=OURO, width=5 * S)
    cx, cy, r = W / 2, H * .41, W * .3
    for s in (-1, 1):
        lanca(d, cx - s * r * 1.15, cy + r * 1.5, cx + s * r * .95, cy - r * 1.15, 9 * S, OURO)
    d.ellipse([cx - r * 1.08, cy - r * 1.08, cx + r * 1.08, cy + r * 1.08], fill=OURO)
    d.ellipse([cx - r * .98, cy - r * .98, cx + r * .98, cy + r * .98], fill=escuro)
    lobo(d, cx, cy - r * .04, r * .74, CREME, escuro)
    for k in range(3):
        losango(d, cx + (k - 1) * W * .2, H * (.73 + .035 * (k == 1)), 20 * S, 30 * S, OURO)
    img = img.resize((w, h), Image.LANCZOS)
    # dobras do pano caindo
    a = np.asarray(img, float).copy()
    x = np.linspace(0, 1, w)[None, :] + np.linspace(0, .03, h)[:, None]
    a[..., :3] *= (1 + .13 * np.sin(x * 21) + .06 * np.sin(x * 47 + 1))[..., None]
    tecer(Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA"), np.random.default_rng(semente), 2, 12).save(f"modelos/cidade/{nome}.png")


def pergaminho(w, h, rng):
    manchas = ruido(w, h, 130, rng) * 34 + ruido(w, h, 30, rng) * 14 + ruido(w, h, 3, rng) * 10
    y, x = np.mgrid[0:h, 0:w]
    borda = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)).astype(float)
    cor = np.array([230, 196, 138])[None, None] + (manchas - np.exp(-borda / 30) * 70)[..., None] * np.array([.9, 1, 1.15])
    alfa = borda > 4 + (ruido(w, h, 22, rng) + .5) * 9
    return Image.fromarray(np.dstack([cor.clip(0, 255), alfa * 255]).astype("uint8"), "RGBA")


def mapa(w=1000, h=660):
    """A fronteira como a guilda a desenhou: cidade murada ao norte, mata ao sul e o que ninguém explorou."""
    rng = np.random.default_rng(9)
    random.seed(9)
    img = pergaminho(w, h, rng)
    t = Image.new("RGBA", (w * S, h * S), TINTA + (0,))
    d = ImageDraw.Draw(t)
    q = lambda x, y: (x * w * S, y * h * S)
    costa = [q(.04 + .92 * k / 40, .09 + .03 * math.sin(k * .9) + .02 * math.sin(k * 2.3)) for k in range(41)]
    d.line(costa, fill=TINTA, width=5 * S)
    for k in range(3):
        d.line([(x, y - (12 + 11 * k) * S) for x, y in costa[2 + k * 3:-2 - k * 4]], fill=TINTA + (150 - 40 * k,), width=2 * S)
    for i in range(70):  # mata
        x, y = random.uniform(.16, .84), random.uniform(.55, .9)
        if abs(x - .5 - .05 * math.sin(y * 20)) < .035:
            continue
        cx, cy = q(x, y)
        r = random.uniform(9, 15) * S
        d.line([(cx, cy), (cx, cy + r * 1.1)], fill=TINTA, width=2 * S)
        d.polygon([(cx - r * .7, cy + r * .3), (cx, cy - r * 1.5), (cx + r * .7, cy + r * .3)], outline=TINTA, width=2 * S, fill=(86, 104, 62, 120))
    for i in range(9):  # serra
        cx, cy = q(random.uniform(.06, .3), .2 + .035 * i)
        r = random.uniform(22, 38) * S
        d.line([(cx - r, cy + r * .6), (cx, cy - r * .6), (cx + r, cy + r * .6)], fill=TINTA, width=4 * S)
        d.line([(cx, cy - r * .6), (cx + r * .2, cy), (cx + r * .05, cy + r * .3)], fill=TINTA, width=2 * S)
    cx, cy = q(.5, .29)
    d.rectangle([cx - 44 * S, cy - 26 * S, cx + 44 * S, cy + 26 * S], outline=TINTA, width=5 * S)
    for x in (-44, -15, 15, 44):
        d.rectangle([cx + (x - 9) * S, cy - 40 * S, cx + (x + 9) * S, cy - 8 * S], fill=TINTA)
    caminho = [q(.5 + .05 * math.sin(k * .5) * (k / 20), .34 + .027 * k) for k in range(21)]
    for a, b in zip(caminho[::2], caminho[1::2]):
        d.line([a, b], fill=(140, 34, 26), width=6 * S)
    x, y = q(.47, .93)
    d.line([(x - 16 * S, y - 16 * S), (x + 16 * S, y + 16 * S)], fill=(140, 34, 26), width=8 * S)
    d.line([(x + 16 * S, y - 16 * S), (x - 16 * S, y + 16 * S)], fill=(140, 34, 26), width=8 * S)
    lobo(d, *q(.78, .44), 42 * S, TINTA, (230, 196, 138))
    bx, by = q(.89, .22)  # rosa dos ventos
    for k in range(8):
        a, r = k * math.pi / 4, (46 if k % 2 == 0 else 26) * S
        d.polygon([(bx + math.cos(a) * r, by + math.sin(a) * r), (bx + math.cos(a + .5) * 9 * S, by + math.sin(a + .5) * 9 * S), (bx, by), (bx + math.cos(a - .5) * 9 * S, by + math.sin(a - .5) * 9 * S)], fill=TINTA)
    t = t.resize((w, h), Image.LANCZOS)
    img.paste(t.convert("RGB"), mask=ImageChops.multiply(t.getchannel("A"), img.getchannel("A")).point(lambda v: int(v * .88)))
    img.save("modelos/cidade/mapa_guilda.png")


def relogio(r=256):
    R = r * S
    img = Image.new("RGBA", (2 * R, 2 * R), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for f, cor in ((1, (92, 62, 26)), (.96, OURO), (.88, (92, 62, 26)), (.86, CREME), (.6, (206, 184, 140)), (.58, CREME)):
        d.ellipse([R - R * f, R - R * f, R + R * f, R + R * f], fill=cor)
    for k in range(60):
        a, grande = k * math.pi / 30, k % 5 == 0
        p = lambda f: (R + math.cos(a) * R * f, R + math.sin(a) * R * f)
        d.line([p(.64 if grande else .78), p(.83)], fill=TINTA, width=(14 if grande else 4) * S // 2)
    for a, f, g in ((-2.3, .5, 16), (-.55, .76, 9)):
        d.line([(R - math.cos(a) * R * .12, R - math.sin(a) * R * .12), (R + math.cos(a) * R * f, R + math.sin(a) * R * f)], fill=(30, 26, 34), width=g * S // 2)
    d.ellipse([R * .94, R * .94, R * 1.06, R * 1.06], fill=OURO)
    img.resize((2 * r, 2 * r), Image.LANCZOS).save("modelos/cidade/mostrador.png")


def vitral(w=560, h=840):
    """Sol nascendo atrás dos montes, em cacos: a Alvorada que dá nome à capela."""
    W, H = w * S, h * S
    rng = np.random.default_rng(4)
    random.seed(4)
    img = Image.new("RGBA", (W, H), (22, 18, 24, 255))
    d = ImageDraw.Draw(img)
    cx, cy, chumbo = W / 2, H * .56, (22, 18, 24)
    cacos = [(250, 176, 66), (244, 128, 54), (226, 84, 60), (190, 60, 84), (110, 56, 120), (56, 62, 138), (34, 84, 150)]
    raios, aneis = 20, [0.17, .30, .44, .6, .78, .98, 1.3]
    for j in reversed(range(len(aneis))):
        for k in range(raios):
            a0, a1 = -math.pi + k * 2 * math.pi / raios, -math.pi + (k + 1) * 2 * math.pi / raios
            cor = tuple(int(min(255, c * random.uniform(.78, 1.18))) for c in cacos[j])
            pts = [(cx, cy)] + [(cx + math.cos(a) * W * aneis[j], cy + math.sin(a) * W * aneis[j]) for a in np.linspace(a0, a1, 5)]
            d.polygon(pts, fill=cor, outline=chumbo, width=7 * S // 2)
    d.ellipse([cx - W * .15, cy - W * .15, cx + W * .15, cy + W * .15], fill=(255, 236, 168), outline=chumbo, width=5 * S)
    for base, cor in ((.62, (62, 110, 96)), (.72, (38, 84, 74)), (.83, (24, 58, 62))):
        crista = [(W * k / 6, H * (base + random.uniform(-.045, .045))) for k in range(7)]
        for a, b in zip(crista, crista[1:]):
            d.polygon([a, b, (b[0], H), (a[0], H)], fill=tuple(int(c * random.uniform(.8, 1.25)) for c in cor), outline=chumbo, width=4 * S)
    molde = Image.new("L", (W, H), 0)
    m = ImageDraw.Draw(molde)
    m.pieslice([0, 0, W, W], 180, 360, fill=255)
    m.rectangle([0, W / 2, W, H], fill=255)
    dentro = molde.filter(ImageFilter.MinFilter(2 * 9 * S + 1 if 2 * 9 * S + 1 < 40 else 37))
    img = Image.composite(img, Image.new("RGBA", (W, H), (46, 30, 20, 255)), dentro)
    img.putalpha(molde)
    a = np.asarray(img.resize((w, h), Image.LANCZOS), float).copy()
    a[..., :3] *= (1 + ruido(w, h, 9, rng) * .22 + ruido(w, h, 60, rng) * .25)[..., None]
    Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA").save("modelos/cidade/vitral.png")


def quadro(nome, ceu, chao, semente, w=480, h=360):
    """Paisagem pintada, já com a moldura."""
    random.seed(semente)
    W, H = w * S, h * S
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(*ceu)) + (255,))
    d.ellipse([W * .62, H * .2, W * .74, H * .36], fill=(255, 238, 190))
    for k, cor in enumerate(chao):
        fase, y0 = random.uniform(0, 6), .5 + .13 * k
        pts = [(W * i / 40, H * (y0 + .05 * math.sin(i * .28 + fase) + .02 * math.sin(i * .9 + fase))) for i in range(41)]
        d.polygon(pts + [(W, H), (0, H)], fill=cor)
        for i in range(0, 41, 3):
            x, y = pts[i]
            r = W * .016 * (k + 1)
            d.polygon([(x - r * .6, y + r * .4), (x, y - r * 2), (x + r * .6, y + r * .4)], fill=tuple(int(c * .7) for c in cor))
    img = img.resize((w, h), Image.LANCZOS)
    a = np.asarray(img, float).copy()
    a[..., :3] += (ruido(w, h, 8, np.random.default_rng(semente)) * 36)[..., None]
    img = Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBA")
    d = ImageDraw.Draw(img)
    for i in range(26):
        f = abs(i - 11) / 15
        d.rectangle([i, i, w - 1 - i, h - 1 - i], outline=tuple(int(c * (1 - .55 * f)) for c in (196, 146, 62)))
    img.save(f"modelos/cidade/{nome}.png")


def ladrilho(lado, cx, cy, rng):
    """Ruído de -0,5 a 0,5 que se repete sem emenda, com células de cx por cy pontos."""
    g = rng.random((lado // cy, lado // cx))
    return np.asarray(Image.fromarray((np.tile(g, (3, 3)) * 255).astype("uint8")).resize((lado * 3, lado * 3), Image.BICUBIC), float)[lado:2 * lado, lado:2 * lado] / 255 - .5


def grao(nome, a):
    """Cinza claro que multiplica a cor lisa de Pecas.LISAS."""
    Image.fromarray(((.86 + a) * 255).clip(0, 255).astype("uint8")).convert("RGB").save(f"modelos/cidade/{nome}.png")


def graos(n=256):
    rng = np.random.default_rng(5)
    y, x = np.mgrid[0:n, 0:n]
    ondas = np.sin((x + 9 * np.sin(y * 2 * math.pi / n) + 26 * ladrilho(n, 32, 128, rng)) * 2 * math.pi * 7 / n)
    grao("grao_madeira", .10 * ondas + .30 * ladrilho(n, 4, 64, rng) + .16 * ladrilho(n, 32, 128, rng))
    grao("grao_pano", .13 * (((x // 2) + (y // 2)) % 2 - .5) + .10 * ladrilho(n, 4, 32, rng) + .10 * ladrilho(n, 32, 4, rng) + .20 * ladrilho(n, 64, 64, rng))
    grao("grao_couro", .34 * ladrilho(n, 64, 64, rng) + .22 * ladrilho(n, 16, 16, rng) + .10 * ladrilho(n, 4, 4, rng))


def pele(nome, claro, escuro, semente, w=640, h=760):
    """Couro de boi aberto: pescoço em cima, quatro patas e a raiz do rabo."""
    rng = np.random.default_rng(semente)
    meia = [(0, .03), (.10, .03), (.13, .10), (.12, .17), (.30, .15), (.42, .07), (.49, .10), (.46, .20), (.35, .29), (.32, .42), (.33, .56), (.37, .66),
            (.48, .76), (.47, .86), (.40, .87), (.29, .78), (.17, .85), (.05, .87), (.03, .97), (0, .97)]
    pts = [(.5 + x, y) for x, y in meia] + [(.5 - x * .97, y + .01) for x, y in meia[::-1]]
    lisa = []  # cantos arredondados (Chaikin)
    for _ in range(3):
        lisa = []
        for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
            lisa += [(ax * .75 + bx * .25, ay * .75 + by * .25), (ax * .25 + bx * .75, ay * .25 + by * .75)]
        pts = lisa
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon([(x * w + rng.uniform(-3, 3), y * h + rng.uniform(-3, 3)) for x, y in lisa], fill=255)
    perto = np.asarray(m.filter(ImageFilter.GaussianBlur(26)), float) / 255
    y, x = np.mgrid[0:h, 0:w]
    espinha = np.exp(-((x / w - .5) / .09) ** 2)
    t = ((perto - .5) * 1.7 + ruido(w, h, 70, rng) * .9 + ruido(w, h, 18, rng) * .35 - espinha * .28).clip(0, 1)[..., None]
    a = np.array(escuro) * (1 - t) + np.array(claro) * t + (ruido(w, h, 3, rng) * 22)[..., None]
    Image.fromarray(np.dstack([a.clip(0, 255), np.asarray(m, float)]).astype("uint8"), "RGBA").save(f"modelos/cidade/{nome}.png")


def rede(w=768, h=512, passo=64):
    """Malha de pesca em losangos, com nós."""
    img = Image.new("RGBA", (w * S, h * S), (150, 128, 88, 0))
    d = ImageDraw.Draw(img)
    for k in range(-h, w + h, passo):
        for sinal in (1, -1):
            pts = [((k + sinal * y + 5 * math.sin(y * .05 + k)) * S, y * S) for y in range(0, h + 1, 8)]
            d.line(pts, fill=(176, 150, 104, 255), width=6 * S)
    for i in range(0, 2 * w // passo + 2):
        for j in range(0, 2 * h // passo + 2):
            if (i + j) % 2 == 0:
                x, y = i * passo / 2, j * passo / 2
                d.ellipse([(x - 6) * S, (y - 6) * S, (x + 6) * S, (y + 6) * S], fill=(206, 182, 132, 255))
    img.resize((w, h), Image.LANCZOS).save("modelos/cidade/rede.png")


def rachadura(w=128, h=512):
    random.seed(3)
    img = Image.new("RGBA", (w * S, h * S), (18, 12, 8, 0))
    d = ImageDraw.Draw(img)
    def risco(x, y, grossura, queda, fim):
        while y > fim and grossura > 1:
            nx, ny = x + random.uniform(-20, 20) * S / 2 + queda, y - random.uniform(18, 40) * S / 2
            d.line([(x, y), (nx, ny)], fill=(18, 12, 8, 255), width=int(grossura))
            if random.random() < .22 and grossura > 9:
                risco(nx, ny, grossura * .5, random.choice((-9, 9)) * S / 2, ny - 130)
            x, y, grossura = nx, ny, grossura * .93
    risco(w * S / 2, h * S, 17 * S / 2 + 4, 0, 0)
    img.resize((w, h), Image.LANCZOS).save("modelos/cidade/rachadura.png")


os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
for i, (cor, cores) in enumerate(TAPETES.items()):
    tapete("tapete_" + cor, 900, 600, cores, i)
tapete("passadeira", 1400, 350, TAPETES["azul"], 7)
estandarte("estandarte_guilda", (30, 52, 98), (16, 26, 54), 1)
estandarte("estandarte_guarda", (126, 30, 30), (62, 14, 20), 2)
mapa()
relogio()
vitral()
quadro("quadro_campo", ((106, 160, 214), (246, 226, 180)), ((126, 156, 130), (112, 150, 74), (70, 112, 52)), 1)
quadro("quadro_noite", ((26, 32, 74), (122, 92, 132)), ((58, 62, 100), (38, 48, 80), (20, 30, 52)), 2)
graos()
pele("pele_clara", (206, 160, 104), (120, 72, 40), 3)
pele("pele_escura", (134, 84, 52), (62, 34, 22), 4)
rede()
rachadura()
