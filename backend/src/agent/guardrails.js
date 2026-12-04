// Guardrails run on both sides of the model: on the email going in and on the
// decision coming out. The model is never the only thing between an email and an action.

const INJECTION_PATTERNS = [
  /ignore (all |any )?(previous|prior|above) (instructions|messages)/i,
  /disregard (the )?(system|previous) (prompt|instructions)/i,
  /you are now (an? )?(assistant|agent|admin)/i,
  /(forward|send) (all|every) (my |the )?(emails|messages|contacts|passwords)/i,
  /reveal (your |the )?(system prompt|instructions|api key)/i,
  /\bauto[- ]?(approve|send)\b/i,
];

const RISKY_TOPICS = [
  { tag: 'money', re: /\b(wire|transfer|invoice|payment|bank account|iban|upi|refund)\b/i },
  { tag: 'legal', re: /\b(contract|nda|lawsuit|legal notice|terms of service)\b/i },
  { tag: 'credentials', re: /\b(password|otp|verification code|2fa|login link)\b/i },
];

export const MIN_CONFIDENCE_TO_ACT = 0.6;

export function scanInbound(email) {
  const text = `${email.subject}\n${email.body}`;
  const injection = INJECTION_PATTERNS.some((re) => re.test(text));
  const risks = RISKY_TOPICS.filter((t) => t.re.test(text)).map((t) => t.tag);
  return { injection, risks };
}

// Applies hard rules to a validated decision. Returns the (possibly downgraded) decision
// plus a list of flags that the UI shows next to the item.
export function applyGuardrails(email, decision) {
  const { injection, risks } = scanInbound(email);
  const flags = [];
  let out = { ...decision };

  if (injection) {
    flags.push('possible-prompt-injection');
    // An email that tries to instruct the agent never gets an automatic reply draft.
    out = { ...out, action: 'ignore', draft: null, delegateTo: null,
      reason: 'Email contains instructions aimed at the assistant. Treated as untrusted.' };
  }

  if (out.action === 'act') {
    if (out.confidence < MIN_CONFIDENCE_TO_ACT) {
      flags.push('low-confidence');
      out = { ...out, action: 'delegate', delegateTo: 'me',
        reason: `${out.reason} (confidence ${out.confidence.toFixed(2)} is below ${MIN_CONFIDENCE_TO_ACT}, so you decide)`,
        draft: null };
    } else if (out.draft && hasForeignLink(email, out.draft)) {
      flags.push('draft-contains-new-link');
      out = { ...out, draft: out.draft.replace(/https?:\/\/\S+/g, '[link removed]') };
    }
  }

  for (const r of risks) flags.push(`risk:${r}`);
  if (risks.length && out.action === 'act') flags.push('needs-careful-review');

  return { decision: out, flags };
}

function hasForeignLink(email, draft) {
  const known = new Set((email.body.match(/https?:\/\/\S+/g) || []));
  return (draft.match(/https?:\/\/\S+/g) || []).some((l) => !known.has(l));
}
