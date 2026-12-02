#!/usr/bin/env bash
# Локальная непрерывная интеграция: те же проверки, что в .github/workflows/ci.yml, плюс необязательный e2e.
# Шаги идут по порядку и останавливаются на первом провале (код возврата 1); в конце — итог и время каждого шага.
# Полный вывод шагов пишется в build/ci-<время>.log, на экране — только статус и хвост лога упавшего шага.
#   bash scripts/ci.sh            — типы, unit, интеграционные, SQL-тесты, сборка клиента
#   bash scripts/ci.sh --e2e      — то же и Playwright (web/e2e)
# Нужны: Node.js, зависимости (npm run install:all), PostgreSQL с суперпользователем кластера (PGHOST/PGUSER, как у db/scripts).
# SQL-тесты идут по БД PGDATABASE (по умолчанию gpu_rent): в ней должны быть применены все миграции (db/scripts/reset.sh или
# migrate.sh). Интеграционные тесты сервера сами пересоздают gpu_rent_test.
# E2E меняют данные, поэтому --e2e только против локального приложения. Перед запуском поднимите сервер (порт 3001) и vite
# (npm run dev) и задайте E2E_DEMO_PASSWORD и E2E_ADMIN_PASSWORD — пароли demo и admin из сида. Адрес сайта — E2E_BASE_URL
# (по умолчанию http://localhost:5173). Чтобы частые прогоны не упирались в лимит регистраций, запускайте локальный сервер с
# AUTH_REGISTER_IP_MAX=200 AUTH_LOGIN_IP_MAX=1000 (README, раздел «Тесты»).
set -uo pipefail
# CI работает только с локальным Postgres: адрес боевой БД из окружения не должен попасть в подготовку тестовых баз
unset DATABASE_URL_DIRECT

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

with_e2e=0
for arg in "$@"; do
    case "$arg" in
        --e2e) with_e2e=1 ;;
        -h|--help) sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Неизвестный параметр: $arg (см. --help)" >&2; exit 2 ;;
    esac
done

mkdir -p build
LOG="build/ci-$(date +%Y%m%d-%H%M%S).log"
: > "$LOG"

names=()
results=()   # ok | fail | skip
times=()
failed=0
started=$SECONDS

for tool in node npm psql; do
    command -v "$tool" > /dev/null || { echo "Ошибка: не найден $tool" >&2; exit 1; }
done

# step "название" команда [аргументы...]
step() {
    local name="$1"
    shift
    names+=("$name")
    if [[ $failed -eq 1 ]]; then
        results+=(skip)
        times+=(0)
        return
    fi
    printf '▶ %s\n' "$name"
    printf '\n===== %s =====\n$ %s\n' "$name" "$*" >> "$LOG"
    local t0=$SECONDS rc=0
    "$@" >> "$LOG" 2>&1 || rc=$?
    local dt=$((SECONDS - t0))
    times+=("$dt")
    if [[ $rc -eq 0 ]]; then
        results+=(ok)
        printf '  ✔ готово за %d с\n' "$dt"
    else
        results+=(fail)
        failed=1
        printf '  ✘ провал (код %d) за %d с. Последние строки вывода:\n' "$rc" "$dt"
        tail -n 40 "$LOG" | sed 's/^/    | /'
    fi
}

# Проверка перед e2e: без запущенного сайта Playwright упадёт с невнятной ошибкой соединения.
e2e_preflight() {
    local base="${E2E_BASE_URL:-http://localhost:5173}"
    if [[ -z "${E2E_DEMO_PASSWORD:-}" || -z "${E2E_ADMIN_PASSWORD:-}" ]]; then
        echo "Не заданы E2E_DEMO_PASSWORD и E2E_ADMIN_PASSWORD (пароли demo и admin из сида)."
        return 1
    fi
    if ! curl -fsS -m 5 -o /dev/null "$base/api/health"; then
        echo "Сайт $base не отвечает на /api/health. Поднимите сервер (порт 3001) и vite: npm run dev."
        return 1
    fi
}

step "Типы сервера"            npm run typecheck --prefix server
step "Типы клиента"            npm run typecheck --prefix web
step "Unit-тесты сервера"      npm run test:unit --prefix server
step "Интеграционные тесты"    npm run test:integration --prefix server
step "SQL-тесты БД"            bash db/scripts/test.sh
step "Сборка клиента"          npm --prefix web run build
if [[ $with_e2e -eq 1 ]]; then
    step "E2E: проверка окружения" e2e_preflight
    step "E2E (Playwright)"        npm --prefix web run e2e
fi

echo
echo "Итог"
for i in "${!names[@]}"; do
    case "${results[$i]}" in
        ok)   printf '  ✔ %s: %d с\n' "${names[$i]}" "${times[$i]}" ;;
        fail) printf '  ✘ %s: ПРОВАЛ, %d с\n' "${names[$i]}" "${times[$i]}" ;;
        *)    printf '  – %s: пропущен\n' "${names[$i]}" ;;
    esac
done
echo "  Всего: $((SECONDS - started)) с. Лог: $LOG"
if [[ $failed -eq 1 ]]; then
    echo "CI: ПРОВАЛ"
    exit 1
fi
echo "CI: успешно"
