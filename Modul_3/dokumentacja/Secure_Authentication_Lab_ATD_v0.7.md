# Secure Authentication Lab

## Architecture & Technical Design (ATD)

**Wersja:** 0.7  
**Data:** 30 listopada 2026  
**Status:** aktualizacja projektu technicznego po CP7; CP0–CP5 i CP7 zakończone, CP6 do realizacji  
**Powiązane dokumenty:** SRS v0.6, Implementation Plan v0.5, CP4_KANBAN_CARDS_v0.2, CP5_KANBAN_CARDS_v0.2

### 1. Założenia architektoniczne

Aplikacja jest zrealizowana jako **modularny monolit**, uruchamiany lokalnie za pomocą FastAPI i Uvicorn.

Architektura powinna pozostać prosta, czytelna i łatwa do testowania. Gotowe biblioteki będą odpowiadać za implementację standardów kryptograficznych i WebAuthn, natomiast przepływy uwierzytelniania, zarządzanie sesjami i logika aplikacyjna zostaną zaimplementowane samodzielnie.

Główne zasady:

- Oddzielenie routingu HTTP od logiki aplikacyjnej.
- Oddzielenie operacji bazodanowych od logiki uwierzytelniania.
- Niezależne komponenty TOTP i WebAuthn.
- Centralizacja konfiguracji zabezpieczeń.
- Stosowanie wzorców projektowych wyłącznie tam, gdzie są uzasadnione.
- Minimalizacja zależności i konfiguracji infrastrukturalnej.

### 2. Stos technologiczny

| Obszar | Rozwiązanie |
|---|---|
| Python | 3.14+ (README środowiska: 3.14.7; zgodność innych wersji niepotwierdzona) |
| HTTP / routing | FastAPI, python-multipart (formularze) |
| Serwer ASGI | Uvicorn |
| Renderowanie HTML | Jinja2 |
| Frontend | HTML, CSS, JavaScript |
| Baza danych | SQLite |
| Dostęp do danych | SQLAlchemy Core |
| Password hashing | argon2-cffi (Argon2id) |
| TOTP | PyOTP |
| WebAuthn | `webauthn` (Duo Labs py_webauthn) |
| QR | Segno |
| Szyfrowanie | cryptography / Fernet |
| Testy | pytest, FastAPI/Starlette TestClient (httpx2), Playwright, Node.js `node --test` |
| Linting | Ruff |
| Wersjonowanie | Git |

Schemat bazy definiuje `schema.sql`. Inicjalizacja `python -m app.database.init_db` tworzy brakujące tabele i wykonuje idempotentne migracje 004 i 005 z CP4 oraz `006_recovery_management_grants.sql` z CP7. Migracja 006 transakcyjnie przebudowuje `management_grants` w SQLite, rozszerza CHECK i celowo usuwa krótkotrwałe stare granty; zachowuje konta, sesje, poświadczenia, kody i audyt. Tabela `recovery_reset_proofs` powstaje addytywnie z aktualnego `schema.sql`. Nowa baza od razu ma aktualny schemat. Przed aktualizacją zatrzymać serwer i wykonać kopię bazy; bez Alembic.

### 3. Architektura logiczna

System jest podzielony na cztery główne obszary:

**Presentation**

- Endpointy FastAPI i obsługa HTTP.
- Widoki Jinja2.
- Formularze i podstawowy JavaScript.
- Integracja z przeglądarkowym WebAuthn API.

**Application Services**

- Rejestracja użytkowników.
- Przepływy logowania, MFA i usernameless passwordless.
- Wspólne zarządzanie challenge, anonimowym kontekstem przeglądarki i reautoryzacją operacji.
- Zarządzanie sesjami.
- Zarządzanie poświadczeniami, kodami odzyskiwania i awaryjnym resetem MFA.
- Obsługa zdarzeń bezpieczeństwa.

**Security**

- Haszowanie i weryfikacja haseł.
- Obsługa TOTP i WebAuthn.
- Szyfrowanie sekretów.
- Zabezpieczenia sesji i CSRF.
- Generowanie i walidacja kodów odzyskiwania.
- Profil HIGH; warianty LOW/MID planowane w CP6.

**Data Access**

- Połączenie z SQLite.
- Zapytania SQLAlchemy Core.
- Repozytoria dla najważniejszych encji.
- Operacje transakcyjne.

### 4. Struktura katalogów

```text
secure-auth-lab/
├── app/
│   ├── main.py, config.py
│   ├── routes/
│   │   ├── auth.py, mfa.py, protected.py, recovery.py
│   │   └── webauthn_management.py, webauthn_mfa.py, passwordless.py
│   ├── services/
│   │   ├── accounts.py, authentication.py, sessions.py, security_events.py
│   │   ├── dashboard.py, event_history.py
│   │   ├── totp.py, totp_management_guard.py
│   │   ├── webauthn.py, webauthn_challenges.py, management_authorization.py
│   │   ├── webauthn_management.py, webauthn_mfa.py, passwordless.py
│   │   └── recovery_authentication.py, recovery_management.py, recovery_reset.py
│   ├── security/
│   │   ├── passwords.py, validation.py, secret_encryption.py, totp.py
│   │   ├── audit_events.py, audit_context.py, recovery_codes.py
│   │   └── webauthn.py, rate_limiting.py, mfa_rate_limiting.py, passwordless_rate_limiting.py
│   ├── database/
│   │   ├── connection.py, init_db.py
│   │   ├── account_repository.py, session_repository.py, totp_repository.py, audit_repository.py
│   │   ├── webauthn_repository.py, webauthn_challenge_repository.py
│   │   ├── recovery_code_repository.py
│   │   ├── webauthn_migration.py, management_migration.py
│   │   └── migrations/ (004, 005, 006)
│   ├── web/
│   │   ├── csrf.py, session_cookies.py, dependencies.py, templates.py
│   │   ├── audit_context.py
│   │   └── anonymous_auth.py, webauthn_cookies.py, webauthn_csrf.py, webauthn_http.py
│   ├── templates/ (m.in. dashboard.html, recovery_verify.html, recovery_settings.html)
│   └── static/ (styles.css, js/recovery_management.js i pozostałe JS)
├── tests/ (pytest oraz *.mjs)
├── docs/
├── schema.sql (lokalizacja zgodna z init_db.py)
├── .env.example
├── requirements.txt
└── README.md
```

Struktura przedstawia najważniejsze moduły potwierdzone w przesłanych plikach i archiwach CP4–CP7, nie pełny listing lokalnego repozytorium. `profiles.py` i opcjonalne CLI pozostają planowane. Nie zakładamy ich istnienia w aktualnym kodzie.

### 5. Model danych

Baza SQLite zawiera dziesięć tabel aplikacyjnych: siedem podstawowych z CP0–CP3 (w tym `recovery_codes`), dwie z CP4 (`webauthn_challenges`, `management_grants`) i `recovery_reset_proofs` z CP7. Funkcje kodów odzyskiwania są zrealizowane. Opcjonalna tabela resetowania haseł nie istnieje w aktualnym schemacie.

**`users`**

- `id` – INTEGER, PK
- `username` – TEXT, UNIQUE, NOT NULL; zapis wyłącznie w znormalizowanej postaci lowercase (dozwolone znaki ASCII: małe litery, cyfry, `.`, `_`, `-`). Rejestracja, logowanie i klucze liczników rate limitingu stosują identyczną normalizację.
- `webauthn_user_handle` – BLOB, UNIQUE, NOT NULL; trwały losowy identyfikator, bez PII, maks. 64 bajty; niezmienny przy zmianie hasła/nazwy użytkownika
- `is_active` – INTEGER, NOT NULL, DEFAULT 1
- `created_at`, `updated_at` – TEXT, NOT NULL

**`password_credentials`**

- `user_id` – INTEGER, PK/FK → users.id
- `password_hash` – TEXT, NOT NULL
- `updated_at` – TEXT, NOT NULL

**`totp_credentials`**

- `user_id` – INTEGER, PK/FK → users.id
- `encrypted_secret` – BLOB, NOT NULL
- `is_enabled` – INTEGER, NOT NULL
- `last_used_step` – INTEGER, NULL
- `created_at` – TEXT, NOT NULL

**`webauthn_credentials`**

- `id` – INTEGER, PK
- `user_id` – INTEGER, FK → users.id
- `credential_id` – BLOB, UNIQUE, NOT NULL
- `public_key` – BLOB, NOT NULL (COSE public key z wyniku biblioteki, nigdy klucz prywatny)
- `sign_count` – INTEGER, NOT NULL
- `device_type` – TEXT, NOT NULL
- `backed_up` – INTEGER, NOT NULL
- `transports` – TEXT, NULL (JSON)
- `aaguid` – TEXT, NULL
- `name` – TEXT, NULL
- `created_at`, `last_used_at` – TEXT; rejestracja inicjalizuje `last_used_at` wartością `created_at` (pierwsze użycie, nie dowód logowania)

**`recovery_codes`**

- `id` – INTEGER, PK
- `user_id` – INTEGER, FK → users.id
- `code_hash` – TEXT, UNIQUE, NOT NULL
- `created_at` – TEXT, NOT NULL
- `used_at` – TEXT, NULL (NULL oznacza niewykorzystany kod).

Hash SHA-256 oryginalnych 16 losowych bajtów, globalnie unikalny; indeks `idx_recovery_codes_user_id`. Zestaw liczy 10 kodów; wymiana i usuwanie są atomowe, a zapis użycia warunkowy względem właściciela i dotychczasowego stanu.

**`sessions`**

- `id` – INTEGER, PK
- `user_id` – INTEGER, FK → users.id
- `token_hash` – TEXT, UNIQUE, NOT NULL
- `auth_state` – TEXT, NOT NULL (`pending_mfa` / `authenticated`)
- `created_at`, `last_seen_at`, `expires_at` – TEXT, NOT NULL; `expires_at` jest bezwzględnym terminem wygaśnięcia sesji
- `revoked_at` – TEXT, NULL
- `webauthn_challenge`, `webauthn_operation`, `webauthn_expires_at` – dawne nullable pola CP0–CP3, od CP4 nieużywane (deprecated); pozostają fizycznie w tabeli dla kompatybilności migracji, nie stanowią źródła prawdy.

**`webauthn_challenges` – CP4-02**

| Pole | Typ / ograniczenie | Znaczenie |
|---|---|---|
| `id` | TEXT, PK | Losowy identyfikator operacji |
| `challenge` | BLOB, UNIQUE, NOT NULL | 32 losowe bajty |
| `operation` | TEXT, NOT NULL | Typ ceremonii |
| `session_id` | INTEGER, FK, NULL | Właściwa sesja, jeśli znana |
| `user_id` | INTEGER, FK, NULL | Właściciel w kontekście uwierzytelnionym |
| `browser_token_hash` | TEXT, NULL | Hash anonimowego tokenu przeglądarki |
| `context` | TEXT, NULL (JSON) | Serwerowy cel, target, powiązanie reauth |
| `created_at`, `expires_at` | TEXT, NOT NULL | UTC, TTL 120 s |
| `consumed_at` | TEXT, NULL | Zużycie lub unieważnienie |

Typy: `registration`, `mfa_authentication`, `passwordless_authentication` oraz `management_verification` dla świeżego dowodu WebAuthn. Dla passwordless `session_id` i `user_id` są NULL, hash tokenu przeglądarki jest wymagany. Dla pozostałych typów wymagamy `session_id` i `user_id` oraz ich zgodności, bez anonimowego tokenu. Rejestracja i management wymagają pełnej sesji, MFA wymaga `pending_mfa`.

Projekt ograniczeń: CHECK typu, kontekstu, terminów i długości challenge; indeksy FK, `expires_at`, częściowe unikalne indeksy aktywnego kontekstu (osobno dla sesji i anonimowego hasha, `consumed_at IS NULL`). Nowy begin atomowo unieważnia poprzednią ceremonię w kontekście także wtedy, gdy wygasła; potem tworzy nową. Ograniczone sprzątanie przeterminowanych i zużytych rekordów. Maksymalnie 1000 rekordów challenge; ograniczone sprzątanie przy begin. Właściwy grant ma osobną tabelę; nie stanowi sesji ani ogólnego uprawnienia.

**`management_grants` — CP4-06A**

| Pole | Typ / ograniczenie |
|---|---|
| `session_id` | INTEGER, PK/FK → sessions.id, ON DELETE CASCADE |
| `user_id` | INTEGER, NOT NULL, FK → users.id, ON DELETE CASCADE |
| `proof_ref` | TEXT, UNIQUE, NOT NULL, 43 znaki (losowa referencja base64url) |
| `purpose` | TEXT, `register_webauthn`, `remove_webauthn`, `enroll_totp`, `generate_recovery_codes`, `revoke_recovery_codes` |
| `target_id` | INTEGER, wymagany dodatni ID dla remove, inaczej NULL |
| `password_version`, `factor_version` | TEXT, NOT NULL, po 64 znaki (SHA-256) |
| `method` | TEXT, `password`, `totp` lub `webauthn`; dla recovery tylko `totp` lub `webauthn` |
| `created_at`, `expires_at` | TEXT, NOT NULL, UTC; expiry > creation |

Jeden grant na sesję; nowy udany grant zastępuje poprzedni, TTL maks. 120 s ograniczony kontekstem, indeks `ix_management_grants_expiry`. Zużycie przez usunięcie rekordu w transakcji operacji. Jawne `proof_ref` jest referencją wymagającą dodatkowo sesji, CSRF i zgodnego kontekstu; nie jest samodzielnym bearer tokenem. Nie logujemy tej referencji. Fingerprint metod obejmuje stabilne identyfikatory i klucze oraz aktywny zaszyfrowany sekret TOTP, nie zmienne liczniki i metadane użycia. Dla operacji recovery fingerprint obejmuje także hashe i daty utworzenia całego zestawu (bez `used_at`); zmiana zestawu unieważnia dowód, użycie pojedynczego kodu nie zmienia fingerprintu.

**`recovery_reset_proofs` — CP7-04C**

| Pole | Typ / ograniczenie |
|---|---|
| `session_id` | INTEGER, PK/FK → sessions.id, ON DELETE CASCADE |
| `user_id` | INTEGER, NOT NULL, FK → users.id, ON DELETE CASCADE |
| `password_version`, `factor_version` | TEXT, NOT NULL, po 64 znaki |
| `created_at`, `expires_at` | TEXT, NOT NULL; expiry > creation |

Jeden dowód na sesję uzyskaną przez recovery login; TTL do 5 min, ograniczony terminem sesji. Indeksy `ix_recovery_reset_proofs_expiry` i `ix_recovery_reset_proofs_user`. Dowód jest wewnętrzny (nie ma odrębnego tokenu klienta). Fingerprint obejmuje handle, konfigurację TOTP (w tym draft), stabilne dane WebAuthn i zestaw kodów, bez liczników i dat użycia. Wersja hasła to hash hasha hasła. Zmiana stanu lub unieważnienie sesji blokują reset. Zużycie przez usunięcie dowodów konta w transakcji resetu; wygasłe rekordy sprzątane partiami podczas wydawania nowych dowodów.

**`security_events`**

- `id` – INTEGER, PK
- `user_id` – INTEGER, NULL, FK → users.id ON DELETE SET NULL; konto docelowe zdarzenia, niekoniecznie zweryfikowany wykonawca
- `event_type` – TEXT, NOT NULL
- `auth_method` – TEXT, NULL
- `ip_address` – TEXT, NULL
- `user_agent` – TEXT, NULL
- `created_at` – TEXT, NOT NULL

CP5 nie zmienia schematu; istniejące kolumny i indeks `(user_id, created_at)` wystarczają.

**`password_reset_tokens` – COULD (projekt, nie istnieje w aktualnej bazie)**

- `id` – INTEGER, PK
- `user_id` – INTEGER, FK → users.id
- `token_hash` – TEXT, UNIQUE, NOT NULL
- `created_at`, `expires_at` – TEXT, NOT NULL
- `used_at` – TEXT, NULL

Relacje:

- `users` 1:1 `password_credentials`
- `users` 1:0..1 `totp_credentials`
- `users` 1:N `webauthn_credentials`
- `users` 1:N `recovery_codes`
- `users` 1:N `sessions`
- `users` 1:N `webauthn_challenges` (powiązanie opcjonalne)
- `sessions` 1:N `webauthn_challenges` (powiązanie opcjonalne; maks. jedna niezużyta ceremonia)
- `users` 1:N `management_grants`
- `sessions` 1:0..1 `management_grants`
- `users` 1:N `recovery_reset_proofs`
- `sessions` 1:0..1 `recovery_reset_proofs`
- `users` 1:N `security_events` (user_id może być NULL)
- `users` 1:N `password_reset_tokens` (opcjonalnie)

W `schema.sql` zdefiniowano m.in. `CHECK (auth_state IN ('pending_mfa', 'authenticated'))`, `NOT NULL` dla wymaganych znaczników czasu oraz indeksy `sessions(user_id)` i `security_events(user_id, created_at)`. Tabele `webauthn_challenges` i `management_grants` powstały w CP4, nie w historycznym CP0. Tabela `recovery_reset_proofs` powstała w CP7. Opcjonalna tabela `password_reset_tokens` nie jest tworzona. Klucze obce SQLite są egzekwowane przez `PRAGMA foreign_keys=ON`. Znaczniki czasu są przechowywane w UTC, w spójnym formacie ISO 8601.

Sesja jest uznawana za aktywną tylko wtedy, gdy nie została unieważniona, nie minął jej `expires_at` i — w profilach z limitem bezczynności — `last_seen_at` mieści się w dopuszczalnym oknie. Te same warunki obowiązują przy kontroli dostępu i na liście aktywnych sesji. Wygasłych rekordów nie trzeba usuwać natychmiast.

### 6. Przepływy uwierzytelniania

#### 6.1. Logowanie hasłem i MFA

1. Użytkownik podaje login i hasło.
2. System sprawdza stan konta i weryfikuje hash hasła.
3. Jeżeli MFA jest wymagane, tworzony jest krótkotrwały stan `pending_mfa`.
4. Użytkownik wybiera dostępną metodę i wykonuje weryfikację TOTP, WebAuthn lub dostępnego kodu odzyskiwania.
5. Po sukcesie system tworzy pełną sesję (`authenticated`), rotując identyfikator.
6. Użytkownik otrzymuje dostęp do chronionych zasobów.

W HIGH stan `pending_mfa` nie zapewnia dostępu do zasobów wymagających pełnego uwierzytelnienia. Dla kont bez wymaganego MFA poprawne hasło może bezpośrednio prowadzić do pełnej sesji.

#### 6.2. Rejestracja i uwierzytelnianie WebAuthn

**Parametry wspólne**

| Parametr | Polityka CP4 |
|---|---|
| RP ID / expected origin | `localhost` / `http://localhost:8000` |
| RP name | AuthLab |
| Challenge / TTL | 32 losowe bajty / 120 s (nie dłużej niż ważność sesji lub reauth) |
| Resident key | `required` |
| User verification | `required`, egzekwowana także na serwerze |
| User presence | Wymagane |
| Attestation / attachment | `none` / bez wymuszania attachment |
| Reprezentacja | BLOB w DB, base64url na granicy JSON |

Konfiguracja RP/origin pochodzi z serwera, nie z Host ani klienta. WebAuthn obsługuje kompatybilne discoverable credentials i UV; nie dowodzimy właściwości sprzętu na podstawie attestation none ani nie deklarujemy konkretnego AAL. Jedno poświadczenie obsługuje obie ścieżki. Biblioteka `webauthn` odpowiada za weryfikację protokołu i podpisów; brak własnej implementacji CBOR/COSE.

**Rejestracja:**

1. Pełna sesja, aktualne hasło oraz świeży dowód istniejącego MFA, jeśli konto już posiada metodę. Serwer tworzy ograniczony kontekst operacji rejestracji i challenge.
2. Przeglądarka wywołuje `navigator.credentials.create()` z trwałym user handle, polityką resident key/UV oraz listą istniejących credential do wykluczenia.
3. Serwer weryfikuje odpowiedź, challenge, RP ID, origin, typ ceremonii, UP/UV, właściciela i aktualność reauth. Zapisuje credential ID, public key i metadane wyłącznie z wyniku biblioteki; nazwa/transports są walidowanymi danymi pomocniczymi.
4. W jednej transakcji zużywa challenge/grant, dodaje poświadczenie (duplikat odrzucany), odwołuje wszystkie sesje i zapisuje `MFA_ENROLL`. Cookie usuwamy po commit.

**WebAuthn jako drugi składnik:**

1. Po poprawnym haśle konto z aktywnym MFA otrzymuje `pending_mfa` (5 minut bez przedłużenia). TOTP-only prowadzi do TOTP, WebAuthn-only do WebAuthn, oba do wyboru metody; dostępny kod odzyskiwania jest dodatkową opcją w UI.
2. Begin generuje challenge z `allowCredentials` właściwego konta. Przeglądarka wywołuje `navigator.credentials.get()` i przesyła assertion.
3. Serwer sprawdza właściciela, dopuszczalność credential ID, zgodność `userHandle`, jeśli podany, podpis, challenge, RP ID, origin, UP/UV, aktywność konta i sesję.
4. W jednej transakcji zużywa challenge, aktualizuje metadane, odwołuje pending i wystawia nową pełną sesję; zapisuje `MFA_SUCCESS` i `LOGIN_SUCCESS`. Cookie dopiero po commit, CSRF pending jest usuwany.

**Usernameless passwordless — SHOULD:**

1. Anonimowy użytkownik wybiera passkey bez podawania username ani hasła. Begin tworzy challenge bez `allowCredentials` (lub z pustą listą); authenticator pozwala wybrać konto.
2. Krótkotrwały losowy token przeglądarki (256 bitów) jest przekazywany oddzielnym HttpOnly, SameSite=Lax, host-only cookie; w SQLite zapisujemy hash. Nie jest to sesja i nie ma `user_id`. CSRF anonimowego kontekstu jest związany z tokenem przeglądarki. Begin i finish wymagają CSRF i dokładnego originu; ważne cookie sesji przedstawione w żądaniu blokuje anonimowe logowanie (409). Również anonimowe login/register nie mogą nadpisywać przedstawionej ważnej sesji lub jej CSRF. Dwa niezależne równoległe anonimowe logowania przed dostarczeniem cookie nie są w pełni serializowane (zob. §12).
3. Serwer odszukuje credential po ID, wymaga zgodnego `userHandle` właściciela, sprawdza aktywność konta i wykonuje tę samą weryfikację assertion, w tym wymaganą UV. Nie przyjmuje user_id jako dowodu, nie tworzy nowych kont.
4. W jednej transakcji warunkowo zużywa challenge, aktualizuje metadane i wystawia nową `authenticated` sesję bez sztucznego pending; zapisuje `MFA_SUCCESS` i `LOGIN_SUCCESS` z `auth_method=webauthn_passwordless`. Nie wymaga dodatkowego TOTP. Cookie i wyczyszczenie anonimowego kontekstu/CSRF po commit; dashboard generuje nowy CSRF.
5. Funkcja jest domyślnie wyłączona (`AUTHLAB_PASSWORDLESS_ENABLED=0`), oba endpointy zwracają 404. Po akceptacji CP4-09 można ustawić `1` na potrzeby lokalnej demonstracji; flaga nie zmienia polityki UV. Brak UV, błędny podpis, obcy handle, nieznany lub usunięty credential, nieaktywne konto lub nieważny kontekst powodują odmowę.

**Challenge i atomowość:**

Wspólnym źródłem prawdy jest `webauthn_challenges` (§5). Jedna trwająca operacja na sesję lub anonimowy kontekst; nowy begin zastępuje starą atomowo. Nie przedłużamy TTL po błędzie. Po weryfikacji kryptograficznej ponownie sprawdzamy typ, identyfikator, termin (aktualny czas po oczekiwaniu na limiter/blokadę), kontekst, stan konta/sesji, reauth i aktualność poświadczenia w warunkowym zapisie. Zużycie challenge, mutacje poświadczenia, wydanie/odwołanie sesji i audyt sukcesu są w jednej transakcji. Rollback przy awarii. Błędna odpowiedź nie tworzy sesji; zużycie na sukces, błędy limitowane, nowy begin unieważnia poprzednią operację. Przetrwałe challenge nie są odtwarzane z pamięci; wygasłe/zużyte nie działają po restarcie.

**Metadane:** `credential_id` globalnie unikalne; `public_key` tylko z bazy podczas assertion. `sign_count=0` może być prawidłowe (np. passkeys synchronizowane); nie wymagamy wzrostu przy obu licznikach równych zero. Dla pozostałych przypadków respektujemy weryfikację biblioteki; nie zerujemy licznika. Aktualizacja `sign_count`, `backed_up`, `last_used_at` warunkowa względem odczytanego credential i właściciela. `device_type` (backup eligibility) pozostaje stałe. Licznik nie zastępuje jednorazowego challenge.

**Zarządzanie i świeża reautoryzacja:**

| Operacja | Wymagany dowód oprócz pełnej sesji |
|---|---|
| Pierwszy passkey bez MFA | Aktualne hasło |
| Dodanie passkey przy istniejącym MFA | Aktualne hasło + świeże TOTP lub WebAuthn z UV |
| Usunięcie passkey | Aktualne hasło + świeży dowód istniejącego MFA (może być usuwany klucz) |
| Dodanie TOTP na koncie z WebAuthn | Aktualne hasło + świeży istniejący WebAuthn; potwierdzenie nowego OTP |
| Wyłączenie TOTP | Aktualne hasło + świeże TOTP |
| Wydanie/regeneracja lub unieważnienie kodów | Aktualne hasło + świeże aktywne TOTP lub WebAuthn z UV |
| Awaryjny reset MFA | Ważny Recovery Reset Proof + aktualne hasło i potwierdzenie konsekwencji |

Dowód jest serwerowy, jednorazowy, krótkotrwały i związany z sesją, typem operacji, aktualnością poświadczeń/hasła i targetem przy usunięciu. Nie jest ogólną flagą MFA, nie można go przenosić między operacjami. Reauth przy begin musi pozostać ważna przy finish; ponowne sprawdzenie kontekstu wewnątrz transakcji, nie przechowujemy hasła ani surowych tokenów sesyjnych. Jawne `proof_ref` w tabeli grantu i kontekście challenge jest wyjątkiem dotyczącym referencji operacji, nie tokenu dostępowego. Zużycie grantu i mutacja następują atomowo. Integracja dodawania TOTP musi respektować tę samą politykę przy rozpoczęciu i aktywacji (bez ponownego użycia zużytego dowodu). Draft TOTP na koncie WebAuthn jest powiązany z grantem przez podpisaną HMAC-SHA256 referencję `v1.<draft_ref>.<proof_ref>.<signature>` (176 znaków). Standardowy draft ma TTL 10 min, autoryzowany draft nie może być użyty po wygaśnięciu grantu; klucz HMAC jest procesowy, restart unieważnia niezakończone podpisane drafty. Użycie tego samego kroku TOTP do logowania i reautoryzacji jest odrzucane. Każda udana zmiana odwołuje wszystkie sesje i audytuje zmianę. Usunięcie ostatniej metody umożliwia powrót do hasła wyłącznie po świadomej zweryfikowanej operacji; pozostałe metody pozostają, a usunięcie ostatniej metody usuwa również recovery codes. Brak dostępnego składnika blokuje standardową reautoryzację; odrębna ścieżka resetu z §6.3 nie wystawia zwykłego grantu.

**Kontrakt HTTP (CP4):**

| Metoda | Endpoint | Kontekst |
|---|---|---|
| GET | `/mfa/select` | pending_mfa |
| GET | `/mfa/webauthn` | authenticated |
| POST | `/mfa/webauthn/reauth/password` | authenticated |
| POST | `/mfa/webauthn/reauth/totp` | authenticated |
| POST | `/mfa/webauthn/reauth/webauthn/begin` | authenticated |
| POST | `/mfa/webauthn/reauth/webauthn/finish` | authenticated |
| POST | `/mfa/webauthn/register/begin` | authenticated + reauth |
| POST | `/mfa/webauthn/register/finish` | authenticated + challenge/reauth |
| POST | `/mfa/webauthn/remove` | authenticated + świeży dowód związany z targetem |
| GET | `/mfa/webauthn/verify` | pending_mfa |
| POST | `/mfa/webauthn/authenticate/begin` | pending_mfa |
| POST | `/mfa/webauthn/authenticate/finish` | pending_mfa |
| POST | `/auth/passkey/begin` | anonymous |
| POST | `/auth/passkey/finish` | anonymous |

Reauth wystawia grant dla konkretnej operacji. Anonimowe endpointy passkey wymagają flagi i osobnego CSRF związanego z browser cookie (Max-Age 300 s); limit JSON HTTP wynosi 132 KiB, a credential JSON 128 KiB. Neutralne błędy assertion nie identyfikują konta; nie wszystkie odrzucenia walidacji HTTP są audytowane. Wszystkie POST chronione CSRF i originem, także JSON `fetch()`; JSON sukces zawiera lokalny redirect dopiero po commit, formularze HTML zachowują 303. Błędy 400/401/403/429/503 zależnie od klasy, anonimowe odpowiedzi neutralne. `Cache-Control: no-store`, `Referrer-Policy: same-origin` (nie `no-referrer`, który może powodować `Origin: null` w formularzach). Bez zmiany `/api/me`.

**Rate limiting:** współdzielony per-account limiter MFA (3 błędy/60 s, cooldown 120 s) dla znanych kont, osobny reauth limiter dla hasła. Hasło nie resetuje licznika MFA; sukces po commit resetuje wspólny licznik TOTP/WebAuthn/recovery login. Anonimowe begin i finish mają oddzielne ograniczenia per kontekst i globalnie, ograniczoną pamięć i liczbę challenge/payload; rotacja cookie nie omija globalnego budżetu. Nie blokujemy konta na podstawie niezaufanego credential ID. Progi CP4-08 (sliding window 60 s): begin 6/kontekst i 120 globalnie, finish 5/kontekst i 60 globalnie, maks. 512 kontekstów; budżety nie resetują się po sukcesie. Jeden worker, liczniki ulotne; globalny limit może ograniczyć uczciwy ruch. Wszystkie profile zachowują bezpieczeństwo WebAuthn, anonimowego kontekstu i zarządzania MFA.

#### 6.3. Odzyskiwanie MFA — SHOULD (zrealizowane)

**Generowanie i zarządzanie.** `app/security/recovery_codes.py` generuje 10 różnych sekretów po 16 bajtów przez `secrets.token_bytes`. Format Base32 bez paddingu (26 znaków lub 32 z myślnikami w grupach 4-4-4-4-4-4-2); akceptowane są małe/duże litery ASCII, bez dodatkowych znaków. Walidacja wymaga kanonicznego kodowania. SHA-256 jest obliczany z 16 bajtów sekretu, nie z formatu prezentacji. Wysoka entropia uzasadnia hash bez kosztownego KDF stosowanego do haseł.

Użytkownik inicjuje operację na `/mfa/recovery`; wydanie nie następuje automatycznie przy enrollment MFA. `recovery_management.py` wymaga pełnej ważnej sesji i grantu `generate_recovery_codes` lub `revoke_recovery_codes` z aktywnym TOTP/WebAuthn. Po aktualnym haśle i świeżym dowodzie istniejącego składnika grant jest związany z aktualną konfiguracją i zestawem. W transakcji ponownie sprawdzamy i zużywamy grant pod blokadą zapisu, zastępujemy/usuwamy zestaw, odwołujemy wszystkie sesje i zapisujemy audyt. Przy awarii rollback obejmuje również grant; puste unieważnienie jest odrzucane. Wyłączenie ostatniej podstawowej metody MFA usuwa wszystkie kody w transakcji zmiany konfiguracji. Dodanie metody lub usunięcie jednej z kilku zachowuje zestaw.

**Logowanie awaryjne.** `recovery_authentication.py` wymaga ważnej sesji `pending_mfa`, dokładnie odpowiadającego tokenowi, aktywnego konta i aktywnej podstawowej metody MFA. UI oferuje kod, jeżeli istnieje niewykorzystany. Wspólny limiter MFA obejmuje także recovery. Po weryfikacji formatu pod blokadą zapisu następuje ponowne sprawdzenie kontekstu, atomowe zużycie kodu, rotacja sesji, wydanie dowodu resetu (§5) i zapis `MFA_SUCCESS`/`LOGIN_SUCCESS` z `auth_method=recovery_code`. Commit poprzedza ustawienie nowego cookie. Błędne i ograniczone próby rejestrowane są jako `MFA_FAILURE` w routerze; błędy CSRF/origin nie muszą tworzyć wpisu. Kod nie jest samodzielnym hasłem ani standardową metodą reautoryzacji.

**Awaryjny reset.** `recovery_reset.py` sprawdza dowód dla dokładnie tej sesji, aktywność konta, czas, wersję hasła i fingerprint metod oraz zestawu. Użytkownik podaje aktualne hasło (osobny limiter reauth) i świadomie potwierdza konsekwencje. Po ponownej walidacji pod blokadą zapisu usuwane są dowody resetu, TOTP (także draft), WebAuthn, kody, management grants i challenge przypisane do konta. Wszystkie sesje są unieważniane; audyt `RECOVERY_CODES_REVOKED` (jeśli usunięto zestaw) i `MFA_RECOVERY_RESET` powstaje w tej samej transakcji. Hasło, konto i historia pozostają. Po resecie użytkownik loguje się hasłem i sam konfiguruje MFA; nie wymuszamy automatycznego enrollment. Działa również po zużyciu ostatniego kodu, gdyż `used_at` nie wchodzi do fingerprintu. Dowód nie daje ogólnych uprawnień management.

**Kontrakt HTTP (CP7):**

| Metoda | Endpoint | Kontekst i rezultat |
|---|---|---|
| GET | `/mfa/recovery/verify` | pending_mfa, formularz, dostępny kod |
| POST | `/mfa/recovery/verify` | pending_mfa, formularz `recovery_code` + CSRF; 303 do dashboardu po sukcesie |
| GET | `/mfa/recovery` | authenticated, status i dostępność resetu |
| POST | `/mfa/recovery/generate` | authenticated, JSON `proof_ref`, `acknowledge: true`; 10 kodów i redirect `/login` |
| POST | `/mfa/recovery/revoke` | authenticated, ten sam kontrakt JSON z grantem revoke; redirect `/login` |
| POST | `/mfa/recovery/reset` | authenticated, JSON `current_password`, `acknowledge_reset: true`; redirect `/login` |

Reautoryzacja wykorzystuje istniejące `/mfa/webauthn/reauth/*` (TOTP lub WebAuthn). JSON management sprawdza origin dokładnie oraz CSRF związany z sesją, odrzuca nadmiarowe pola i nieprawidłowe typy. Formularz verify korzysta z istniejącej polityki lokalnego origin/referer i CSRF. Błąd weryfikacji kodu → 400, ograniczenie → 429 z Retry-After, brak uprawnień → 401/403, problem persystencji → 503. Sukces mutacji usuwa cookies sesji/CSRF. Odpowiedzi recovery mają `Cache-Control: no-store`; formularz verify i błędy walidacji JSON stosują `Referrer-Policy: same-origin`, widok ustawień i sukces mutacji `no-referrer`. Poprawka `webauthn_http.py` po CP7-04D zachowuje nagłówki również dla wyjątków CSRF; CP7-05 analogicznie dla formularza verify.

**Jednorazowa prezentacja.** `recovery_settings.html` i `recovery_management.js` wyświetlają jawne kody z odpowiedzi POST dopiero po commit; brak endpointu ponownego pobrania. JavaScript używa `textContent`, nie zapisuje ich w localStorage/sessionStorage, czyści DOM na `pagehide` i przeładowuje stronę przy przywróceniu BFCache. Utrata odpowiedzi po commit nie jest odwracalna przez ponowne pobranie; UI informuje o niepewnym wyniku, nie powtarza automatycznie mutacji. Użytkownik musi zachować kody poza urządzeniem MFA, kopiując sam kod bez numeracji.

#### 6.4. Reset hasła — COULD

Niezrealizowany, opcjonalny projekt procesu z wykorzystaniem lokalnego CLI (przykładowa komenda, obecnie niedostępna):

```bash
python -m app.cli issue-password-reset --username alice
```

CLI generuje token, zapisuje jego hash i wyświetla token zaufanemu lokalnemu operatorowi. Token jest ważny przez krótki czas (wstępnie 15 minut) i może zostać użyty tylko raz.

Po ustawieniu nowego hasła system unieważnia istniejące sesje, zachowuje skonfigurowane MFA i wymaga ponownego normalnego logowania.

### 7. Zabezpieczenia

**Hasła:** Argon2id, bezpieczna weryfikacja i możliwość aktualizacji parametrów haszowania.

**Sesje:** losowe identyfikatory z modułu `secrets`, przechowywanie wyłącznie ich hashy w SQLite, wygasanie, rotacja po uwierzytelnieniu, unieważnianie i zabezpieczenia cookie.

**TOTP:** sekrety szyfrowane za pomocą Fernet. Interwał 30 s i `valid_window=1` (bieżący oraz sąsiednie kroki); zapisujemy **rzeczywisty dopasowany krok czasowy** i atomowo wymagamy, aby był większy od `last_used_step`, zapobiegając replay również na granicy przedziałów. Limit prób MFA pozostaje aktywny we wszystkich profilach.

**WebAuthn:** walidacja po stronie serwera zgodnie z §6.2, w tym UP/UV, jednorazowy challenge, kontrola właściciela, originu i RP ID; bez osłabiania w LOW/MID.

**Aplikacja:** ochrona CSRF, parametryzowane zapytania SQL, kontrola dostępu po stronie serwera, walidacja wejścia i ograniczanie prób uwierzytelniania.

**Recovery:** kod jest jednorazowy, przypisany do konta, podlega wspólnemu limiterowi MFA i rotacji sesji; reset wymaga ponownego hasła i aktualnego dowodu (§6.3). Nie osłabiać tych mechanizmów w CP6.

**Audyt:** `app/security/audit_events.py` definiuje 13 typów: LOGIN_SUCCESS, LOGIN_FAILURE, LOGIN_THROTTLED, LOGIN_PASSWORD_VERIFIED, LOGOUT, PASSWORD_CHANGE, MFA_SUCCESS, MFA_FAILURE, MFA_ENROLL, MFA_DISABLE, RECOVERY_CODES_GENERATED, RECOVERY_CODES_REVOKED, MFA_RECOVERY_RESET. Metody: password, totp, webauthn, webauthn_passwordless, recovery_code, session lub NULL. Wspólny `insert_security_event()` waliduje słownik, dodatni identyfikator lub NULL i normalizuje czas do UTC ISO 8601 z mikrosekundami i Z; `log_event()` tworzy własną transakcję i używa tego samego INSERT. Audyt sukcesu jest atomowy z mutacją (także wystawieniem sesji hasłowej i logoutem od CP5-02); awaria audytu logoutu cofa unieważnienie, nie zwraca sukcesu. LOGIN_SUCCESS występuje dopiero przy pełnej sesji, a LOGIN_PASSWORD_VERIFIED przy pending MFA. Passwordless i recovery login zapisują MFA_SUCCESS i LOGIN_SUCCESS w jednej transakcji; generowanie i unieważnianie kodów używają metody reautoryzacji, reset metody recovery_code. Zdarzenia CP7 nie zapisują jawnych kodów ani hashy.

**Kontekst HTTP:** `app/web/audit_context.py` tworzy niezmienny `AuditContext` z `app/security/audit_context.py`, przekazywany jawnie do usług. IP z `request.client.host`, walidacja IPv4/IPv6 (mapped IPv4 normalizowane), niepoprawne lub brak → NULL. User-Agent do 512 znaków, znaki kontrolne/formatujące zastępowane spacjami; puste → NULL. Uruchamiać Uvicorn z `--no-proxy-headers`, inaczej serwer ASGI może wcześniej przepisać adres klienta. Metadane niezaufane, nie stanowią dowodu tożsamości; przypadkowe sekrety umieszczone przez klienta w User-Agent nie są automatycznie rozpoznawane. Nie zapisujemy haseł, OTP, cookies, kluczy czy payloadów jako pól zdarzenia. Nie wszystkie błędy HTTP (np. CSRF) są audytowane.

**Atrybucja i cooldown (CP5-04A):** LOGIN_FAILURE i LOGIN_THROTTLED z metodą password rozwiązują znormalizowany login w parametryzowanym podzapytaniu INSERT. Istniejący cel (również nieaktywny) → ID, nieznany/niepoprawny → NULL. Nie zapisujemy loginu jako dodatkowego pola; `CredentialCheckResult.user_id` i `PasswordLoginResult.user_id` pozostają NULL przy odmowie. Anonimowy błąd passwordless pozostaje NULL, niezależnie od podanego credential ID/handle. Historyczne rekordy nie są migrowane. Hasłowy limiter per znormalizowana nazwa (3/60 s, cooldown 120 s) odczytuje pozostały czas pod lockiem, monotonicznie, ceil do sekund. Trzecia błędna próba nadal 401, następne w cooldownie 429 z Retry-After; bez weryfikacji hasła i przedłużania cooldownu. Ten sam kontrakt dla istniejącej, nieistniejącej i nieaktywnej nazwy przy równym stanie limitera. Passwordless niezależne. Dodatkowy limiter IP i profilowanie CP6.

**Dashboard:** `GET /dashboard` używa CurrentUser (pełna sesja aktywnego konta), `get_event_history()` (20 zdarzeń, WHERE user_id, ORDER BY created_at DESC, id DESC), `list_active_sessions()` (authenticated, właściciel, aktywne konto, revoked_at NULL, expires_at > now, last_seen_at > idle_cutoff w HIGH, bieżąca na początku), `get_passkey_overview()` (tylko nazwa i daty) oraz `get_totp_status()`, `get_recovery_status()` i `recovery_reset_available()`. W razie błędu odczytu status recovery jest niedostępny i reset nie jest oferowany; nie stanowi to autoryzacji. Jinja2 otrzymuje projekcje, metadane są escapowane, bez tokenów, sekretów i kluczy poświadczeń w sekcjach przeglądu. Czas UTC, brak paginacji; CP7 dodaje endpointy recovery, bez zmiany `/api/me`. Dane sekcji nie są wspólnym atomowym snapshotem. Odczyt nie przedłuża innych sesji. UI z CP5_UI_polish nie pokazuje zbędnego Anuluj w passwordless; AbortController i anulowanie natywne pozostają.

Szczegółowe różnice LOW/MID/HIGH określa **Penetration Testing Plan v0.6**. HIGH jest jedynym dostępnym profilem na tym etapie; LOW/MID zostaną dodane w CP6 wyłącznie do lokalnych demonstracji.

### 8. Testowanie

**Testy jednostkowe:**

- Haszowanie i weryfikacja haseł.
- TOTP i ochrona przed ponownym użyciem kodu.
- Logika sesji i wygasania (w tym jednoczesna kontrola `expires_at` i idle timeout).
- Generowanie, normalizacja i haszowanie kodów odzyskiwania.

**Testy integracyjne:**

- Rejestracja, logowanie i wylogowanie.
- Przepływ logowania z MFA.
- Rejestracja, zarządzanie poświadczeniami i weryfikacja WebAuthn jako MFA; usernameless passwordless (za flagą).
- Migracja istniejącej bazy CP3, zachowanie TOTP i poświadczeń po restarcie, świeża reautoryzacja, atomowe mutacje i audyt.
- Zmiana hasła i unieważnianie sesji.
- Odrzucanie nieaktywnych kont.
- CP7: migracja 006, wydanie/regeneracja/unieważnienie zestawu, logowanie kodem, reset MFA (także ostatni kod), izolacja kont i audyt.

**Testy bezpieczeństwa:**

- Brute Force and Weak Passwords, Session Hijacking, Authentication Bypass — porównawcze demonstracje planowane w CP6.
- Błędne lub ponownie wykorzystane kody TOTP, również w sąsiednich krokach czasowych.
- Niepoprawne, obce, wygasłe, zastąpione i powtórzone challenge WebAuthn; równoległe użycie i rollback.
- Weryfikacja rzeczywistych podpisanych fixture (nie tylko mocki), RP hash, origin, UP/UV, credential ID i userHandle, liczników i backup flags.
- Passwordless: anonimowy CSRF/kontekst, neutralne błędy, limity globalne i per kontekst, brak pełnej sesji przed sukcesem, izolacja kont; CP4-09 warunkiem udostępnienia.
- Test przeglądarkowy na localhost (Chrome z wirtualnym authenticatorem jako alternatywa przy niedostępności Safari), regresja TOTP i zarządzania metodami. Weryfikacja fizycznego authenticatora/Safari nie wynika z testów wirtualnych.
- Próby uzyskania dostępu ze stanem `pending_mfa`.
- CP7: błędne, zużyte, cudze i stare kody, limity, replay, współbieżność, rollback, wygasłe/obce granty i dowody resetu, CSRF/origin, brak sekretów w logach i odpowiedziach błędów.

Testy są realizowane przy użyciu pytest, TestClient (httpx2), Node.js i scenariuszy przeglądarkowych; Playwright jest w zależnościach projektu. Użytkownik potwierdził końcową regresję E2E i testy manualne CP4; szczegóły liczbowe, wersje i osobny wynik Safari pozostają do odnotowania w raporcie. Właściciel potwierdził pełną regresję po CP7-05 i poprawne logowanie kodem w przeglądarce; liczby testów i odrębny dowód manualnego resetu nie zostały przekazane. Demonstracje LOW/MID/HIGH pozostają do realizacji w CP6.

### 9. Środowisko uruchomieniowe

Aplikacja działa wyłącznie lokalnie, bez Dockera, reverse proxy, Redis czy CI/CD.

Podstawowe uruchomienie developerskie:

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
export SECURITY_LEVEL=high
python -m app.database.init_db
# Użyj istniejącego klucza; dla nowej bazy zob. README.
export AUTHLAB_TOTP_ENCRYPTION_KEY="$(cat .secrets/totp.key)"
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000 --workers 1 --no-proxy-headers
```

Podczas demonstracji pentesterskich i porównywania liczników limitowania uruchamiamy **jeden proces bez `--reload`**, np. `uvicorn app.main:app --host 127.0.0.1 --port 8000 --no-proxy-headers`. Liczniki in-memory resetują się po restarcie procesu, dlatego test wymaga stabilnego uruchomienia i przygotowania stanu początkowego. Nie dodajemy Redis ani osobnej tabeli limiterów.

Domyślny adres aplikacji: `http://localhost:8000`. Opcjonalnie, po akceptacji CP4-09, przed startem ustawić `export AUTHLAB_PASSWORDLESS_ENABLED=1`; domyślnie funkcja pozostaje wyłączona według kontraktu CP4. Przesłany `.env.example` nie zawiera tej flagi; warto uzupełnić wzorzec po potwierdzeniu aktualnego `config.py`.

Dla WebAuthn:

- RP ID: `localhost`
- Expected origin: `http://localhost:8000`
- Wykorzystanie zaufanego kontekstu localhost w przeglądarce; nie używamy zamiennie adresu 127.0.0.1 dla WebAuthn.
- Testy CP4 prowadzone na Python 3.14 i localhost; Chrome z wirtualnym authenticatorem CTAP2 umożliwia akceptację przepływu przy niedostępności Safari. Nie rozluźniamy originu, RP ID ani UV w przypadku problemów. Nie uznajemy kompatybilności Safari za potwierdzoną bez osobnego wyniku.

Parametry sesji i ciasteczek są testowane przy lokalnym HTTP. Produkcyjne wymagania HTTPS nie są objęte zakresem projektu.

SQLite przechowuje dane w lokalnym pliku wyłączonym z Git. Klucz TOTP oraz poufne ustawienia pozostają poza repozytorium. `os.getenv` nie ładuje automatycznie `.env`; wymagany jest eksport `AUTHLAB_TOTP_ENCRYPTION_KEY`. Brak klucza lub niemożliwe odszyfrowanie powoduje 503 w TOTP; nie generujemy zastępczego klucza dla istniejącej bazy. `http://127.0.0.1:8000` nie spełnia polityki origin WebAuthn (403).

### 10. Dalszy rozwój

Możliwe rozszerzenia obejmują rejestrację kont bez hasła, usunięcie hasła, conditional UI, reset hasła oraz dodatkowe demonstracje podatności. Usernameless passwordless jest już zaimplementowanym SHOULD CP4, a nie odrębnym przyszłym checkpointem.

Projekt pozostaje samodzielnym środowiskiem edukacyjnym. Zdobyta wiedza oraz wybrane komponenty TOTP, WebAuthn, audytu i testów mogą zostać wykorzystane w przyszłym MFA Gateway.

### 11. Historia zmian i źródła techniczne

- v0.7: CP7 — recovery codes, migracja 006, dowód awaryjnego resetu, HTTP/UI, audyt, regresja i ryzyka; zachowano szczegóły CP4–CP5.
- v0.6: CP5, wspólny audyt i HTTP, atomowość login/logout, dashboard, atrybucja celu, 429 i Retry-After; bez migracji.
- v0.5: synchronizacja z CP4, druga migracja, granty i draft TOTP, kontrakt HTTP, limity, feature flag, środowisko i ograniczenia.
- v0.4: wspólny model challenge, migracja addytywna, WebAuthn MFA i usernameless passwordless, reautoryzacja operacji zarządzania, nowe testy. Parametry anonimowego limitera i format grantu pozostają do dopracowania; dokument jest projektem, nie raportem z implementacji.
- [W3C WebAuthn Level 3](https://www.w3.org/TR/webauthn-3/)
- [Duo Labs — py_webauthn](https://duo-labs.github.io/py_webauthn/)
- [MDN Web Authentication API](https://developer.mozilla.org/en-US/docs/Web/API/Web_Authentication_API)
- [NIST SP 800-63B-4](https://pages.nist.gov/800-63-4/sp800-63b.html)

### 12. Znane ograniczenia i decyzje po CP4

| ID | Ograniczenie | Postępowanie |
|---|---|---|
| CP4-R01 | Dwa niezależne anonimowe logowania bez nowego cookie mogą skończyć się zmianą tożsamości UI przez ostatnią odpowiedź | Replay jednej ceremonii blokowany atomowo; wspólna koordynacja wszystkich logowań poza obecnym MVP, decyzja właściciela do odnotowania |
| CP4-R02 | Limiter procesowy i globalny budżet | Jeden worker bez reload; nie jest ochroną rozproszonego DoS |
| CP4-R03 | Wirtualny authenticator nie dowodzi zgodności sprzętowej/Safari | Zachować politykę UV/origin; odnotować przeglądarkę i ograniczenie |
| CP4-R04 | Utrata ostatniego dostępnego składnika | Konta testowe, zapasowe metody; CP7 umożliwia odzyskanie przy ważnym kodzie i znanym haśle, bez nich brak samoobsługowej ścieżki |
| CP4-R05 | Attestation none, passkeys synchronizowane i alternatywy hasłowe/TOTP | Nie deklarować konkretnego AAL, hardware-bound ani odporności całego konta na phishing |
| CP4-R06 | Jawne proof_ref | Locator powiązany z sesją, CSRF, celem, targetem i aktualnym stanem; bez logowania; akceptacja odstępstwa do odnotowania |
| CP4-R07 | HTTP lokalne, cookie nie wymaga Secure w laboratorium | Wyłącznie loopback; nie publikować, produkcyjne HTTPS poza zakresem |
| CP4-R08 | Symulowany restart w pytest nie jest restartem procesu OS | Manualny restart i zachowanie DB/klucza/authenticatora; szczegółowy dowód w raporcie |

### 13. Znane ograniczenia i decyzje po CP5

| ID | Ograniczenie | Postępowanie |
|---|---|---|
| CP5-R01 | Retry-After może ujawniać wcześniejszy stan licznika; różnice czasowe lookup/FK; brak gwarancji stałego czasu | Neutralne odpowiedzi przy równym stanie, dummy hash; nie deklarować pełnej odporności na enumerację |
| CP5-R02 | Licznik hasłowy procesowy, check i weryfikacja nie są jedną rezerwacją; brak globalnej ochrony i ograniczenia liczby kluczy | Jeden worker, CP6 limiter IP; pozostałe ograniczenia do oceny, nie produkcja |
| CP5-R03 | Zalew zdarzeń wypiera wpisy z ostatnich 20, baza rośnie; cel przypisywany w chwili zapisu | Brak retencji/paginacji w MVP; nie klasyfikować błędów jako ataków; rekordy pozostają w bazie |
| CP5-R04 | Awaria audytu sukcesu cofa operację, także logout | Nie potwierdzać sukcesu; sesja pozostaje ważna po rollbacku logoutu |
| CP5-R05 | User-Agent kontrolowany przez klienta, adres IP zależy od konfiguracji ASGI | Escapowanie i normalizacja; --no-proxy-headers; nie używać metadanych jako tożsamości |
| CP5-R06 | Stary router z nowym szablonem może pokazać puste listy | Restart po podmianie kodu; test HTTP z niepustą historią i poświadczeniem; globalne StrictUndefined nie wdrożone |
| CP5-R07 | Sekcje dashboardu są odczytywane osobno | Stan chwilowy, brak atomowego snapshotu; nie osłabiać guardów |
| CP5-R08 | W CP6 zmieniają się timeouty i wyjątek pending_mfa dla /dashboard | Wspólna polityka aktywności; jawnie obsłużyć LOW bez HTTP 500, nie osłabiać ustawień MFA i pozostałych tras |

Status akceptacji ryzyk CP4/CP5: zachowano wcześniejsze pozycje; formalna akceptacja poszczególnych ryzyk nie została udokumentowana w tym przeglądzie. Potwierdzenie regresji nie oznacza formalnego audytu bezpieczeństwa.


### 14. Znane ograniczenia i decyzje po CP7

| ID | Ograniczenie | Postępowanie |
|---|---|---|
| CP7-R01 | Utrata wszystkich metod i kodów lub zapomniane hasło | Brak samoobsługowego odzyskania; przechowywać kody poza urządzeniem MFA. Reset hasła pozostaje COULD. |
| CP7-R02 | Znajomość hasła i ważnego kodu może umożliwić pełny dostęp, a następnie reset MFA | Jednorazowe kody, rate limiting, dowód sesyjny do 5 min, ponowne hasło, audyt i odwołanie sesji; nie deklarować odporności całego konta na phishing. |
| CP7-R03 | Po awaryjnym resecie konto może logować się tylko hasłem | Jawne ostrzeżenie i świadoma akceptacja; ponownie skonfigurować MFA. Wymuszone enrollment poza zakresem. |
| CP7-R04 | Utrata odpowiedzi po commit lub opuszczenie ekranu kodów | Brak ponownego pobrania; po ponownym logowaniu wygenerować kolejny zestaw, jeśli dostępne MFA. Brak automatycznego retry. |
| CP7-R05 | Jawne kody widoczne w przeglądarce/odpowiedzi HTTP | no-store, ograniczenie referera, czyszczenie DOM; nie zabezpiecza przed świadomym zapisaniem odpowiedzi, schowka lub zrzutu ekranu. |
| CP7-R06 | W CP6 osłabienie dostępu do dashboardu może kolidować ze ścisłym recovery | Nie osłabiać sesyjnych guardów zarządzania i resetu; nie ujawniać uprawnień przez UI; regresja CP7 na HIGH i sprawdzenie ścieżek recovery przy implementacji profili. |
| CP7-R07 | Testy TestClient nie dowodzą zachowania rzeczywistej przeglądarki przy polityce referrer i Origin | Potwierdzić manualnie generowanie, unieważnienie i reset w przeglądarce, w tym ścisłą kontrolę Origin w żądaniach z widoku `no-referrer`; nie osłabiać CSRF ani walidacji originu. |

Status: zakończenie CP7 i regresja potwierdzone przez właściciela. Ryzyka opisują ograniczenia projektu laboratoryjnego, nie wyniki zewnętrznego audytu.
