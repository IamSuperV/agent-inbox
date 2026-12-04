import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const FIXTURE = fileURLToPath(new URL('../../data/inbox.json', import.meta.url));

// Sandbox inbox for development and demos. Effects are recorded, never sent.
export function createMockMail() {
  const effects = [];
  return {
    effects,
    async listInbox() { return JSON.parse(await readFile(FIXTURE, 'utf8')); },
    async createDraft(email, body) { effects.push({ type: 'draft', to: email.from.address, body }); },
    async forwardNote(email, to) { effects.push({ type: 'delegate', to, subject: email.subject }); },
    async archive(id) { effects.push({ type: 'archive', id }); },
  };
}
