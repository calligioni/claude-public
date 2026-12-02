"""Cria as tasks de teste (uma por cenario APROVADO) como filhas do WI, Activity=Testing, atribuidas ao QA.

Uso:  PAT=<pat> python cria_tasks_teste.py <WI> <cenarios.json> [--validar] [--responsavel email]

cenarios.json = [ {"titulo": "...", "precondicoes": "...", "passos": ["...", "..."], "esperado": "..."}, ... ]

- Titulo da task: "[TESTE] <titulo>". Descricao em HTML (pre-condicoes, passos numerados, resultado esperado).
- Herda AreaPath e IterationPath do WI pai. Custom.Reprova = 0 (obrigatorio no processo). Estado inicial "To Do".
- Responsavel padrao: Renan Andrade Ribeiro (renan.andrade@onclick.com.br).
- Idempotente: pula cenario cujo titulo "[TESTE] ..." ja exista entre as filhas do WI.
- --validar: usa validateOnly=true da API (nada e criado) - rodar antes para pegar campo obrigatorio faltando.
- O PAT vem SO da variavel de ambiente (nunca gravar em disco).
"""
import html, json, os, subprocess, sys

B = 'https://dev.azure.com/onclickbr'
PROJ = 'Onclick%20-%20Produtos'


def curl(args, data=None):
    r = subprocess.run(['curl', '-s', '-w', '\n%{http_code}', '-u', ':' + os.environ['PAT']] + args,
                       input=data, capture_output=True)
    body, code = r.stdout.decode('utf-8', 'replace').rsplit('\n', 1)
    return code, (json.loads(body) if body.strip()[:1] in '{[' else {})


def descricao(c):
    e = lambda t: html.escape(t, quote=False)
    passos = ''.join('<li>%s</li>' % e(p) for p in c['passos'])
    return ('<div><b>Pré-condições:</b> %s</div><div><br><b>Passos:</b></div><ol>%s</ol>'
            '<div><b>Resultado esperado:</b> %s</div>' % (e(c['precondicoes']), passos, e(c['esperado'])))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if '--responsavel' in sys.argv:
        args.remove(sys.argv[sys.argv.index('--responsavel') + 1])
    if len(args) < 2 or not os.environ.get('PAT'):
        sys.exit(__doc__)
    wi, arq = args
    validar = '--validar' in sys.argv
    resp = sys.argv[sys.argv.index('--responsavel') + 1] if '--responsavel' in sys.argv else 'renan.andrade@onclick.com.br'
    cen = json.load(open(arq, encoding='utf-8'))

    code, w = curl([f'{B}/_apis/wit/workitems/{wi}?$expand=relations&api-version=7.0'])
    if code != '200':
        sys.exit(f'erro lendo WI {wi}: HTTP {code} {w.get("message", "")}')
    f = w['fields']
    filhos = [r['url'].rsplit('/', 1)[1] for r in w.get('relations') or [] if r['rel'] == 'System.LinkTypes.Hierarchy-Forward']
    existentes = set()
    if filhos:
        code, lote = curl([f'{B}/_apis/wit/workitems?ids={",".join(filhos)}&fields=System.Title&api-version=7.0'])
        existentes = {x['fields']['System.Title'] for x in lote.get('value', [])}

    for c in cen:
        titulo = '[TESTE] ' + c['titulo']
        if titulo in existentes:
            print(f'ja existe, pulado: {titulo}')
            continue
        patch = [
            {"op": "add", "path": "/fields/System.Title", "value": titulo},
            {"op": "add", "path": "/fields/System.Description", "value": descricao(c)},
            {"op": "add", "path": "/fields/System.AreaPath", "value": f['System.AreaPath']},
            {"op": "add", "path": "/fields/System.IterationPath", "value": f['System.IterationPath']},
            {"op": "add", "path": "/fields/System.AssignedTo", "value": resp},
            {"op": "add", "path": "/fields/Microsoft.VSTS.Common.Activity", "value": "Testing"},
            {"op": "add", "path": "/fields/Custom.Reprova", "value": 0},
            {"op": "add", "path": "/relations/-", "value": {"rel": "System.LinkTypes.Hierarchy-Reverse",
                                                            "url": f'{B}/_apis/wit/workItems/{wi}'}}]
        url = f'{B}/{PROJ}/_apis/wit/workitems/$Task?api-version=7.0' + ('&validateOnly=true' if validar else '')
        code, r = curl(['-X', 'POST', '-H', 'Content-Type: application/json-patch+json', '--data-binary', '@-', url],
                       json.dumps(patch).encode('utf-8'))
        if code != '200':
            sys.exit(f'falhou em "{titulo}": HTTP {code} {r.get("message", "")}')
        if validar:
            print(f'validado (nada criado): {titulo}')
        else:
            print(f'criada {r["id"]}: {titulo} | {B}/{PROJ}/_workitems/edit/{r["id"]}')


if __name__ == '__main__':
    main()
