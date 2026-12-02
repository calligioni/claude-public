// Compila o ABACOS.exe de um worktree pelo dcc32 (mesmo caminho do CI/CD em ProcessosKPL\kpl-devops),
// sem abrir a IDE: tools/prepararDcc32.js monta as junctions em C:\DCC32 e gera o ABACOS.cfg (git-ignored).
//
// Uso: node compila-dcc32.js <worktree> [build revisao] [--govexp-fix <repoPrincipal>]
//   <worktree>      caminho Windows (com barras invertidas), ex.: F:\DEV\adriano.calligioni\wt\100293_on
//   build revisao   (opcional) grava FAbacosBuild/FAbacosRevisao no IntMainDtm.pas SO durante a compilacao,
//                   para o exe abrir na base local cuja TGEN_VERCTR exige versao (ex.: ON local = 106 94).
//                   O arquivo e SEMPRE restaurado byte a byte no fim - nunca commitar esse ajuste.
//   --govexp-fix    (Cloud) copia temporariamente o GOVEXP_NFEGER_L.pas corrigido da branch
//                   KPL_Fix_CompilacaoConjuntoStatus539_CLOUD_98182 (conjunto Delphi 5 <= 255) e restaura com
//                   git checkout no fim. Use enquanto o PR 12786 nao estiver na baseline.
const path = require('path');
const fs = require('fs');
const cp = require('child_process');

const DEVOPS = process.env.KPL_DEVOPS || 'F:\\DEV\\adriano.calligioni\\ProcessosKPL\\kpl-devops';
const GOVEXP_BRANCH = 'origin/KPL_Fix_CompilacaoConjuntoStatus539_CLOUD_98182';
const GOVEXP_REL = 'Aplicacoes/BackOfficeDelphi/Integracao/Governo/GOVEXP_NFEGER_L.pas';

const args = process.argv.slice(2);
let govexpRepo = null;
const gi = args.indexOf('--govexp-fix');
if (gi >= 0) { govexpRepo = args[gi + 1]; args.splice(gi, 2); }
const wt = args[0];
const bui = args[1];
const rev = args[2];
if (!wt) { console.log('uso: node compila-dcc32.js <worktree> [build revisao] [--govexp-fix <repoPrincipal>]'); process.exit(2); }

try { process.chdir(DEVOPS); } catch (e) { console.log('chdir ' + DEVOPS + ': ' + e.message); }
const t = require(path.join(DEVOPS, 'tools', 'prepararDcc32.js'));

const imd = path.join(wt, 'Aplicacoes', 'BackOfficeDelphi', 'Interface', 'IntMainDtm.pas');
const principal = path.join(wt, 'Aplicacoes', 'BackOfficeDelphi', 'Principal');
const govexp = path.join(wt, GOVEXP_REL);
const orig = fs.readFileSync(imd);
let code = 1;
let govexpTrocado = false;
try {
  if (bui) {
    let s = orig.toString('latin1');
    const novo = s.replace('  FAbacosBuild     := 0;', '  FAbacosBuild     := ' + bui + ';')
                  .replace('  FAbacosRevisao   := 0;', '  FAbacosRevisao   := ' + rev + ';');
    if (novo === s) console.log('AVISO: nao achei FAbacosBuild/FAbacosRevisao := 0 no IntMainDtm.pas - versao nao ajustada');
    fs.writeFileSync(imd, Buffer.from(novo, 'latin1'));
  }
  if (govexpRepo) {
    // git show devolve LF; o dcc32 do Delphi 5 exige CRLF (com LF: "Line too long (more than 1023 characters)")
    const conteudo = cp.execFileSync('git', ['-C', govexpRepo, 'show', GOVEXP_BRANCH + ':' + GOVEXP_REL], { maxBuffer: 50 * 1024 * 1024 });
    const crlf = Buffer.from(conteudo.toString('latin1').replace(/\r\n/g, '\n').replace(/\n/g, '\r\n'), 'latin1');
    fs.writeFileSync(govexp, crlf);
    govexpTrocado = true;
  }
  t.preparar(wt);
  // -Q obrigatorio: com a saida detalhada o dcc32 do Delphi 5 estoura access violation (0xC0000005) no Cloud.
  const r = cp.spawnSync(t.DCC32, ['-Q', 'ABACOS.dpr'], { cwd: principal, encoding: 'latin1', maxBuffer: 50 * 1024 * 1024 });
  const linhas = (r.stdout || '').split('\n');
  linhas.filter(function (l) { return /Fatal|Error|lines,/i.test(l); }).slice(-12).forEach(function (l) { console.log('  ' + l.trim()); });
  code = r.status;
} finally {
  fs.writeFileSync(imd, orig);   // nunca deixa o ajuste de versao no worktree
  if (govexpTrocado) {
    try { cp.execFileSync('git', ['-C', wt, 'checkout', '--', GOVEXP_REL]); } catch (e) { console.log('ATENCAO: restaurar ' + GOVEXP_REL + ' manualmente: ' + e.message); }
  }
}
const exe = path.join(principal, 'ABACOS.exe');
console.log('RESULTADO exit=' + code + ' exe=' + (fs.existsSync(exe) ? fs.statSync(exe).mtime.toISOString() + ' ' + fs.statSync(exe).size : 'NAO GERADO'));
process.exit(code || 0);
