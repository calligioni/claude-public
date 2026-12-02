# -*- coding: utf-8 -*-
"""Replica ajustarVersao() + ajustarVersaoResource() do buildProcess/project/index.js.

index.js (linhas 700-752), encoding latin1 nos dois casos:
  IntMainDtm.pas : '  FAbacosBuild     := 0;'   -> build
                   '  FAbacosRevisao   := 0;'   -> revisao
  KPLVERSION.RC  : #VER# -> '0' | #MAJOR# -> '50'
                   #BUILD# -> build.padStart(4,'0') | #REV# -> revisao.padStart(2,'0')
                   #TAG#  -> buildTo

Uso: carimbar_versao.py <worktree> <buildTo>   (ex.: V50B0106R0139)
     carimbar_versao.py <worktree> --restaurar
"""
import os
import subprocess
import sys

wt = sys.argv[1]
arg = sys.argv[2]

IMD = os.path.join(wt, 'Aplicacoes', 'BackOfficeDelphi', 'Interface', 'IntMainDtm.pas')
RC = os.path.join(wt, 'Aplicacoes', 'BackOfficeDelphi', 'Principal', 'KPLVERSION.RC')
RES = os.path.join(wt, 'Aplicacoes', 'BackOfficeDelphi', 'Principal', 'KPLVERSION.RES')
TRES = os.path.join(wt, 'Aplicacoes', 'BackOfficeDelphi', 'Principal', 'Resources', 'Templates.RES')

if arg == '--restaurar':
    rel = [os.path.relpath(p, wt).replace('\\', '/') for p in (IMD, RC, RES, TRES)]
    subprocess.run(['git', '-C', wt, 'checkout', '--'] + rel, check=True)
    print('restaurados: ' + ', '.join(os.path.basename(p) for p in (IMD, RC, RES, TRES)))
    raise SystemExit

buildTo = arg
build = int(buildTo[4:8])        # index.js: buildTo.substr(4,4)
revisao = int(buildTo[9:13])     # index.js: buildTo.substr(9,4)
print('buildTo=%s -> build=%d revisao=%d' % (buildTo, build, revisao))

# ---------- ajustarVersao() ----------
s = open(IMD, 'rb').read().decode('latin1')
novo = (s.replace('  FAbacosBuild     := 0;', '  FAbacosBuild     := %d;' % build)
         .replace('  FAbacosRevisao   := 0;', '  FAbacosRevisao   := %d;' % revisao))
if novo == s:
    raise SystemExit('ABORTADO: nao achei FAbacosBuild/FAbacosRevisao := 0 no IntMainDtm.pas')
open(IMD, 'wb').write(novo.encode('latin1'))
print('IntMainDtm.pas  : FAbacosBuild=%d FAbacosRevisao=%d' % (build, revisao))

# ---------- ajustarVersaoResource() ----------
r = open(RC, 'rb').read().decode('latin1')
# O RC do repo OnPremise nao tem #VER# (traz "00," fixo); o marcador que sempre existe e' #MAJOR#.
if '#MAJOR#' not in r:
    raise SystemExit('ABORTADO: KPLVERSION.RC ja esta carimbado (sem #MAJOR#) - restaure antes')
r2 = (r.replace('#VER#', '0')
       .replace('#MAJOR#', '50')
       .replace('#BUILD#', str(build).rjust(4, '0'))
       .replace('#REV#', str(revisao).rjust(2, '0'))
       .replace('#TAG#', buildTo))
open(RC, 'wb').write(r2.encode('latin1'))
for l in r2.split('\n'):
    if 'FILEVERSION' in l or 'Comments' in l:
        print('KPLVERSION.RC   :%s' % l.rstrip())
