"""Publica o guia do WI como POP na base de conhecimento do Deskmanager (somente operadores), com o PDF anexo.

Uso:
  python pop_desk.py <WI> <guia.html> <guia.pdf> --categoria <cod> --versoes "ONCLOUD: ...|ONPREMISSES: ..."
                     [--chamado MMYY-NNNNNN] [--palavras "termo1, termo2"] [--dry-run]

- Titulo "[ONCLICK KPL] [POP] KPL - <h1 do guia>"; conteudo = texto do guia no padrao dos POPs (Helvetica 14px).
  As imagens nao vao para o corpo (fica a legenda "imagem no PDF anexo"); o PDF completo vai anexado.
- Visibilidade: so operadores (VisivelTodosOperadores S, VisivelTodosUsuarios N, Public N) - usuario, 01/12/2026.
- Idempotente: grava pop_<WI>.json ao lado do PDF ASSIM que o artigo e criado; antes de criar, busca pelo titulo exato
  (a busca por palavra-chave nao acha artigo recem-criado).
- Credencial: a do MCP desk-integrations do Claude Code (.claude.json). Nada e impresso.
- --dry-run: so gera pop_<WI>_preview.html para conferir o texto.
"""
import argparse, base64, hashlib, html, json, os, re, sys, urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pop_conv import monta  # noqa: E402
from desk_mcp import call  # noqa: E402


def _dados(r):
    d = r.get('data', r) if isinstance(r, dict) else r
    if isinstance(d, str) and d.strip()[:1] in '{[':
        return json.loads(d)
    return d


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    ap = argparse.ArgumentParser()
    ap.add_argument('wi'); ap.add_argument('guia'); ap.add_argument('pdf')
    ap.add_argument('--categoria', required=True); ap.add_argument('--versoes', required=True)
    ap.add_argument('--chamado', default=''); ap.add_argument('--palavras', default='')
    ap.add_argument('--adicionais', default='', help='subcategorias adicionais (codigos de 6 digitos, separados por virgula)')
    ap.add_argument('--dry-run', action='store_true')
    a = ap.parse_args()
    # Categoria = Sequencia (6 digitos) da SUBCATEGORIA da categoria principal "ONCLICK KPL" (ex.: 005838 Separacao).
    # A chave interna (ex.: 98001) e aceita pela API mas o artigo fica SEM categoria (aconteceu em 01/12/2026).
    adic = [x.strip() for x in a.adicionais.split(',') if x.strip()]
    for c in [a.categoria] + adic:
        if not re.fullmatch(r'00\d{4}', c):
            sys.exit('categoria %s invalida: use o codigo de 6 digitos da subcategoria ONCLICK KPL (ver SKILL.md 5b)' % c)
    art = monta(a.wi, a.guia, a.pdf, a.chamado, a.categoria, a.versoes, a.palavras)
    pasta = os.path.dirname(os.path.abspath(a.pdf))
    est_p = os.path.join(pasta, 'pop_%s.json' % a.wi)

    if a.dry_run:
        prev = os.path.join(pasta, 'pop_%s_preview.html' % a.wi)
        open(prev, 'w', encoding='utf-8').write('<meta charset="utf-8"><h3>%s</h3>%s' % (html.escape(art['titulo']), art['conteudo']))
        print('dry-run:', art['titulo'], '|', len(art['conteudo']), 'chars |', prev)
        return

    est = json.load(open(est_p, encoding='utf-8')) if os.path.exists(est_p) else {}
    chave = est.get('chave')
    if not chave:
        busca = _dados(call('lista_de_base_de_conhecimento', {'Pesquisa': art['titulo'], 'Colunas': {'Titulo': 'on'}}))
        if any(x.get('Titulo') == art['titulo'] for x in (busca or {}).get('root', [])):
            sys.exit('ja existe artigo com este titulo na base - conferir antes de criar outro: ' + art['titulo'])
        r = call('salvar_base_de_conhecimento_simples', {'TBaseConhecimento': {
            'Chave': '', 'Titulo': art['titulo'], 'Categoria': a.categoria, 'Conteudo': art['conteudo'], 'LinkExterno': '',
            'PalavrasChave': art['palavras'], 'Comentarios': 'Guia da entrega do DEVOPS-%s (PDF anexo).' % a.wi,
            'VisivelTodosOperadores': 'S', 'VisivelTodosUsuarios': 'N', 'Public': 'N',
            # lista vazia vira o texto "Array" na base: so enviar quando houver adicional
            **({'CatAdicional': adic} if adic else {})}})
        chave = str(_dados(r) or '').strip()
        if not re.fullmatch(r'\d+', chave):
            sys.exit('criacao falhou: %s' % json.dumps(r, ensure_ascii=False)[:300])
        est = {'chave': chave, 'titulo': art['titulo']}
        json.dump(est, open(est_p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
        print('criado:', chave)

    nome = os.path.basename(a.pdf)
    local = open(a.pdf, 'rb').read()

    def anexos():
        return (_dados(call('lista_de_anexos_post_base_de_conhecimento', {'codbase': chave})) or {}).get('root', [])

    if not any(x.get('name') == nome for x in anexos()):
        call('enviar_anexos_put_base_de_conhecimento', {'codbase': chave, 'base64': base64.b64encode(local).decode(),
                                                        'type': 'application/pdf', 'name': nome})
    ok = [x for x in anexos() if x.get('name') == nome]
    igual = bool(ok) and hashlib.md5(urllib.request.urlopen(ok[0]['urltmp'], timeout=60).read()).hexdigest() == hashlib.md5(local).hexdigest()
    est['anexo'] = nome if igual else None
    json.dump(est, open(est_p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

    t = _dados(call('dados_de_uma_base_de_conhecimento', {'Chave': chave}))['TBaseConhecimento']
    cats = [c.get('text') for c in t.get('Categoria') or []]
    print('POP %s | %s | categoria %s | adicionais %s | operadores %s usuarios %s publico %s | PDF %s | %s' % (
        t['Chave'], t['Titulo'], cats or 'VAZIA', t.get('CatAdicionais') or '-', t.get('VisivelTodosOperadores'),
        t.get('VisivelTodosUsuarios'), t.get('Publico'), 'anexado e conferido (MD5)' if igual else 'FALHOU', t.get('LinkDireto')))
    if not igual or not cats or not all(c.startswith('ONCLICK KPL') for c in cats):
        sys.exit(1)


if __name__ == '__main__':
    main()
