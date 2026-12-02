"""Anexa o PDF do guia no work item (idempotente pelo nome do arquivo).

Uso:  PAT=<pat> python anexa_pdf.py <WI> <arquivo.pdf> "<comentario do anexo>"

- Se ja existir anexo com o MESMO nome no WI, nao anexa de novo (para substituir, renomeie com _v2).
- O PAT vem so da variavel de ambiente (nunca gravar em disco).
"""
import json, os, subprocess, sys, urllib.parse

B = 'https://dev.azure.com/onclickbr'


def curl(args, data=None):
    r = subprocess.run(['curl', '-s', '-w', '\n%{http_code}', '-u', ':' + os.environ['PAT']] + args,
                       input=data, capture_output=True)
    body, code = r.stdout.decode('utf-8', 'replace').rsplit('\n', 1)
    return code, (json.loads(body) if body.strip()[:1] in '{[' else {})


def main():
    if len(sys.argv) < 4 or not os.environ.get('PAT'):
        sys.exit(__doc__)
    wi, pdf, comentario = sys.argv[1], sys.argv[2], sys.argv[3]
    nome = os.path.basename(pdf)
    code, w = curl([f'{B}/_apis/wit/workitems/{wi}?$expand=relations&api-version=7.0'])
    if code != '200':
        sys.exit(f'erro lendo WI {wi}: HTTP {code} {w.get("message", "")}')
    for r in w.get('relations') or []:
        if r['rel'] == 'AttachedFile' and r.get('attributes', {}).get('name') == nome:
            print(f'ja anexado: {nome} ({r["url"]})')
            return
    code, a = curl(['-X', 'POST', '-H', 'Content-Type: application/octet-stream', '--data-binary', '@' + pdf,
                    f'{B}/Onclick%20-%20Produtos/_apis/wit/attachments?fileName={urllib.parse.quote(nome)}&api-version=7.0'])
    if code not in ('200', '201'):
        sys.exit(f'upload falhou: HTTP {code} {a.get("message", "")}')
    patch = json.dumps([{"op": "add", "path": "/relations/-", "value": {
        "rel": "AttachedFile", "url": a['url'], "attributes": {"comment": comentario}}}]).encode('utf-8')
    code, r = curl(['-X', 'PATCH', '-H', 'Content-Type: application/json-patch+json', '--data-binary', '@-',
                    f'{B}/_apis/wit/workitems/{wi}?api-version=7.0'], patch)
    if code != '200':
        sys.exit(f'vinculo falhou: HTTP {code} {r.get("message", "")}')
    print(f'anexado: {nome} -> WI {wi} rev {r.get("rev")} | {a["url"]}')


if __name__ == '__main__':
    main()
