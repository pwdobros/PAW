#!/usr/bin/env bash
set -u

API_URL="${API_URL:-http://127.0.0.1:8000}"
PASSED=0
FAILED=0

check() {
  local expected="$1"
  local method="$2"
  local path="$3"
  local body="${4:-}"
  local actual

  if [ -n "$body" ]; then
    actual=$(curl -s -o /dev/null -w "%{http_code}" -X "$method" -H "Content-Type: application/json" -d "$body" "${API_URL}${path}")
  else
    actual=$(curl -s -o /dev/null -w "%{http_code}" -X "$method" "${API_URL}${path}")
  fi

  if [ "$actual" = "$expected" ]; then
    echo "OK    $method $path -> $actual"
    ((PASSED++))
  else
    echo "BLAD  $method $path -> $actual (oczekiwano: $expected)"
    ((FAILED++))
  fi
}

echo "=== Rozpoczęcie testów kontraktu API ($API_URL) ==="

# Tworzenie dynamicznego projektu dla testów
UNIQUE_ID="$$"
PROJ_NAME="ProjektTest_${UNIQUE_ID}"

# 1. /users
check 200 GET /users
check 200 GET /users/1
check 404 GET /users/99999

# 2. /projects
check 200 GET /projects
# POST /projects: sukces 201
CREATE_PROJ_RESP=$(curl -s -i -X POST "${API_URL}/projects" -H "Content-Type: application/json" -d "{\"name\": \"${PROJ_NAME}\"}")
PROJ_LOCATION=$(echo "$CREATE_PROJ_RESP" | grep -i "^location:" | tr -d '\r' | awk '{print $2}')
PROJ_ID="${PROJ_LOCATION##*/}"

if [ -n "$PROJ_ID" ]; then
  echo "OK    POST /projects -> 201 (utworzono projekt ID: $PROJ_ID)"
  ((PASSED++))
else
  echo "BLAD  POST /projects nie zwrócił nagłówka Location"
  ((FAILED++))
  PROJ_ID=1
fi

check 409 POST /projects "{\"name\": \"${PROJ_NAME}\"}"
check 422 POST /projects '{"name": "   "}'
check 200 GET "/projects/${PROJ_ID}"
check 404 GET /projects/99999
check 200 PATCH "/projects/${PROJ_ID}" '{"description": "Nowy opis"}'
check 404 PATCH /projects/99999 '{"name": "Nowa nazwa"}'
check 409 PATCH "/projects/${PROJ_ID}" '{"name": "TaskBoard"}'
check 422 PATCH "/projects/${PROJ_ID}" '{"name": null}'

# 3. /tasks
check 200 GET "/tasks?project_id=${PROJ_ID}"
check 422 GET /tasks?limit=-1

# POST /tasks: sukces 201
CREATE_TASK_RESP=$(curl -s -i -X POST "${API_URL}/tasks" -H "Content-Type: application/json" -d "{\"project_id\": ${PROJ_ID}, \"title\": \"Zadanie testowe ${UNIQUE_ID}\"}")
TASK_LOCATION=$(echo "$CREATE_TASK_RESP" | grep -i "^location:" | tr -d '\r' | awk '{print $2}')
TASK_ID="${TASK_LOCATION##*/}"

if [ -n "$TASK_ID" ]; then
  echo "OK    POST /tasks -> 201 (utworzono zadanie ID: $TASK_ID)"
  ((PASSED++))
else
  echo "BLAD  POST /tasks nie zwrócił nagłówka Location"
  ((FAILED++))
  TASK_ID=1
fi

check 400 POST /tasks '{"title": '
check 409 POST /tasks "{\"project_id\": ${PROJ_ID}, \"title\": \"Zadanie testowe ${UNIQUE_ID}\"}"
check 422 POST /tasks "{\"project_id\": ${PROJ_ID}, \"title\": \"   \"}"
check 422 POST /tasks "{\"project_id\": 99999, \"title\": \"Nieistniejący projekt\"}"
check 422 POST /tasks "{\"project_id\": ${PROJ_ID}, \"title\": \"Błędny user\", \"assignee_id\": 99999}"

# GET /tasks/{id}
check 200 GET "/tasks/${TASK_ID}"
check 404 GET /tasks/99999

# PATCH /tasks/{id}
check 200 PATCH "/tasks/${TASK_ID}" '{"status": "done"}'
check 400 PATCH "/tasks/${TASK_ID}" '{"status": '
check 404 PATCH /tasks/99999 '{"status": "done"}'
check 409 PATCH "/tasks/1" '{"title": "Przeczytać RFC 9110"}'
check 422 PATCH "/tasks/${TASK_ID}" '{"title": null}'

# DELETE /projects z zadaniami -> 409
check 409 DELETE "/projects/${PROJ_ID}"

# DELETE /tasks/{id}
check 204 DELETE "/tasks/${TASK_ID}"
check 404 DELETE "/tasks/${TASK_ID}"

# Teraz projekt jest pusty -> DELETE /projects/{id} -> 204
check 204 DELETE "/projects/${PROJ_ID}"
check 404 DELETE "/projects/${PROJ_ID}"

echo "=================================================="
echo "Podsumowanie testów: $PASSED zaliczonych, $FAILED błędów"
if [ "$FAILED" -eq 0 ]; then
  echo "Wszystkie testy zakończone SUKCESEM!"
  exit 0
else
  echo "Niektóre testy ZAKOŃCZYŁY SIĘ BŁĘDEM!"
  exit 1
fi
