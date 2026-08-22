# AI Review — Advisory Second-Opinion Layer

**Status**: Optional, non-blocking, disabled by default.
**Relationship to the contract**: This document describes tooling that sits
*outside* [`ENFORCEMENT_CONTRACT.md`](ENFORCEMENT_CONTRACT.md). That contract
governs the mandatory Claude review (`scripts/ai_review.sh` +
`scripts/hooks/aiad-commit-gate.sh`, wired via
`.githooks/pre-commit.d/03-ai-review-gate`) exclusively. Nothing below changes
that contract, and nothing below may block a commit.

## What this is

`scripts/ai_review_advisory.sh` asks one or more of **OpenAI**, **Gemini**, or
**Claude** for an independent second opinion on the same diff the mandatory
gate already reviewed. It is useful when you want a second set of eyes on a
risky change — it is not a requirement for any commit, push, or merge.

```
git commit
  ├─ 03-ai-review-gate         (UNCHANGED — mandatory, blocking, Claude only)
  └─ 04-ai-review-advisory     (NEW — optional, non-blocking, opt-in)
         ├─ claude   (reuses the same CLI invocation contract)
         ├─ openai   (Chat Completions, JSON mode)
         └─ gemini   (generateContent, JSON mode)
     → writes .aiad/reports/advisory-review/latest.json
     → NEVER calls block(), NEVER affects the commit's exit code
```

## The one invariant that matters

**This script always exits `0`**, except when given an invalid CLI flag. Every
provider outcome — missing credentials, exhausted quota, rate limits, auth
failures, 5xx, network/DNS failure, timeouts, malformed responses — is
reported as an explicit, truthful `status: "unavailable"` entry with an
`error_class`. None of these are ever silently upgraded to "reviewed and found
nothing" (`status: "ok"` with empty findings), and none of them can fail your
commit.

## Enabling it

Disabled by default. To opt in for the pre-commit hook slot:

```bash
export PRISMATIC_AI_REVIEW_ADVISORY_ENABLED=1
```

Or run it manually at any time, independent of the hook:

```bash
just ai-review-advisory-staged                    # review what's staged
just ai-review-advisory --providers openai HEAD   # review a specific commit
just ai-review-advisory-test                      # run the offline regression suite
```

## Credentials

Each provider is **inert** — not broken, just skipped — when its key is
unset:

| Provider | Env var | Existing convention |
|----------|---------|----------------------|
| OpenAI | `OPENAI_API_KEY` | `.envrc.local` via `load_keychain_secret openai-api-key` |
| Gemini | `GEMINI_API_KEY` | `.envrc.local` via `load_keychain_secret gemini-api-key` (see `scripts/check-gemini.sh`) |
| Claude | `ANTHROPIC_API_KEY` or the `claude` CLI on `PATH` | same as the mandatory gate |

No new secret-loading mechanism was introduced.

## Budget controls

| Variable | Default | Meaning |
|----------|---------|---------|
| `PRISMATIC_AI_REVIEW_ADVISORY_TIMEOUT` | `45`s | Per-provider-call budget (deliberately smaller than the mandatory gate's 600s — this is a second opinion, not the gate of record) |
| `PRISMATIC_AI_REVIEW_ADVISORY_MAX_OUTPUT_TOKENS` | `2000` | Cap on response size |
| `PRISMATIC_AI_REVIEW_ADVISORY_MAX_DIFF_SIZE` | `40000` chars | Diff truncation threshold |
| `PRISMATIC_OPENAI_REVIEW_MODEL` | `gpt-4o-mini` | Cost-efficient default; fully configurable |
| `PRISMATIC_GEMINI_REVIEW_MODEL` | `gemini-2.5-flash` | Matches `scripts/check-gemini.sh`'s existing fallback model list |

Retry policy is deliberately minimal: a timeout, network error, server error,
or plain rate limit gets exactly one retry; quota exhaustion, authentication
failure, invalid requests, and malformed responses get zero — retrying those
only delays the same answer while burning the same budget. A provider marked
`quota_exhausted` or `authentication_error` is put on a session-local cooldown
for the remainder of that single invocation (never persisted across commits —
a credential fix or credit top-up needs no manual reset).

## Findings

Findings normalize into the same shape the mandatory gate's Claude reviewer
already produces (`severity`, `category`, `file`, `line`, `message`,
`suggestion`), with an added `provider` field on every finding so OpenAI,
Gemini, and Claude findings are never conflated. The per-provider report
carries its own `status` (`ok` | `unavailable`) and, when unavailable, an
`error_class` drawn from a fixed taxonomy: `missing_api_key`,
`authentication_error`, `quota_exhausted`, `rate_limited`, `timeout`,
`network_error`, `server_error`, `invalid_request`, `malformed_response`,
`unexpected_error`.

## Testing

`test/scripts/test_ai_review_advisory.sh` exercises every failure mode above
against fake `curl` binaries — no real credentials or network access
required. Run it with `just ai-review-advisory-test`.

## What this deliberately does not do

- It does not participate in the commit-gate decision in any way.
- It does not implement fallback-until-someone-says-PASS, consensus voting,
  or cross-provider anchoring — each provider reviews the diff independently.
- It does not run automatically on every commit unless a developer opts in.
- It does not persist provider health state beyond a single invocation.
