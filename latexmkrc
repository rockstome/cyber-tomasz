# Uruchom `latexmk` w katalogu głównym repozytorium:
# buduje 6 PDF-ów (po sprawozdaniu i prezentacji z każdego modułu)
# do katalogu głównego. Pliki pomocnicze trafiają do .aux/ obok źródeł.
# Sprzątanie: `latexmk -c` (pomocnicze) lub `latexmk -C` (także PDF-y).

@default_files = (
    'Modul_1/sprawozdanie/M1_Sprawozdanie_MFA_Fatigue.tex',
    'Modul_1/prezentacja/M1_Prezentacja_MFA_Fatigue.tex',
    'Modul_2/sprawozdanie/M2_Sprawozdanie_MFA_Windows.tex',
    'Modul_2/prezentacja/M2_Prezentacja_MFA_Windows.tex',
    'Modul_3/sprawozdanie/M3_Sprawozdanie_AuthLab.tex',
    'Modul_3/prezentacja/M3_Prezentacja_AuthLab.tex',
);

$pdf_mode = 1;      # pdflatex
$do_cd    = 1;      # kompilacja w katalogu pliku .tex (ścieżki względne do media/)
$out_dir  = '../..'; # względem katalogu pliku .tex => katalog główny
$aux_dir  = '.aux';
$pdflatex = 'pdflatex -interaction=nonstopmode -halt-on-error -file-line-error %O %S';
