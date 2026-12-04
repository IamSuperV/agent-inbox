import { heuristicProvider } from './providers/heuristic.js';
import { openaiCompatibleProvider } from './providers/openaiCompatible.js';

export function providerFromEnv(env = process.env) {
  if (env.LLM_PROVIDER === 'openai-compatible') {
    return openaiCompatibleProvider({
      baseUrl: env.LLM_BASE_URL, model: env.LLM_MODEL, apiKey: env.LLM_API_KEY || 'none',
    });
  }
  return heuristicProvider;
}
export { triageEmail } from './agent.js';
