import { isIP } from 'node:net';
import { Router } from 'express';
import type { NextFunction, Request, Response } from 'express';
import type { Config } from '../config';
import { withUser } from '../db';
import { conflict } from '../errors';
import { NO_STORE, iso, userCtx, wrap } from '../http';
import { authenticate, requireUser } from '../auth/middleware';
import { feedbackBody, parse } from '../schemas';

const MAX_FEEDBACK_PER_DAY = 5;
const MY_FEEDBACK_LIMIT = 50;

export interface FeedbackRow {
  id: number;
  category: 'bug' | 'idea' | 'ux' | 'billing' | 'other';
  rating: number | null;
  message: string;
  page: string | null;
  user_agent: string | null;
  status: 'new' | 'reviewed' | 'done';
  created_at: Date;
}

export const FEEDBACK_COLUMNS = 'id, category, rating, message, page, user_agent, status, created_at';

/** Пользователю User-Agent не возвращаем: он нужен администратору для разбора, а не автору. */
export const feedbackDto = (f: FeedbackRow) => ({
  id: f.id,
  category: f.category,
  rating: f.rating,
  message: f.message,
  page: f.page,
  status: f.status,
  createdAt: iso(f.created_at)!,
});

const noStore = (_req: Request, res: Response, next: NextFunction): void => {
  res.set('Cache-Control', NO_STORE);
  next();
};

export function feedbackRoutes(config: Config): Router {
  const router = Router();
  const auth = authenticate(config);

  router.use('/feedback', noStore);

  // POST /api/feedback — отзыв создаётся только от имени текущего пользователя
  router.post(
    '/feedback',
    auth,
    requireUser,
    wrap(async (req, res) => {
      const body = parse(feedbackBody, req.body);
      const user = req.user!;
      const created = await withUser(userCtx(req), async (c) => {
        // Без потолка один аккаунт мог бы забить таблицу текстом; проверка и вставка под одной блокировкой, иначе параллельные запросы проскочат лимит.
        await c.query('SELECT pg_advisory_xact_lock(hashtextextended($1, 0))', [`feedback:${user.id}`]);
        const recent = await c.query<{ n: number }>(`SELECT count(*)::int AS n FROM feedback WHERE user_id = $1 AND created_at > now() - interval '1 day'`, [user.id]);
        if ((recent.rows[0]?.n ?? 0) >= MAX_FEEDBACK_PER_DAY) {
          throw conflict(`Не более ${MAX_FEEDBACK_PER_DAY} отзывов за сутки: попробуйте позже`, 'LIMIT_REACHED');
        }
        // user_id берём из сессии, не из тела; RLS (p_feedback_insert) дополнительно не даст вставить чужого
        const r = await c.query<FeedbackRow>(
          `INSERT INTO feedback (user_id, category, rating, message, page, user_agent) VALUES ($1, $2, $3, $4, $5, $6) RETURNING ${FEEDBACK_COLUMNS}`,
          [user.id, body.category, body.rating ?? null, body.message, body.page ?? null, body.userAgent ?? null],
        );
        const row = r.rows[0]!;
        // текст отзыва в журнал не пишем: в нём бывают контакты и другие персональные данные
        await c.query('INSERT INTO audit_log (actor_user_id, action, entity, entity_id, details, ip) VALUES ($1, $2, $3, $4, $5::jsonb, $6)', [
          user.id,
          'feedback.create',
          'feedback',
          String(row.id),
          JSON.stringify({ category: row.category, rating: row.rating }),
          req.ip !== undefined && isIP(req.ip) !== 0 ? req.ip : null,
        ]);
        return row;
      });
      res.status(201).json(feedbackDto(created));
    }),
  );

  // GET /api/feedback — свои отзывы, новые первыми
  router.get(
    '/feedback',
    auth,
    requireUser,
    wrap(async (req, res) => {
      // user_id проверяем явно: RLS показывает администратору отзывы всех, а в «моих» должны быть только его
      const r = await withUser(userCtx(req), (c) =>
        c.query<FeedbackRow>(`SELECT ${FEEDBACK_COLUMNS} FROM feedback WHERE user_id = $1 ORDER BY created_at DESC, id DESC LIMIT $2`, [req.user!.id, MY_FEEDBACK_LIMIT]),
      );
      res.json(r.rows.map(feedbackDto));
    }),
  );

  return router;
}
