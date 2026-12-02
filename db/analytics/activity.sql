-- Аналитика активности GPU Rent: набор именованных запросов только на чтение.
-- Запуск: db/analytics/run.sh (печатает отчёт в markdown по БД из PGDATABASE).
--
-- Формат файла, на который опирается run.sh: перед каждым запросом идут три строки-заголовка
--   -- name: короткий_идентификатор
--   -- title: заголовок раздела отчёта
--   -- note: пояснение, как читать цифры (необязательно)
-- и сам запрос, заканчивающийся «;». Всё до первого «-- name:» — общая подготовка сеанса.
--
-- Запрашиваются sessions, audit_log и feedback, которых у роли аналитика нет (ей доступны только маскированные
-- представления), поэтому отчёт запускает владелец БД или суперпользователь. Персональных данных в выводе нет:
-- только агрегаты и категории устройств, сырой User-Agent и email наружу не выходят.
-- Сутки считаются по Москве, как в дашборде администратора.
-- Параметр :days (по умолчанию 30) — сколько последних дней с активностью показать в рядах по дням.

SET search_path = gpu_rent, pg_catalog;
SET statement_timeout = '120s';

-- Любое действие пользователя, которое оставляет след в БД: вход, работа в сеансе, запуск инстанса, платёж,
-- отзыв, запись журнала аудита от его имени. По этой выборке считаются активные пользователи.
CREATE TEMP VIEW user_events AS
    SELECT user_id, created_at   AS ts, 'login'    AS source FROM sessions
    UNION ALL
    SELECT user_id, last_seen_at AS ts, 'session'  AS source FROM sessions
    UNION ALL
    SELECT user_id, created_at   AS ts, 'instance' AS source FROM instances
    UNION ALL
    SELECT user_id, created_at   AS ts, 'payment'  AS source FROM payments
    UNION ALL
    SELECT user_id, created_at   AS ts, 'feedback' AS source FROM feedback
    UNION ALL
    SELECT actor_user_id, created_at AS ts, 'audit' AS source FROM audit_log WHERE actor_user_id IS NOT NULL;

-- Сеансы с типом устройства и браузером, разобранными из User-Agent.
-- Порядок проверок важен: Edge и Opera в строке называют себя ещё и Chrome, Chrome — ещё и Safari.
CREATE TEMP VIEW session_ua AS
SELECT s.id, s.user_id, s.created_at, s.last_seen_at, s.expires_at,
       CASE
           WHEN s.user_agent IS NULL OR s.user_agent = '' THEN 'неизвестно'
           WHEN s.user_agent !~* 'mozilla|opera' THEN 'скрипт / CLI'
           WHEN s.user_agent ~* 'ipad|tablet' OR (s.user_agent ~* 'android' AND s.user_agent !~* 'mobile') THEN 'планшет'
           WHEN s.user_agent ~* 'mobile|iphone|android' THEN 'телефон'
           ELSE 'компьютер'
       END AS device,
       CASE
           WHEN s.user_agent IS NULL OR s.user_agent = '' THEN 'неизвестно'
           WHEN s.user_agent !~* 'mozilla|opera' THEN 'скрипт / CLI'
           WHEN s.user_agent ~* 'headlesschrome' THEN 'HeadlessChrome (автотесты)'
           WHEN s.user_agent ~* 'edg(e|a|ios)?/' THEN 'Edge'
           WHEN s.user_agent ~* 'opr/|opera' THEN 'Opera'
           WHEN s.user_agent ~* 'firefox/|fxios/' THEN 'Firefox'
           WHEN s.user_agent ~* 'chrome/|crios/' THEN 'Chrome'
           WHEN s.user_agent ~* 'safari/' THEN 'Safari'
           ELSE 'другой'
       END AS browser
FROM sessions s;

-- name: summary
-- title: Сводка
-- note: Активным считается пользователь с любым событием из user_events (вход, инстанс, платёж, отзыв, запись аудита). Окна считаются от последнего события в БД, а не от сегодняшнего дня: на старых данных ряд не должен получиться пустым.
WITH last_event AS (
    SELECT max(ts) AS ts FROM user_events
)
SELECT 'Пользователей (клиенты)' AS "Показатель", count(*)::text AS "Значение" FROM users WHERE role = 'client'
UNION ALL SELECT 'из них с подтверждённым email', count(*)::text FROM users WHERE role = 'client' AND email_verified_at IS NOT NULL
UNION ALL SELECT 'из них заблокировано', count(*)::text FROM users WHERE role = 'client' AND status = 'blocked'
UNION ALL SELECT 'Последнее событие', coalesce(to_char(ts AT TIME ZONE 'Europe/Moscow', 'YYYY-MM-DD HH24:MI'), '—') FROM last_event
UNION ALL SELECT 'Активных за последние 7 суток',
                 count(DISTINCT e.user_id)::text FROM user_events e, last_event l WHERE e.ts > l.ts - interval '7 days'
UNION ALL SELECT 'Активных за последние 30 суток',
                 count(DISTINCT e.user_id)::text FROM user_events e, last_event l WHERE e.ts > l.ts - interval '30 days'
UNION ALL SELECT 'Сеансов в таблице sessions', count(*)::text FROM sessions
UNION ALL SELECT 'Записей в журнале аудита', count(*)::text FROM audit_log
UNION ALL SELECT 'Отзывов', count(*)::text FROM feedback;

-- name: dau
-- title: Активные пользователи по дням
-- note: Последние дни с активностью, новые сверху. Столбцы справа — сколько событий каждого вида в этот день; один пользователь может дать несколько событий.
SELECT (ts AT TIME ZONE 'Europe/Moscow')::date AS "День",
       count(DISTINCT user_id)              AS "Активных",
       count(*) FILTER (WHERE source = 'login')    AS "Входов",
       count(*) FILTER (WHERE source = 'instance') AS "Запусков инстансов",
       count(*) FILTER (WHERE source = 'payment')  AS "Платежей создано",
       count(*) FILTER (WHERE source = 'feedback') AS "Отзывов",
       count(*) FILTER (WHERE source = 'audit')    AS "Записей аудита"
FROM user_events
GROUP BY 1
ORDER BY 1 DESC
LIMIT :days;

-- name: mau
-- title: Активные пользователи и новые регистрации по месяцам
-- note: За последние 12 месяцев с активностью. Доля вернувшихся — активные месяца, зарегистрированные раньше этого месяца, от всех активных.
WITH months AS (
    SELECT date_trunc('month', ts AT TIME ZONE 'Europe/Moscow')::date AS month, user_id
    FROM user_events
    GROUP BY 1, 2
), active AS (
    SELECT m.month, count(*) AS active_users,
           count(*) FILTER (WHERE (u.created_at AT TIME ZONE 'Europe/Moscow')::date < m.month) AS returning_users
    FROM months m JOIN users u ON u.id = m.user_id
    GROUP BY m.month
), registered AS (
    SELECT date_trunc('month', created_at AT TIME ZONE 'Europe/Moscow')::date AS month, count(*) AS new_users
    FROM users WHERE role = 'client' GROUP BY 1
)
SELECT to_char(a.month, 'YYYY-MM') AS "Месяц",
       a.active_users AS "Активных",
       coalesce(r.new_users, 0) AS "Новых регистраций",
       round(100.0 * a.returning_users / NULLIF(a.active_users, 0), 1) AS "Вернувшихся, %"
FROM active a LEFT JOIN registered r USING (month)
ORDER BY a.month DESC
LIMIT 12;

-- name: session_duration_stats
-- title: Длительность сеансов
-- note: Длительность = last_seen_at - created_at. Выход из системы удаляет сеанс, поэтому в таблице остаются живые и просроченные сеансы, а завершённые не видны: цифры занижены. Окно скользящее, last_seen_at обновляется при обращениях.
SELECT count(*) AS "Сеансов",
       count(DISTINCT user_id) AS "Пользователей",
       coalesce(to_char(avg(last_seen_at - created_at), 'HH24:MI:SS'), '—') AS "Средняя",
       coalesce(to_char(percentile_cont(0.5) WITHIN GROUP (ORDER BY last_seen_at - created_at), 'HH24:MI:SS'), '—') AS "Медиана",
       coalesce(to_char(percentile_cont(0.9) WITHIN GROUP (ORDER BY last_seen_at - created_at), 'HH24:MI:SS'), '—') AS "90-й процентиль",
       coalesce(to_char(max(last_seen_at - created_at), 'HH24:MI:SS'), '—') AS "Самый долгий",
       count(*) FILTER (WHERE expires_at > now()) AS "Ещё действуют"
FROM sessions;

-- name: session_duration_buckets
-- title: Сеансы по длительности
SELECT b.bucket AS "Длительность",
       count(s.id) AS "Сеансов",
       coalesce(round(100.0 * count(s.id) / NULLIF(sum(count(s.id)) OVER (), 0), 1), 0) AS "Доля, %"
FROM (VALUES (1, 'до 1 минуты'), (2, '1–5 минут'), (3, '5–30 минут'), (4, '30 минут – 2 часа'), (5, 'больше 2 часов')) AS b(ord, bucket)
LEFT JOIN sessions s ON CASE
        WHEN s.last_seen_at - s.created_at < interval '1 minute' THEN 1
        WHEN s.last_seen_at - s.created_at < interval '5 minutes' THEN 2
        WHEN s.last_seen_at - s.created_at < interval '30 minutes' THEN 3
        WHEN s.last_seen_at - s.created_at < interval '2 hours' THEN 4
        ELSE 5 END = b.ord
GROUP BY b.ord, b.bucket
ORDER BY b.ord;

-- name: devices
-- title: Типы устройств
-- note: Разбор User-Agent сеансов: «скрипт / CLI» — запросы без Mozilla в строке (curl, node, клиенты API), «HeadlessChrome» в браузерах ниже — автотесты.
SELECT device AS "Устройство",
       count(*) AS "Сеансов",
       count(DISTINCT user_id) AS "Пользователей",
       round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 1) AS "Доля, %"
FROM session_ua
GROUP BY device
ORDER BY count(*) DESC, device;

-- name: browsers
-- title: Браузеры по типам устройств
SELECT browser AS "Браузер", device AS "Устройство",
       count(*) AS "Сеансов",
       count(DISTINCT user_id) AS "Пользователей"
FROM session_ua
GROUP BY browser, device
ORDER BY count(*) DESC, browser, device;

-- name: actions
-- title: Популярные действия (журнал аудита)
-- note: Топ-20 действий. Журнал ведёт приложение и триггеры БД: смена статуса инстанса, платежи, ключи, цены, блокировки, отзывы. Действия системы (биллинг) идут без автора.
SELECT action AS "Действие",
       count(*) AS "Событий",
       count(DISTINCT actor_user_id) AS "Исполнителей",
       to_char(min(created_at AT TIME ZONE 'Europe/Moscow'), 'YYYY-MM-DD') AS "Первое",
       to_char(max(created_at AT TIME ZONE 'Europe/Moscow'), 'YYYY-MM-DD') AS "Последнее"
FROM audit_log
GROUP BY action
ORDER BY count(*) DESC, action
LIMIT 20;

-- name: funnel
-- title: Воронка: регистрация, подтверждение email, пополнение, первый запуск
-- note: Строгая воронка: на каждом шаге остаются только те, кто прошёл все предыдущие (клиенты, не администраторы). Пополнение — платёж succeeded, запуск — любой инстанс пользователя. Конверсия считается от предыдущего шага и от регистрации.
WITH reg AS (
    SELECT id FROM users WHERE role = 'client'
), verified AS (
    SELECT id FROM users WHERE role = 'client' AND email_verified_at IS NOT NULL
), paid AS (
    SELECT DISTINCT v.id FROM verified v JOIN payments p ON p.user_id = v.id AND p.status = 'succeeded'
), launched AS (
    SELECT DISTINCT p.id FROM paid p JOIN instances i ON i.user_id = p.id
), steps AS (
    SELECT 1 AS n, 'Регистрация' AS step, count(*) AS users FROM reg
    UNION ALL SELECT 2, 'Email подтверждён', count(*) FROM verified
    UNION ALL SELECT 3, 'Первое пополнение', count(*) FROM paid
    UNION ALL SELECT 4, 'Первый запуск инстанса', count(*) FROM launched
)
SELECT n AS "№", step AS "Шаг", users AS "Пользователей",
       round(100.0 * users / NULLIF(lag(users) OVER (ORDER BY n), 0), 1) AS "От предыдущего, %",
       round(100.0 * users / NULLIF(first_value(users) OVER (ORDER BY n), 0), 1) AS "От регистрации, %"
FROM steps
ORDER BY n;

-- name: funnel_timing
-- title: Воронка: сколько времени проходит между шагами
-- note: Медиана по тем, кто дошёл до шага. Шаги с отрицательным интервалом (событие раньше предыдущего, бывает в синтетических данных) не учитываются.
WITH t AS (
    SELECT u.id,
           u.created_at AS registered_at,
           u.email_verified_at AS verified_at,
           (SELECT min(p.paid_at) FROM payments p WHERE p.user_id = u.id AND p.status = 'succeeded') AS first_paid_at,
           (SELECT min(i.created_at) FROM instances i WHERE i.user_id = u.id) AS first_instance_at
    FROM users u WHERE u.role = 'client'
), d AS (
    SELECT 1 AS n, 'Регистрация → подтверждение email' AS transition, verified_at - registered_at AS delta FROM t
    UNION ALL SELECT 2, 'Подтверждение → первое пополнение', first_paid_at - verified_at FROM t
    UNION ALL SELECT 3, 'Первое пополнение → первый запуск', first_instance_at - first_paid_at FROM t
)
SELECT transition AS "Переход",
       count(delta) FILTER (WHERE delta >= interval '0') AS "Пользователей",
       coalesce(round(extract(epoch FROM percentile_cont(0.5) WITHIN GROUP (ORDER BY delta) FILTER (WHERE delta >= interval '0')) / 3600.0, 1)::text, '—') AS "Медиана, ч"
FROM d
GROUP BY n, transition
ORDER BY n;

-- name: gpu_models
-- title: Популярные модели GPU
-- note: Запуски и пользователи — по таблице instances (все статусы, включая удалённые); GPU-часы и выручка — по витрине mv_daily_revenue (обновляется планировщиком, поэтому может отставать от инстансов).
WITH launches AS (
    SELECT i.gpu_model_id,
           count(*) AS launches,
           count(DISTINCT i.user_id) AS users,
           sum(i.gpu_count) AS gpus,
           round(100.0 * count(*) FILTER (WHERE i.pricing_type = 'spot') / count(*), 1) AS spot_pct
    FROM instances i GROUP BY i.gpu_model_id
), revenue AS (
    SELECT gpu_model_id, sum(gpu_hours) AS gpu_hours, sum(revenue) AS revenue
    FROM mv_daily_revenue GROUP BY gpu_model_id
)
SELECT m.name AS "Модель", m.vram_gb AS "VRAM, ГБ",
       l.launches AS "Запусков", l.users AS "Пользователей", l.gpus AS "GPU", l.spot_pct AS "Spot, %",
       round(coalesce(r.gpu_hours, 0), 0) AS "GPU-часов",
       round(coalesce(r.revenue, 0), 0) AS "Выручка, ₽"
FROM launches l
JOIN gpu_models m ON m.id = l.gpu_model_id
LEFT JOIN revenue r ON r.gpu_model_id = l.gpu_model_id
ORDER BY l.launches DESC, m.name
LIMIT 15;

-- name: datacenters
-- title: Популярные дата-центры
SELECT d.code AS "Дата-центр", d.city AS "Город",
       count(i.id) AS "Запусков",
       count(DISTINCT i.user_id) AS "Пользователей",
       round(100.0 * count(i.id) / NULLIF(sum(count(i.id)) OVER (), 0), 1) AS "Доля, %",
       round(coalesce((SELECT sum(r.revenue) FROM mv_daily_revenue r WHERE r.datacenter_id = d.id), 0), 0) AS "Выручка, ₽"
FROM datacenters d
LEFT JOIN nodes n ON n.datacenter_id = d.id
LEFT JOIN instances i ON i.node_id = n.id
GROUP BY d.id, d.code, d.city
ORDER BY count(i.id) DESC, d.code;

-- name: top_offers
-- title: Самые востребованные пары «дата-центр × модель»
SELECT d.code AS "Дата-центр", m.name AS "Модель",
       count(*) AS "Запусков",
       count(DISTINCT i.user_id) AS "Пользователей"
FROM instances i
JOIN nodes n ON n.id = i.node_id
JOIN datacenters d ON d.id = n.datacenter_id
JOIN gpu_models m ON m.id = i.gpu_model_id
GROUP BY d.code, m.name
ORDER BY count(*) DESC, d.code, m.name
LIMIT 10;

-- name: feedback_summary
-- title: Отзывы: категории и средняя оценка
-- note: Строка «все» — итог по таблице. Средняя оценка считается только по отзывам, где оценка поставлена.
SELECT CASE category WHEN 'bug' THEN 'Ошибка (bug)' WHEN 'idea' THEN 'Идея (idea)' WHEN 'ux' THEN 'Удобство (ux)'
                    WHEN 'billing' THEN 'Оплата (billing)' WHEN 'other' THEN 'Другое (other)' ELSE 'все' END AS "Категория",
       count(*) AS "Отзывов",
       count(rating) AS "С оценкой",
       coalesce(round(avg(rating), 2)::text, '—') AS "Средняя оценка",
       count(*) FILTER (WHERE status = 'new') AS "Новых",
       count(*) FILTER (WHERE status = 'reviewed') AS "Просмотрено",
       count(*) FILTER (WHERE status = 'done') AS "Решено"
FROM feedback
GROUP BY ROLLUP (category)
ORDER BY (category IS NULL), count(*) DESC, category;

-- name: feedback_pages
-- title: Отзывы: с каких страниц пишут
SELECT coalesce(page, '(не указана)') AS "Страница",
       count(*) AS "Отзывов",
       coalesce(round(avg(rating), 2)::text, '—') AS "Средняя оценка"
FROM feedback
GROUP BY page
ORDER BY count(*) DESC, page
LIMIT 10;
