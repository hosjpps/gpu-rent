import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { ADMIN, Api, closeAll, loginAs, makeApp, newUser, sql, uniq } from './helpers';
import type { TestUser } from './helpers';

const app = makeApp();
let admin: Api;
let user: TestUser;

beforeAll(async () => {
  admin = await loginAs(app, ADMIN.email, ADMIN.password);
  user = await newUser(app);
});
afterAll(closeAll);

const valid = (over: Record<string, unknown> = {}) => ({ category: 'idea', rating: 4, message: `Добавьте тёмную тему ${uniq()}`, page: '/settings', userAgent: 'Mozilla/5.0 (test)', ...over });
const countOf = async (userId: number): Promise<number> => (await sql<{ n: number }>('SELECT count(*)::int AS n FROM feedback WHERE user_id = $1', [userId]))[0]!.n;

describe('POST /api/feedback', () => {
  it('201: отзыв создан от имени сессии, статус new, ответ не раскрывает User-Agent', async () => {
    const u = await newUser(app);
    const body = valid();
    const res = await u.api.post('/api/feedback', body);
    expect(res.status, JSON.stringify(res.body)).toBe(201);
    expect(res.headers['cache-control']).toBe('private, no-store');
    expect(res.body).toEqual({ id: expect.any(Number), category: 'idea', rating: 4, message: body.message, page: '/settings', status: 'new', createdAt: expect.any(String) });

    const [row] = await sql<{ user_id: number; page: string; user_agent: string; status: string }>('SELECT user_id, page, user_agent, status FROM feedback WHERE id = $1', [res.body.id]);
    expect(row).toEqual({ user_id: u.id, page: '/settings', user_agent: 'Mozilla/5.0 (test)', status: 'new' });
  });

  it('оценка, страница и браузер необязательны; текст обрезается по краям', async () => {
    const u = await newUser(app);
    const res = await u.api.post('/api/feedback', { category: 'bug', message: '   Не открывается каталог   ' });
    expect(res.status).toBe(201);
    expect(res.body).toMatchObject({ rating: null, page: null, message: 'Не открывается каталог' });
    const withNull = await u.api.post('/api/feedback', { category: 'ux', rating: null, message: 'Мелкий шрифт в таблице' });
    expect(withNull.status).toBe(201);
    expect(withNull.body.rating).toBeNull();
  });

  it('запись попадает в журнал аудита без текста отзыва', async () => {
    const u = await newUser(app);
    const res = await u.api.post('/api/feedback', valid({ category: 'billing', rating: 2 }));
    const [a] = await sql<{ actor_user_id: number; details: Record<string, unknown> }>(
      "SELECT actor_user_id, details FROM audit_log WHERE action = 'feedback.create' AND entity_id = $1",
      [String(res.body.id)],
    );
    expect(a).toEqual({ actor_user_id: u.id, details: { category: 'billing', rating: 2 } });
  });

  it('пользователь из тела запроса не принимается: лишнее поле — 400, чужой отзыв не создан', async () => {
    const victim = await newUser(app);
    const u = await newUser(app);
    const res = await u.api.post('/api/feedback', valid({ userId: victim.id }));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
    expect(await countOf(victim.id)).toBe(0);
    expect(await countOf(u.id)).toBe(0);
  });

  it.each<[string, Record<string, unknown>]>([
    ['неизвестная категория', { category: 'praise' }],
    ['нет категории', { category: undefined }],
    ['оценка 0', { rating: 0 }],
    ['оценка 6', { rating: 6 }],
    ['дробная оценка', { rating: 3.5 }],
    ['оценка строкой', { rating: '5' }],
    ['текст короче 5 символов', { message: 'abcd' }],
    ['текст из пробелов', { message: '          ' }],
    ['нет текста', { message: undefined }],
    ['текст длиннее 2000', { message: 'я'.repeat(2001) }],
    ['страница без «/»', { page: 'settings' }],
    ['страница длиннее 200', { page: `/${'a'.repeat(200)}` }],
    ['страница с переводом строки и разметкой', { page: '/x\n| *инъекция* |' }],
    ['браузер длиннее 300', { userAgent: 'a'.repeat(301) }],
    ['статус в теле', { status: 'done' }],
  ])('400 VALIDATION_ERROR: %s', async (_name, over) => {
    const u = await newUser(app);
    const res = await u.api.post('/api/feedback', valid(over));
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
    expect(await countOf(u.id)).toBe(0);
  });

  it('границы допустимого проходят: текст ровно 5 и 2000 символов, оценки 1 и 5', async () => {
    const u = await newUser(app);
    expect((await u.api.post('/api/feedback', valid({ message: 'abcde', rating: 1 }))).status).toBe(201);
    expect((await u.api.post('/api/feedback', valid({ message: 'я'.repeat(2000), rating: 5 }))).status).toBe(201);
  });

  it('нет входа — 401; без заголовков CSRF — 403 CSRF; заблокированный пользователь — 403', async () => {
    expect((await new Api(app).post('/api/feedback', valid())).status).toBe(401);
    const noCsrf = await user.api.post('/api/feedback', valid(), { csrf: false });
    expect(noCsrf.status).toBe(403);
    expect(noCsrf.body.error.code).toBe('CSRF');

    const blocked = await newUser(app);
    await sql("UPDATE users SET status = 'blocked' WHERE id = $1", [blocked.id]);
    // сессия заблокированного пользователя уже недействительна для этого маршрута
    const res = await blocked.api.post('/api/feedback', valid());
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('USER_BLOCKED');
    expect(await countOf(blocked.id)).toBe(0);
  });

  it('по API-ключу отзыв тоже можно отправить, заголовок CSRF не нужен', async () => {
    const u = await newUser(app);
    const key = await u.api.post('/api/api-keys', { name: 'bot' });
    const bot = new Api(app);
    bot.bearer = key.body.key;
    expect((await bot.post('/api/feedback', valid(), { csrf: false })).status).toBe(201);
    expect(await countOf(u.id)).toBe(1);
  });
});

describe('потолок: 5 отзывов за сутки', () => {
  it('шестой — 409 LIMIT_REACHED, у другого пользователя счётчик свой', async () => {
    const u = await newUser(app);
    for (let i = 0; i < 5; i++) expect((await u.api.post('/api/feedback', valid())).status).toBe(201);
    const sixth = await u.api.post('/api/feedback', valid());
    expect(sixth.status).toBe(409);
    expect(sixth.body.error.code).toBe('LIMIT_REACHED');
    expect(await countOf(u.id)).toBe(5);

    const other = await newUser(app);
    expect((await other.api.post('/api/feedback', valid())).status).toBe(201);
  });

  it('параллельные запросы не проскакивают лимит: из 10 создано ровно 5', async () => {
    const u = await newUser(app);
    const results = await Promise.all(Array.from({ length: 10 }, () => u.api.post('/api/feedback', valid())));
    expect(results.filter((r) => r.status === 201)).toHaveLength(5);
    expect(results.filter((r) => r.status === 409)).toHaveLength(5);
    expect(await countOf(u.id)).toBe(5);
  });

  it('отзывы старше суток в лимит не входят', async () => {
    const u = await newUser(app);
    for (let i = 0; i < 5; i++) {
      await sql("INSERT INTO feedback (user_id, category, message, created_at) VALUES ($1, 'other', $2, now() - interval '25 hours')", [u.id, `Вчерашний отзыв ${i}`]);
    }
    expect((await u.api.post('/api/feedback', valid())).status).toBe(201);
  });
});

describe('GET /api/feedback', () => {
  it('только свои отзывы, новые первыми, no-store; чужих нет', async () => {
    const a = await newUser(app);
    const b = await newUser(app);
    const first = await a.api.post('/api/feedback', valid({ message: 'Первый отзыв клиента A' }));
    const second = await a.api.post('/api/feedback', valid({ message: 'Второй отзыв клиента A' }));
    await b.api.post('/api/feedback', valid({ message: 'Отзыв клиента B' }));

    const res = await a.api.get('/api/feedback');
    expect(res.status).toBe(200);
    expect(res.headers['cache-control']).toBe('private, no-store');
    expect(res.body.map((f: { id: number }) => f.id)).toEqual([second.body.id, first.body.id]);
    expect(JSON.stringify(res.body)).not.toContain('клиента B');
    expect(res.body[0]).not.toHaveProperty('userAgent');
    expect(res.body[0]).not.toHaveProperty('author');
  });

  it('не больше 50 записей', async () => {
    const u = await newUser(app);
    await sql("INSERT INTO feedback (user_id, category, message, created_at) SELECT $1, 'other', 'Старый отзыв ' || g, now() - (g || ' days')::interval FROM generate_series(2, 56) g", [u.id]);
    const res = await u.api.get('/api/feedback');
    expect(res.status).toBe(200);
    expect(res.body).toHaveLength(50);
  });

  it('администратор в «моих» отзывах видит только свои, а не всех', async () => {
    const u = await newUser(app);
    await u.api.post('/api/feedback', valid({ message: 'Отзыв обычного клиента' }));
    const res = await admin.get('/api/feedback');
    expect(res.status).toBe(200);
    expect(JSON.stringify(res.body)).not.toContain('обычного клиента');
  });

  it('аноним — 401', async () => {
    expect((await new Api(app).get('/api/feedback')).status).toBe(401);
  });
});

describe('администратор: /api/admin/feedback', () => {
  it('видит отзывы всех пользователей с email автора и браузером', async () => {
    const a = await newUser(app);
    const b = await newUser(app);
    const ra = await a.api.post('/api/feedback', valid({ message: 'Админ-тест отзыв A' }));
    const rb = await b.api.post('/api/feedback', valid({ message: 'Админ-тест отзыв B', userAgent: 'Mozilla/5.0 (B)' }));
    const res = await admin.get('/api/admin/feedback');
    expect(res.status).toBe(200);
    expect(res.headers['cache-control']).toBe('private, no-store');
    const byId = new Map<number, Record<string, unknown>>(res.body.map((f: { id: number }) => [f.id, f]));
    expect(byId.get(ra.body.id)).toMatchObject({ author: { id: a.id, email: a.email }, message: 'Админ-тест отзыв A' });
    expect(byId.get(rb.body.id)).toMatchObject({ author: { id: b.id, email: b.email }, userAgent: 'Mozilla/5.0 (B)' });
  });

  it('фильтры по статусу и категории; неверное значение — 400', async () => {
    const u = await newUser(app);
    const bug = await u.api.post('/api/feedback', valid({ category: 'bug', message: 'Фильтр: ошибка' }));
    const idea = await u.api.post('/api/feedback', valid({ category: 'idea', message: 'Фильтр: идея' }));
    await admin.post(`/api/admin/feedback/${idea.body.id}/status`, { status: 'done' });

    const ids = async (qs: string): Promise<number[]> => (await admin.get(`/api/admin/feedback${qs}`)).body.map((f: { id: number }) => f.id);
    const done = await ids('?status=done');
    expect(done).toContain(idea.body.id);
    expect(done).not.toContain(bug.body.id);
    const bugs = await ids('?category=bug');
    expect(bugs).toContain(bug.body.id);
    expect(bugs).not.toContain(idea.body.id);
    expect(await ids('?status=done&category=bug')).not.toContain(bug.body.id);
    expect(await ids('?status=new&category=bug')).toContain(bug.body.id);
    expect((await admin.get('/api/admin/feedback?status=closed')).status).toBe(400);
    expect((await admin.get('/api/admin/feedback?category=praise')).status).toBe(400);
  });

  it('не больше 100 записей', async () => {
    const u = await newUser(app);
    await sql("INSERT INTO feedback (user_id, category, message) SELECT $1, 'other', 'Массовый отзыв ' || g FROM generate_series(1, 105) g", [u.id]);
    const res = await admin.get('/api/admin/feedback');
    expect(res.status).toBe(200);
    expect(res.body).toHaveLength(100);
  });

  it('клиент и аноним: GET и POST недоступны (403 / 401), статус не меняется', async () => {
    const u = await newUser(app);
    const created = await u.api.post('/api/feedback', valid());
    const id = created.body.id as number;

    expect((await new Api(app).get('/api/admin/feedback')).status).toBe(401);
    const get = await u.api.get('/api/admin/feedback');
    expect(get.status).toBe(403);
    expect(get.body.error.code).toBe('FORBIDDEN');

    expect((await new Api(app).post(`/api/admin/feedback/${id}/status`, { status: 'done' })).status).toBe(401);
    const post = await u.api.post(`/api/admin/feedback/${id}/status`, { status: 'done' });
    expect(post.status).toBe(403);
    expect(post.body.error.code).toBe('FORBIDDEN');
    expect((await sql<{ status: string }>('SELECT status FROM feedback WHERE id = $1', [id]))[0]!.status).toBe('new');
  });

  it('смена статуса: 200, запись в журнале аудита; повтор — changed:false без новой записи', async () => {
    const u = await newUser(app);
    const created = await u.api.post('/api/feedback', valid());
    const id = created.body.id as number;

    const res = await admin.post(`/api/admin/feedback/${id}/status`, { status: 'reviewed' });
    expect(res.status, JSON.stringify(res.body)).toBe(200);
    expect(res.headers['cache-control']).toBe('private, no-store');
    expect(res.body).toEqual({ id, status: 'reviewed', changed: true });
    expect((await sql<{ status: string }>('SELECT status FROM feedback WHERE id = $1', [id]))[0]!.status).toBe('reviewed');

    const again = await admin.post(`/api/admin/feedback/${id}/status`, { status: 'reviewed' });
    expect(again.body).toEqual({ id, status: 'reviewed', changed: false });
    const audit = await sql<{ details: Record<string, unknown> }>("SELECT details FROM audit_log WHERE action = 'feedback.status_changed' AND entity_id = $1", [String(id)]);
    expect(audit.map((a) => a.details)).toEqual([{ from: 'new', to: 'reviewed' }]);

    // автор видит новый статус в своём списке
    const mine = await u.api.get('/api/feedback');
    expect(mine.body[0]).toMatchObject({ id, status: 'reviewed' });
  });

  it('неверный статус или лишнее поле — 400, неизвестный и некорректный id — 404 и 400', async () => {
    const u = await newUser(app);
    const id = (await u.api.post('/api/feedback', valid())).body.id as number;
    expect((await admin.post(`/api/admin/feedback/${id}/status`, { status: 'closed' })).status).toBe(400);
    expect((await admin.post(`/api/admin/feedback/${id}/status`, { status: 'done', message: 'подмена' })).status).toBe(400);
    expect((await admin.post(`/api/admin/feedback/${id}/status`, {})).status).toBe(400);
    const missing = await admin.post('/api/admin/feedback/999999999/status', { status: 'done' });
    expect(missing.status).toBe(404);
    expect(missing.body.error.code).toBe('NOT_FOUND');
    expect((await admin.post('/api/admin/feedback/abc/status', { status: 'done' })).status).toBe(400);
    expect((await sql<{ status: string }>('SELECT status FROM feedback WHERE id = $1', [id]))[0]!.status).toBe('new');
  });

  it('статус нельзя менять по API-ключу администратора: только сессия', async () => {
    const id = (await (await newUser(app)).api.post('/api/feedback', valid())).body.id as number;
    const key = await admin.post('/api/api-keys', { name: `fb-${uniq()}` });
    const bot = new Api(app);
    bot.bearer = key.body.key;
    const res = await bot.post(`/api/admin/feedback/${id}/status`, { status: 'done' }, { csrf: false });
    expect(res.status).toBe(403);
    expect(res.body.error.code).toBe('SESSION_REQUIRED');
  });
});
