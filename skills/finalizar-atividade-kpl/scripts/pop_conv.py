# Converte o guia (guia.html da finalizar-atividade-kpl) no HTML dos POPs da base de conhecimento do Deskmanager.
import re, html, json, sys
from html.parser import HTMLParser

F0 = '<font face="Helvetica"><span style="font-size: 14px;">'
F1 = '</span></font>'


def par(txt, bold=False):
    if bold:
        txt = '<b>%s</b>' % txt
    return '<p class="ql-align-justify">%s%s%s</p>\n' % (F0, txt, F1)


def lista(itens, tag='ul'):
    return '<%s>\n%s</%s>\n' % (tag, ''.join('<li>%s%s%s</li>\n' % (F0, i, F1) for i in itens), tag)


class Guia(HTMLParser):
    """Arvore minima: guarda nos com tag, atributos e filhos."""
    VOID = {'img', 'br', 'hr', 'meta', 'link', 'input', 'path'}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.root = {'tag': 'root', 'a': {}, 'c': []}
        self.pilha = [self.root]

    def handle_starttag(self, tag, attrs):
        n = {'tag': tag, 'a': dict(attrs), 'c': []}
        self.pilha[-1]['c'].append(n)
        if tag not in self.VOID:
            self.pilha.append(n)

    def handle_endtag(self, tag):
        for k in range(len(self.pilha) - 1, 0, -1):
            if self.pilha[k]['tag'] == tag:
                del self.pilha[k:]
                break

    def handle_data(self, d):
        self.pilha[-1]['c'].append(d)


def texto(n, inline=True):
    """Texto do no preservando <b>, <code> e quebras de pre."""
    if isinstance(n, str):
        return html.escape(n, quote=False)
    t = n['tag']
    cls = n['a'].get('class', '')
    inner = ''.join(texto(c, inline) for c in n['c'])
    if t in ('svg', 'img', 'script', 'style'):
        return ''
    if t in ('b', 'strong'):
        return '<b>%s</b>' % inner
    if t == 'code':
        return '<code>%s</code>' % inner
    if t == 'br':
        return '<br>'
    if 'pill' in cls:
        return inner.strip()
    return inner


def limpa(s):
    s = re.sub(r'[ \t\r\n]+', ' ', s).strip()
    return s


def secao(n, out):
    for c in n['c']:
        if isinstance(c, str):
            continue
        t, cls = c['tag'], c['a'].get('class', '')
        if 'running' in cls or 'eyebrow' in cls or 'foot' in cls:
            continue
        if t == 'h2':
            out.append('<p><br></p>\n' + par(limpa(texto(c)), True))
        elif t == 'h3':
            out.append(par(limpa(texto(c)), True))
        elif t == 'p':
            s = limpa(texto(c))
            if s:
                out.append(par(s))
        elif t in ('ol', 'ul'):
            out.append(lista([limpa(texto(li)) for li in c['c'] if not isinstance(li, str) and li['tag'] == 'li'], t))
        elif t == 'table':
            linhas = []
            for tr in [x for x in walk(c) if x['tag'] == 'tr']:
                cel = [limpa(texto(td)) for td in tr['c'] if not isinstance(td, str) and td['tag'] in ('td', 'th')]
                linhas.append((tr, cel))
            cab = [cel for tr, cel in linhas if any(not isinstance(x, str) and x['tag'] == 'th' for x in tr['c'])]
            cab = cab[0] if cab else None
            itens = []
            for tr, cel in linhas:
                if cab is not None and cel == cab:
                    continue
                if cab and len(cab) == len(cel) and len(cel) > 1:
                    itens.append('%s - %s' % (cel[0] if cel[0].startswith('<b>') else '<b>%s</b>' % cel[0], '; '.join('%s: %s' % (cab[k], cel[k]) for k in range(1, len(cel)) if cel[k])))
                else:
                    itens.append(' - '.join(x for x in cel if x))
            out.append(lista(itens))
        elif t == 'pre':
            s = ''.join(texto(x) for x in c['c']).strip('\n')
            out.append('<pre>%s</pre>\n' % s)
        elif t == 'figure':
            cap = [x for x in walk(c) if x['tag'] == 'figcaption']
            if cap:
                out.append(par('<i>%s (imagem no PDF anexo)</i>' % limpa(texto(cap[0]))))
        elif t == 'dl':
            itens, dt = [], None
            for x in c['c']:
                if isinstance(x, str):
                    continue
                if x['tag'] == 'dt':
                    dt = limpa(texto(x))
                elif x['tag'] == 'dd':
                    itens.append('<b>%s</b><br>%s' % (dt, limpa(texto(x))))
            out.append(lista(itens))
        elif t == 'div' and 'callout' in cls:
            partes = [x for x in c['c'] if not (isinstance(x, str) and not x.strip())]
            rot = ''
            if partes and not isinstance(partes[0], str) and partes[0]['tag'] == 'b':
                rot = limpa(''.join(texto(x) for x in partes[0]['c'])); partes = partes[1:]
            corpo = limpa(''.join(texto(x) for x in partes))
            out.append(par('<b>%s:</b> %s' % (rot, corpo) if rot else corpo))
        elif t in ('div', 'section'):
            secao(c, out)


def walk(n):
    for c in n['c']:
        if not isinstance(c, str):
            yield c
            yield from walk(c)


def monta(w, guia, pdf, chamado, cat, versoes, pc):
    s = open(guia, encoding='utf-8').read()
    g = Guia(); g.feed(s[s.find('<body'):])
    nos = list(walk(g.root))
    h1 = limpa(texto(next(n for n in nos if n['tag'] == 'h1')))
    lead = limpa(texto(next(n for n in nos if 'lead' in n['a'].get('class', ''))))
    meta = {}
    for m in [n for n in nos if n['tag'] == 'div' and 'meta' in n['a'].get('class', '')][:1]:
        for d in [x for x in m['c'] if not isinstance(x, str)]:
            b = next((x for x in d['c'] if not isinstance(x, str) and x['tag'] == 'b'), None)
            if b:
                meta[limpa(''.join(texto(x) for x in b['c']))] = limpa(''.join(texto(x) for x in d['c'] if x is not b))
    titulo = '[ONCLICK KPL] [POP] KPL - ' + h1
    out = ['<p class="ql-align-justify"><font color="#1a12ee" face="Helvetica"><span style="font-size: 14px;"><b>%s</b></span></font></p>\n<p><br></p>\n' % html.escape(titulo, quote=False),
           par(lead), '<p><br></p>\n',
           par('<b>Produto:</b> ONCLICK KPL'),
           par('<b>Vale para:</b> ' + meta.get('Vale para', '')),
           par('<b>Versões atendidas:</b>'), lista([v.strip().rstrip('.') + '.' for v in versoes.split('|') if v.strip()]),
           par('<b>Origem:</b> DEVOPS-%s%s' % (w, (' · chamado %s' % chamado) if chamado else '')),
           par('<b>Guia completo com as imagens:</b> PDF anexo a este artigo (DEVOPS-%s).' % w)]
    for sec in [n for n in nos if n['tag'] == 'section']:
        secao(sec, out)
    conteudo = ''.join(out)
    pal = 'DEVOPS-%s, %s%s' % (w, (chamado + ', ') if chamado else '', pc)
    return dict(wi=w, titulo=titulo, categoria=cat, conteudo=conteudo, palavras=pal,
                pdf=pdf)


