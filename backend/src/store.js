import { randomUUID } from 'node:crypto';

// In-memory store. Small on purpose: the interesting part is the state machine, not the database.
// Item states: pending -> approved -> executed | pending -> rejected
export function createStore() {
  const items = new Map();
  const log = [];

  function record(type, itemId, detail = {}) {
    log.push({ id: randomUUID(), at: new Date().toISOString(), type, itemId, ...detail });
  }

  return {
    upsertTriage(email, triage) {
      const item = { id: email.id, email, triage, status: 'pending', editedDraft: null };
      items.set(item.id, item);
      record('triaged', item.id, { action: triage.action, flags: triage.flags });
      return item;
    },
    get: (id) => items.get(id),
    list: () => [...items.values()],
    editDraft(id, text) {
      const it = items.get(id);
      if (!it || it.status !== 'pending') return null;
      it.editedDraft = text;
      record('draft_edited', id);
      return it;
    },
    transition(id, status, detail) {
      const it = items.get(id);
      if (!it) return null;
      it.status = status;
      record(status, id, detail);
      return it;
    },
    log: () => [...log].reverse(),
    record,
  };
}
