#!/usr/bin/env bash
# Локальный CD: проверка дерева, CI, миграции на Neon, деплой на Vercel и проверка работающего сайта.
#   SECRETS_FILE=~/.secrets/gpu-rent-neon.env bash scripts/deploy.sh
#   bash scripts/deploy.sh --dry-run     — только план и проверка окружения, ничего не запускается и не меняется
# Шаги:
#   1. рабочее дерево git чистое (изменённых и неотслеживаемых файлов нет): деплоится то, что закоммичено;
#   2. scripts/ci.sh (без e2e): типы, тесты, сборка;
#   3. db/scripts/migrate.sh на Neon: применяются только ещё не применённые миграции, они только добавляют объекты,
#      поэтому прежняя версия кода продолжает работать, если деплой придётся откатить;
#   4. npx vercel deploy --prod --yes;
#   5. smoke: ждёт, пока GET $APP_URL/api/health вернёт version = первые 7 символов хэша HEAD, затем проверяет
#      /api/health?deep=1 (db = ok). При провале — код 1 и подсказка про откат.
# Окружение (значения не печатаются):
#   DATABASE_URL_DIRECT  прямой (не pooler) адрес Neon владельца; берётся из окружения, иначе из SECRETS_FILE
#                        (там же допустим NEON_DATABASE_URL_UNPOOLED — так называется эта строка в интеграции Vercel и Neon)
#   APP_URL              адрес production без слэша на конце: из окружения или из SECRETS_FILE
#   SECRETS_FILE         путь к файлу KEY=value; из него читаются только перечисленные выше ключи, остальное не загружается
#   VERCEL_TOKEN         токен Vercel CLI, если вход (vercel login) не выполнен
#   SMOKE_TIMEOUT        сколько секунд ждать новую версию на сайте (по умолчанию 240)
# Версия на сайте — первые 7 символов VERCEL_GIT_COMMIT_SHA (server/src/config.ts). Vercel CLI берёт его из локального
# git-репозитория; если деплой уходит без git-метаданных, smoke не дождётся совпадения версии, и это надо проверить вручную.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

dry_run=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=1 ;;
        -h|--help) sed -n '2,23p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Неизвестный параметр: $arg (см. --help)" >&2; exit 2 ;;
    esac
done

die() { echo "Ошибка: $*" >&2; exit 1; }
say() { printf '\n== %s\n' "$*"; }

# Значение ключа из SECRETS_FILE без source: файл содержит десятки других переменных (VERCEL_*, NEON_*), и загрузка всех
# изменила бы поведение vercel CLI. Кавычки по краям значения снимаются.
secret() {
    [[ -n "${SECRETS_FILE:-}" && -r "$SECRETS_FILE" ]] || return 0
    local line v
    line="$(grep -E "^$1=" "$SECRETS_FILE" | tail -n 1)" || return 0
    v="${line#*=}"
    v="${v%\"}"; v="${v#\"}"; v="${v%\'}"; v="${v#\'}"
    printf '%s' "$v"
}

DATABASE_URL_DIRECT="${DATABASE_URL_DIRECT:-$(secret DATABASE_URL_DIRECT)}"
[[ -n "$DATABASE_URL_DIRECT" ]] || DATABASE_URL_DIRECT="$(secret NEON_DATABASE_URL_UNPOOLED)"
APP_URL="${APP_URL:-$(secret APP_URL)}"
APP_URL="${APP_URL%/}"
# Не экспортируем: адрес Neon получает только migrate.sh. Иначе db/scripts/* внутри CI (подготовка тестовой БД)
# подключились бы к боевой Neon вместо локального Postgres — так и случилось на первом прогоне 02.12.2026.
SMOKE_TIMEOUT="${SMOKE_TIMEOUT:-240}"

for tool in git node npm npx curl psql; do
    command -v "$tool" > /dev/null || die "не найден $tool"
done
[[ -n "${SECRETS_FILE:-}" && ! -r "${SECRETS_FILE}" ]] && die "SECRETS_FILE указывает на нечитаемый файл"

commit="$(git rev-parse HEAD)" || die "это не git-репозиторий"
short="${commit:0:7}"
branch="$(git rev-parse --abbrev-ref HEAD)"
dirty="$(git status --porcelain)"

say "План (коммит $short, ветка $branch)"
cat <<PLAN
  1. рабочее дерево git чистое
  2. bash scripts/ci.sh
  3. bash db/scripts/migrate.sh        (Neon, DATABASE_URL_DIRECT: $([[ -n "$DATABASE_URL_DIRECT" ]] && echo задан || echo НЕ ЗАДАН))
  4. npx vercel deploy --prod --yes --env APP_VERSION=$short
  5. smoke: ${APP_URL:-<APP_URL не задан>}/api/health ждём version=$short, затем /api/health?deep=1 с db=ok (до ${SMOKE_TIMEOUT} с)
PLAN

if [[ $dry_run -eq 1 ]]; then
    say "Проверка окружения (dry-run, ничего не меняется)"
    [[ -z "$dirty" ]] && echo "  дерево git: чистое" || echo "  дерево git: ЕСТЬ незакоммиченные изменения ($(wc -l <<<"$dirty" | tr -d ' ') путей), реальный запуск остановится"
    [[ -n "$DATABASE_URL_DIRECT" ]] && echo "  DATABASE_URL_DIRECT: задан" || echo "  DATABASE_URL_DIRECT: НЕ ЗАДАН, реальный запуск остановится"
    [[ -n "$APP_URL" ]] && echo "  APP_URL: задан" || echo "  APP_URL: НЕ ЗАДАН, реальный запуск остановится"
    echo "  список ещё не применённых миграций: bash db/scripts/migrate.sh --dry-run (с тем же DATABASE_URL_DIRECT; здесь БД не трогается)"
    echo "dry-run: ничего не выполнено."
    exit 0
fi

say "1/5 Рабочее дерево git"
if [[ -n "$dirty" ]]; then
    echo "$dirty" | head -n 20 >&2
    die "дерево не чистое: закоммитьте или уберите изменения, деплой собирается из закоммиченного"
fi
echo "  чисто"
[[ -n "$DATABASE_URL_DIRECT" ]] || die "не задан DATABASE_URL_DIRECT (окружение или SECRETS_FILE)"
[[ -n "$APP_URL" ]] || die "не задан APP_URL (окружение или SECRETS_FILE): без него нечем проверить сайт"

say "2/5 CI"
env -u DATABASE_URL_DIRECT -u PGHOST -u PGPORT -u PGUSER -u PGPASSWORD -u PGDATABASE -u PGSSLMODE bash scripts/ci.sh || die "CI не прошёл, деплой отменён (ничего не изменено)"

say "3/5 Миграции на Neon"
DATABASE_URL_DIRECT="$DATABASE_URL_DIRECT" bash db/scripts/migrate.sh || die "миграции не применились. Каждая миграция идёт в своей транзакции: БД в состоянии до упавшей миграции, код на сайте не менялся"

say "4/5 Деплой на Vercel"
# Версию передаём явно: из рабочей копии git worktree CLI не читает git-метаданные, и VERCEL_GIT_COMMIT_SHA приходит пустой
npx vercel deploy --prod --yes --env "APP_VERSION=$short" || die "vercel deploy завершился с ошибкой. Миграции уже применены, они совместимы с прежним кодом: сайт продолжает работать на старой версии"

say "5/5 Smoke-проверка $APP_URL"
rollback_hint() {
    cat >&2 <<HINT

Версия $short на сайте не подтверждена. Что делать:
  - посмотреть журнал:  npx vercel logs "$APP_URL"
  - откатить код:       npx vercel rollback   (возврат на предыдущий production-деплой, секунды)
  - миграции откатывать не нужно: они только добавляют объекты и работают с прежней версией кода
HINT
}

json_field() { sed -n "s/.*\"$1\":\"\\([^\"]*\\)\".*/\\1/p" | head -n 1; }

deadline=$((SECONDS + SMOKE_TIMEOUT))
seen=""
while :; do
    body="$(curl -sS -m 10 "$APP_URL/api/health" 2>/dev/null || true)"
    seen="$(json_field version <<<"$body")"
    [[ "$seen" == "$short" ]] && break
    if [[ $SECONDS -ge $deadline ]]; then
        echo "За ${SMOKE_TIMEOUT} с версия не совпала: ожидалась $short, сайт отвечает «${seen:-ничего}»." >&2
        rollback_hint
        exit 1
    fi
    echo "  версия на сайте «${seen:-нет ответа}», ждём ${short}…"
    sleep 5
done
echo "  /api/health: version=$seen"

deep="$(curl -sS -m 30 -w '\n%{http_code}' "$APP_URL/api/health?deep=1" 2>/dev/null || true)"
code="${deep##*$'\n'}"
db="$(json_field db <<<"${deep%$'\n'*}")"
if [[ "$code" != "200" || "$db" != "ok" ]]; then
    echo "/api/health?deep=1: HTTP ${code:-нет ответа}, db=${db:-нет}. Ожидалось 200 и db=ok." >&2
    rollback_hint
    exit 1
fi
echo "  /api/health?deep=1: HTTP 200, db=ok"
say "Готово: $short развёрнут на $APP_URL"
