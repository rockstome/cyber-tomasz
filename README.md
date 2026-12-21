# Cyberbezpieczeństwo — moduły 1–3

Do oddania jest 6 plików PDF w katalogu głównym (sprawozdanie i prezentacja z każdego modułu):

| Moduł | Temat | Sprawozdanie | Prezentacja |
|---|---|---|---|
| 1 | MFA Fatigue | `M1_Sprawozdanie_MFA_Fatigue.pdf` | `M1_Prezentacja_MFA_Fatigue.pdf` |
| 2 | Ochrona logowania do Windows za pomocą MFA (Rublon, Cisco Duo) | `M2_Sprawozdanie_MFA_Windows.pdf` | `M2_Prezentacja_MFA_Windows.pdf` |
| 3 | AuthLab — WebAuthn i MFA (projekt zespołowy) | `M3_Sprawozdanie_AuthLab.pdf` | `M3_Prezentacja_AuthLab.pdf` |

## Struktura

```
Modul_N/
  sprawozdanie/   MN_Sprawozdanie_*.tex, bibliografia, media/
  prezentacja/    MN_Prezentacja_*.tex, motyw Beamer (beamer*Simple.sty), media/
Modul_3/
  zespol.tex      skład zespołu (wspólny dla sprawozdania i prezentacji)
  dokumentacja/   SRS i ATD aplikacji AuthLab
```

Prezentacja modułu 3 korzysta ze zrzutów z `Modul_3/sprawozdanie/media/`.

## Kompilacja

W katalogu głównym (MiKTeX/TeX Live z `latexmk`, `pdflatex`, `bibtex`, `biber`):

```
latexmk        # buduje wszystkie 6 PDF-ów do katalogu głównego
latexmk Modul_2/prezentacja/M2_Prezentacja_MFA_Windows.tex   # tylko jeden dokument
latexmk -c     # usuwa pliki pomocnicze (katalogi .aux/)
```

Konfiguracja jest w `latexmkrc`. Pliki pomocnicze trafiają do `.aux/` obok źródeł.
Prezentacje mają datę `\today`, więc zmienia się ona przy każdej kompilacji.

Na Overleaf: wgraj zawartość wybranego katalogu (`sprawozdanie/` lub `prezentacja/`;
w module 3 cały `Modul_3/`), ustaw plik `.tex` jako główny i wybierz pdfLaTeX.

## Uwagi dla prezentujących

- Komentarze dla występujących są w poleceniach `\note`. Same notatki można
  przejrzeć, dodając przed `\begin{document}` polecenie `\setbeameroption{show only notes}`.
- Moduł 1: około 3 minut na osobę, wspólna dyskusja kolejne 3–5 minut.
- Moduł 2: zrzuty ekranu w projektach zostały zanonimizowane.
- Moduł 3: Tomasz wprowadza pojęcia, Andrzej przedstawia obsługę WebAuthn w AuthLab,
  a Wiktor prowadzi pokaz i porównuje ścieżki logowania. Zrzuty na slajdach pozwalają
  omówić przebieg, jeśli zabraknie czasu na pokaz na żywo. Próby zespołu (T1–T6, w tym
  dostęp kodem odzyskiwania) przeprowadzono 16.12.2026 na wersji z 14.12.2026;
  wyniki i zrzuty są w sprawozdaniu. Instrukcja uruchomienia AuthLab jest w README
  repozytorium aplikacji.
