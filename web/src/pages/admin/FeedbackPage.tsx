import { useState } from 'react';
import { useAdminFeedback, useSetFeedbackStatus } from '../../api/hooks';
import type { FeedbackCategory, FeedbackStatus } from '../../api/types';
import { ErrorNote } from '../../components/ErrorNote';
import { useToast } from '../../components/Toast';
import { Empty, QueryState } from '../../components/ui';
import { FEEDBACK_CATEGORY_LABEL, FEEDBACK_STATUS_LABEL, formatDateTime } from '../../lib/format';

const STATUSES = Object.keys(FEEDBACK_STATUS_LABEL) as FeedbackStatus[];
const CATEGORIES = Object.keys(FEEDBACK_CATEGORY_LABEL) as FeedbackCategory[];

export default function FeedbackPage() {
  const [status, setStatus] = useState<FeedbackStatus | ''>('');
  const [category, setCategory] = useState<FeedbackCategory | ''>('');
  const list = useAdminFeedback({ status, category });
  const setStatusMutation = useSetFeedbackStatus();
  const toast = useToast();
  const rows = list.data ?? [];

  return (
    <>
      <div className="filters">
        <label className="field">
          <span className="field-label">Статус</span>
          <select name="status" value={status} onChange={(e) => setStatus(e.target.value as FeedbackStatus | '')}>
            <option value="">Все</option>
            {STATUSES.map((s) => (
              <option key={s} value={s}>
                {FEEDBACK_STATUS_LABEL[s]}
              </option>
            ))}
          </select>
        </label>
        <label className="field">
          <span className="field-label">Категория</span>
          <select name="category" value={category} onChange={(e) => setCategory(e.target.value as FeedbackCategory | '')}>
            <option value="">Все</option>
            {CATEGORIES.map((c) => (
              <option key={c} value={c}>
                {FEEDBACK_CATEGORY_LABEL[c]}
              </option>
            ))}
          </select>
        </label>
      </div>
      <QueryState isLoading={list.isLoading} error={list.error} onRetry={() => void list.refetch()} />
      <ErrorNote error={setStatusMutation.error} />
      {list.data && rows.length === 0 && <Empty title="Отзывов нет">Измените фильтры или дождитесь новых отзывов.</Empty>}
      {rows.length > 0 && (
        <div className="card flush tall">
          <table className="table responsive" data-testid="admin-feedback">
            <thead>
              <tr>
                <th>Отправлен</th>
                <th>Автор</th>
                <th>Категория</th>
                <th>Сообщение</th>
                <th>Статус</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((f) => (
                <tr key={f.id} data-id={f.id}>
                  <td data-label="Отправлен" className="nowrap">
                    {formatDateTime(f.createdAt)}
                  </td>
                  <td data-label="Автор" className="break small">
                    {f.author.email}
                  </td>
                  <td data-label="Категория">
                    {FEEDBACK_CATEGORY_LABEL[f.category] ?? f.category}
                    <div className="muted small">{f.rating === null ? 'без оценки' : `оценка ${f.rating} из 5`}</div>
                  </td>
                  <td data-label="Сообщение" className="break cell-wide">
                    {f.message}
                    {f.page && (
                      <div className="muted small mono" title={f.userAgent ?? undefined}>
                        {f.page}
                      </div>
                    )}
                  </td>
                  <td data-label="Статус">
                    <select
                      className="select-inline"
                      aria-label={`Статус отзыва ${f.id}`}
                      value={f.status}
                      disabled={setStatusMutation.isPending}
                      onChange={(e) =>
                        setStatusMutation.mutate(
                          { id: f.id, status: e.target.value as FeedbackStatus },
                          { onSuccess: () => toast('Статус отзыва изменён') },
                        )
                      }
                    >
                      {STATUSES.map((s) => (
                        <option key={s} value={s}>
                          {FEEDBACK_STATUS_LABEL[s]}
                        </option>
                      ))}
                    </select>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}
