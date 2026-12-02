"""Grava a analise (HTML) ABAIXO do texto atual de um work item do DevOps.

Uso:  PAT=<pat> python grava_analise.py <WI> <arquivo.html> [--campo <ref>] [--dry-run]

- Campo de destino pelo TIPO (01/12/2026, vindo da copia do Rodolpho): Bug -> Microsoft.VSTS.TCM.ReproSteps
  (em Bug a System.Description nao aparece no formulario e esconde a analise); demais -> System.Description.
  --campo forca outro campo.
- Nunca sobrescreve: le o campo atual e acrescenta o HTML no fim.
- Concorrencia: o PATCH leva {"op":"test","path":"/rev"} -> se alguem editou o WI entre a leitura
  e a gravacao, o DevOps recusa (HTTP 412/400) e nada e gravado. Rode de novo.
- Idempotente: se o primeiro <h2> do HTML (o titulo da analise, com data) ja estiver no campo,
  nao grava de novo. Analise nova em outro dia = titulo com outra data = entra como versao adicional.
- Conferencia depois de gravar: rele o WI e confirma rev nova, campo comecando EXATAMENTE com o conteudo anterior
  e terminando com a analise. Divergiu = sai com erro (restaurar pela revisao anterior no historico do WI).
- O PAT vem SO da variavel de ambiente (nunca gravar em disco).
"""
import json, os, re, subprocess, sys

CAMPO_POR_TIPO = {'Bug': 'Microsoft.VSTS.TCM.ReproSteps'}


def ler(url, pat):
    out = subprocess.run(['curl', '-s', '-u', ':' + pat, url], capture_output=True).stdout
    w = json.loads(out.decode('utf-8'))
    if 'fields' not in w:
        sys.exit(f'erro lendo WI: {w.get("message", out[:300])}')
    return w


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    flags = sys.argv[1:]
    if '--campo' in flags:
        args.remove(flags[flags.index('--campo') + 1])
    if len(args) < 2:
        sys.exit(__doc__)
    wi, html_path = args[0], args[1]
    pat = os.environ.get('PAT') or sys.exit('defina PAT no ambiente do comando')
    url = f'https://dev.azure.com/onclickbr/_apis/wit/workitems/{wi}?api-version=7.0'

    w = ler(url, pat)
    tipo = w['fields'].get('System.WorkItemType', '')
    campo = flags[flags.index('--campo') + 1] if '--campo' in flags else CAMPO_POR_TIPO.get(tipo, 'System.Description')
    atual = w['fields'].get(campo) or ''
    rev = w['rev']
    novo_html = open(html_path, encoding='utf-8').read()

    m = re.search(r'<h2[^>]*>(.*?)</h2>', novo_html, re.S | re.I)
    marcador = m.group(1).strip() if m else None
    if not marcador:
        sys.exit('o HTML precisa comecar com <hr><h2>TITULO - dd/mm/aaaa</h2> (marcador de idempotencia)')
    for c in ('System.Description', 'Microsoft.VSTS.TCM.ReproSteps'):
        if marcador in (w['fields'].get(c) or ''):
            print(f'ja gravado: "{marcador}" existe em {c} do WI {wi} (rev {rev}). Nada feito.')
            return

    novo = atual + novo_html
    print(f'WI {wi} ({tipo}) rev {rev} | {campo}: {len(atual)} -> {len(novo)} chars | marcador "{marcador}"')
    if '--dry-run' in flags:
        print('dry-run: nada gravado')
        return

    body = json.dumps([{"op": "test", "path": "/rev", "value": rev},
                       {"op": "add", "path": f"/fields/{campo}", "value": novo}]).encode('utf-8')
    r = subprocess.run(['curl', '-s', '-w', '\n%{http_code}', '-u', ':' + pat, '-X', 'PATCH', url,
                        '-H', 'Content-Type: application/json-patch+json', '--data-binary', '@-'],
                       input=body, capture_output=True)
    txt = r.stdout.decode('utf-8', 'replace')
    corpo, code = txt.rsplit('\n', 1)
    resp = json.loads(corpo) if corpo.strip().startswith('{') else {}
    if code != '200':
        sys.exit(f'HTTP {code}: {resp.get("message", corpo[:300])}')

    # conferencia independente: o DevOps pode normalizar o HTML; o que importa e nao ter perdido o texto anterior
    w2 = ler(url, pat)
    gravado = w2['fields'].get(campo) or ''
    ok_rev = w2['rev'] > rev
    ok_ini = gravado.startswith(atual) or (re.sub(r'\s+', '', gravado).startswith(re.sub(r'\s+', '', atual)))
    ok_fim = marcador in gravado[len(atual) // 2:] if atual else marcador in gravado
    print(f'HTTP 200 | rev {rev} -> {w2["rev"]} | conferencia: rev {"OK" if ok_rev else "FALHOU"}, '
          f'texto anterior {"preservado" if ok_ini else "ALTERADO"}, analise {"presente" if ok_fim else "AUSENTE"}')
    if not (ok_rev and ok_ini and ok_fim):
        sys.exit(f'DIVERGENCIA: restaurar {campo} pela revisao {rev} no historico do WI {wi}')


if __name__ == '__main__':
    main()
