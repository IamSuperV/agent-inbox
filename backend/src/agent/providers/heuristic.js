// Offline provider. No API key, no network, deterministic.
// It exists so the whole pipeline (agent loop, guardrails, evals, CI) runs for free.
// Swap in a real model with LLM_PROVIDER=openai-compatible (see README).

const IGNORE = [
  /\bunsubscribe\b/i, /\bnewsletter\b/i, /\b\d+% off\b/i, /\bsale\b/i,
  /\bno[- ]?reply\b/i, /\bdigest\b/i, /\bpromo(tion)?\b/i, /\bwebinar\b/i,
];
const DELEGATE = [
  { re: /\b(invoice|billing|receipt|payment failed)\b/i, to: 'finance' },
  { re: /\b(bug|stack ?trace|outage|incident|500 error)\b/i, to: 'engineering' },
  { re: /\b(press|media inquiry|sponsorship)\b/i, to: 'marketing' },
];
const ACT = [
  /\?\s*$/m, /\bcan you\b/i, /\bcould you\b/i, /\bplease (send|confirm|review|share)\b/i,
  /\b(meeting|call|interview|schedule|availability)\b/i, /\bdeadline\b/i,
];

export const heuristicProvider = {
  name: 'heuristic',
  async triage(email) {
    const text = `${email.subject}\n${email.body}`;
    const firstName = (email.from.name || 'there').split(' ')[0];

    if (IGNORE.some((re) => re.test(text)) && !/\?/.test(email.body)) {
      return { action: 'ignore', confidence: 0.85, reason: 'Bulk or promotional mail, nothing asked of you.' };
    }
    const d = DELEGATE.find((x) => x.re.test(text));
    if (d) {
      return { action: 'delegate', confidence: 0.75, delegateTo: d.to,
        reason: `Looks like a ${d.to} matter, not something you need to answer yourself.` };
    }
    const hits = ACT.filter((re) => re.test(text)).length;
    if (hits > 0) {
      return {
        action: 'act',
        confidence: Math.min(0.55 + hits * 0.15, 0.95),
        reason: 'Someone is asking you something directly.',
        draft: `Hi ${firstName},\n\nThanks for reaching out. I'll look at this and get back to you shortly.\n\nBest,\nVedant`,
      };
    }
    return { action: 'ignore', confidence: 0.55, reason: 'No question or request found.' };
  },
};
