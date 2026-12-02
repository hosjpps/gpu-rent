import { useState, type FormEvent } from 'react';
import { useLocation } from 'react-router-dom';
import { useCreateFeedback, useMyFeedback } from '../api/hooks';
import type { FeedbackCategory } from '../api/types';
import { ErrorNote } from '../components/ErrorNote';
import { useToast } from '../components/Toast';
import { Empty, Field, PageHead, QueryState } from '../components/ui';
import { FEEDBACK_BADGE, FEEDBACK_CATEGORY_LABEL, FEEDBACK_STATUS_LABEL, formatDateTime } from '../lib/format';
import { validateFeedback } from '../lib/validation';

const CATEGORIES = Object.keys(FEEDBACK_CATEGORY_LABEL) as FeedbackCategory[];
const MAX_MESSAGE = 2000;

export function FeedbackPage() {
  return (
    <>
      <PageHead title="Обратная связь" />
      <p className="muted page-lead">Нашли ошибку или хотите что-то улучшить? Напишите нам: каждый отзыв читает администратор.</p>
      <FeedbackForm />
      <MyFeedback />
    </>
  );
}

function FeedbackForm() {
  const location = useLocation();
  const toast = useToast();
  const create = useCreateFeedback();
  const [category, setCategory] = useState<FeedbackCategory>('idea');
  const [rating, setRating] = useState<number | null>(null);
  const [message, setMessage] = useState('');
  const [error, setError] = useState<string | null>(null);

  function submit(e: FormEvent) {
    e.preventDefault();
    const err = validateFeedback(message);
    setError(err);
    if (err) return;
    // Страница, с которой пользователь открыл форму (её передаёт пункт меню); при прямом заходе — адрес самой формы.
    const from = (location.state as { from?: string } | null)?.from;
    create.mutate(
      {
        category,
        ...(rating === null ? {} : { rating }),
        message: message.trim(),
        page: (from ?? location.pathname).slice(0, 200),
        userAgent: navigator.userAgent.slice(0, 300),
      },
      {
        onSuccess: () => {
          toast('Спасибо, отзыв отправлен');
          setMessage('');
          setRating(null);
        },
      },
    );
  }

  return (
    <section className="card section">
      <h2>Новый отзыв</h2>
      <form className="stack" onSubmit={submit} noValidate>
        <Field label="Категория">
          <select name="category" value={category} onChange={(e) => setCategory(e.target.value as FeedbackCategory)}>
            {CATEGORIES.map((c) => (
              <option key={c} value={c}>
                {FEEDBACK_CATEGORY_LABEL[c]}
              </option>
            ))}
          </select>
        </Field>
        <div className="field">
          <span className="field-label" id="rating-label">
            Оценка сервиса, необязательно
          </span>
          <div className="chips" role="group" aria-labelledby="rating-label">
            {[1, 2, 3, 4, 5].map((n) => (
              <button
                type="button"
                key={n}
                className="chip"
                aria-pressed={rating === n}
                aria-label={`Оценка ${n} из 5`}
                onClick={() => setRating(rating === n ? null : n)}
              >
                {n}
              </button>
            ))}
          </div>
        </div>
        <Field label="Сообщение" error={error} hint={`${message.trim().length} из ${MAX_MESSAGE}`}>
          <textarea
            name="message"
            rows={5}
            maxLength={MAX_MESSAGE}
            value={message}
            onChange={(e) => setMessage(e.target.value)}
            aria-invalid={!!error}
            placeholder="Что случилось или что стоит улучшить"
          />
        </Field>
        <ErrorNote error={create.error} />
        <div>
          <button type="submit" className="btn btn-primary" disabled={create.isPending}>
            {create.isPending ? 'Отправляем…' : 'Отправить отзыв'}
          </button>
        </div>
      </form>
    </section>
  );
}

function MyFeedback() {
  const list = useMyFeedback();
  const rows = list.data ?? [];
  return (
    <section className="card section">
      <h2>Мои отзывы</h2>
      <QueryState isLoading={list.isLoading} error={list.error} onRetry={() => void list.refetch()} />
      {list.data && rows.length === 0 && <Empty title="Отзывов пока нет">Отправленные отзывы появятся здесь со статусом разбора.</Empty>}
      {rows.length > 0 && (
        <div className="table-scroll">
          <table className="table responsive" data-testid="my-feedback">
            <thead>
              <tr>
                <th>Отправлен</th>
                <th>Категория</th>
                <th>Оценка</th>
                <th>Сообщение</th>
                <th>Статус</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((f) => (
                <tr key={f.id}>
                  <td data-label="Отправлен" className="nowrap">
                    {formatDateTime(f.createdAt)}
                  </td>
                  <td data-label="Категория">{FEEDBACK_CATEGORY_LABEL[f.category] ?? f.category}</td>
                  <td data-label="Оценка">{f.rating === null ? '—' : `${f.rating} из 5`}</td>
                  <td data-label="Сообщение" className="break">
                    {f.message}
                  </td>
                  <td data-label="Статус">
                    <span className={FEEDBACK_BADGE[f.status]}>{FEEDBACK_STATUS_LABEL[f.status] ?? f.status}</span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </section>
  );
}
