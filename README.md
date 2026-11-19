# TaskBoard

System zarządzania projektami i zadaniami rozwijany na laboratoriach przedmiotu
Podstawy programowania aplikacji webowych.

## Uruchomienie

API:

```bash
uv sync
uv run fastapi dev app/main.py
```

Frontend, w drugim terminalu:

```bash
uv run python -m http.server 5500 --bind 127.0.0.1 --directory frontend
```

API: http://127.0.0.1:8000, frontend: http://127.0.0.1:5500

Frontend musi być otwierany pod adresem `http://127.0.0.1:5500`. Ten origin jest
wpisany w konfiguracji CORS. Adres `http://localhost:5500` jest innym origin.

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
| `routers/` | jak zasób wygląda w HTTP: ścieżka, metoda, status, nagłówki |
| `schemas.py` | jak wyglądają dane na granicy systemu |
| `services.py` | jakie reguły obowiązują w domenie |
| `storage.py` | gdzie są dane |
| `dependencies.py` | kto dostarcza endpointom serwisy i magazyn |
| `errors.py` | jak błąd zamienia się w odpowiedź HTTP |
| `config.py` | co zależy od środowiska uruchomienia |
| `main.py` | jak te elementy składają się w aplikację |

## Frontend

| Plik | Odpowiedzialność |
|---|---|
| `frontend/js/api.js` | komunikacja z API |
| `frontend/js/ui.js` | operacje na DOM |
| `frontend/js/main.js` | obsługa zdarzeń, połączenie obu modułów |

## Stan projektu

Po laboratorium 3: frontend w vanilla JavaScript pobiera, tworzy i usuwa zadania
przez Fetch API. Backend ma skonfigurowany CORS.

Dane są przechowywane w pamięci procesu i znikają po restarcie serwera.
Trwałość danych zostanie dodana na zajęciach 6.
