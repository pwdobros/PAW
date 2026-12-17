# TaskBoard

System zarządzania projektami i zadaniami rozwijany na laboratoriach przedmiotu
Podstawy programowania aplikacji webowych.

## Uruchomienie

1. Baza danych PostgreSQL 18 w kontenerze (Docker/Podman):

```bash
docker run -d --name taskboard-db \
  -e POSTGRES_USER=taskboard \
  -e POSTGRES_PASSWORD=taskboard \
  -e POSTGRES_DB=taskboard \
  -p 127.0.0.1:5432:5432 \
  -v taskboard-pgdata:/var/lib/postgresql \
  postgres:18
```

Przy ponownym uruchomieniu istniejącego kontenera:

```bash
docker start taskboard-db
```

2. Zależności, migracje schematu i dane startowe:

```bash
uv sync
uv run alembic upgrade head
uv run python -m app.seed
```

3. Aplikacja (API oraz frontend pod jednym adresem):

```bash
uv run fastapi dev app/main.py
```

Aplikacja: http://127.0.0.1:8000/ (dokumentacja API: http://127.0.0.1:8000/docs).

Konfiguracja: zmienne środowiskowe z prefiksem `TASKBOARD_` albo plik `.env`
(wzór w `.env.example`). Bez konfiguracji obowiązują wartości domyślne:

| Zmienna | Domyślnie |
|---|---|
| `TASKBOARD_APP_TITLE` | `TaskBoard` |
| `TASKBOARD_DATABASE_URL` | `postgresql+psycopg://taskboard:taskboard@127.0.0.1:5432/taskboard` |
| `TASKBOARD_DATABASE_ECHO` | `false` |
| `TASKBOARD_SESSION_COOKIE_SECURE` | `true` |

Kontrola kontraktu, przy uruchomionym serwerze:

```bash
./check-api.sh
```

## Endpointy

Endpointy zasobów (`/projects`, `/users`, `/tasks`) oraz `GET /auth/me` wymagają
zalogowania (cookie sesji `taskboard_session`). Bez poprawnej sesji zwracają `401`.
Dostęp do projektów, zadań i członków jest ograniczony rolą w projekcie
(`owner` albo `member`); próba operacji bez uprawnień zwraca `403`.

| Metoda | Ścieżka | Sukces | Błędy | Wymagana rola |
|---|---|---|---|---|
| POST | `/auth/register` | 201 | 409, 422 | publiczny |
| POST | `/auth/login` | 200 | 401, 422 | publiczny |
| GET | `/auth/me` | 200 | 401 | zalogowany |
| POST | `/auth/logout` | 204 | | publiczny |
| GET | `/projects` | 200 | 401 | zalogowany (filtr członkostwa) |
| POST | `/projects` | 201 | 401, 409, 422 | zalogowany (twórca staje się `owner`) |
| GET | `/projects/{project_id}` | 200 | 401, 403, 404 | `member` / `owner` |
| PATCH | `/projects/{project_id}` | 200 | 401, 403, 404, 409, 422 | `owner` |
| DELETE | `/projects/{project_id}` | 204 | 401, 403, 404, 409 | `owner` |
| GET | `/projects/{project_id}/members` | 200 | 401, 403, 404 | `member` / `owner` |
| POST | `/projects/{project_id}/members` | 201 | 401, 403, 404, 409, 422 | `owner` |
| DELETE | `/projects/{project_id}/members/{user_id}` | 204 | 401, 403, 404, 409 | `owner` |
| GET | `/users` | 200 | 401 | zalogowany |
| GET | `/users/{user_id}` | 200 | 401, 404 | zalogowany |
| GET | `/tasks` | 200 | 401, 422 | zalogowany (filtr członkostwa) |
| POST | `/tasks` | 201 | 400, 401, 403, 409, 422 | `member` / `owner` |
| GET | `/tasks/{task_id}` | 200 | 401, 403, 404 | `member` / `owner` |
| PATCH | `/tasks/{task_id}` | 200 | 400, 401, 403, 404, 409, 422 | `member` / `owner` |
| DELETE | `/tasks/{task_id}` | 204 | 401, 403, 404 | `member` / `owner` |

Parametry `GET /tasks`: `status`, `project_id`, `assignee_id`, `limit` (1-100, domyślnie 20), `offset` (>= 0, domyślnie 0).

Pomocnicze: `GET /health`, dokumentacja `GET /docs`.

### Decyzje projektowe

- Zadanie należy do projektu. Relację wyraża filtr `GET /tasks?project_id=1`, a nie zagnieżdżenie `/projects/1/tasks`.
- Zadanie zmieniamy przez PATCH. PUT zostaje usunięty.
- Konta użytkowników tworzone są przez `POST /auth/register`, z hasłem hashowanym algorytmem Argon2id (15–128 znaków). Użytkownicy startowi bez hasła nie mogą się zalogować.
- Sesje są przechowywane po stronie serwera w tabeli `sessions`, a przeglądarka otrzymuje losowy token w cookie `taskboard_session` (`HttpOnly`, `Secure`, `SameSite=lax`).
- Autoryzacja na poziomie projektów: twórca projektu otrzymuje rolę `owner`, a dodani członkowie otrzymują rolę `member` (zasada *least privilege* — `role` nie jest polem wejściowym przy dodawaniu członka). Właściciela nie można usunąć z projektu (`409`).
- Kolejność sprawdzeń: najpierw istnienie obiektu (`404`), potem uprawnienia (`403`). Listy (`GET /projects`, `GET /tasks`) zwracają wyłącznie zasoby projektów użytkownika.
- Tytuł zadania jest unikalny w obrębie projektu.
- Projektu z zadaniami nie można usunąć (`409`).
- Odwołanie w ciele żądania do nieistniejącego projektu lub użytkownika to `422`, a nie `404`.
- Wszystkie błędy mają format Problem Details (RFC 9457).

## Struktura backendu

| Moduł | Odpowiedzialność |
|---|---|
| `app/main.py` | utworzenie aplikacji, rejestracja routerów (z ochroną sesją), handlerów i plików statycznych `frontend/` |
| `app/routers/` | HTTP: ścieżki, statusy, nagłówki, cookies, parametry zapytań (`auth.py`, `users.py`, `projects.py`, `tasks.py`) |
| `app/schemas.py` | kontrakt danych wejścia i wyjścia (Pydantic, w tym `Role`, `MemberAdd`, `MemberOut`) |
| `app/services.py` | reguły domeny, autoryzacja operacji, transakcje i zapytania SQLAlchemy |
| `app/access.py` | polityka dostępu do projektów (`require_member`, `require_owner`, `member_project_ids`) |
| `app/models.py` | modele tabel ORM (`users`, `projects`, `tasks`, `project_members`, `sessions`) |
| `app/security.py` | hashowanie i weryfikacja haseł (Argon2id), generowanie tokenów sesji |
| `app/db.py` | `engine` SQLAlchemy i zależność sesji `get_session()` |
| `app/seed.py` | skrypt ładujący dane startowe do pustej bazy (wraz z rolami w projektach) |
| `app/dependencies.py` | dostarczanie sesji, bieżącego użytkownika (`CurrentUserDep`) i serwisów przez `Depends()` |
| `app/errors.py` | wyjątki domenowe (`UnauthorizedError`, `ForbiddenError`, itp.), Problem Details |
| `app/config.py` | konfiguracja ze zmiennych `TASKBOARD_*` |
| `migrations/` | migracje schematu bazy (Alembic) |

## Frontend

| Plik | Odpowiedzialność |
|---|---|
| `frontend/index.html` | dokument HTML z kontenerem `#app` |
| `frontend/styles.css` | arkusz stylów |
| `frontend/vendor/vue.esm-browser.js` | moduł ES Vue 3 z kompilatorem szablonów |
| `frontend/js/main.js` | uruchomienie aplikacji Vue |
| `frontend/js/api.js` | komunikacja z API (sesja, zadania, projekty) i formatowanie błędów |
| `frontend/js/App.js` | stan aplikacji, weryfikacja sesji, lista projektów/zadań, tworzenie projektu, wylogowanie |
| `frontend/js/LoginForm.js` | formularz logowania i rejestracji konta |
| `frontend/js/TaskItem.js` | komponent pojedynczego zadania (zmiana statusu i usuwanie) |

## Stan projektu

Po laboratorium 9: aplikacja egzekwuje kontrolę dostępu opartą na rolach
(`owner` / `member`) w projektach, zadania dziedziczą uprawnienia po projekcie,
właściciel zarządza członkami projektu przez `/projects/{id}/members`, interfejs Vue 3
umożliwia zakładanie projektów i chroni przed XSS dzięki domyślnemu escapowaniu,
a atrybut `SameSite=lax` blokuje dołączanie cookie przy żądaniach POST z obcych witryn.
