-- 0015: обратная связь пользователей: оценка, категория и текст отзыва, статус разбора администратором.
--
-- Принципы:
--   * клиент создаёт и видит только свои отзывы, администратор видит все и меняет только status (UPDATE
--     выдан на один столбец, поэтому текст и автора после отправки не изменить даже администратору);
--   * ограничения продублированы в CHECK: приложение проверяет те же границы, но база не должна принимать
--     мусор от другого клиента или ручного INSERT;
--   * роль аналитика получает только представление без текста и автора: отзыв — свободный текст, в нём
--     бывают email и телефоны, а аналитике нужны категория, оценка и динамика (как с v_users_masked);
--   * миграция только добавляет объекты: откат кода на предыдущую версию её не ломает.
BEGIN;
SET LOCAL ROLE gpu_rent_owner;
SET LOCAL search_path = gpu_rent, pg_catalog;

CREATE TABLE feedback (
    id         bigint GENERATED ALWAYS AS IDENTITY,
    user_id    bigint      NOT NULL,
    category   text        NOT NULL,
    rating     smallint,                 -- NULL: пользователь оценку не поставил
    message    text        NOT NULL,
    page       text,                     -- путь страницы, с которой отправлен отзыв (location.pathname)
    user_agent text,                     -- усечённый User-Agent браузера: помогает воспроизводить ошибки вёрстки
    status     text        NOT NULL DEFAULT 'new',
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_feedback PRIMARY KEY (id),
    CONSTRAINT fk_feedback_user FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
    CONSTRAINT ck_feedback_category CHECK (category IN ('bug', 'idea', 'ux', 'billing', 'other')),
    CONSTRAINT ck_feedback_rating CHECK (rating IS NULL OR rating BETWEEN 1 AND 5),
    -- длина считается без крайних пробелов: «     » из пяти пробелов отзывом не является
    CONSTRAINT ck_feedback_message CHECK (char_length(btrim(message)) >= 5 AND char_length(message) <= 2000),
    CONSTRAINT ck_feedback_page CHECK (page IS NULL OR char_length(page) <= 200),
    CONSTRAINT ck_feedback_user_agent CHECK (user_agent IS NULL OR char_length(user_agent) <= 300),
    CONSTRAINT ck_feedback_status CHECK (status IN ('new', 'reviewed', 'done'))
);
CREATE INDEX idx_feedback_created      ON feedback (created_at DESC);
CREATE INDEX idx_feedback_user_created ON feedback (user_id, created_at DESC);

COMMENT ON TABLE feedback IS 'Отзывы пользователей: категория, оценка 1–5 (необязательна), текст, страница и браузер. status меняет только администратор.';

-- ---------------------------------------------------------------------------------------------
-- Права и RLS
-- ---------------------------------------------------------------------------------------------
GRANT SELECT ON feedback TO gpu_rent_app;
GRANT INSERT (user_id, category, rating, message, page, user_agent) ON feedback TO gpu_rent_app;
GRANT UPDATE (status) ON feedback TO gpu_rent_app;

ALTER TABLE feedback ENABLE ROW LEVEL SECURITY;

CREATE POLICY p_feedback_select ON feedback FOR SELECT TO gpu_rent_app
    USING (user_id = fn_app_user_id() OR fn_app_is_admin());
-- Писать отзыв можно только от своего имени, и администратору тоже: чужой user_id подделать нельзя.
CREATE POLICY p_feedback_insert ON feedback FOR INSERT TO gpu_rent_app
    WITH CHECK (user_id = fn_app_user_id());
CREATE POLICY p_feedback_update ON feedback FOR UPDATE TO gpu_rent_app
    USING (fn_app_is_admin())
    WITH CHECK (fn_app_is_admin());

-- Для аналитика: без текста, без автора и без User-Agent.
CREATE VIEW v_feedback_masked AS
SELECT f.id, f.category, f.rating, f.status, f.page, f.created_at
FROM feedback f;

COMMENT ON VIEW v_feedback_masked IS 'Отзывы без текста и автора: единственный доступ роли gpu_rent_analyst к feedback (свободный текст может содержать ПДн).';

GRANT SELECT ON v_feedback_masked TO gpu_rent_analyst;

INSERT INTO schema_migrations (version) VALUES ('0015_feedback');
COMMIT;
