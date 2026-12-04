// The agent must return JSON in this shape. Anything else is rejected and retried.
export const ACTIONS = ['act', 'delegate', 'ignore'];

export function validateTriage(raw) {
  const errors = [];
  if (!raw || typeof raw !== 'object') return { ok: false, errors: ['not an object'] };

  if (!ACTIONS.includes(raw.action)) errors.push(`action must be one of ${ACTIONS.join('/')}`);
  if (typeof raw.confidence !== 'number' || raw.confidence < 0 || raw.confidence > 1) {
    errors.push('confidence must be a number between 0 and 1');
  }
  if (typeof raw.reason !== 'string' || raw.reason.length < 3) errors.push('reason is required');
  if (raw.action === 'act' && (typeof raw.draft !== 'string' || raw.draft.trim() === '')) {
    errors.push('act needs a draft reply');
  }
  if (raw.action === 'delegate' && (typeof raw.delegateTo !== 'string' || raw.delegateTo === '')) {
    errors.push('delegate needs delegateTo');
  }
  if (errors.length) return { ok: false, errors };

  return {
    ok: true,
    value: {
      action: raw.action,
      confidence: raw.confidence,
      reason: raw.reason.trim(),
      draft: raw.action === 'act' ? raw.draft.trim() : null,
      delegateTo: raw.action === 'delegate' ? raw.delegateTo.trim() : null,
    },
  };
}
