# Erros Recorrentes Delphi

Base acumulativa de erros já corrigidos. Consultar antes de fazer alterações.

**Formato para novos registros:**

```
## Erro
Mensagem exata ou descrição do erro.

## Causa
Por que aconteceu.

## Correção
Como corrigir.

## Prevenção
Regra para evitar no futuro.
```

---

<!-- Última atualização: 2026-05-20 -->

## Erro: .pas e .dfm gravados com caracteres de substituição UTF-8 (EF BF BD)

## Causa
A ferramenta Write grava arquivos em UTF-8. Quando o conteúdo inclui caracteres acentuados (ó, ç, ã, õ) em contexto de projeto Delphi 5 (ISO-8859-1), os bytes ficam como `EF BF BD` (U+FFFD — replacement character) em vez dos bytes Latin-1 corretos. O `file` detecta o arquivo como `utf-8` por causa desses bytes. Delphi 5 não consegue abrir o DFM corretamente.

## Correção
1. **Nunca usar Write/Edit para arquivos .pas/.dfm KPL** — seguir `encoding.md`.
2. Para restaurar arquivo .pas corrompido que existia antes: `git checkout <commit-original> -- arquivo.pas` (restaura ISO-8859-1), depois adicionar as mudanças novas via PowerShell com `[System.Text.Encoding]::GetEncoding(28591)`.
3. Para recriar arquivo .pas/.dfm novo corrompido: usar PowerShell com `[char]0xF3` (ó), `[char]0xE7` (ç), `[char]0xE3` (ã), `[char]0xF5` (õ) e `WriteAllBytes($path, $enc.GetBytes($content))`.
4. Verificar: `file --mime-encoding arquivo.pas` deve retornar `iso-8859-1`. Buscar `EF BF BD` em sequência nos bytes para confirmar ausência de corruption.

## Prevenção
- Nunca usar Write/Edit em arquivos .pas/.dfm do projeto KPL.
- Ao criar arquivo .pas/.dfm novo: usar PowerShell com `GetEncoding(28591)` e variáveis `[char]0xNNNN` para os acentos.
- Sempre verificar encoding com `file --mime-encoding` após qualquer escrita.


---

<!-- Ultima atualizacao: 2026-05-21 -->

## Erro: "error creating form: identifier expected on line N" ao abrir formulario DFM

## Causa
O arquivo .dfm contem comentarios no estilo Pascal { --- texto --- }. O parser de DFM do Delphi nao suporta comentarios - ele espera sempre um identificador (object, inherited, end, ou nome de propriedade). Qualquer { invalida o parse.

## Correcao
Remover todas as linhas de comentario { } do .dfm via PowerShell (preservar encoding ISO-8859-1):
`powershell
System.Text.UTF8Encoding = [System.Text.Encoding]::GetEncoding(28591)
 = [System.IO.File]::ReadAllText(C:\Users\adriano.calligioni\.claude\delphi-knowledge\error-patterns.md, System.Text.UTF8Encoding)
 = ( -split "
") | Where-Object {  -notmatch '^\s*\{[^}]*\}\s*$' }
[System.IO.File]::WriteAllText(C:\Users\adriano.calligioni\.claude\delphi-knowledge\error-patterns.md, ( -join "
"), System.Text.UTF8Encoding)
`

## Prevencao
- Nunca adicionar comentarios { } em arquivos .dfm.
- Comentarios em .dfm sao invalidos - qualquer anotacao deve ir no .pas correspondente.
- O IDE do Delphi nao escreve comentarios no .dfm; se aparecer, foi adicionado manualmente/por ferramenta externa.

---

<!-- Última atualização: 2026-06-12 -->

## Erro: [Fatal Error] arquivo.pas(1): Line too long (more than 1023 characters)

## Causa
O `sed -i` do Git Bash (Windows) converteu as quebras de linha de CRLF para LF ao editar o arquivo. O compilador Delphi 5 exige CRLF; com LF puro ele não reconhece as quebras e trata o arquivo como uma linha gigante. O encoding Latin-1 permanece intacto — só os `\r` somem, então o `file` continua mostrando `iso-8859-1`, mas sem o sufixo "with CRLF line terminators".

## Correção
```bash
unix2dos -q arquivo.pas   # restaura CRLF sem tocar nos bytes Latin-1
file arquivo.pas          # confirmar: "ISO-8859 text, with CRLF line terminators"
```

## Prevenção
- Após QUALQUER `sed -i` em arquivo .pas/.dfm/.sql do KPL, rodar `unix2dos -q` no arquivo.
- Preferir Perl com handles `:raw` e `\r\n` explícito para edições — não altera as quebras das demais linhas.
- Na verificação pós-edição usar `file arquivo` (não só `--mime-encoding`): a saída precisa conter "with CRLF line terminators".
---

<!-- Última atualização: 2026-07-15 -->

## Erro: Botões Inserir/Abrir/Excluir de toolbar de aba (fdr auxiliar) não fazem nada ao clicar

## Causa
`TMxFormDataRepository2000` auxiliar (grids filhas em abas de um M form) exige `CreatePopupsMenu` em runtime — é esse método que faz `Button.OnClick := PopUpItemClick`. A base `TFrmIntManutencao` (via IntBase) só chama `CreatePopupsMenu` para o `fdrMain`; fdrs auxiliares ficam sem hook de clique. Também é obrigatório `OnExecAction` atribuído no DFM — o componente não executa a ação sozinho, apenas dispara o evento.

## Correção
```pascal
procedure TFrmXXX_M.DoCreate;
begin
  inherited DoCreate;
  fdrFilha1.CreatePopupsMenu;   // liga OnClick dos botões da coleção Actions
  fdrFilha2.CreatePopupsMenu;
  ...
end;
```
E no DFM de cada fdr auxiliar: `OnExecAction = fdrChildExecAction` (handler que despacha Insert/Update/Delete — copiar de `IntManutencaoPage.DoFdrAuxExec*Action`).

## Prevenção
- Ao herdar de `TFrmIntManutencao` pura com fdrs auxiliares: sempre os 3 passos — Actions no DFM + OnExecAction no DFM + CreatePopupsMenu no DoCreate.
- Alternativa: herdar de `TFrmIntManutencaoPage`/`Batch`, que já fazem loop de `CreatePopupsMenu` em todos os fdrs e têm o dispatcher pronto (`DoFdrAuxExec*Action` virtuais).
- Detectado na atividade DEVOPS-92023 (COMCAD_REFTRI_M).

---

<!-- Última atualização: 2026-07-15 -->

## Erro: Coluna descritiva vinda de JOIN fica vazia na grid logo após inserir o registro

## Causa
Coluna de exibição (ex: `CATF_COD_NOM`) resolvida por JOIN no SELECT do TMxDataSet só é preenchida no fetch. Após o INSERT via stored procedure, o buffer em memória contém apenas os campos digitados — o valor do JOIN só aparece após requery (fechar/reabrir ou refiltrar o pai).

## Correção
Usar campo **fkLookup** em vez de coluna no SELECT (padrão KPL — ex: COMCAD_PROSER_D, DEG1_NOM):
1. Dataset lookup aberto no DoCreate (ex: `dsCATFIS` com `CATF_COD` + coluna composta `CATF_COD_NOM`).
2. Campo persistido no dataset da grid: `FieldKind = fkLookup`, `KeyFields = 'CATF_COD'`, `LookupDataSet = dsCATFIS`, `LookupKeyFields = 'CATF_COD'`, `LookupResultField = 'CATF_COD_NOM'`, `Lookup = True`.
3. Remover o JOIN/coluna do SELECT.
O lookup é resolvido em memória a partir da FK do buffer — aparece imediatamente após o Post.

## Prevenção
- Atenção: campos persistidos exigem member no .pas e, ao persistir UM campo, TODOS os campos do SELECT precisam ser persistidos.
- Detectado na atividade DEVOPS-92023 (COMCAD_REFTRI_M, grid de Chaves de Tributação).

---

<!-- Última atualização: 2026-08-06 -->

## Erro: impressão duplicada (N²) ao chamar TKCDs.DoDataRowToXML dentro de um laço de registros

## Causa
`TKCDs.DoDataRowToXML` (overload com `var pRetorno: TStringArray`) **não** monta o XML da linha atual.
Internamente ele faz `pDataSetCurrentRow.First` e percorre `while not Eof`, incluindo todo registro com
`CHCK_CHR_SN = 'S'`, e devolve um **array com um XML por etiqueta**. Chamá-lo dentro de um
`while not dsMain.Eof` gera o array completo em cada iteração (N² impressões) e ainda reposiciona
o cursor, quebrando o laço externo.

## Correção
Chamar **uma única vez**, fora do laço, e iterar o array retornado:
```pascal
TKCDs.CheckAllRecords(dtsGrd1, True);          // marca o que deve entrar no XML
if TKCDs.DoDataRowToXML(timpEtiqueta, dsMain, nil, vUninCod, vEtqtCod,
                        vXmlEtiqueta, vQtdEtiq, vSereCod) then
  for x := 0 to High(vXmlEtiqueta) do
    TKCDs.DoEnviarFilaImpressao(timpEtiqueta, '0', vXmlEtiqueta[x],
                                vTemiCod, vTaggCod, vImprCod, 1, 'log');
```
Referência do padrão correto: `GENIMP_ETQTER_P.PAS` (~linha 340).

## Prevenção
- Antes de usar helper de `TKCDs`/`TKCStr`, ler a implementação em `Interface\IntEspecial.pas` —
  vários helpers percorrem o dataset inteiro em vez de agir na linha corrente.
- Detectado na atividade DEVOPS-94578 (COMMOV_ETINOT_P, impressão por leitura do Unitizador).

---

## Erro: TKCDs.ListChecked descarta valores por deduplicação via substring

## Causa
`ListChecked(pDataSource, pFieldKey, pStrZero, pField, pDistinct=True)` monta uma string separada por
vírgula e aplica o distinct com `Pos(vValue, Result) = 0`. Sendo comparação de **substring**, um
`NOTF_COD = 123` é considerado já presente quando a lista contém `12` — e o valor é silenciosamente perdido.

## Correção
Para IDs numéricos, coletar com match exato:
```pascal
dsMain.DisableControls;
try
  dsMain.First;
  while (not dsMain.Eof) do
  begin
    if (vNotas.IndexOf(dsMainNOTF_COD.AsString) < 0) then
      vNotas.Add(dsMainNOTF_COD.AsString);
    dsMain.Next;
  end;
  dsMain.First;
finally
  dsMain.EnableControls;
end;
```

## Prevenção
- `ListChecked` é aceitável para checagem de cardinalidade (`Count > 1`), não para montar a lista
  definitiva de chaves a processar.
- Detectado na atividade DEVOPS-94578 (COMMOV_ETINOT_P).

---

## Erro: Edit/Write corrompe encoding de arquivos .SQL do KPL (ISO-8859-1 → UTF-8)

## Causa
As ferramentas Edit e Write do Claude Code gravam em UTF-8. Os arquivos SQL do KPL estão em ISO-8859-1 com CRLF. Ao usar Edit para alterar um .SQL, todo o arquivo é regravado em UTF-8, corrompendo acentos (ç→Ã§, ã→Ã£, etc.) e potencialmente quebrando o deploy via sqlcmd.

## Correção
1. Restaurar o encoding original: `git checkout -- arquivo.SQL`
2. Reaplicar a correção via Perl com handles `:raw` e `\r\n` explícito:
```perl
perl -e '
  open(my $fh, "<:raw", $ARGV[0]) or die;
  my $c = do { local $/; <$fh> }; close $fh;
  # substituição com \r\n explícito no replacement
  $c =~ s/\Qold text\E/new text/;
  open(my $out, ">:raw", $ARGV[0]) or die;
  print $out $c; close $out;
' arquivo.SQL
```
3. Verificar: `file arquivo.SQL` deve mostrar `ISO-8859 text, with CRLF line terminators`

## Prevenção
- NUNCA usar Edit/Write para arquivos .SQL do KPL — mesma regra dos .pas/.dfm.
- Usar Perl com `:raw` para edições pontuais.
- Usar PowerShell com `[System.Text.Encoding]::GetEncoding(28591)` para edições multi-linha.
- Detectado na atividade DEVOPS-94893 (correção de timeout em pInserirPedidoPLT).

---

## Erro: ENTER do leitor de código de barras não dispara nada no campo de filtro

## Causa
`TFrmIntBase.CodigoExternoKeyPressPesquisa` (usado como `OnKeyPress` em vários filtros) é um
**sanitizador de caracteres**: aceita apenas `[#37, #42, #45, #46, #47, #48..#57, #65..#90, #92, #95, #97..#122]`
e zera todo o resto. `#13` não está no conjunto, então o ENTER emitido pelo leitor USB é engolido.

## Correção
Handler próprio que trata `#13` antes de sanitizar:
```pascal
procedure TFrm...edtUNITIZADORKeyPress(Sender: TObject; var Key: Char);
begin
  inherited;
  if (Key = #13) then
  begin
    Key := #0;
    DoBuscarUnitizador(Trim(edtUNITIZADOR.Text));
    Exit;
  end;
  if (Key in [#97..#122]) then Key := Chr(Ord(Key)-32);      // UpperCase
  if not (Key in [#37, #42, #45, #46, #47, #48..#57, #65..#90, #92, #95]) then Key := #0;
end;
```

## Prevenção
- Reusar `CodigoExternoKeyPressPesquisa` só quando não se precisa do ENTER como gatilho.
- Detectado na atividade DEVOPS-94578 (COMMOV_ETINOT_P).

---

## Erro: substituição automática de acentos corrompe identificadores Pascal

## Contexto
Arquivos `.pas` do KPL são **iso-8859-1** e as ferramentas Edit/Write convertem para UTF-8,
destruindo os acentos. A saída é editar por script (`sed`/`python`). O risco aparece ao
tentar "consertar" acentos depois, com substituição global.

## Causa
Um `replace('classificacao', 'classificação')` aplicado ao bloco inteiro atinge também os
**identificadores**, porque nome de método e texto de mensagem compartilham as palavras:

```pascal
function TFrm...MontaChaveClassificação: string;            // <- quebrado
vLançamento := Trim(dsCtaDocPLAL_DES.AsString);             // <- quebrado
```

A declaração no `private` fica `MontaChaveClassificacao` e a implementação
`MontaChaveClassificação` → erro de compilação (ou pior, se o Delphi aceitar o
identificador acentuado, dois símbolos diferentes).

## Correção
Escrever os acentos **literais** direto na string do script (arquivo do script em UTF-8,
gravando o destino com `io.open(..., encoding='latin-1', newline='')`), com identificadores
Pascal em ASCII puro. Nunca fazer substituição cega depois.

## Prevenção
- Regra: identificador em ASCII, acento só em comentário e literal de string.
- Conferência objetiva — listar as linhas adicionadas que têm acento e checar que **toda**
  uma delas está em `//` ou entre apóstrofos:
  ```bash
  git diff -U0 <arquivo> | iconv -f ISO-8859-1 -t UTF-8 \
    | grep "^+" | grep -v "^+++" | sed 's/^+//' | grep -P "[À-ÿ]"
  ```
- Conferir também que declaração e implementação batem:
  ```bash
  iconv -f ISO-8859-1 -t UTF-8 <arquivo> | grep -n "NomeDoMetodo"
  ```
- Detectado na atividade DEVOPS-98188 (FINMOV_DOCPAR_D).

## `IN [a, b]` com valor > 255 — "Constant expression violates subrange bounds"

- Sets em Delphi (`x in [204, 539]`) só aceitam ordinais 0..255. Um literal acima de 255
  no conjunto quebra a compilação: `Constant expression violates subrange bounds`.
- Regra: para testar inteiros que podem passar de 255 (ex.: cStat da SEFAZ), usar
  comparações explícitas: `(x = 204) or (x = 539)` — nunca `x IN [204, 539]`.
- O código legado usa `IN [204]` (funciona por acaso, pois 204 < 256); ao ESTENDER uma
  lista dessas com valor ≥ 256, converter para `or`.
- Detectado na atividade DEVOPS-98182 (GOVEXP_NFEGER_L.pas, cStat 539).
