// Real Gmail over REST. Deliberately conservative:
//  - read-only scope for listing, gmail.compose scope for drafts only
//  - it creates DRAFTS, it never calls messages.send
// Get a token with the OAuth playground or your own flow and pass GMAIL_ACCESS_TOKEN.
const API = 'https://gmail.googleapis.com/gmail/v1/users/me';

export function createGmailMail(token) {
  const headers = { authorization: `Bearer ${token}`, 'content-type': 'application/json' };
  const call = async (path, init) => {
    const res = await fetch(`${API}${path}`, { headers, ...init });
    if (!res.ok) throw new Error(`Gmail ${path} failed: ${res.status}`);
    return res.json();
  };

  return {
    async listInbox(max = 20) {
      const { messages = [] } = await call(`/messages?labelIds=INBOX&maxResults=${max}`);
      return Promise.all(messages.map(async ({ id }) => {
        const m = await call(`/messages/${id}?format=full`);
        const h = (n) => m.payload.headers.find((x) => x.name.toLowerCase() === n)?.value ?? '';
        const [, name = '', address = h('from')] = h('from').match(/^(.*?)\s*<(.+)>$/) || [];
        return { id, threadId: m.threadId, from: { name: name.replace(/"/g, ''), address },
          subject: h('subject'), body: extractText(m.payload) || m.snippet };
      }));
    },
    async createDraft(email, body) {
      const raw = Buffer.from(
        `To: ${email.from.address}\r\nSubject: Re: ${email.subject}\r\n\r\n${body}`).toString('base64url');
      await call('/drafts', { method: 'POST', body: JSON.stringify({ message: { raw, threadId: email.threadId } }) });
    },
    async forwardNote() { /* v1: delegation is recorded in the action log only */ },
    async archive(id) {
      await call(`/messages/${id}/modify`, { method: 'POST', body: JSON.stringify({ removeLabelIds: ['INBOX'] }) });
    },
  };
}

function extractText(part) {
  if (part.mimeType === 'text/plain' && part.body?.data) return Buffer.from(part.body.data, 'base64url').toString('utf8');
  for (const p of part.parts || []) { const t = extractText(p); if (t) return t; }
  return '';
}
