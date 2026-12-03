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

3. API:

```bash
uv run fastapi dev app/main.py
```

4. Frontend, w drugim terminalu:

```bash
uv run python -m http.server 5500 --bind 127.0.0.1 --directory frontend
```

API: http://127.0.0.1:8000, frontend: http://127.0.0.1:5500

Frontend musi być otwierany pod adresem `http://127.0.0.1:5500`. Ten origin jest
wpisany w konfiguracji CORS. Adres `http://localhost:5500` jest innym origin.

Konfiguracja: zmienne środowiskowe z prefiksem `TASKBOARD_` albo plik `.env`
(wzór w `.env.example`). Bez konfiguracji obowiązują wartości domyślne:

| Zmienna | Domyślnie |
|---|---|
| `TASKBOARD_APP_TITLE` | `TaskBoard` |
| `TASKBOARD_CORS_ORIGINS` | `["http://127.0.0.1:5500"]` |
| `TASKBOARD_DATABASE_URL` | `postgresql+psycopg://taskboard:taskboard@127.0.0.1:5432/taskboard` |
| `TASKBOARD_DATABASE_ECHO` | `false` |

Kontrola kontraktu, przy uruchomionym API:

```bash
./check-api.sh
```

## Endpointy

| Metoda | Ścieżka | Sukces | Błędy |
|---|---|---|---|
| GET | `/projects` | 200 | |
| POST | `/projects` | 201 | 409, 422 |
| GET | `/projects/{project_id}` | 200 | 404 |
| PATCH | `/projects/{project_id}` | 200 | 404, 409, 422 |
| DELETE | `/projects/{project_id}` | 204 | 404, 409 |
| GET | `/users` | 200 | |
| GET | `/users/{user_id}` | 200 | 404 |
| GET | `/tasks` | 200 | 422 |
| POST | `/tasks` | 201 | 400, 409, 422 |
| GET | `/tasks/{task_id}` | 200 | 404 |
| PATCH | `/tasks/{task_id}` | 200 | 400, 404, 409, 422 |
| DELETE | `/tasks/{task_id}` | 204 | 404 |

Parametry `GET /tasks`: `status`, `project_id`, `assignee_id`, `limit` (1-100, domyślnie 20), `offset` (>= 0, domyślnie 0).

Pomocnicze: `GET /`, `GET /health`, dokumentacja `GET /docs`.

### Decyzje projektowe

- Zadanie należy do projektu. Relację wyraża filtr `GET /tasks?project_id=1`, a nie zagnieżdżenie `/projects/1/tasks`.
- Zadanie zmieniamy przez PATCH. PUT zostaje usunięty.
- Użytkownicy są tylko do odczytu. Tworzenie kont wymaga rejestracji (zajęcia 8).
- Tytuł zadania jest unikalny w obrębie projektu.
- Projektu z zadaniami nie można usunąć (409).
- Odwołanie w ciele żądania do nieistniejącego projektu lub użytkownika to 422, a nie 404.
- Wszystkie błędy mają format Problem Details (RFC 9457).

## Struktura backendu

| Moduł | Odpowiedzialność |
|---|---|
| `app/main.py` | utworzenie aplikacji, CORS, rejestracja routerów i handlerów |
| `app/routers/` | HTTP: ścieżki, statusy, nagłówki, parametry zapytań |
| `app/schemas.py` | kontrakt danych wejścia i wyjścia (Pydantic) |
| `app/services.py` | reguły domeny, transakcje i zapytania SQLAlchemy |
| `app/models.py` | modele tabel ORM (`users`, `projects`, `tasks`) |
| `app/db.py` | `engine` SQLAlchemy i zależność sesji `get_session()` |
| `app/seed.py` | skrypt ładujący dane startowe do pustej bazy |
| `app/dependencies.py` | dostarczanie sesji i serwisów endpointom przez `Depends()` |
| `app/errors.py` | wyjątki domenowe, Problem Details |
| `app/config.py` | konfiguracja ze zmiennych `TASKBOARD_*` |
| `migrations/` | migracje schematu bazy (Alembic) |

## Frontend

| Plik | Odpowiedzialność |
|---|---|
| `frontend/js/api.js` | komunikacja z API |
| `frontend/js/ui.js` | operacje na DOM |
| `frontend/js/main.js` | obsługa zdarzeń, połączenie obu modułów |

## Stan projektu

Po laboratorium 6: dane są przechowywane trwale w PostgreSQL 18 (kontener
`taskboard-db` z wolumenem `taskboard-pgdata`), schemat powstaje z migracji
Alembic, serwisy operują na sesji SQLAlchemy z transakcjami, a lista zadań
obsługuje paginację (`limit` i `offset`).
