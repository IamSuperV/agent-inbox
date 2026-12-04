import { test } from 'node:test';
import assert from 'node:assert/strict';
import { buildApp } from '../src/server.js';
import { createMockMail } from '../src/gmail/mock.js';
import { heuristicProvider } from '../src/agent/providers/heuristic.js';

test('triage -> edit draft -> approve -> log', async () => {
  const mail = createMockMail();
  const server = buildApp({ mail, provider: heuristicProvider }).listen(0);
  const base = `http://127.0.0.1:${server.address().port}`;
  const j = (path, method = 'GET', body) =>
    fetch(base + path, { method, body: body && JSON.stringify(body), headers: { 'content-type': 'application/json' } }).then((r) => r.json());

  const items = await j('/api/triage', 'POST');
  assert.ok(items.length >= 30);
  const act = items.find((i) => i.triage.action === 'act' && !i.triage.flags.length);
  await j(`/api/items/${act.id}/draft`, 'PATCH', { draft: 'Edited by me' });
  const done = await j(`/api/items/${act.id}/approve`, 'POST');
  assert.equal(done.status, 'executed');
  assert.equal(mail.effects.at(-1).body, 'Edited by me');
  const log = await j('/api/log');
  assert.ok(log.some((l) => l.type === 'executed' && l.itemId === act.id));
  server.close();
});
