import { createServer } from 'node:http';
import { createStore } from './store.js';
import { createExecutor } from './executor.js';
import { createMockMail } from './gmail/mock.js';
import { createGmailMail } from './gmail/real.js';
import { providerFromEnv, triageEmail } from './agent/index.js';

export function buildApp({ mail, provider }) {
  const store = createStore();
  const executor = createExecutor({ store, mail });

  async function route(req, url, body) {
    const m = (re) => url.pathname.match(re);
    if (req.method === 'GET' && url.pathname === '/api/health') return { ok: true, provider: provider.name };
    if (req.method === 'GET' && url.pathname === '/api/items') return store.list();
    if (req.method === 'GET' && url.pathname === '/api/log') return store.log();
    if (req.method === 'POST' && url.pathname === '/api/triage') {
      const inbox = await mail.listInbox();
      for (const email of inbox) {
        if (store.get(email.id)) continue;
        store.upsertTriage(email, await triageEmail(provider, email));
      }
      return store.list();
    }
    let r;
    if (req.method === 'POST' && (r = m(/^\/api\/items\/([^/]+)\/approve$/))) return executor.approve(r[1]);
    if (req.method === 'POST' && (r = m(/^\/api\/items\/([^/]+)\/reject$/))) return executor.reject(r[1]);
    if (req.method === 'PATCH' && (r = m(/^\/api\/items\/([^/]+)\/draft$/))) {
      const it = typeof body?.draft === 'string' && store.editDraft(r[1], body.draft);
      if (!it) throw Object.assign(new Error('cannot edit'), { status: 409 });
      return it;
    }
    throw Object.assign(new Error('not found'), { status: 404 });
  }

  return createServer(async (req, res) => {
    res.setHeader('access-control-allow-origin', '*');
    res.setHeader('access-control-allow-methods', 'GET,POST,PATCH,OPTIONS');
    res.setHeader('access-control-allow-headers', 'content-type');
    if (req.method === 'OPTIONS') return res.writeHead(204).end();
    try {
      const chunks = [];
      for await (const c of req) chunks.push(c);
      const body = chunks.length ? JSON.parse(Buffer.concat(chunks).toString()) : null;
      const out = await route(req, new URL(req.url, 'http://x'), body);
      res.writeHead(200, { 'content-type': 'application/json' }).end(JSON.stringify(out));
    } catch (err) {
      res.writeHead(err.status || 500, { 'content-type': 'application/json' })
        .end(JSON.stringify({ error: err.message }));
    }
  });
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const mail = process.env.GMAIL_ACCESS_TOKEN ? createGmailMail(process.env.GMAIL_ACCESS_TOKEN) : createMockMail();
  const provider = providerFromEnv();
  const port = Number(process.env.PORT || 8787);
  buildApp({ mail, provider }).listen(port, () =>
    console.log(`agent-inbox backend on :${port} (mail: ${process.env.GMAIL_ACCESS_TOKEN ? 'gmail' : 'sandbox'}, agent: ${provider.name})`));
}
