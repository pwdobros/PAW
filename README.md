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

Kontrola kontraktu, przy uruchomionym serwerze:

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

Pomocnicze: `GET /health`, dokumentacja `GET /docs`.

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
| `app/main.py` | utworzenie aplikacji, rejestracja routerów, handlerów i plików statycznych `frontend/` |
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
| `frontend/index.html` | dokument HTML z kontenerem `#app` |
| `frontend/styles.css` | arkusz stylów |
| `frontend/vendor/vue.esm-browser.js` | moduł ES Vue 3 z kompilatorem szablonów |
| `frontend/js/main.js` | uruchomienie aplikacji Vue |
| `frontend/js/api.js` | komunikacja z API i formatowanie błędów |
| `frontend/js/App.js` | stan aplikacji, lista projektów i zadań, formularz dodawania |
| `frontend/js/TaskItem.js` | komponent pojedynczego zadania (zmiana statusu i usuwanie) |

## Stan projektu

Po laboratorium 7: frontend przepisany na Vue 3 (moduły ES bez build step)
i serwowany bezpośrednio przez FastAPI spod adresu `http://127.0.0.1:8000/`
(jeden origin, bez CORS). Aplikacja obsługuje wybór projektu, dodawanie zadań,
zmianę statusu, usuwanie oraz stany loading, error i empty.
