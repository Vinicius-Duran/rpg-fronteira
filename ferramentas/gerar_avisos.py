"""Desenha os papéis do quadro de missões em modelos/cidade/aviso_*.png. Uso: python ferramentas/gerar_avisos.py
Precisa de Pillow e numpy. A letra é rabisco de propósito: o texto das missões fica em dados/."""
import math, os, random
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

PX = 1400  # pontos por metro
S = 3  # desenha maior e reduz, para a borda do traço ficar lisa
TINTA = (52, 34, 22)
VERMELHO = (134, 30, 24)
# nome, largura e altura em metros (as mesmas de dados/firstia.json), desenho, tachinhas
AVISOS = [
    ("coelho", 0.38, 0.52, "coelho", 1), ("carta", 0.34, 0.44, None, 1), ("goblin", 0.36, 0.40, "goblin", 2),
    ("coroa", 0.46, 0.60, "coroa", 2), ("recado", 0.30, 0.36, None, 1), ("lista", 0.32, 0.30, None, 1)]


def ruido(w, h, celula, rng):
    grade = rng.random((h // celula + 2, w // celula + 2)) * 255
    return np.asarray(Image.fromarray(grade.astype("uint8")).resize((w, h), Image.BICUBIC), float) / 255 - 0.5


def papel(w, h, rng):
    manchas = ruido(w, h, 130, rng) * 34 + ruido(w, h, 34, rng) * 14 + ruido(w, h, 3, rng) * 12
    y, x = np.mgrid[0:h, 0:w]
    borda = np.minimum(np.minimum(x, w - 1 - x), np.minimum(y, h - 1 - y)).astype(float)
    queimado = np.exp(-borda / 26) * (62 + ruido(w, h, 60, rng) * 70)
    dobra = 16 * np.exp(-np.abs(y - h * 0.52) / 2.5) - 10 * np.exp(-np.abs(y - h * 0.52 - 5) / 4)
    cor = np.array([228, 190, 128])[None, None] + (manchas - queimado - dobra)[..., None] * np.array([0.9, 1.0, 1.15])
    # Borda roída: o recorte entra e sai alguns pontos.
    alfa = borda > 5 + (ruido(w, h, 22, rng) + 0.5) * 9 + (ruido(w, h, 7, rng) + 0.5) * 5
    return Image.fromarray(np.dstack([cor.clip(0, 255), alfa * 255]).astype("uint8"), "RGBA")


def rabisco(d, x, y, largura, alto, grosso, cor):
    """Uma linha de letra corrida, com espaço entre as palavras."""
    fim = x + largura
    while x < fim - alto:
        palavra = min(random.uniform(2.0, 6.5) * alto, fim - x)
        pontos, t = [], 0.0
        while t < palavra:
            sobe = random.choice([0.5, 0.55, 0.6, 1.25])
            pontos += [(x + t, y), (x + t + alto * 0.22, y - alto * sobe), (x + t + alto * 0.34, y - alto * 0.1)]
            t += alto * random.uniform(0.42, 0.62)
        d.line(pontos, fill=cor, width=grosso, joint="curve")
        x += palavra + alto * 0.75


def curva(pontos, passos=14):
    """Contorno fechado e liso passando pelos pontos (Catmull-Rom)."""
    saida, n = [], len(pontos)
    for i in range(n):
        a, b, c, e = (np.array(pontos[(i + k) % n], float) for k in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, passos, endpoint=False):
            saida.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t**2 + (3 * b - a - 3 * c + e) * t**3)))
    return saida


def desenhar(d, nome, cx, cy, r):
    """Figura centrada em (cx, cy), cabendo em um quadrado de lado 2r."""
    P = lambda pontos: [(cx + x * r, cy + y * r) for x, y in pontos]
    forma = lambda pontos, cor=TINTA: d.polygon(curva(P(pontos)), fill=cor)
    reta = lambda pontos, cor=TINTA: d.polygon(P(pontos), fill=cor)
    bola = lambda x, y, raio, cor: d.ellipse([cx + (x - raio) * r, cy + (y - raio) * r, cx + (x + raio) * r, cy + (y + raio) * r], fill=cor)
    CLARO = (214, 186, 136)
    if nome == "coelho":  # de lado, sentado, com os dentes de fora
        forma([(-.62, .9), (-.86, .45), (-.6, -.02), (-.15, -.14), (.12, -.3), (.3, -.5), (.62, -.42), (.8, -.16), (.6, .06), (.34, .12), (.36, .5), (.5, .84), (.3, .92)])
        forma([(.3, -.42), (.02, -.72), (-.08, -1.0), (.12, -.98), (.32, -.76), (.46, -.45)])
        forma([(.42, -.45), (.32, -.8), (.38, -1.06), (.54, -.94), (.58, -.66), (.56, -.42)])
        bola(-.84, .56, .15, TINTA)
        bola(.52, -.24, .07, VERMELHO)
        reta([(.5, .04), (.62, .0), (.58, .34)], CLARO)
        reta([(.65, -.01), (.76, -.06), (.73, .3)], CLARO)
        d.line(curva(P([(-.5, .72), (-.52, .4), (-.24, .22), (.02, .4), (.0, .74), (-.02, .42), (-.24, .26), (-.46, .42)])), fill=CLARO, width=int(r * .03))
    elif nome == "goblin":  # de frente, orelhas compridas
        forma([(-.42, -.2), (-1.0, -.5), (-.86, -.14), (-.44, .18)])
        forma([(.42, -.2), (1.0, -.5), (.86, -.14), (.44, .18)])
        forma([(0, -.74), (-.36, -.62), (-.52, -.2), (-.46, .24), (-.2, .66), (0, .78), (.2, .66), (.46, .24), (.52, -.2), (.36, -.62)])
        reta([(-.4, -.24), (-.08, -.08), (-.14, .06), (-.34, .02)], CLARO)
        reta([(.4, -.24), (.08, -.08), (.14, .06), (.34, .02)], CLARO)
        bola(-.2, -.05, .05, VERMELHO); bola(.2, -.05, .05, VERMELHO)
        reta([(0, .02), (-.09, .26), (.09, .26)], CLARO)
        reta([(-.3, .34), (.3, .34), (.2, .5), (-.2, .5)], CLARO)
        for x in (-.2, -.07, .06, .19):
            reta([(x - .06, .33), (x + .06, .33), (x, .46)])
    elif nome == "coroa":
        reta([(-.8, .5), (-.94, -.4), (-.48, .02), (-.02, -.72), (.02, -.72), (.48, .02), (.94, -.4), (.8, .5)])
        for x, y in ((-.94, -.46), (0, -.78), (.94, -.46)):
            bola(x, y, .11, TINTA)
        reta([(-.78, .3), (.78, .3), (.79, .22), (-.79, .22)], CLARO)
        for x in (-.46, 0, .46):
            reta([(x, -.08 + abs(x) * .3), (x + .1, .06 + abs(x) * .2), (x, .18), (x - .1, .06 + abs(x) * .2)], VERMELHO)


def tacha(img, x, y, r):
    sombra = Image.new("L", img.size)
    ImageDraw.Draw(sombra).ellipse([x - r * .7, y - r * .5, x + r * 1.5, y + r * 1.8], fill=150)
    img.paste((40, 26, 16, 255), mask=ImageChops.multiply(sombra.filter(ImageFilter.GaussianBlur(r * .35)), img.getchannel("A")))
    d = ImageDraw.Draw(img)
    for k in range(20):
        f = k / 19
        cor = tuple(int(a + (b - a) * f) for a, b in zip((92, 58, 20), (236, 190, 96)))
        d.ellipse([x - r + r * .55 * f, y - r + r * .4 * f, x + r - r * .95 * f, y + r - r * 1.1 * f], fill=cor + (255,))


def aviso(nome, larg, alt, figura, tachas, semente):
    random.seed(semente)
    w, h = round(larg * PX), round(alt * PX)
    img = papel(w, h, np.random.default_rng(semente))
    tinta = Image.new("RGBA", (w * S, h * S), TINTA + (0,))
    d = ImageDraw.Draw(tinta)
    m, W, H = w * S * .13, w * S, h * S
    rabisco(d, W * .22, H * (.215 if nome == "lista" else .19), W * .56, W * (.055 if nome == "lista" else .075), int(W * .013), TINTA)  # título, mais grosso
    d.line([(m, H * .245), (W - m, H * .25)], fill=TINTA, width=int(W * .006))
    y = H * .34
    if figura:
        raio = min(W * .34, H * .24)
        desenhar(d, figura, W / 2, H * .27 + raio, raio)
        y = H * .27 + raio * (1.65 if figura == "coroa" else 2) + H * .085
    passo = 42 * S
    fundo = H * (.78 if nome in ("carta", "coroa") else .9)
    while y < fundo:
        ultima = y + passo >= fundo
        if nome == "lista":
            d.ellipse([m, y - 14 * S, m + 9 * S, y - 5 * S], fill=TINTA)
        recuo = 24 * S if nome == "lista" else 0
        rabisco(d, m + recuo, y, (W - 2 * m - recuo) * (.5 if ultima else random.uniform(.86, 1)), 15 * S, int(2.6 * S), TINTA)
        y += passo
    tinta = tinta.resize((w, h), Image.LANCZOS)
    # A tinta velha falha um pouco e nunca sai do papel.
    falha = Image.fromarray(((ruido(w, h, 4, np.random.default_rng(semente + 50)) * .3 + .86).clip(0, .95) * 255).astype("uint8"))
    alfa = ImageChops.multiply(ImageChops.multiply(tinta.getchannel("A"), falha), img.getchannel("A"))
    img.paste(tinta.convert("RGB"), mask=alfa)
    if nome in ("carta", "coroa"):  # lacre de cera
        x, y0, r = w * .78, h * .87, w * .085
        d = ImageDraw.Draw(img)
        d.polygon(curva([(x + math.cos(a) * r * random.uniform(.88, 1.12), y0 + math.sin(a) * r * random.uniform(.88, 1.12)) for a in np.linspace(0, 2 * math.pi, 11)[:-1]]), fill=VERMELHO + (255,))
        d.ellipse([x - r * .68, y0 - r * .68, x + r * .68, y0 + r * .68], outline=(92, 16, 14, 255), width=4)
        desenhar(d, "coroa", x, y0, r * .42)
    for i in range(tachas):
        tacha(img, w * (.5 if tachas == 1 else (.1, .9)[i]), h * .062, 15)
    img.save(f"modelos/cidade/aviso_{nome}.png")


os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
os.makedirs("modelos/cidade", exist_ok=True)
for i, a in enumerate(AVISOS):
    aviso(*a, i + 1)
