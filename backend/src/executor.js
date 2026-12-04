// The only place side effects happen. The rule is enforced here, not in the UI:
// nothing executes unless a human moved the item to "approved" first.
export function createExecutor({ store, mail }) {
  return {
    async approve(id, approver = 'user') {
      const it = store.get(id);
      if (!it) throw httpError(404, 'item not found');
      if (it.status !== 'pending') throw httpError(409, `item is ${it.status}`);
      if (it.triage.action === 'ignore') {
        store.transition(id, 'executed', { by: approver, effect: 'archived' });
        return mail.archive(it.email.id).then(() => store.get(id));
      }
      store.transition(id, 'approved', { by: approver });
      return run(it);
    },
    async reject(id) {
      const it = store.get(id);
      if (!it) throw httpError(404, 'item not found');
      if (it.status !== 'pending') throw httpError(409, `item is ${it.status}`);
      return store.transition(id, 'rejected', { by: 'user' });
    },
  };

  async function run(it) {
    if (it.status !== 'approved') throw httpError(409, 'refusing to execute unapproved item');
    try {
      let effect;
      if (it.triage.action === 'act') {
        const body = it.editedDraft ?? it.triage.draft;
        await mail.createDraft(it.email, body);
        effect = 'draft_created';
      } else {
        await mail.forwardNote(it.email, it.triage.delegateTo);
        effect = `delegated_to_${it.triage.delegateTo}`;
      }
      store.transition(it.id, 'executed', { effect });
    } catch (err) {
      store.transition(it.id, 'failed', { error: err.message });
    }
    return store.get(it.id);
  }
}

export function httpError(status, message) {
  return Object.assign(new Error(message), { status });
}
