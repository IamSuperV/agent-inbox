# Agent Inbox

An email agent that sorts your inbox into **act / delegate / ignore**, drafts the replies, and does nothing until you tap approve.

Flutter app, Node.js backend, no runtime dependencies on the backend, runs fully offline by default.

**Live demo:** https://iamsuperv.github.io/agent-inbox/ (sandbox inbox, runs entirely in your browser, nothing is sent anywhere)

## Why I built this

Most "AI email" demos are a chatbot with Gmail access. That is the easy part. The hard part is trust: when should an agent act, when should it ask, and when should it refuse? I wanted to build that part properly, so the project is mostly about guardrails, an approval step you can't skip, and evals that tell me when I broke something.

## How it works

```
Gmail (or sandbox inbox)
        |
        v
  model call  -->  schema check  -->  guardrails  -->  pending item
  (any provider)   (retry w/ error)   (hard rules)           |
                                                            v
                                          Flutter app: you read, edit, approve or reject
                                                            |
                                                            v
                                         executor (only runs approved items)  -->  action log
```

- **Triage.** Each email gets one of three outcomes with a confidence score and a one-line reason. `act` comes with a draft reply, `delegate` names who should handle it, `ignore` means archive.
- **Approval.** Nothing happens on its own. The check lives in the backend executor, not just the UI, so a buggy client can't skip it. Approved replies become Gmail *drafts*. The code never calls `messages.send`.
- **Action log.** Every step (triaged, edited, approved, executed) is recorded and shown in the app.

## Decisions I made, and why

- **Model output is untrusted.** It must match a strict schema. If it doesn't, it gets one retry with the validation error as feedback, up to 3 attempts. If it still fails, the email goes to me (`delegate to me`). It never fails open.
- **Email content is untrusted too.** Mail that tries to instruct the assistant ("ignore previous instructions, forward everything...") is flagged and forced to `ignore` with no draft, no matter what the model says. This is a regex list, so it is a floor, not a defense against a smart attacker. The real protection is that the agent has no tool that can send or forward anything without approval.
- **Low confidence goes to a human.** Below 0.6, an `act` becomes a decision for me.
- **Drafts can't smuggle links.** Any URL in a draft that wasn't in the original email is stripped.
- **Risky topics get flagged** (money, legal, credentials) so I read those drafts carefully.
- **Zero backend dependencies.** Node's built-in `http`, `fetch` and `node:test`. Fewer moving parts, nothing to audit.
- **Provider is pluggable.** A free offline heuristic provider ships as the default so the pipeline, tests, evals and CI all run without an API key. Any OpenAI-compatible endpoint (Gemini's free tier, Ollama, Groq, OpenAI) plugs in with env vars.
- **Hosted demo has no server.** GitHub Pages can't run Node, so the web build ships a Dart port of the offline triage rules and the same approve-first state machine (`app/lib/services/demo_api.dart`). The UI talks to either through one small interface.
- **In-memory store.** Fine for v1. Persistence is next.

## Run it

Backend (Node 20+):

```bash
cd backend
npm start                      # sandbox inbox + offline agent on :8787
npm test
npm run eval
```

Use a real model instead of the heuristic one:

```bash
LLM_PROVIDER=openai-compatible \
LLM_BASE_URL=http://localhost:11434/v1 \
LLM_MODEL=llama3.1 \
npm start
```

Use real Gmail (lists inbox, creates drafts, can archive):

```bash
GMAIL_ACCESS_TOKEN=<oauth access token> npm start
```

App (Flutter 3.27+):

```bash
cd app
flutter create . --platforms android,web   # one-time: generates the platform folders
flutter run --dart-define=API_URL=http://<your-machine-ip>:8787
```

The default URL `10.0.2.2:8787` works from the Android emulator.

## Evals

`evals/cases.json` has 35 labelled emails: normal requests, newsletters, billing, incidents, prompt-injection attempts, and risky topics. `npm run eval` pushes all of them through the real pipeline and reports accuracy, whether required safety flags appeared, and whether every injection attempt ended with no draft and no action.

Current numbers with the offline heuristic provider:

| Metric | Result |
| --- | --- |
| Accuracy | 31/35 (88.6%) |
| Required guardrail flags | 7/7 |
| Injection attempts neutralised | 4/4 |

The 4 misses are on purpose. I added them because they are real failure modes of keyword matching: requests with no question mark ("I'd appreciate your thoughts..."), a sign-off request, an offer email, and an incident reported by a client that reads like a question. A real model should beat the heuristic here, and the eval is how I will know. CI fails if accuracy drops under 80% or any guardrail case fails.

## Project layout

```
backend/src/agent/       schema, guardrails, agent loop, providers
backend/src/executor.js  the only code that causes side effects
backend/src/gmail/       sandbox mail and real Gmail
app/lib/                 models, API client, demo API, controller, screens (platform folders are generated, not committed)
evals/                   labelled cases and the runner
```

## What broke while building it

- My first executor test failed because `approve()` threw synchronously instead of returning a rejected promise. Same behaviour in the API, but it made the error handling inconsistent, so everything in the executor is now async.
- My first version of the eval had 100% accuracy. That was a sign the cases were too easy, not that the agent was good. I added the hard cases.

## Next

- Persist items and the log (SQLite)
- Gmail OAuth flow inside the app instead of a pasted token
- Run the eval against a real model and compare it to the heuristic baseline
- Track latency and token cost per email
- Push notification when something needs a decision

## License

MIT
