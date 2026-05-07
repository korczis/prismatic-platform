# Autoheal ⇄ Logs Bridge

Autoheal subsystems consume the persisted observability stream as
**structured evidence**, not as fuzzy AI input. Every autoheal claim
must be backed by an event row, a fingerprint cluster, or a
remediation hint authored as static playbook.

## Public API

```elixir
alias Prismatic.Observability.AutohealBridge

# Top candidates from the last 30 minutes:
candidates = AutohealBridge.candidates(Prismatic.Repo, window_minutes: 30)
# => [
#   %{
#     fingerprint: "1a4d…",
#     count: 47, level: :error,
#     classification: :ecto_timeout,
#     remediation_hint: %{summary: "...", files: [...], configs: [...], actions: [...]},
#     ...
#   },
#   ...
# ]

# Drill into a specific cluster:
AutohealBridge.inspect_fingerprint(Prismatic.Repo, "1a4d…")
# => %{
#   what: "boom", where: %{module: ..., function: ..., line: ..., subsystem: ...},
#   how_often: 47, since_when: ~U[…], last_seen: ~U[…],
#   recurring: true, worsening: true,
#   classification: :ecto_timeout,
#   remediation_hint: %{...}
# }

# Trend probe (was the count higher in the last 5 min vs the 5 min before?)
AutohealBridge.trend(Prismatic.Repo, "1a4d…")  # => true | false | :unknown
```

## Classification

`Prismatic.Observability.FailureClassifier.classify/1` maps a
`%LogEvent{}` to one of:

- `:startup_zero_load` — bootstrap loaded fewer items than expected
- `:storage_lock` — DuckDB/Kuzu lock or busy
- `:websocket_failure` — Phoenix channel / LiveView socket error
- `:ecto_timeout` — connection pool / query timeout
- `:source_missing` — file/directory not found
- `:rate_limited` — upstream 429 / throttle
- `:crash_loop` — same fingerprint at high rate
- `:repeated_warning` — non-error warning recurring
- `:unknown_error`
- `nil` — could not classify

Classification is heuristic — over-fitting hurts, so the classifier
prefers `:unknown_error` over a wrong specific guess.

## Remediation hints

Static playbooks in
`Prismatic.Observability.RemediationHint.for_classification/2`. Each
hint surfaces:

- `summary` — one-line human description
- `files` — file globs / paths likely involved
- `configs` — config keys to inspect
- `actions` — operator actions to try
- `runbook` — relative link (default
  `docs/runbooks/debugging-production.md`)

## Severity scoring

Per-event severity in `EventNormalizer`:

| Level | Base score |
|-------|------------|
| debug | 5 |
| info | 15 |
| notice | 25 |
| warning | 50 |
| error | 75 |
| critical | 90 |
| alert | 95 |
| emergency | 100 |

Bonus +10 for crash-reason events. The autoheal candidate flag is
set when level ≥ `:warning` and severity ≥ 60, OR `:autoheal_candidate`
is explicitly set in metadata, OR a `:crash_reason` is present.

Cluster-aware severity (recurring fingerprint → bump score) is
computed at query time by `AutohealBridge`, not at write time, so
new evidence affects severity without back-fill.

## Operator command

```
mix logs.autoheal              # list candidates from last 30 min
mix logs.autoheal --window 60
mix logs.autoheal --json
```

## Adding a new failure category

1. Add a clause to `FailureClassifier.classify/1`.
2. Add a clause to `RemediationHint.for_classification/2`.
3. Add a test in
   `apps/prismatic/test/prismatic/observability/failure_classifier_test.exs`
   asserting the heuristic works on a representative log line.
4. Document the new category in this file.

## What this is NOT

- It is **not** an ML system. There is no model, no training, no
  inference. Classification is regex/heuristic over the persisted
  event stream.
- It is **not** a notification system. Autoheal subsystems poll the
  bridge and decide what to do. Direct alerts (Slack/email/webhook)
  are the alerting subsystem's job (`PrismaticTelemetry.AlertManager`).
- It is **not** authorized to apply fixes automatically. The bridge
  is read-only — write side belongs to a higher-level autoheal
  orchestrator that consumes these answers.
