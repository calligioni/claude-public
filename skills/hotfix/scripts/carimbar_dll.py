# -*- coding: utf-8 -*-
"""Replica ajustarVersaoDLL() + getAllConfigurationFiles() do buildProcess/project/index.js.

REGRA QUE E FACIL ERRAR (index.js, linhas 684-691): a varredura procura AssemblyInfo.cs,
mas quando existe um VersionInfo.cs NA MESMA PASTA, e o VersionInfo.cs que e carimbado -
o AssemblyInfo.cs fica intocado. Nos projetos de webservice do KPL e o VersionInfo.cs que
carrega o [assembly: AssemblyVersion]. Carimbar os dois da
"error CS0579: Duplicate 'AssemblyVersion' attribute".

Depois (linhas 767-790): troca o ULTIMO [assembly: AssemblyVersion(...)] por
[assembly: AssemblyVersion("50.<build4>.<rev4>")]; se nao existir, acrescenta. Encoding latin1.

50.0106.0139 e normalizado pelo .NET para 50.106.139.0 - o que as DLLs da R139 carregam.

Uso: carimbar_dll.py <diretorio> <buildTo>              ex.: ...\\Aplicacoes\\Webservices V50B0106R0139
     carimbar_dll.py <diretorio> --restaurar <worktree>
"""
import os
import subprocess
import sys

base = sys.argv[1]
arg = sys.argv[2]
MARCA = '[assembly: AssemblyVersion'


def alvos(raiz):
    """Mesma selecao do getAllConfigurationFiles: AssemblyInfo.cs, ou VersionInfo.cs
    quando este existir na mesma pasta."""
    r = []
    for dirpath, _dirnames, filenames in os.walk(raiz):
        if 'AssemblyInfo.cs' in filenames:
            vi = os.path.join(dirpath, 'VersionInfo.cs')
            r.append(vi if os.path.exists(vi) else os.path.join(dirpath, 'AssemblyInfo.cs'))
    return sorted(r)


if arg == '--restaurar':
    wt = sys.argv[3]
    rel = [os.path.relpath(p, wt).replace('\\', '/') for p in alvos(base)]
    subprocess.run(['git', '-C', wt, 'checkout', '--'] + rel, check=True)
    print('restaurados %d arquivos de versao' % len(rel))
    raise SystemExit

buildTo = arg
build = int(buildTo[4:8])
rev = int(buildTo[9:13])
nova = '[assembly: AssemblyVersion("50.%s.%s")]' % (str(build).rjust(4, '0'), str(rev).rjust(4, '0'))
print('buildTo=%s -> %s' % (buildTo, nova))

lista = alvos(base)
vi = sum(1 for p in lista if p.endswith('VersionInfo.cs'))
print('arquivos de versao: %d  (VersionInfo.cs: %d | AssemblyInfo.cs: %d)'
      % (len(lista), vi, len(lista) - vi))

alterados = acrescentados = 0
for p in lista:
    data = open(p, 'rb').read().decode('latin1')
    i = data.rfind(MARCA)
    if i == -1:
        novo = data + '\n \r ' + nova
        acrescentados += 1
    else:
        j = data.index(']', i)
        novo = data.replace(data[i:j + 1], nova)
    if novo != data:
        open(p, 'wb').write(novo.encode('latin1'))
        alterados += 1

print('alterados: %d (atributo acrescentado em %d)' % (alterados, acrescentados))
if acrescentados:
    print('ATENCAO: acrescentar atributo pode duplicar se houver outro arquivo com AssemblyVersion no projeto')
