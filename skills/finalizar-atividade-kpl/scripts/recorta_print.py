"""Recorta um screenshot da /testar-kpl para a area relevante e grava em <guia>/img/.

Uso:
  python recorta_print.py <origem.png> <destino.png> <x1> <y1> <x2> <y2> [--tarja x1,y1,x2,y2 ...] [--largura 1600]

- Coordenadas em pixels do screenshot ORIGINAL (3440x1440 na maquina de teste).
- --tarja: cobre retangulos (dado pessoal: CPF, nome, e-mail, endereco, telefone) com cinza solido. Pode repetir.
- --largura: reduz proporcionalmente se o recorte passar disso (PDF A4 nao precisa mais que ~1600 px).
"""
import sys
from PIL import Image, ImageDraw


def main():
    a = sys.argv[1:]
    if len(a) < 6:
        sys.exit(__doc__)
    src, dst = a[0], a[1]
    x1, y1, x2, y2 = map(int, a[2:6])
    tarjas, largura = [], 1600
    i = 6
    while i < len(a):
        if a[i] == '--tarja':
            tarjas.append(tuple(map(int, a[i + 1].split(','))))
            i += 2
        elif a[i] == '--largura':
            largura = int(a[i + 1])
            i += 2
        else:
            sys.exit('argumento desconhecido: ' + a[i])
    im = Image.open(src).convert('RGB')
    d = ImageDraw.Draw(im)
    for t in tarjas:
        d.rectangle(t, fill=(205, 205, 210))
    im = im.crop((x1, y1, x2, y2))
    if im.width > largura:
        im = im.resize((largura, round(im.height * largura / im.width)), Image.LANCZOS)
    im.save(dst, optimize=True)
    print(f'{dst}: {im.width}x{im.height}')


if __name__ == '__main__':
    main()
