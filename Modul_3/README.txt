AuthLab — Cyberbezpieczeństwo, Moduł 3

W katalogu głównym są pliki PDF sprawozdania i prezentacji.
Katalog zrodla zawiera pliki LaTeX, style i zrzuty z prób.
Skład zespołu znajduje się w pliku zrodla/zespol.tex.

Kompilacja PDF-ów z katalogu paczki:
  cd zrodla/sprawozdanie
  latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex
  cd ../prezentacja
  latexmk -pdf -interaction=nonstopmode -halt-on-error main.tex

Próby zespołu przeprowadzono 16.12.2026 na wersji z 14.12.2026.
Wyniki T1–T6, w tym dostęp kodem odzyskiwania, oraz zrzuty
z prób znajdują się w sprawozdaniu.
Instrukcja uruchomienia AuthLab znajduje się w README repozytorium.

Na zajęciach Tomasz wprowadza pojęcia, Andrzej przedstawia
obsługę WebAuthn w AuthLab, a Wiktor prowadzi pokaz
i porównuje ścieżki logowania. Zrzuty na slajdach umożliwiają
omówienie przebiegu, jeśli zabraknie czasu na pokaz na żywo.
