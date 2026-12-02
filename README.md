# GPU Rent

Проект сервиса аренды облачных GPU-серверов (по мотивам RunPod, Vast.ai, Immers.cloud).
Клиент пополняет баланс, выбирает модель GPU в дата-центре, запускает инстанс из шаблона
(PyTorch, Jupyter, Stable Diffusion), подключается по SSH и платит посекундно. Администратор
управляет дата-центрами, нодами, GPU и ценами, смотрит загрузку и выручку.

## Отчёты по практическим занятиям

| № | Тема | PDF | Исходник |
|---|---|---|---|
| 1 | Введение в дисциплину. Организация командной работы и выбор проекта | [reports/pr1.pdf](reports/pr1.pdf) | [pr1-vvedenie.md](docs/reports/pr1-vvedenie.md) |
| 2 | Анализ требований и планирование разработки монолитного веб-приложения | [reports/pr2.pdf](reports/pr2.pdf) | [pr2-trebovaniya-i-plan.md](docs/reports/pr2-trebovaniya-i-plan.md) |
| 3 | Проектирование БД: концептуальная и логическая модель | [reports/pr3.pdf](reports/pr3.pdf) | [pr3-logicheskoe-proektirovanie-bd.md](docs/reports/pr3-logicheskoe-proektirovanie-bd.md) |
| 4 | Проектирование БД: физическая реализация, оптимизация и безопасность | [reports/pr4.pdf](reports/pr4.pdf) | [pr4-fizicheskaya-realizaciya-bd.md](docs/reports/pr4-fizicheskaya-realizaciya-bd.md) |
| 5 | Реализация серверной части: REST API, аутентификация, безопасность, кэширование, тесты | [reports/pr5.pdf](reports/pr5.pdf) | [pr5-realizaciya-servera.md](docs/reports/pr5-realizaciya-servera.md) |
| 6 | Реализация клиентской части и интеграция с сервером | [reports/pr6.pdf](reports/pr6.pdf) | [pr6-realizaciya-klienta.md](docs/reports/pr6-realizaciya-klienta.md) |
| 7 | Развёртывание: Vercel и Neon, окружение, CI/CD | [reports/pr7.pdf](reports/pr7.pdf) | [pr7-deploy.md](docs/reports/pr7-deploy.md) |
| 8 | Безопасность, мониторинг и надёжность развёрнутой системы | [reports/pr8.pdf](reports/pr8.pdf) | [pr8-bezopasnost-i-nadezhnost.md](docs/reports/pr8-bezopasnost-i-nadezhnost.md) |
| 16 | Проектирование пользовательского интерфейса и опыта взаимодействия (UI/UX) веб-приложения GPU Rent | [reports/pr16.pdf](reports/pr16.pdf) | [pr16-ui-ux.md](docs/reports/pr16-ui-ux.md) |
| 17 | Разработка схемы и структуры базы данных веб-приложения: требования, схема, SQL-скрипты, запросы и тестирование | [reports/pr17.pdf](reports/pr17.pdf) | [pr17-baza-dannyh.md](docs/reports/pr17-baza-dannyh.md) |
| 18 | Серверная логика и бизнес-правила GPU Rent: каталог правил, программирование, безопасность, тестирование и отладка | [reports/pr18.pdf](reports/pr18.pdf) | [pr18-servernaya-logika.md](docs/reports/pr18-servernaya-logika.md) |
| 19 | Создание и документирование REST API веб-приложения: эндпоинты, реализация, спецификация OpenAPI, тестирование | [reports/pr19.pdf](reports/pr19.pdf) | [pr19-api.md](docs/reports/pr19-api.md) |
| 20 | Разработка механизма аутентификации и авторизации веб-приложения GPU Rent | [reports/pr20.pdf](reports/pr20.pdf) | [pr20-autentifikaciya.md](docs/reports/pr20-autentifikaciya.md) |
| 21 | Интеграция фронтенда GPU Rent с серверным API: запросы и обработка ответов, управление состоянием, согласование проверок и тестирование | [reports/pr21.pdf](reports/pr21.pdf) | [pr21-integraciya.md](docs/reports/pr21-integraciya.md) |
| 22 | Обеспечение безопасности веб-приложения и защита данных, хранящихся и передаваемых в сервисе GPU Rent | [reports/pr22.pdf](reports/pr22.pdf) | [pr22-bezopasnost.md](docs/reports/pr22-bezopasnost.md) |
| 23 | Кэширование и оптимизация производительности веб-приложения: замеры, кэш CDN и браузера, оптимизация SQL и объёма передаваемых данных | [reports/pr23.pdf](reports/pr23.pdf) | [pr23-keshirovanie.md](docs/reports/pr23-keshirovanie.md) |
| 24 | Паттерны проектирования и лучшие практики разработки в веб-приложении GPU Rent | [reports/pr24.pdf](reports/pr24.pdf) | [pr24-patterny.md](docs/reports/pr24-patterny.md) |
| 25 | Тестирование веб-приложения GPU Rent: модульное, интеграционное и нагрузочное, анализ результатов и устранение дефектов | [reports/pr25.pdf](reports/pr25.pdf) | [pr25-testirovanie.md](docs/reports/pr25-testirovanie.md) |
| 26 | Развёртывание веб-приложения и настройка серверной инфраструктуры: выбор хостинга, конфигурация Vercel и Neon, безопасность, мониторинг | [reports/pr26.pdf](reports/pr26.pdf) | [pr26-razvertyvanie.md](docs/reports/pr26-razvertyvanie.md) |
| 27 | Непрерывная интеграция и непрерывная доставка (CI/CD) веб-приложения GPU Rent: локальный конвейер проверок, миграций, деплоя и smoke-проверки | [reports/pr27.pdf](reports/pr27.pdf) | [pr27-ci-cd.md](docs/reports/pr27-ci-cd.md) |
| 28 | Мониторинг и логирование веб-приложения GPU Rent на Vercel и Neon | [reports/pr28.pdf](reports/pr28.pdf) | [pr28-monitoring.md](docs/reports/pr28-monitoring.md) |
| 29 | Сбор и анализ данных о пользовательской активности GPU Rent как часть мониторинга и приватность этих данных | [reports/pr29.pdf](reports/pr29.pdf) | [pr29-aktivnost-monitoring.md](docs/reports/pr29-aktivnost-monitoring.md) |
| 30 | Анализ пользовательской активности и сбор обратной связи в GPU Rent: форма отзывов, отчёты активности и итерационные улучшения | [reports/pr30.pdf](reports/pr30.pdf) | [pr30-obratnaya-svyaz.md](docs/reports/pr30-obratnaya-svyaz.md) |
| 31 | Подведение итогов, часть 1. Систематизация знаний по курсу на примере проекта GPU Rent (вопросы 1–50 из 100) | [reports/pr31.pdf](reports/pr31.pdf) | [pr31-itogi-1.md](docs/reports/pr31-itogi-1.md) |
| 32 | Подведение итогов, часть 2: ответы на вопросы 51–100 и итоги курса по проекту GPU Rent | [reports/pr32.pdf](reports/pr32.pdf) | [pr32-itogi-2.md](docs/reports/pr32-itogi-2.md) |

## Стек

- Сервер: Node.js 24 LTS, TypeScript, Express 4. На Vercel всё приложение работает как одна serverless-функция (`api/index.ts`), локально — обычный процесс.
- Клиент: React 18 + Vite, собирается в статику, которую раздаёт CDN Vercel; `/api/*` направляется в функцию.
- СУБД: PostgreSQL (`pgcrypto`, `btree_gist`, `citext`): на Neon (бесплатный тариф, Frankfurt), локально 16; миграции проверены на 16 и 18.
- Сессии хранятся в PostgreSQL (в БД только SHA-256 хэш токена), Redis не используется. Кэш каталога — HTTP-кэш CDN (`s-maxage`) и TanStack Query на клиенте.
- Деплой: Vercel (Hobby) + Neon, инструкции — [docs/deploy/vercel.md](docs/deploy/vercel.md) и [docs/deploy/neon.md](docs/deploy/neon.md). Расписание биллинга и проверки — GitHub Actions и Vercel Cron.

## Структура

```text
api/                 вход Vercel: export default createApp()
server/              бэкенд (Express, TypeScript): src/, test/, openapi.yaml
web/                 фронтенд (React, Vite), e2e-тесты Playwright в web/e2e
vercel.json          сборка, rewrites, заголовки безопасности, Vercel Cron
.github/workflows/   CI, вызов биллинга по расписанию, проверка доступности, резервная копия БД
docs/reports/        отчёты (markdown-исходники)
docs/diagrams/src/   диаграммы PlantUML
docs/diagrams/png/   отрендеренные диаграммы
docs/deploy/         развёртывание: Vercel, Neon, проверка резервной копии
docs/screenshots/    снимки экранов приложения
db/migrations/       SQL-миграции по порядку (NNNN_name.sql)
db/seed/             seed.sql (~1,2 млн записей потребления) и компактный seed_demo.sql
db/tests/            SQL-тесты и тест конкурентного доступа
db/bench/            сценарии EXPLAIN ANALYZE, результаты — в db/bench/results/
db/analytics/        запросы аналитики активности и run.sh, примеры отчётов — в db/analytics/results/
db/scripts/          reset.sh, test.sh, bench.sh, скрипты для Neon
scripts/             локальные CI и CD: ci.sh, deploy.sh
tools/               вспомогательные инструменты
reports/             готовые отчёты в PDF
```

## Запуск приложения локально

Нужны Node.js 20.19 или новее, либо 22.12+ (этого требуют Vite 7 и `@vitejs/plugin-react` 5; на Vercel используется 24) и PostgreSQL 16 с суперпользователем кластера
(подключение — переменные `PGHOST`, `PGUSER`, как в разделе про БД). Пароли ниже — только для локальной разработки.

```bash
# 1. База gpu_rent_dev: миграции, компактный демо-сид (пользователи admin@gpu-rent.example и demo@gpu-rent.example)
PGDATABASE=gpu_rent_dev DEMO_PASSWORD=demo12345 ADMIN_PASSWORD=admin12345 bash db/scripts/reset.sh --demo
# 2. LOGIN-роль gpu_rent_web, под которой работает сервер (RLS и GRANT действуют, это не владелец схемы)
PGDATABASE=gpu_rent_dev GPU_RENT_WEB_PASSWORD=webdev12345 bash db/scripts/create_login_role.sh
# 3. Переменные окружения сервера и зависимости
cp .env.example server/.env
npm run install:all
# 4. Сервер (порт 3001) и Vite (порт 5173) вместе; Vite проксирует /api на сервер
npm run dev
```

Сайт открывается на `http://localhost:5173`, документация API — на `http://localhost:3001/api/docs`.
Файл `server/.env` в `.gitignore`; в нём `DEMO_MAIL=1` и `DEMO_PAYMENTS=1`: вместо письма и платёжного шлюза
ответ API содержит ссылку подтверждения email или оплаты.

## Тесты

```bash
bash db/scripts/test.sh                  # SQL-тесты БД и конкурентный тест (нужна БД из раздела «База данных»)
npm test                                 # сервер: unit и интеграционные (vitest + supertest)
npm run test:unit --prefix server        # только unit, без БД
npm run typecheck                        # типы сервера и клиента
npm --prefix web run build               # сборка клиента
```

Интеграционные тесты сервера сами пересоздают БД `gpu_rent_test` (`db/scripts/test_server_db.sh`: миграции,
демо-сид, роль `gpu_rent_web`) и работают под настоящей LOGIN-ролью, как приложение. Имя тестовой БД должно
оканчиваться на `_test`.

Нагрузочные сценарии (autocannon) щадящие: не больше 20 соединений и 20 секунд на сценарий.

```bash
cd server && npm run build && set -a && . ./.env && set +a && NODE_ENV=development PORT=3016 node dist/index.js &
cd server && BASE_URL=http://localhost:3016 LOAD_PASSWORD=demo12345 CONNECTIONS=10 DURATION=15 \
  LOAD_NOTE="собранный dist, NODE_ENV=development" npm run load
```

Результаты с условиями прогона пишутся в `server/test/load/results/<имя>-<дата>.txt`. `NODE_ENV=production`
по http не подходит: cookie сессии получает флаг Secure и в браузере или клиенте без https не сохраняется.
Без `LOAD_PASSWORD` сценарии с входом пропускаются.

E2E (Playwright) лежат в `web/e2e`; адрес проверяемого сайта — `E2E_BASE_URL`, пароли пользователей —
`E2E_DEMO_PASSWORD`, `E2E_ADMIN_PASSWORD`. Изменяющие сценарии запускают только против локального приложения
или отдельной тестовой БД; против production — `E2E_READONLY=1`.

```bash
npx --prefix web playwright install chromium   # один раз; свой браузер — переменная E2E_CHROMIUM_PATH
E2E_DEMO_PASSWORD=demo12345 E2E_ADMIN_PASSWORD=admin12345 npm --prefix web run e2e
npm --prefix web run e2e:screenshots           # то же, плюс снимки экранов в docs/screenshots (пароли — как выше)
```

Каждый прогон регистрирует двух новых пользователей, а лимит регистраций с одного IP по умолчанию — 10 в час. При частых
прогонах поднимите его только для локального сервера: `AUTH_REGISTER_IP_MAX=200 AUTH_LOGIN_IP_MAX=1000`.
Сервер на другом порту: `API_URL=http://localhost:3101 npm --prefix web run dev` направит прокси Vite туда.

### Непрерывная интеграция

В `.github/workflows`:

- `ci.yml` — на push в main и на pull request: SQL-тесты БД, типы и тесты сервера, типы и сборка клиента (Postgres 16 как service, Node 24);
- `billing-cron.yml` — каждые 30 минут вызывает `POST /api/internal/billing`; нужны `secrets.CRON_SECRET` и `vars.APP_URL`, без них шаг пропускается;
- `uptime.yml` — раз в час проверяет `/api/health` и `/api/health?deep=1`; нужен `vars.APP_URL`;
- `db-backup.yml` — раз в сутки `pg_dump` боевой БД с проверочным восстановлением в Postgres service; нужен `secrets.DATABASE_URL_DIRECT`. В артефакт (7 дней) дамп попадает только зашифрованным (`secrets.BACKUP_PASSPHRASE`): репозиторий публичный, артефакты видны любому вошедшему в GitHub.

### Локальный CI/CD

GitHub Actions выше требуют права `workflow` у токена, поэтому те же проверки доступны локально:

- `bash scripts/ci.sh` — типы сервера и клиента, unit, интеграционные, SQL-тесты (`db/scripts/test.sh`, БД `PGDATABASE`, по умолчанию `gpu_rent`, миграции применены) и сборка клиента; шаги идут по порядку и останавливаются на первом провале, в конце итог со временем шагов, полный вывод — в `build/ci-<время>.log`. `--e2e` добавляет Playwright: нужны запущенные сервер и vite, `E2E_DEMO_PASSWORD` и `E2E_ADMIN_PASSWORD`.
- `bash scripts/deploy.sh` — чистое дерево git, `scripts/ci.sh`, миграции на Neon (`db/scripts/migrate.sh`), `npx vercel deploy --prod --yes`, затем проверка сайта: `/api/health` должен вернуть `version` = первые 7 символов хэша HEAD, `/api/health?deep=1` — `db: ok`; при провале код 1 и подсказка про `npx vercel rollback`. `DATABASE_URL_DIRECT` и `APP_URL` берутся из окружения или из файла `SECRETS_FILE=путь` (читаются только эти ключи, значения не печатаются). `--dry-run` печатает план и проверяет окружение, ничего не меняя.

## База данных

Нужен PostgreSQL 16 с расширениями `pgcrypto`, `btree_gist`, `citext` и пользователь с правами
суперпользователя кластера (скрипты создают роли `gpu_rent_owner`, `gpu_rent_app`,
`gpu_rent_analyst`). Параметры подключения — стандартные переменные `PGHOST`, `PGPORT`, `PGUSER`,
имя БД — `PGDATABASE` (по умолчанию `gpu_rent`).

```bash
bash db/scripts/reset.sh            # пересоздать БД: миграции + сид (около минуты)
bash db/scripts/reset.sh --no-seed  # только миграции
bash db/scripts/test.sh             # SQL-тесты, ненулевой код при падении
bash db/tests/concurrency.sh        # параллельные сессии: запуск инстансов, пополнение, биллинг
bash db/scripts/bench.sh            # сценарии EXPLAIN ANALYZE → db/bench/results/
```

Ключевые решения схемы:

- запрет двойного выделения GPU — `EXCLUDE USING gist (gpu_id WITH =, allocated_during WITH &&)`;
- история цен без пересечений периодов — `tstzrange` + `EXCLUDE`;
- журнал операций баланса неизменяем, `users.balance` — кэш суммы журнала, поддерживается триггером;
- `usage_records` секционирована по месяцам (BRIN по времени, partition pruning);
- изоляция клиентов — Row Level Security по контексту `app.user_id`;
- секреты окружения инстансов — `pgp_sym_encrypt`, ключ передаётся приложением и в БД не хранится.

## Обратная связь

Пользователь отправляет отзыв на странице «Обратная связь» (категория, оценка 1–5, текст до 2000 символов; страница и браузер подставляются сами) и видит свои отзывы со статусом. Не более 5 отзывов в сутки на пользователя. Администратор разбирает их в «Админка → Отзывы»: фильтры по статусу и категории, статусы `new`, `reviewed`, `done`. Таблица `feedback` — миграция `0015_feedback.sql`, клиент видит только свои строки (RLS), статус меняет только администратор; роли аналитика доступно представление `v_feedback_masked` без текста и автора. API: `POST` и `GET /api/feedback`, `GET /api/admin/feedback`, `POST /api/admin/feedback/{id}/status` (описаны в `server/openapi.yaml`).

## Аналитика активности

`db/analytics/activity.sql` — именованные запросы на чтение: активные пользователи по дням и месяцам, длительность сеансов, устройства и браузеры по User-Agent, популярные действия по `audit_log`, воронка «регистрация → email → пополнение → первый запуск», модели GPU и дата-центры, сводка по отзывам. Отчёт в markdown: `PGDATABASE=gpu_rent bash db/analytics/run.sh [--days 30] [--note "текст"]`. Запускает владелец БД или суперпользователь (у роли аналитика нет доступа к `sessions` и `audit_log`); в отчёте только агрегаты. Примеры на синтетических данных — `db/analytics/results/`.
