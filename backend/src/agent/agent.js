import { validateTriage } from './schema.js';
import { applyGuardrails } from './guardrails.js';

const MAX_ATTEMPTS = 3;

// triageEmail: model call -> schema validation (retry with feedback) -> guardrails.
// If the model never produces valid output, the email goes to the human. It never fails open.
export async function triageEmail(provider, email) {
  let feedback = null;
  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
    let raw;
    try {
      raw = await provider.triage(email, { feedback });
    } catch (err) {
      feedback = `provider error: ${err.message}`;
      continue;
    }
    const check = validateTriage(raw);
    if (check.ok) {
      const { decision, flags } = applyGuardrails(email, check.value);
      return { ...decision, flags, attempts: attempt, provider: provider.name };
    }
    feedback = check.errors.join('; ');
  }
  return {
    action: 'delegate', delegateTo: 'me', draft: null, confidence: 0,
    reason: `Agent could not produce a valid decision (${feedback}). Needs your eyes.`,
    flags: ['agent-failed'], attempts: MAX_ATTEMPTS, provider: provider.name,
  };
}
