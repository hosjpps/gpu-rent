-- 15: обратная связь (0015): ограничения таблицы, RLS клиент/администратор, права на столбцы, представление аналитика.
-- Проверки под настоящими ролями (SET LOCAL ROLE), как в 07.
\set ON_ERROR_STOP on
BEGIN;
\ir _helpers.sql
\ir _fixture.sql

-- ---------------------------------------------------------------------------------------------
-- Ограничения таблицы (суперпользователь, чтобы проверять именно CHECK, а не права)
-- ---------------------------------------------------------------------------------------------
DO $$
DECLARE
    u1 bigint := pg_temp.fx('u1');
BEGIN
    INSERT INTO feedback (user_id, category, message) VALUES (u1, 'bug', 'Кнопка не нажимается');
    PERFORM pg_temp.assert_eq((SELECT status FROM feedback WHERE user_id = u1), 'new', 'new feedback starts as new');
    PERFORM pg_temp.assert_true((SELECT rating IS NULL AND page IS NULL AND user_agent IS NULL FROM feedback WHERE user_id = u1), 'rating, page and user_agent are optional');
    DELETE FROM feedback;

    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message) VALUES (%s, ''praise'', ''Всё отлично'')', u1),
                                  '23514', 'category outside of the list is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, rating) VALUES (%s, ''idea'', ''Добавьте тёмную тему'', 0)', u1),
                                  '23514', 'rating 0 is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, rating) VALUES (%s, ''idea'', ''Добавьте тёмную тему'', 6)', u1),
                                  '23514', 'rating 6 is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message) VALUES (%s, ''idea'', ''abcd'')', u1),
                                  '23514', 'message shorter than 5 characters is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message) VALUES (%s, ''idea'', ''   a   '')', u1),
                                  '23514', 'message of spaces around one character is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message) VALUES (%s, ''idea'', repeat(''я'', 2001))', u1),
                                  '23514', 'message longer than 2000 characters is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, page) VALUES (%s, ''ux'', ''Длинный путь'', repeat(''/'', 201))', u1),
                                  '23514', 'page longer than 200 characters is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, user_agent) VALUES (%s, ''ux'', ''Длинный агент'', repeat(''a'', 301))', u1),
                                  '23514', 'user_agent longer than 300 characters is rejected');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, status) VALUES (%s, ''ux'', ''Неизвестный статус'', ''closed'')', u1),
                                  '23514', 'unknown status is rejected');
    PERFORM pg_temp.assert_raises('INSERT INTO feedback (user_id, category, message) VALUES (-1, ''ux'', ''Нет такого пользователя'')',
                                  '23503', 'feedback of an unknown user is rejected (FK)');
    INSERT INTO feedback (user_id, category, message, rating) VALUES (u1, 'billing', repeat('я', 2000), 5);
    PERFORM pg_temp.ok('message of exactly 2000 characters and rating 5 are accepted');
    DELETE FROM feedback;
END
$$;

-- ---------------------------------------------------------------------------------------------
-- Клиент: свои отзывы
-- ---------------------------------------------------------------------------------------------
SET LOCAL ROLE gpu_rent_app;
SELECT pg_temp.as_user(pg_temp.fx('u1')) \g /dev/null
DO $$
DECLARE
    u1 bigint := pg_temp.fx('u1'); u2 bigint := pg_temp.fx('u2'); n int;
BEGIN
    INSERT INTO feedback (user_id, category, message, rating, page, user_agent) VALUES (u1, 'idea', 'Добавьте тёмную тему', 4, '/settings', 'Mozilla/5.0 test');
    PERFORM pg_temp.ok('u1 can create feedback for itself');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message) VALUES (%s, ''bug'', ''Подделка от имени другого'')', u2),
                                  '42501', 'u1 cannot create feedback in the name of u2 (WITH CHECK)');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, status) VALUES (%s, ''bug'', ''Сразу в статусе done'', ''done'')', u1),
                                  '42501', 'client cannot set status on INSERT (column privilege)');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message, created_at) VALUES (%s, ''bug'', ''Задним числом'', now() - interval ''1 year'')', u1),
                                  '42501', 'client cannot set created_at on INSERT (column privilege)');

    UPDATE feedback SET status = 'done' WHERE user_id = u1;
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM pg_temp.assert_eq(n, 0, 'client UPDATE of status affects 0 rows (RLS: only admin updates)');
    PERFORM pg_temp.assert_raises('UPDATE feedback SET message = ''изменено клиентом''', '42501', 'client cannot update message (column privilege)');
    PERFORM pg_temp.assert_raises('DELETE FROM feedback', '42501', 'client cannot delete feedback (no DELETE grant)');
END
$$;
RESET ROLE;

-- Данные второго пользователя готовим суперпользователем, чтобы не зависеть от проверок выше.
INSERT INTO feedback (user_id, category, message, rating) VALUES (pg_temp.fx('u2'), 'bug', 'Ошибка при запуске инстанса', 2);

SET LOCAL ROLE gpu_rent_app;
SELECT pg_temp.as_user(pg_temp.fx('u1')) \g /dev/null
DO $$
BEGIN
    PERFORM pg_temp.assert_eq((SELECT count(*)::int FROM feedback), 1, 'u1 sees exactly one row: its own');
    PERFORM pg_temp.assert_eq((SELECT count(*)::int FROM feedback WHERE user_id = pg_temp.fx('u2')), 0, 'u1 cannot see the feedback of u2 even by an explicit filter');
    PERFORM pg_temp.assert_eq((SELECT status FROM feedback), 'new', 'the status of the own feedback was not changed by the rejected update');
END
$$;
SELECT pg_temp.as_user(pg_temp.fx('u2')) \g /dev/null
DO $$
BEGIN
    PERFORM pg_temp.assert_eq((SELECT count(*)::int FROM feedback), 1, 'u2 sees exactly one row: its own');
    PERFORM pg_temp.assert_eq((SELECT user_id FROM feedback), pg_temp.fx('u2'), 'and it is the row of u2');
END
$$;
-- без контекста пользователя строк нет, ошибки нет
SELECT set_config('app.user_id', '', true), set_config('app.user_role', '', true) \g /dev/null
DO $$
BEGIN
    PERFORM pg_temp.assert_eq((SELECT count(*)::int FROM feedback), 0, 'no app.user_id: zero rows, no error');
END
$$;

-- ---------------------------------------------------------------------------------------------
-- Администратор: видит все, меняет только status, пишет только от своего имени
-- ---------------------------------------------------------------------------------------------
SELECT pg_temp.as_user(pg_temp.fx('adm'), 'admin') \g /dev/null
DO $$
DECLARE
    n int;
BEGIN
    PERFORM pg_temp.assert_eq((SELECT count(*)::int FROM feedback), 2, 'admin sees the feedback of everyone');
    UPDATE feedback SET status = 'reviewed' WHERE user_id = pg_temp.fx('u2');
    GET DIAGNOSTICS n = ROW_COUNT;
    PERFORM pg_temp.assert_eq(n, 1, 'admin can change the status of someone else''s feedback');
    PERFORM pg_temp.assert_raises('UPDATE feedback SET status = ''closed''', '23514', 'admin cannot set a status outside of the list');
    PERFORM pg_temp.assert_raises('UPDATE feedback SET message = ''правка администратора''', '42501', 'admin cannot rewrite the message (column privilege)');
    PERFORM pg_temp.assert_raises('UPDATE feedback SET user_id = ' || pg_temp.fx('adm'), '42501', 'admin cannot reassign the author (column privilege)');
    PERFORM pg_temp.assert_raises(format('INSERT INTO feedback (user_id, category, message) VALUES (%s, ''bug'', ''Админ пишет от имени клиента'')', pg_temp.fx('u1')),
                                  '42501', 'admin cannot create feedback in the name of a client');
END
$$;
RESET ROLE;
DO $$
BEGIN
    PERFORM pg_temp.assert_eq((SELECT status FROM feedback WHERE user_id = pg_temp.fx('u2')), 'reviewed', 'the status change by admin was stored');
END
$$;

-- ---------------------------------------------------------------------------------------------
-- Аналитик: только представление без текста и автора
-- ---------------------------------------------------------------------------------------------
SET LOCAL ROLE gpu_rent_analyst;
DO $$
BEGIN
    PERFORM pg_temp.assert_raises('SELECT * FROM feedback', '42501', 'analyst cannot SELECT from feedback');
    PERFORM pg_temp.assert_raises('SELECT message FROM feedback', '42501', 'analyst cannot SELECT feedback.message');
    PERFORM pg_temp.assert_raises('UPDATE v_feedback_masked SET status = ''done''', '42501', 'analyst cannot modify feedback through the view');
    PERFORM pg_temp.assert_eq((SELECT count(*)::int FROM v_feedback_masked), 2, 'analyst can read v_feedback_masked (all rows, no RLS for the view owner)');
    PERFORM pg_temp.assert_true(NOT EXISTS (SELECT 1 FROM information_schema.columns
                                            WHERE table_name = 'v_feedback_masked' AND column_name IN ('message', 'user_id', 'user_agent')),
                                'the view has no message, user_id or user_agent columns');
END
$$;
RESET ROLE;

ROLLBACK;
