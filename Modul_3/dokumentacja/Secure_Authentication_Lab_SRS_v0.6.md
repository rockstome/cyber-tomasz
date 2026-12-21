# Secure Authentication Lab

## Software Requirements Specification (SRS)

**Wersja:** 0.6  
**Data:** 30 listopada 2026  
**Status:** wymagania projektowe — stan po CP7; CP0–CP5 i CP7 zakończone, CP6 do realizacji  
**Typ projektu:** Edukacyjna aplikacja webowa

### 1. Cel i zakres projektu

Celem projektu jest opracowanie lokalnej aplikacji webowej służącej do nauki projektowania, implementowania oraz testowania bezpieczeństwa mechanizmów uwierzytelniania.

Aplikacja udostępnia zarządzanie kontami użytkowników, uwierzytelnianie hasłem, obsługę sesji oraz MFA z wykorzystaniem TOTP i WebAuthn. Rozszerzenie CP4 obejmuje zaimplementowane usernameless passwordless z WebAuthn i wymaganą lokalną weryfikacją użytkownika (UV). Udostępnia również kody odzyskiwania, awaryjny reset MFA i analizę zdarzeń uwierzytelniania. Demonstracja podatności pozostaje zakresem CP6.

Projekt ma charakter edukacyjny, nieprodukcyjny. Nie jest systemem IAM ani MFA Gateway i nie służy do zabezpieczania zewnętrznych aplikacji.

### 2. Wymagania funkcjonalne

#### 2.1. Konta użytkowników i hasła — MUST

- Rejestracja użytkowników z unikalną nazwą użytkownika i hasłem.
- Logowanie i wylogowywanie.
- Przechowywanie haseł w postaci hashy Argon2id.
- Zmiana hasła z potwierdzeniem dotychczasowego hasła.
- Status konta (`is_active`) i blokowanie dostępu kont nieaktywnych.
- Ochrona zasobów wymagających uwierzytelnienia.

#### 2.2. Zarządzanie sesjami — MUST

- Tworzenie, weryfikowanie i unieważnianie sesji.
- Przechowywanie stanu sesji po stronie serwera.
- Bezpieczne identyfikatory sesji przekazywane przez cookies.
- Wygasanie sesji, rotacja identyfikatorów i obsługa wylogowania.
- Rozróżnienie uwierzytelnienia częściowego (oczekiwanie na MFA) od pełnego.
- Podstawowy podgląd aktywnych sesji użytkownika.

#### 2.3. Wieloskładnikowe uwierzytelnianie — MUST

**TOTP (RFC 6238):**

- Rejestracja metody za pomocą sekretu i kodu QR.
- Aktywacja po weryfikacji poprawnego kodu.
- Weryfikacja kodów TOTP podczas logowania.
- Ochrona przed ponownym wykorzystaniem zaakceptowanego kodu.
- Bezpieczne wyłączenie metody.

**WebAuthn / FIDO2:**

- Rejestracja poświadczeń WebAuthn (passkeys oraz kompatybilne klucze sprzętowe obsługujące discoverable credentials i UV).
- Wymaganie discoverable credentials i UV w opcjach rejestracji; serwer weryfikuje UP i UV podczas rejestracji i uwierzytelniania.
- Krótkotrwałe, jednorazowe challenge powiązane z właściwym kontekstem i typem operacji.
- Weryfikacja challenge, origin, RP ID i pozostałych wymaganych parametrów protokołu.
- Uwierzytelnianie WebAuthn jako drugi składnik po haśle.
- Obsługa wielu poświadczeń przypisanych do użytkownika.
- Przegląd i usuwanie zarejestrowanych poświadczeń.
- Aktualizacja odpowiednich metadanych po uwierzytelnieniu.

Podstawowy przepływ: **hasło → TOTP, WebAuthn lub dostępny kod odzyskiwania → uwierzytelniona sesja**. Jeśli konto nie wymaga MFA, poprawne hasło może zakończyć logowanie.

**Zarządzanie metodami MFA (wspólne wymagania CP4):**

- Dodanie lub usunięcie poświadczenia WebAuthn wymaga pełnej sesji i aktualnego hasła. Jeśli konto ma już MFA, wymagany jest także świeży dowód istniejącej metody (TOTP albo WebAuthn z UV); nowy klucz nie może być takim dowodem.
- Dodawanie TOTP na koncie posiadającym WebAuthn wymaga również świeżego dowodu istniejącego WebAuthn; dotychczasowa aktywacja TOTP wymaga potwierdzenia nowym OTP. Wyłączenie TOTP nadal wymaga hasła i świeżego OTP tej metody.
- Dowód reautoryzacji jest jednorazowy, krótkotrwały i związany z sesją oraz konkretną operacją (i poświadczeniem docelowym przy usuwaniu). Po udanej zmianie odwołujemy wszystkie sesje konta i zapisujemy audyt atomowo. Inne metody pozostają nienaruszone. Usunięcie ostatniej aktywnej metody MFA unieważnia także zestaw kodów odzyskiwania. UI ostrzega przed usunięciem ostatniej metody MFA.
- Zmiana hasła zachowuje poświadczenia MFA. Brak dostępnej metody nie uprawnia do obejścia weryfikacji.

#### 2.3.1. Usernameless passwordless WebAuthn — SHOULD

- Logowanie z anonimowej strony logowania, bez wpisywania nazwy użytkownika ani hasła do aplikacji, przy wykorzystaniu wcześniej zarejestrowanego discoverable passkey.
- Wspólne poświadczenie dla WebAuthn jako drugiego składnika i passwordless; wybór konta przez authenticator, identyfikacja po `credential_id` i obowiązkowym zgodnym `userHandle`.
- Wymagana kryptograficzna weryfikacja odpowiedzi, UP i UV oraz kontrola aktywności konta. Poprawne passwordless z UV kończy uwierzytelnienie bez dodatkowego TOTP, zgodnie z przyjętą polityką; nie jest obejściem MFA. Brak UV nie może prowadzić do wystawienia sesji.
- Anonimowy kontekst przeglądarki nie jest sesją uwierzytelnioną. Challenge musi być jednorazowy, ograniczony czasowo, powiązany z przeglądarką i typem operacji. Wystawienie nowej pełnej sesji, zużycie challenge, metadane i audyt sukcesu są atomowe.
- CSRF, kontrola originu, neutralne komunikaty i ograniczenia prób anonimowych obowiązują również dla tej ścieżki; nie może ona nadpisywać ważnej sesji pełnej ani częściowej przedstawionej w żądaniu. Niezależne równoległe logowania anonimowe, zanim klient otrzyma cookie sesyjne, nie są w obecnej wersji w pełni serializowane; jest to jawne ograniczenie opisane w ATD i rejestrze ryzyk.
- Rejestracja kont nadal wymaga hasła; nie implementujemy passwordless signup, usuwania hasła ani conditional UI. Funkcja została zaimplementowana w CP4-08, a testy bezpieczeństwa przewidziano w CP4-09. Jest domyślnie wyłączona; oba endpointy muszą respektować flagę konfiguracyjną. Włączenie na potrzeby lokalnej demonstracji wymaga zaliczenia testów bezpieczeństwa i akceptacji znanych ograniczeń.

UV może oznaczać lokalny PIN lub biometrię; serwer nie otrzymuje tych danych. Samo UP nie wystarcza. Nie deklarujemy konkretnego poziomu AAL ani sprzętowego powiązania każdego passkey. Odporność na phishing dotyczy poprawnego przepływu WebAuthn, a nie całego konta, jeśli dostępne są słabsze alternatywy.

#### 2.4. Odzyskiwanie MFA — SHOULD (zrealizowane w CP7)

- Na koncie z aktywnym TOTP lub WebAuthn użytkownik może świadomie wygenerować zestaw dziesięciu losowych jednorazowych kodów (128 bitów entropii każdy). Kody są wyświetlane tylko po udanym zapisie; baza przechowuje wyłącznie ich hashe SHA-256, nie jawne wartości.
- Kod zastępuje niedostępny drugi składnik wyłącznie po poprawnej weryfikacji hasła, w ważnej sesji `pending_mfa` właściwego konta z aktywnym MFA. Zużycie kodu, rotacja sesji i audyt sukcesu są atomowe; błędny, cudzy, zużyty lub unieważniony kod nie daje dostępu. Obowiązuje wspólny limiter prób MFA.
- Pierwsze wydanie, regeneracja i unieważnienie zestawu wymagają pełnej sesji, aktualnego hasła oraz świeżego dowodu aktywnego TOTP albo WebAuthn z UV. Dowód jest jednorazowy, krótkotrwały i związany z operacją, sesją oraz aktualną konfiguracją konta i zestawem kodów. Sam kod odzyskiwania nie autoryzuje tych operacji.
- Regeneracja zastępuje cały zestaw; usunięcie ostatniej podstawowej metody MFA usuwa kody. Zmiany zestawu unieważniają wszystkie sesje i są audytowane atomowo. Panel pokazuje liczbę wydanych i dostępnych kodów, bez możliwości ponownego odczytu ich wartości.
- Po logowaniu awaryjnym użytkownik może w ciągu maksymalnie 5 minut wykonać awaryjny reset MFA w tej samej sesji, także po wykorzystaniu ostatniego kodu. Wymagane są ważny serwerowy dowód resetu, ponowna weryfikacja aktualnego hasła i świadome potwierdzenie konsekwencji. Dowód nie stanowi ogólnego uprawnienia do zarządzania MFA.
- Awaryjny reset usuwa TOTP (również draft), wszystkie poświadczenia WebAuthn, kody odzyskiwania, powiązane granty, challenge i dowody resetu oraz unieważnia wszystkie sesje w jednej transakcji z audytem. Zachowuje konto, hasło i historię. Po resecie użytkownik loguje się hasłem i może ponownie skonfigurować MFA; do tego czasu konto nie ma aktywnego MFA.
- Operacje HTTP podlegają kontroli sesji, CSRF, originu, walidacji danych i ochronie przed cache. Kody i ich hashe nie są zapisywane w dzienniku zdarzeń.

Funkcja została zrealizowana; priorytet SHOULD pozostaje historycznym priorytetem wymagania. Reset MFA nie jest resetem zapomnianego hasła. Bez dostępnej metody i ważnego kodu nie ma samoobsługowej ścieżki odzyskiwania.

#### 2.5. Metadane i audyt — MUST

Aplikacja udostępnia prosty panel bezpieczeństwa prezentujący:

- Dane konta i jego status.
- Skonfigurowane metody MFA i ich podstawowe metadane.
- Aktywne sesje.
- Stan zestawu kodów odzyskiwania i dostępność awaryjnego resetu w uprawnionej sesji.
- Ostatnie zdarzenia bezpieczeństwa.

Rejestrowane zdarzenia obejmują udane, nieudane i ograniczone próby logowania, poprawną weryfikację hasła przed MFA, operacje MFA, zmiany hasła, wylogowanie, logowanie awaryjne, generowanie/unieważnianie kodów i awaryjny reset MFA.

- Historia pokazuje ostatnie 20 zdarzeń dotyczących wyłącznie aktualnego konta; próba hasłowa może dotyczyć konta mimo braku zweryfikowanej tożsamości wykonawcy. Zdarzenia bez ustalonego konta docelowego nie są dostępne w historii.
- Odpowiedź przy aktywnym ograniczeniu hasłowym jest jawna (HTTP 429 i Retry-After), neutralna względem istnienia konta przy równym stanie limitera. Pozostałe nieudane próby zachowują neutralną odpowiedź 401.
- Pełna sesja i audyt sukcesu nie mogą powstać przed zakończeniem wymaganej weryfikacji; mutacje bezpieczeństwa i ich audyt sukcesu są atomowe. Odczyt historii, sesji i MFA nie ujawnia sekretów i nie pozwala wybrać cudzego konta.

Każde zdarzenie może zawierać czas, typ, użytkownika, metodę uwierzytelniania, adres IP i User-Agent. Zakres danych musi być ograniczony do informacji przydatnych diagnostycznie i edukacyjnie.

#### 2.6. Profile bezpieczeństwa — SHOULD

Aplikacja powinna przewidywać trzy konfigurowalne profile:

- **LOW:** celowo osłabione wybrane zabezpieczenia.
- **MID:** częściowo wdrożone zabezpieczenia.
- **HIGH:** poprawna implementacja referencyjna.

Profile posłużą do demonstracji zagadnień Brute Force and Weak Passwords, Session Hijacking oraz Authentication Bypass.

Nie jest wymagana odrębna implementacja każdego mechanizmu dla wszystkich trzech profili. Macierz planowanych demonstracji określa Penetration Testing Plan v0.6. Obecnie działa tylko HIGH; wdrożenie LOW/MID i testy porównawcze pozostają zakresem CP6.

Mechanizmy kryptograficzne, UP/UV, kontrola challenge, originu, powiązania poświadczeń z kontem, anonimowe limitowanie, bezpieczne zarządzanie metodami MFA i mechanizmy odzyskiwania pozostaną poprawne niezależnie od profilu. Tryby podatne będą wykorzystywane wyłącznie na lokalnych kontach testowych.

#### 2.7. Reset zapomnianego hasła — COULD

Niezrealizowany opcjonalny mechanizm demonstracyjny, niewymagający integracji z e-mailem ani SMS-em:

- Generowanie jednorazowego tokenu resetowania hasła przez lokalne narzędzie CLI.
- Przechowywanie hasha tokenu i terminu jego ważności.
- Formularz umożliwiający ustawienie nowego hasła po weryfikacji tokenu.
- Jednorazowość tokenu i unieważnienie dotychczasowych sesji po resecie.
- Zachowanie skonfigurowanych metod MFA.

Rozwiązanie zakłada zaufanego operatora posiadającego lokalny dostęp do CLI. Nie jest samoobsługowym mechanizmem odzyskiwania tożsamości.

### 3. Wymagania niefunkcjonalne

1. **Środowisko:** aplikacja działa lokalnie, wyłącznie na interfejsie loopback.
2. **Architektura:** prosty modularny monolit z czytelnym podziałem odpowiedzialności.
3. **Bezpieczeństwo:** profil HIGH stosuje uznane praktyki zabezpieczania uwierzytelniania, sesji, CSRF, przechowywania sekretów i ograniczania prób logowania.
4. **Dane:** SQLite z zachowaniem integralności referencyjnej oraz bezpiecznego dostępu do danych.
5. **Prywatność:** brak haseł, sekretów TOTP, kodów odzyskiwania i ich hashy, tokenów, surowych identyfikatorów sesji, challenge, identyfikatorów poświadczeń i pełnych payloadów WebAuthn w logach; klucze prywatne pozostają po stronie authenticatora.
6. **Testowalność:** testy jednostkowe, integracyjne i wybrane scenariusze bezpieczeństwa.
7. **Prostota:** brak konieczności konteneryzacji, CI/CD i zewnętrznych usług.
8. **Interfejs:** prosty, czytelny i responsywny interfejs webowy, bez rozbudowanych frameworków frontendowych; spójne formularze, widoczny focus i czytelne stany operacji. Uporządkowanie UI w CP5-04. WebAuthn testowany w zaufanym kontekście `http://localhost:8000`, z ustaloną konfiguracją RP ID/origin i rzeczywistym kompatybilnym authenticatoriem.

### 4. Technologie i ograniczenia

| Obszar | Technologia |
|---|---|
| Backend | Python, FastAPI, Uvicorn |
| Frontend | HTML, CSS, JavaScript, Jinja2; python-multipart (formularze) |
| Baza danych | SQLite |
| Dostęp do danych | SQLAlchemy Core |
| Haszowanie haseł | argon2-cffi |
| TOTP | PyOTP |
| WebAuthn | Duo Labs py_webauthn |
| QR | Segno |
| Szyfrowanie sekretów | cryptography / Fernet |
| Testy | pytest, klient HTTP TestClient (httpx2), Playwright, Node.js `node --test` |
| Kontrola wersji | Git |

Projekt nie zakłada LDAP, RADIUS, OIDC, reverse proxy, Adaptive MFA, wielodostępnego IAM ani wdrożenia produkcyjnego.

### 5. Kryteria akceptacji

**Zakres obowiązkowy (MUST):**

1. Użytkownik może utworzyć konto, zalogować się, zmienić hasło i wylogować.
2. Nieaktywne konta nie mogą uzyskać dostępu do chronionych zasobów.
3. System prawidłowo tworzy, weryfikuje, wygasza i unieważnia sesje.
4. Użytkownik może skonfigurować TOTP oraz uwierzytelnić się przy jego użyciu.
5. Użytkownik może zarejestrować i wykorzystać poświadczenie WebAuthn.
6. W HIGH dostęp do zasobów wymagających MFA następuje dopiero po zakończeniu weryfikacji; planowane kontrolowane wyjątki CP6 nie dotyczą zarządzania MFA ani recovery.
7. Panel prezentuje podstawowe informacje o metodach MFA, sesjach i zdarzeniach.
8. Kluczowe funkcjonalności posiadają testy automatyczne.

**Zakres dodatkowy (SHOULD):** usernameless passwordless, recovery MFA oraz demonstracyjne profile zabezpieczeń powinny zostać zrealizowane w miarę dostępnego czasu. Passwordless zostało zaimplementowane w CP4; warunkiem akceptacji i kontrolowanego włączenia są:

1. Logowanie wcześniej zarejestrowanym passkey bez loginu i hasła, z wymaganą UV, na właściwe konto.
2. Odmowa przy braku UV, nieznanym/usuniętym poświadczeniu, niezgodnym `userHandle`, błędnym podpisie, challenge lub originie i przy próbach replay.
3. Ochrona anonimowego kontekstu, CSRF i limitowania; brak sesji przed sukcesem, atomowe wystawienie nowej sesji i audyt.
4. Testy CP4-09, pełna regresja oraz rzeczywisty test przeglądarkowy. Jeśli funkcja odroczona, dokumentujemy to i pozostawiamy ją wyłączoną.

**Odzyskiwanie MFA (SHOULD) — kryteria akceptacji CP7:**

1. Wydanie, regeneracja i unieważnienie zestawu wymagają świeżej autoryzacji; w bazie pozostają wyłącznie hashe, poprzedni zestaw nie działa.
2. Właściwy kod działa jeden raz, tylko dla właściwego konta i sesji częściowej; nieprawidłowe próby nie tworzą sesji, a równoległe użycie tego samego kodu może zakończyć się sukcesem najwyżej raz.
3. Awaryjny reset jest dostępny wyłącznie po logowaniu kodem, w uprawnionej sesji i po ponownej weryfikacji hasła; działa także przy ostatnim kodzie. Wszystkie sesje i konfiguracja MFA zostają unieważnione, konto i hasło pozostają.
4. Testy obejmują reautoryzację, izolację kont, CSRF/origin, wygaśnięcie, replay, współbieżność, rollback i audyt bez sekretów.

Reset zapomnianego hasła pozostaje COULD. Ani reset, ani funkcje SHOULD nie są warunkiem ukończenia podstawowego MVP MUST.

### 5.1. Stan realizacji po CP7 (30.11.2026)

- CP0–CP5: zakończone według stanu zgłoszonego przez właściciela projektu; podstawowe MVP MUST jest zrealizowane. Zachowano wcześniejsze ograniczenia audytu i WebAuthn.
- §2.3.1: passwordless zaimplementowane za flagą; domyślna wartość wyłączona zgodnie z kontraktem CP4. Końcowa regresja CP4 potwierdzona ogólnie; osobny wynik liczbowy CP4-09 i zgodność fizycznego authenticatora/Safari nieudokumentowane w tym przeglądzie.
- §2.4: CP7-01–05 zakończone, w tym awaryjny reset MFA. Właściciel potwierdził przejście pełnej regresji CP7 i poprawne logowanie kodem w przeglądarce. Nie podano osobnej liczby testów ani dowodu manualnego dla każdego scenariusza resetu.
- §2.6: tylko HIGH dostępny; CP6 i trzy demonstracje penetracyjne pozostają do realizacji. §2.7: niewdrożony COULD, nie blokuje podstawowego MVP.
- Szczegółowe dowody (wyniki pytest, wersje przeglądarek, commit/tag i ewentualne potwierdzenia ryzyk) należy zachować w ewidencji projektu. Nie jest to formalna certyfikacja bezpieczeństwa.

### 6. Cel długoterminowy

Projekt stanowi przygotowanie do przyszłej pracy inżynierskiej MFA Gateway. Wybrane moduły, testy i zdobyte doświadczenia mogą zostać ponownie wykorzystane, bez założenia przeniesienia całej architektury.

### 7. Historia zmian i odniesienia

- v0.6: zakończenie CP7, rozszerzenie wymagań recovery, kryteriów akceptacji i statusu; zachowane priorytety i ograniczenia CP4–CP5.
- v0.5: aktualizacja stanu CP5, semantyka konta docelowego w audycie, jawny cooldown i izolacja historii; bez zmiany priorytetów.
- v0.4: aktualizacja stanu po CP4, kontrolowane włączenie passwordless, jawne ograniczenie równoległego logowania i doprecyzowanie UI; bez zmiany priorytetów MUST/SHOULD/COULD.
- v0.3: usernameless passwordless przeniesione z COULD do SHOULD w CP4; wspólne poświadczenia, UV, kontekst anonimowy i bezpieczne zarządzanie metodami. Bez rozszerzenia CP5–CP7.
- Szczegóły: ATD v0.7, Implementation Plan v0.5, Penetration Testing Plan v0.6, CP4_KANBAN_CARDS_v0.2, CP5_KANBAN_CARDS_v0.2.
- Proponowany temat Cyberbezpieczeństwa (do potwierdzenia z prowadzącym): „Projekt i implementacja mechanizmów uwierzytelniania wieloskładnikowego oraz passwordless z wykorzystaniem standardu WebAuthn/FIDO2”.
