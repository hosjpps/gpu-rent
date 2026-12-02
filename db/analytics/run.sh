#!/usr/bin/env bash
# Печатает отчёт об активности (db/analytics/activity.sql) в markdown. Запросы только на чтение.
#   PGDATABASE=gpu_rent_dev bash db/analytics/run.sh                      — в терминал
#   PGDATABASE=gpu_rent bash db/analytics/run.sh --note "синтетический сид" > db/analytics/results/activity-gpu_rent-ДАТА.md
# Параметры: --days N — сколько последних дней с активностью в рядах по дням (по умолчанию 30);
#            --note ТЕКСТ — строка в шапку отчёта (например, что данные синтетические).
# Подключение — как у остальных скриптов db/scripts: PGHOST/PGPORT/PGUSER/PGDATABASE либо DATABASE_URL_DIRECT.
# Нужен владелец БД или суперпользователь: sessions, audit_log и feedback роли аналитика недоступны.
set -euo pipefail
# shellcheck source=../scripts/lib.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)/lib.sh"
use_database_url
# в отчёт не должны попадать NOTICE
export PGOPTIONS="-c client_min_messages=warning"

days=30
note=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --days) days="${2:?--days требует число}"; shift 2 ;;
        --note) note="${2:?--note требует текст}"; shift 2 ;;
        *) echo "Неизвестный параметр: $1" >&2; exit 2 ;;
    esac
done
[[ "$days" =~ ^[0-9]+$ && "$days" -ge 1 && "$days" -le 366 ]] || { echo "Ошибка: --days от 1 до 366" >&2; exit 2; }

sql_file="$(dirname "${BASH_SOURCE[0]}")/activity.sql"
script="$(mktemp)"
trap 'rm -f "$script"' EXIT

# Из activity.sql собирается один сценарий psql: общая подготовка и перед каждым запросом \echo-метки с заголовком.
# Один сеанс нужен, чтобы временные представления из подготовки были видны всем запросам.
# Одинарные кавычки в заголовках удваиваются: так \echo в psql печатает их как есть.
awk '
    function esc(s) { gsub(/\047/, "\047\047", s); return s }
    /^-- name: /  { if (open) print "\\echo @@END"; open = 1; print "\\echo @@BEGIN"; next }
    /^-- title: / { sub(/^-- title: /, ""); print "\\echo \047@@TITLE " esc($0) "\047"; next }
    /^-- note: /  { sub(/^-- note: /, "");  print "\\echo \047@@NOTE " esc($0) "\047"; next }
    { print }
    END { if (open) print "\\echo @@END" }
' "$sql_file" > "$script"

db_name="$(psql -X -Atq -c 'SELECT current_database()')"
server="$(psql -X -Atq -c "SELECT split_part(version(), ' ', 1) || ' ' || split_part(version(), ' ', 2)")"
echo "# Отчёт об активности: БД ${db_name}"
echo
echo "- Сформирован: $(date '+%Y-%m-%d %H:%M %Z')"
echo "- СУБД: ${server}"
echo "- Источник запросов: db/analytics/activity.sql, дней в рядах по дням: ${days}"
[[ -n "$note" ]] && echo "- Примечание: ${note}"

# Вывод psql в «невыровненном» виде с разделителем \037 (его нет в данных) превращается в таблицы markdown.
psql -X -q -v ON_ERROR_STOP=1 -v days="$days" -d "$PGDATABASE" \
    -P format=unaligned -P fieldsep=$'\037' -P footer=off -P null='' -P tuples_only=off \
    -f "$script" | awk -F'\037' '
    function cell(s) { gsub(/\|/, "\\|", s); return s }
    function row(   i, out) { out = "|"; for (i = 1; i <= NF; i++) out = out " " cell($i) " |"; print out }
    /^@@BEGIN$/ { state = "title"; rows = 0; next }
    /^@@TITLE / { sub(/^@@TITLE /, ""); print ""; print "## " $0; next }
    /^@@NOTE /  { sub(/^@@NOTE /, ""); print ""; print "_" $0 "_"; next }
    /^@@END$/   { if (!rows) print "\nНет данных."; state = ""; next }
    state == "title" {
        # первая строка после заголовков — шапка таблицы; печатается вместе с первой строкой данных, у пустого результата таблицы нет
        head = "|"; sep = "|"; for (i = 1; i <= NF; i++) { head = head " " cell($i) " |"; sep = sep " --- |" }
        state = "body"; next
    }
    state == "body" {
        if (!rows) { print ""; print head; print sep }
        rows++; row()
    }
'
