"""Gera o PDF do guia a partir do HTML (Edge headless, mesmo render usado no guia do 103091).

Uso: python gera_pdf.py <guia.html> <saida.pdf>

- O HTML referencia img/... relativo a ele; as fontes vem do Google Fonts (precisa de internet;
  --virtual-time-budget da tempo de carregar).
- Confere no fim: arquivo criado, tamanho e numero de paginas. Para conferir o visual, abrir o PDF
  (Read com pages) e olhar a capa e uma pagina com print.
"""
import os, re, shutil, subprocess, sys, tempfile

EDGE = r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    html, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    if os.path.exists(out):
        os.remove(out)
    prof = tempfile.mkdtemp(prefix='edgepdf_')
    try:
        subprocess.run([EDGE, '--headless=new', '--disable-gpu', '--no-pdf-header-footer',
                        '--virtual-time-budget=8000', f'--user-data-dir={prof}',
                        f'--print-to-pdf={out}', 'file:///' + html.replace('\\', '/')],
                       capture_output=True, timeout=180)
    finally:
        shutil.rmtree(prof, ignore_errors=True)
    if not os.path.exists(out):
        sys.exit('PDF nao foi gerado (Edge aberto com o mesmo perfil? caminho com caracteres especiais?)')
    data = open(out, 'rb').read()
    paginas = len(re.findall(rb'/Type\s*/Page[^s]', data))
    print(f'{out}: {len(data) // 1024} KB, {paginas} paginas')


if __name__ == '__main__':
    main()
