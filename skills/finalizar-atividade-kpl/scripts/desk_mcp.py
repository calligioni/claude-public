# Cliente minimo do MCP desk-integrations (mesmo servidor/credencial configurados no Claude Code).
# Nao imprime credenciais.
import json, urllib.request, sys

import os, glob


def _cfg():
    """Mesmo servidor/credencial do MCP desk-integrations configurado no Claude Code."""
    cand = [os.environ.get('CLAUDE_CONFIG_DIR', ''), os.path.expanduser('~')]
    cand += glob.glob(os.path.join(os.environ.get('APPDATA', ''), 'orca-autoswitch', 'claude-profiles', '*', 'home'))
    for d in cand:
        p = os.path.join(d, '.claude.json')
        if d and os.path.exists(p):
            s = json.load(open(p, encoding='utf-8')).get('mcpServers', {}).get('desk-integrations')
            if s:
                return s
    sys.exit('MCP desk-integrations nao configurado em nenhum .claude.json')


srv = _cfg()
URL, HDR = srv['url'], dict(srv.get('headers') or {})
_sess = {'id': None, 'n': 0}


def _post(payload):
    h = {'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream', **HDR}
    if _sess['id']:
        h['Mcp-Session-Id'] = _sess['id']
    req = urllib.request.Request(URL, data=json.dumps(payload).encode('utf-8'), headers=h, method='POST')
    with urllib.request.urlopen(req, timeout=180) as r:
        sid = r.headers.get('Mcp-Session-Id')
        if sid:
            _sess['id'] = sid
        body = r.read().decode('utf-8', 'replace')
    if not body.strip():
        return None
    if body.lstrip().startswith('{'):
        return json.loads(body)
    msgs = [json.loads(l[5:]) for l in body.splitlines() if l.startswith('data:') and l[5:].strip()]
    return msgs[-1] if msgs else None


def init():
    _sess['n'] += 1
    _post({'jsonrpc': '2.0', 'id': _sess['n'], 'method': 'initialize',
           'params': {'protocolVersion': '2025-03-26', 'capabilities': {}, 'clientInfo': {'name': 'kb-upload', 'version': '1'}}})
    _post({'jsonrpc': '2.0', 'method': 'notifications/initialized'})


def call(tool, body):
    if _sess['n'] == 0:
        init()
    _sess['n'] += 1
    r = _post({'jsonrpc': '2.0', 'id': _sess['n'], 'method': 'tools/call', 'params': {'name': tool, 'arguments': {'body': body}}})
    if r is None:
        return None
    if 'error' in r:
        raise RuntimeError(r['error'])
    txt = ''.join(c.get('text', '') for c in r['result'].get('content', []))
    try:
        return json.loads(txt)
    except Exception:
        return txt


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    print(json.dumps(call(sys.argv[1], json.loads(sys.argv[2])), ensure_ascii=False)[:2000])
