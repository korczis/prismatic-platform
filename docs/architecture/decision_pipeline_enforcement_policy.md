# Decision Pipeline Enforcement Policy (DPL)

**Version**: 1.0.0 (Initial — 2026-05-03)
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: AUDIT-ONLY in Task 1 (`mix prismatic.decision_pipeline.audit`); promotion to BLOCKING per phase below.
**Status**: ACTIVE (AKTIVNÍ)
**Pillar alignment**: NMND (No Mercy, No Doubts), 3NL, DOCS, OTEL

---

## 🇨🇿 Manažerské shrnutí

Tento dokument definuje **jediné povolené místo, kde platforma Prismatic dělá rozhodnutí** — `Prismatic.DecisionPipeline.run/2`. Důvod není technický, ale doktrinální: každé rozhodnutí (verdict, risk score, recommendation, confidence) musí být explicitní, dohledatelné, telemetricky pozorovatelné a re-spustitelné. Bez jednotného vstupního bodu se logika rozpadá do LiveView modulů, kontroleru, ad-hoc service modulů a agentů — to je přesně stav, který Task 1 mise odstraňuje.

Politika definuje tři vrstvy povolených volání:

1. **UI → Adapter → DecisionPipeline.run/2** — preferovaná cesta. UI sestaví doménový vstup (např. DD evidence + hypotéza), předá ho do `Prismatic.DecisionPipeline.Adapters.<Domain>.score_via_pipeline/1`, který transformuje na kanonický tvar a spustí pipeline. Tato cesta je správná pro 6 stávajících domén (DD, OSINT-BF, Threat, Bifurcation, CzechLegal, EU).
2. **UI → DecisionPipeline.run/2** — přímá cesta pro flow, kde adapter nemá smysl (generický rozhodovací uzel bez doménového kontextu). Vstup MUSÍ obsahovat `:hypotheses` a buď `:signals` nebo `:nabla_output`.
3. **Adapter → adapter** (přípustné v rámci kompozice) — jeden adapter může volat druhý, ale **nikdy** nemůže obejít `DecisionPipeline.run/2`.

Zakázané je: UI nebo kontextový modul vyrábějící finální verdict, risk label, doporučení nebo skóre přímo z evidence. Pokud takový kód existuje, musí být buď **migrován** do adapteru, nebo **explicitně označen výjimkou** s odůvodněním a vlastníkem.

Politika je v Task 1 fázi pouze **AUDIT-ONLY** — Mix task `mix prismatic.decision_pipeline.audit` spočítá a vypíše porušení, ale nezablokuje commit. Promoce na BLOCKING (pre-commit hook + CI) přijde v Task 2 po dokončení migrace P0 funkcí. Tento přístup respektuje aktuální stav kodebáze: 195/195 testů zelených, ale 18+ P0 produkčních rozhodovacích flowů ještě nepoužívá pipeline.

---

## English specification

### 1. What counts as a "decision"

A function or code path that produces ANY of:

- A **verdict** atom or string (e.g., `:proceed`, `:halt`, `"escalate"`)
- A **risk level** label (e.g., `:low | :medium | :high | :critical`)
- A **recommendation** map or struct (typically `%{verdict, confidence, summary, ...}`)
- A **confidence score** in the `[0.0, 1.0]` range used to make a downstream choice
- A **classification atom** that drives branching (e.g., `:supported | :refuted | :uncertain`)
- A **score** in `[0, 100]` or normalized form that determines acceptance/rejection

Borderline cases that **DO NOT** count as decisions:

- Pure data transformations (parsing, deserialization, format conversion)
- UI projections of an already-decided value (color mapping, label formatting, percent rendering)
- Internal algorithmic primitives consumed by the pipeline itself (e.g., `Utilities.clamp01/1`)
- Test fixtures and mocks
- Telemetry / monitoring score aggregates that are not consumed for branching

### 2. What MUST use DecisionPipeline

| Pattern | Required path |
|---|---|
| DD case scoring + recommendation | `Adapters.DueDiligence.score_via_pipeline/1` |
| OSINT business/financial risk | `Adapters.OsintBusinessFinancial.score_via_pipeline/1` |
| OSINT Czech legal | `Adapters.OsintCzechLegal.score_via_pipeline/1` |
| OSINT EU institutions | `Adapters.OsintEuInstitutions.score_via_pipeline/1` |
| Threat finding analysis | `Adapters.Threat.score_via_pipeline/1` |
| Bifurcation envelope | `Adapters.Bifurcation.score_via_pipeline/1` |
| Nabla epistemic verdict | `DecisionPipeline.run(input, reasoning_method: :nabla)` |
| Generic hypothesis scoring | `DecisionPipeline.run/2` directly |

### 3. What MAY remain local

- Numerical algorithm primitives (entropy, clamp, percent, normalization). These belong in `Prismatic.DecisionPipeline.Utilities` or a peer math module, NOT in domain code.
- UI helpers that map verdicts to colors/labels (`verdict_to_color/1`, `risk_badge_class/1`).
- Telemetry handlers that observe decisions but don't make new ones.
- Test fixtures and synthetic data generators.

### 4. What is forbidden

- **UI direct synthesis**: LiveView/controller modules computing `:verdict | :risk_level | :recommendation | :confidence` from raw evidence without going through an adapter. The audit task flags these as `UI_VIOLATION`.
- **Parallel pipelines**: defining a second `MyApp.DecisionPipeline` or `MyApp.MyDecisionEngine` that produces the same shape. There is ONE pipeline.
- **Bypass via dynamic dispatch**: calling internal stage modules (`InputNormalizer`, `ReasoningEngine`, etc.) directly from outside the pipeline.
- **Verdict atom invention**: returning verdict atoms not registered in `Prismatic.DecisionPipeline.Verdicts.all/0` from a custom `verdict_fn`. Add the atom to the registry FIRST.

### 5. Adapter shape contract

Every adapter under `Prismatic.DecisionPipeline.Adapters.*` MUST expose:

```elixir
@spec score_via_pipeline(domain_input(), keyword()) ::
        {:ok, %{decision: Decision.t(), scorecard: map(), recommendation: map()}}
        | {:error, Decision.t()}
def score_via_pipeline(domain_input, opts \\ [])
```

Plus pure helpers:

- `to_pipeline_input/1` — domain shape → canonical pipeline input
- `to_scorecard/2` — `%Decision{}` → legacy-compatible scorecard map (for migration parity)
- `to_recommendation/1` — `%Decision{}` → legacy-compatible recommendation map

The adapter MUST set a unique `metadata.source` atom on `decision.metadata` via `Keyword.put_new(opts, :source, :my_adapter)`. This enables observability dashboards to group decisions by adapter.

The adapter MUST NOT call into the downstream domain app directly (e.g., `Prismatic.DecisionPipeline.Adapters.DueDiligence` may NOT call `PrismaticDd.*` modules). It accepts the OUTPUTS of those modules as input maps, transforming them into the canonical pipeline shape. Reverse dependencies break the foundational `prismatic_core` constraint.

### 6. LiveView/controller calling rules

UI modules MAY call `DecisionPipeline.run/2` or any adapter's `score_via_pipeline/1`. They MAY render the resulting `decision.decision`, `decision.confidence`, and `decision.explanation` fields.

UI modules MAY NOT:

- Compute `:verdict | :risk_level | :recommendation | :confidence` from raw inputs themselves
- Override or post-process the pipeline's `decision.decision` field
- Call internal stage modules directly

Allowed UI projection examples:

```elixir
# OK — purely cosmetic, decision already made
def verdict_color(:proceed), do: "emerald-500"
def verdict_color(:halt), do: "rose-500"

# OK — already-computed score formatted for display
def percent_label(c), do: "#{round(c * 100)}%"
```

Forbidden UI direct-synthesis examples:

```elixir
# FORBIDDEN — UI deciding verdict from evidence count
def assign(socket, :verdict, calc_verdict(socket.assigns.evidence))
defp calc_verdict(evidence) when length(evidence) > 5, do: :proceed
defp calc_verdict(_), do: :caution
```

### 7. Reasoner extension point

To add a new reasoning method (e.g., Bayesian, ACH, custom):

1. Create `Prismatic.DecisionPipeline.Reasoners.<MyReasoner>`. Module MUST expose `reason(Decision.t()) :: map()` returning the canonical reasoning map shape (`%{hypotheses, top_hypothesis, contradiction_index, method}`).
2. Add a `def reason(%Decision{} = decision, :my_method), do: Reasoners.MyReasoner.reason(decision)` clause to `Prismatic.DecisionPipeline.ReasoningEngine.reason/2`.
3. Document the method's input contract in moduledoc — what fields on `decision.normalized` it expects, what edge cases it handles.
4. Add unit tests covering the transformation + an end-to-end pipeline test using `reasoning_method: :my_method`.

The reasoner MUST be pure (no I/O, no GenServer state). Async/stateful reasoning happens BEFORE the pipeline, with the result handed in via the input map.

### 8. Telemetry requirements

Every pipeline invocation MUST emit (and adapters automatically inherit this):

| Event | Measurements | Metadata |
|---|---|---|
| `[:prismatic, :decision, :start]` | `system_time` | `decision_id, domain, source` |
| `[:prismatic, :decision, :stage, :start]` | `system_time` | `decision_id, stage, domain, source` |
| `[:prismatic, :decision, :stage, :stop]` | `duration, monotonic_time` | `decision_id, stage, domain, source` |
| `[:prismatic, :decision, :stage, :exception]` | `duration` | `decision_id, stage, exception, reason` |
| `[:prismatic, :decision, :complete]` | `duration, confidence, error_count` | `decision_id, domain, decision_type, status, escalation?, source` |

Adapters MUST set a distinct `metadata.source` atom (e.g., `:dd_adapter`). This is the primary observability filter.

Custom reasoners MUST set `reasoning.method` to a registered atom (`:weighted_signals`, `:nabla`, etc.).

### 9. Testing requirements

Every adapter MUST have:

- **Unit tests** for each public function in the adapter module.
- **Integration tests** for `score_via_pipeline/1` showing end-to-end `{:ok, %{decision, scorecard, recommendation}}` flow.
- **Telemetry assertion** that `metadata.source` propagates correctly via at least one `:telemetry.attach/4` test.
- **Verdict band coverage** — at least one test per verdict band the adapter can produce.
- **Failure mode coverage** — at least one test for `:insufficient_input`, `:halt_due_to_error`, or other error verdicts the adapter emits.

Every reasoner MUST have:

- **Pure transformation tests** for the converter function (e.g., `from_nabla_output/1`).
- **End-to-end pipeline test** using `Prismatic.DecisionPipeline.run(input, reasoning_method: <atom>)`.

---

## Compliance markers

Bypass markers can be placed inline to suppress the audit task's findings WITH justification. The audit task scans for these and reports them in a `bypassed/` section.

```elixir
# DECISION:LOCAL_OK <reason — owner — date>
defp local_helper(score) do
  # Pure UI projection, not a real decision.
  if score >= 0.5, do: "high", else: "low"
end

# DECISION:CUSTOM_VERDICT_OK <verdict atom — registry PR link>
defp my_verdict(_), do: :ship_immediately

# DECISION:LEGACY_PATH <ticket — sunset deadline>
defp legacy_score(...) do
  # Pre-pipeline path scheduled for migration in PR-X.
  # ...
end
```

A marker covers its own line and, as a comment line, the line directly below it: place it
immediately above the `def` it covers (that is where `mix format` moves a trailing comment),
one marker per clause. A marker separated from the `def` by any other line covers nothing.

Markers are scanned by `mix prismatic.decision_pipeline.audit`. They do NOT bypass the underlying problem — they make it auditable and trackable to a deadline.

---

## Exemptions

Auto-exempted file patterns:

- `**/test/**` (test fixtures and mocks)
- `**/.aiad/**` (governance docs)
- `**/docs/**` (documentation)
- `**/lib/mix/tasks/**` (Mix tasks themselves can build decision tooling)
- Files containing `@moduledoc false` for internal modules (audit task respects this as the "internal" signal)
- Files with the file-level marker `# DECISION:EXEMPT_FILE <reason>` on line 1-3

---

## Integration

### Phase 1 (current — Task 1, 2026-05-03)

```bash
# Audit-only — counts violations but exits 0
mix prismatic.decision_pipeline.audit

# JSON output for CI integration
mix prismatic.decision_pipeline.audit --json

# Group by app for prioritization
mix prismatic.decision_pipeline.audit --group=app
```

### Phase 2 (after P0 migrations, target ~2026-06)

- Add to `mix check.precommit` as advisory (warns but does not block)
- Add to `mix check.ci` as advisory
- Track violation count as a ratchet (see `.aiad/baselines/decision-pipeline-violations.count`)

### Phase 3 (after Phase 2 stable, target ~2026-07)

- Promote ratchet to blocking (only monotonic-decrease allowed)
- Pre-commit hook `.githooks/pre-commit.d/45-decision-pipeline-enforcement` (BLOCKING for files newly introducing violations)
- CI gate via `mix check.doctrines` integration

---

## Glossary

- **Decision**: see Section 1.
- **Adapter**: module under `Prismatic.DecisionPipeline.Adapters.*` that transforms domain inputs into canonical pipeline input.
- **Reasoner**: module under `Prismatic.DecisionPipeline.Reasoners.*` that implements an alternative reasoning method (alternative to the default `:weighted_signals`).
- **Verdict**: atom returned by the synthesizer or a custom `verdict_fn`. Must be registered in `Prismatic.DecisionPipeline.Verdicts.all/0`.
- **Source**: atom on `decision.metadata.source` distinguishing which adapter (or direct caller) initiated the pipeline.
- **Marker**: inline comment `# DECISION:<KIND>_OK` documenting an exemption with reason and owner.

## Related

- [Migration Inventory](./decision_pipeline_migration_inventory.md)
- `.claude/session-context/2026-05-03-archer-supreme-decision-pipeline-cycle-{1..5}.md` (cumulative design history)
- `apps/prismatic_core/lib/prismatic/decision_pipeline.ex` (orchestrator)
- `apps/prismatic_core/lib/prismatic/decision_pipeline/verdicts.ex` (registry)
