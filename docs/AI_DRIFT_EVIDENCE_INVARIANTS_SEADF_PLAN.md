# AI Drift — Normative Governing Specification

**Document Type**: AUTHORITATIVE DEVELOPMENT CONTRACT
**Status**: NORMATIVE — supersedes all prior versions
**Date**: 2026-02-18
**Authority**: ABSOLUTE — overrides convenience, performance tuning, exploratory optimization, developer preference

---

## 1. RUNTIME CONTRACT (FROZEN)

**The runtime decision contract is permanently frozen. No change is permitted.**

```
detected == (trinity.level == :critical)
```

This mapping is immutable. The following components are immutable:

- Statistical Engine implementation
- QEVE implementation
- Trinity level assignment semantics
- The mapping `trinity.level == :critical → detected = true`

**Evidence and SEADF are strictly read-only relative to runtime decisions.**

The runtime contract CANNOT be changed by:

- threshold values
- evidence layer logic
- SEADF logic
- bootstrap logic
- configuration changes
- any other mechanism

Any modification to the runtime decision contract constitutes a **P0 breach**. P0 breaches block all deployments and require explicit architectural review.

---

## 2. DETERMINISTIC EXECUTION SPECIFICATION

### 2.1 Canonical JSON Serialization

All hashing inputs MUST be serialized using canonical JSON. Canonical JSON is defined as:

- **Encoding**: UTF-8, NFC normalized
- **Key ordering**: lexicographic, applied recursively to all nested objects
- **Whitespace**: none between tokens (no spaces, no newlines)
- **Floats**: rounded to EXACTLY 9 decimal places using IEEE-754 half-to-even rounding. Default float string conversion is FORBIDDEN. The deterministic rounding function MUST:
  - Multiply the float by 1e9 (scaling to 9 decimal places)
  - Apply IEEE-754 half-to-even rounding on the scaled integer
  - Divide by 1e9 (re-scaling back)
  - For halfway cases (e.g., 0.1234567895 → 0.123456790), round to nearest even digit
- **Integers**: preserved exactly as integers (no decimal representation)
- **Arrays**: original order preserved
- **null**: represented as JSON `null`
- **Booleans**: `true` / `false` (lowercase)
- **Strings**: UTF-8 escaped per RFC 8259

**Rounding Regression-Proof Clause**: The canonical_json rounding function MUST produce identical byte sequences across all machines given identical float inputs. Any deviation constitutes a determinism failure and triggers a HARD FAIL.

**Rounding Golden Vectors** (mandatory for regression testing):

| Input Float | Expected 9dp Output |
|-------------|-------------------|
| 0.123456789123 | "0.123456789" |
| 0.1234567895 | "0.123456790" |
| 0.1234567885 | "0.123456788" |
| 0.999999999499 | "0.999999999" |
| 0.9999999995 | "1.000000000" |
| -0.1234567895 | "-0.123456790" |
| 1.0 | "1.000000000" |
| 0.0 | "0.000000000" |
| 123456789.123456789 | "123456789.123456789" |
| -999.9999999995 | "-1000.000000000" |

### 2.2 Hash Definitions

```
baseline_hash = SHA256(canonical_json(baseline_data))
current_hash  = SHA256(canonical_json(current_data))
config_hash   = SHA256(canonical_json(trinity_config))

dataset_hash  = SHA256(baseline_hash || current_hash || config_hash)
```

Concatenation uses raw bytes. No separators.

**SHA256 Hex Encoding Rule**: All SHA256 digests MUST be encoded as lowercase hexadecimal. Exactly 64 characters. No prefix (no "0x"). No trailing newline. No leading/trailing whitespace. Byte concatenation uses raw bytes, not hex strings. All hashes included in evidence bundles and verdict.json MUST follow this encoding rule. Any deviation constitutes a determinism failure and triggers HARD FAIL.

### 2.3 Seed Derivation

For bootstrap run `i` (0-indexed):

```
seed_i = SHA256(baseline_hash || current_hash || config_hash || to_string(i)) mod 2^32
```

`to_string(i)` produces the decimal ASCII representation of `i`.

### 2.4 Deterministic RNG

- RNG MUST be a local instance per evaluation (no shared or global state)
- RNG MUST be explicitly seeded from `seed_i`
- RNG algorithm: Erlang `:rand.uniform_s/2` with `:exsss`
- Dataset ordering MUST be fixed before resampling begins
- OTP version MUST be pinned in `.tool-versions`
- **OTP Enforcement Binding**: CI MUST verify runtime OTP version equals the pinned version from `.tool-versions`. The `otp_version` field in verdict.json MUST match the exact version specified in `.tool-versions`. Any mismatch constitutes a CI INVALID state and triggers a HARD FAIL.
- **OTP Upgrade Clause**: Any OTP version upgrade REQUIRES a determinism re-proof. The system MUST reproduce identical determinism_hash values for the evidence layer using identical inputs, or MUST trigger a canonical_json_version bump (see Section 2.7).

**Forbidden sources (may not be used in any determinism-critical path)**:

- `System.monotonic_time/0` or `System.monotonic_time/1`
- `System.os_time/0` or `System.os_time/1`
- `:os.timestamp/0`
- `Process.info(self(), :reductions)`
- Any I/O operation
- Any network operation
- Erlang default seeded RNG (`:rand.uniform/1` without explicit state)

### 2.5 Determinism Invariant

Identical inputs MUST produce identical outputs, always, without exception.

Given identical:
- `baseline_data`
- `current_data`
- `trinity_config`

The system MUST produce identical:
- `detected` boolean
- `trinity.level` value
- All evidence metrics
- `determinism_hash`

Any mismatch increments `determinism_failures`.

`determinism_failures > 0` = **HARD FAIL**. CI blocks deployment.

### 2.6 Determinism Hash

```
determinism_hash = SHA256(canonical_json(evidence_struct))
```

`evidence_struct` includes:

- `stability_distribution` (all 4 level probabilities, 9 decimal places)
- `expected_level`
- `stability_score` (9 decimal places)
- `stability_entropy` (9 decimal places)
- `bootstrap_runs` (integer)
- `canonical_json_version` (string)

### 2.7 Canonical JSON Versioning

**canonical_json_version** is an explicit semantic version string (e.g., "1.0.0") that governs all canonical JSON serialization behavior.

**Declaration**: The canonical_json_version is declared as a hard-coded constant `CANONICAL_JSON_VERSION` in the module `AiDrift.Evidence.CanonicalJson`.

**Version Enforcement**:
- CI verdict.json MUST include this exact version string in the `p0.canonical_json_version` field
- The version is included in every evidence bundle's `metadata.json`
- The version is part of the determinism_hash input via the evidence_struct field

**Version Bump Requirements**: Any change to canonical JSON rules REQUIRES:
- Increment canonical_json_version following semantic versioning
- Generate new evidence bundles with the new version
- Verify all gates pass with new bundles
- Add CHANGELOG.md entry referencing both old and new run_ids
- Complete determinism re-proof showing either:
  - Identical determinism_hash values (backward compatible change), OR
  - New determinism_hash values with documented migration path

Changes requiring version bump include but are not limited to:
- Rounding algorithm or precision changes
- Key ordering logic modifications
- Encoding or normalization changes
- Whitespace handling changes
- Numeric formatting changes (float/integer representation)

### 2.8 Execution Environment Determinism

**Rules**:

- All timestamps MUST be generated in UTC.
- ISO 8601 format MUST include "Z" suffix.
- System locale MUST be C / POSIX.
- Decimal separator MUST be "." (period).
- CSV exports MUST use "." for decimals.
- Sorting operations MUST NOT depend on locale.
- Any environment-dependent formatting constitutes determinism failure.

**Enforcement**:

CI MUST validate:
- timezone is UTC
- locale is C or POSIX

If mismatch → HARD FAIL.

---

## 3. EVIDENCE LAYER (STRICTLY NON-INTRUSIVE)

### 3.1 Operational Boundaries

The evidence layer:

- Runs outside the hot path, or via `deep_eval: true` mode only
- MUST NOT mutate runtime inputs
- MUST NOT mutate threshold values
- MUST NOT alter the `detected` result
- MUST NOT alter the `trinity.level` result
- MUST NOT be invoked by default in detect requests

Any evidence layer path that influences runtime decisions constitutes a **P0 breach**.

### 3.2 Evidence Computation

**Resampling**: Bootstrap (with replacement), N = 100 runs.

**Stability Distribution**: For each of N runs, record `trinity.level`. Count occurrences.

```
P(level) = count(level) / N    for level ∈ {none, low, high, critical}
```

**Stability Entropy**:

```
stability_entropy = -Σ( p_i × ln(p_i) ) / ln(4)

where:
  p_i ∈ {P(none), P(low), P(high), P(critical)}
  if p_i == 0: contribution = 0 (not NaN)
  ln = natural logarithm
  ln(4) ≈ 1.386294361119891 (normalization divisor)
  tolerance: ±1e-9
```

**Stability Score**:

```
stability_score = 1.0 - stability_entropy
```

Properties: monotonic, bounded [0, 1], deterministic. No non-linear transforms.

**Expected Level**:

```
expected_level = mode({level_1, …, level_N})
```

Tie-breaking order: `critical > high > low > none`.

### 3.3 Evidence Output Schema

```json
{
  "stability_distribution": {
    "none":     "<float, 9dp>",
    "low":      "<float, 9dp>",
    "high":     "<float, 9dp>",
    "critical": "<float, 9dp>"
  },
  "expected_level":  "<string>",
  "stability_score": "<float, 9dp>",
  "stability_entropy": "<float, 9dp>",
  "qeve_stats": { "mean": "<float, 9dp>", "variance": "<float, 9dp>" },
  "effect_size_stats": { "mean": "<float, 9dp>", "variance": "<float, 9dp>" },
  "bootstrap_runs": 100,
  "computation_time_ms": "<integer>",
  "determinism_hash": "sha256:<hex>"
}
```

### 3.4 Evidence Endpoint

Endpoint: `POST /api/v1/drift/evidence`

Request adds to detect schema:

```json
{
  "baseline": {},
  "current": {},
  "deep_eval": true,
  "bootstrap_runs": 100
}
```

The existing `POST /api/v1/drift/detect` response shape MUST NOT change.

### 3.5 Evidence Bundle

Stored at: `artifacts/evidence_runs/<run_id>/`

```
artifacts/evidence_runs/<run_id>/
├── metadata.json
├── evidence.json
├── evidence.csv
├── summary.md
└── config_snapshot.json
```

`metadata.json` required fields:

```json
{
  "run_id":              "<YYYYMMDD_HHMMSS_shortsha>",
  "timestamp":           "<ISO 8601 UTC>",
  "git_commit":          "<full SHA>",
  "baseline_hash":       "sha256:<hex>",
  "current_hash":        "sha256:<hex>",
  "trinity_config_hash": "sha256:<hex>",
  "bootstrap_runs":      100,
  "otp_version":         "<x.y.z>",
  "rng_algorithm":       "exsss",
  "canonical_json_version": "<x.y.z>"
}
```

Evidence bundle MUST be reproducible bit-for-bit given same inputs, same OTP version, same canonical_json_version.

### 3.6 Performance Constraints

- Deep eval: never on hot path by default
- Max concurrent deep_eval requests: 3
- Timeout: 30 seconds hard limit
- N=100 MUST complete within 5 seconds on 1 000-sample input

### 3.7 Module Boundaries

- `apps/app_ai_drift/lib/ai_drift/evidence/bootstrap_evaluator.ex`
- `apps/app_ai_drift/lib/ai_drift/evidence/stability_metrics.ex`
- `apps/app_ai_drift/lib/ai_drift/evidence/rate_limiter.ex`
- `apps/app_ai_drift/lib/ai_drift/evidence/circuit_breaker.ex`
- `apps/app_ai_drift_web/lib/ai_drift_web/controllers/evidence_controller.ex`

### 3.8 Evidence Tests (Mandatory)

Test files:

- `apps/app_ai_drift/test/ai_drift/evidence/bootstrap_evaluator_test.exs`
- `apps/app_ai_drift/test/ai_drift/evidence/determinism_test.exs`

Required tests:

1. **Determinism**: identical inputs produce identical `determinism_hash`
2. **Monotonicity**: `P(critical)` at `effect_size=0.8` ≥ `P(critical)` at `effect_size=0.3` minus tolerance 0.05
3. **No-drift stability**: identical baseline+current → `stability_entropy < 0.2` AND `P(critical) < 0.1`

Missing any test = **HARD FAIL**.

---

## 4. HARD INVARIANTS (BLOCKING)

CI MUST BLOCK deployment if ANY of the following fails:

| Invariant | Condition | Failure |
|-----------|-----------|---------|
| `determinism_failures` | Must equal 0 | HARD FAIL |
| `contract_violations` | Must equal 0 | HARD FAIL |
| `HARD_FPR (balanced)` | Must be ≤ 0.05 | HARD FAIL |
| `no_drift_sample_size` | Must be ≥ 200 | HARD FAIL |
| `verdict.json` | Must exist and be valid | HARD FAIL |
| Evidence bundle | Must exist for all gating runs | HARD FAIL |
| Canonicalization change | Must be accompanied by version bump | HARD FAIL |
| OTP version match | Must match `.tool-versions` exactly | HARD FAIL |

### 4.1 HARD_FPR Definition (Exact)

```
Precondition:
  N = count(result == "PASS" AND case_type == "NO_DRIFT")
  if N < 200: return INSUFFICIENT_SAMPLE → HARD FAIL

Calculation:
  FP = count(result == "PASS" AND case_type == "NO_DRIFT" AND detected_drift == "true")
  HARD_FPR = FP / N
```

CSV columns: `result`, `case_type`, `detected_drift`. Filter: `result == "PASS"` only.

Division by zero returns `INSUFFICIENT_SAMPLE`. `INSUFFICIENT_SAMPLE` is a **HARD FAIL**, not a warning.

**HARD_FPR Comparison Rule**: HARD_FPR MUST be rounded to EXACTLY 9 decimal places using the canonical IEEE-754 half-to-even rounding defined in Section 2.1 before comparison. Comparison rule:

```
if rounded(HARD_FPR, 9dp) ≤ 0.050000000 then PASS
else HARD FAIL
```

No raw float comparison allowed. No tolerance other than canonical rounding. This rounding rule MUST be identical to canonical_json rounding rule.

### 4.2 Soft Targets (Non-Blocking)

| Target | Condition | Failure mode |
|--------|-----------|--------------|
| `SOFT_TPR (balanced)` | Should be ≥ 0.90 | WARNING only |
| `stability_entropy (no_drift avg)` | Should be ≤ 0.25 | WARNING only |

Soft targets appear in `verdict.json` but do not block CI.

### 4.3 Gating Profiles

- `balanced`: MANDATORY — hard gates enforced
- `strict`, `lenient`: OPTIONAL — reported only

---

## 5. THRESHOLD CHANGE GOVERNANCE

A threshold change is any modification to Trinity configuration values.

Threshold changes REQUIRE, in order:

1. Trinity config version bump: `trinity_v<MAJOR>.<MINOR>.<PATCH>.exs`
2. Archive previous evidence bundle (path retained)
3. Generate new evidence bundle against updated config
4. New evidence bundle passes all hard invariants
5. `CHANGELOG.md` entry referencing both `run_id` values
6. Reviewer approval with evidence review

**No evidence bundle = no threshold change. Non-negotiable.**

### 5.1 Config Storage

```
config/ai_drift/
├── trinity_v1.0.0.exs     # baseline
├── trinity_v1.1.0.exs     # first change
└── CHANGELOG.md            # all changes, version → run_id mapping
```

Config hash: `SHA256(canonical_json(config_file_content))`.

---

## 6. SEADF GOVERNANCE BOUNDARY

SEADF MAY:

- Monitor quality metrics
- Detect FPR regressions
- Track entropy drift trends
- Generate audit reports
- Trigger L1–L5 healing alerts

SEADF MAY NOT:

- Mutate runtime detection logic
- Change threshold values
- Alter canonical JSON rules
- Alter bootstrap parameters
- Bypass CI gates
- Bypass hard invariants

Any SEADF action that mutates runtime behavior or bypasses invariants constitutes a **P0 violation**.

### 6.1 Fitness Function

```
fitness = 0.4 × (1 − FPR) + 0.4 × TPR + 0.2 × stability_score

  FPR ∈ [0, 1]
  TPR ∈ [0, 1]
  stability_score ∈ [0, 1]
  fitness ∈ [0, 1]

Healthy:  fitness ≥ 0.80
Warning:  0.60 ≤ fitness < 0.80
Critical: fitness < 0.60
```

### 6.2 Healing Ladder

| Level | Trigger | Allowed Action |
|-------|---------|----------------|
| L1 | Soft target miss | Alert only |
| L2 | Hard gate failure | Config rollback to previous version |
| L3 | Evidence staleness | Trigger evidence regeneration |
| L4 | Bootstrap instability | Adjust N within approved range |
| L5 | Systemic regression | Human escalation — no automated action |

Healing rate limit: 3 actions per day.

### 6.3 SEADF Mix Task Surfaces

```bash
mix seadf.drift.scan      # execute scanner
mix seadf.drift.heal      # trigger healing
mix seadf.drift.report    # generate audit report
```

### 6.4 SEADF Subsystem Assignments

| Subsystem | Responsibility | Module |
|-----------|---------------|--------|
| Scanner | FPR regression, threshold creep, determinism failure detection | `seadf/scanner/drift_quality.ex` |
| Pipeline | Evidence bundle → quality metrics → trend analysis | `seadf/pipeline/drift_metrics.ex` |
| Quality Guardian | fitness score, threshold monitoring | `seadf/guardian/drift_domain.ex` |
| Knowledge Sync | Persist run_id, hashes, verdicts to quality-dna | `seadf/knowledge/drift_persistence.ex` |
| Cross-Domain Innovator | Propagate bootstrap evaluation pattern to other detectors | `seadf/innovator/detection_patterns.ex` |
| Reporter | Weekly audit reports, config change trail | `seadf/reporter/drift_audit.ex` |
| Enhanced Healing | L1–L5 escalation ladder | `seadf/healer/drift_healing.ex` |

### 6.5 Quality DNA Paths

```
.claude/quality-dna/ai_drift/runs.json       # indexed evidence runs
.claude/quality-dna/ai_drift/verdicts.json   # gate result history
.claude/quality-dna/ai_drift/fitness.json    # fitness score trend
```

### 6.6 Operational Schedule

| Trigger | Action |
|---------|--------|
| PR opened | `quality_gate.sh` — blocking |
| Nightly | Full scan + report |
| Pre-release | Deep evidence generation |
| Manual | `mix seadf.drift.heal` |

---

## 7. CI VERDICT CONTRACT

CI MUST emit `verdict.json`. Exact schema:

```json
{
  "passed": true,
  "timestamp": "<ISO 8601 UTC>",
  "p0": {
    "runtime_contract_frozen": true,
    "determinism_failures": 0,
    "contract_violations": 0,
    "hard_fpr_balanced": {
      "value": "<float>",
      "limit": 0.05,
      "sample_size": "<integer>",
      "passed": true
    },
    "no_drift_sample_min": {
      "value": "<integer>",
      "limit": 200,
      "passed": true
    },
    "canonical_json_version": "<string>",
    "otp_version": "<string>",
    "otp_version_match": {
      "runtime": "<string>",
      "tool_versions": "<string>",
      "passed": true
    },
    "rng_algorithm": "exsss"
  },
  "soft_targets": {
    "soft_tpr_balanced": {
      "value": "<float>",
      "target": 0.90,
      "warning": false
    }
  }
}
```

**Enforcement**:

- Missing any P0 field = CI INVALID = **HARD FAIL**
- `passed: false` = deployment BLOCKED
- Malformed JSON = **HARD FAIL**
- `verdict.json` absent = **HARD FAIL**
- `otp_version_match.passed: false` = **HARD FAIL**

CI script: `scripts/ai_drift/quality_gate.sh`
Invariant checker: `scripts/ai_drift/check_invariants.py`

---

## 8. VERSIONING RULE

Any change to ANY of the following components requires a version bump, migration note, full regression validation, and determinism re-proof:

- Canonical JSON serialization rules
- Hash computation (SHA256 inputs, concatenation order)
- RNG algorithm or seed derivation
- Bootstrap sampling logic (resampling strategy, N)
- Invariant formulas (HARD_FPR, fitness, entropy)
- CI verdict schema
- OTP version (requires determinism re-proof)

Version bump format: semantic versioning. Breaking changes increment MAJOR.

Migration note MUST be added to `config/ai_drift/CHANGELOG.md` before merge.

---

## 9. ABSOLUTE ENFORCEMENT

**This specification overrides:**

- Convenience
- Performance tuning (unless a formal exemption is proven and gated)
- Exploratory optimization
- Developer preference
- Deadline pressure

Quality invariants are superior to velocity.

P0 violations are not debt. They are blockers. They are resolved before any other work proceeds.

---

## 10. EVIDENCE BUNDLE RETENTION

**Retention rules** (whichever set is larger applies):

- Retain LAST 50 evidence runs regardless of age
- PLUS retain ALL runs from last 90 days

**Cleanup**:

- Daily cron at 02:00 UTC
- Archive to `artifacts/evidence_runs/archive/YYYY-MM/`
- Compressed with gzip
- Archive index maintained at `artifacts/evidence_runs/archive/INDEX.json`

**Archive structure**:

```
artifacts/evidence_runs/archive/
├── INDEX.json
├── 2026-01/
│   └── run_20260115_*.tar.gz
└── 2026-02/
    └── run_20260201_*.tar.gz
```

---

## 11. STOP AND ROLLBACK CRITERIA

### Stop Criteria (abandon current approach)

- Evidence computation exceeds 30 seconds for N=100 after targeted optimization
- Bootstrap non-deterministic after 3 independent fix attempts
- FPR gate produces > 50% PR failure rate in first week of operation
- SEADF integration produces measurable performance regression > 20%

### Rollback Criteria (revert deployed changes)

- Production FPR exceeds 10% post-deployment
- Evidence endpoint causes > 3 production incidents
- SEADF healing creates configuration oscillation (> 3 rollbacks per day)

### Rollback Procedure

1. Revert to previous passing `config/ai_drift/trinity_v*.exs` configuration version
2. Feature-flag disable evidence endpoint if it is the incident source
3. Preserve all evidence bundles for investigation
4. Document failure mode in `CHANGELOG.md`
5. **Gates remain enabled and blocking**. CI gates and invariants MUST remain enabled. Disabling gates is a P0 violation.

**Emergency Handling**: Emergencies require reverting code/config to a previous passing state. Gates are never disabled or bypassed.

---

## 12. IMPLEMENTATION SEQUENCE

| Session | Scope | Deliverable |
|---------|-------|-------------|
| S1 | Bootstrap Evaluator core | `bootstrap_evaluator.ex`, deterministic seeds, stability metrics, 3 mandatory tests |
| S2 | Evidence API endpoint | `/api/v1/drift/evidence`, bundle export to `artifacts/evidence_runs/` |
| S3 | Quality gates | `quality_gate.sh`, `check_invariants.py`, `verdict.json` with full P0 block |
| S4 | Config versioning | Trinity config versions, `CHANGELOG.md`, evidence change policy |
| S5 | SEADF Scanner | `FPRRegression`, `DriftThresholdCreep`, `DeterminismFailure` patterns |
| S6 | SEADF Guardian | Fitness function, healing ladder L1–L5 |
| S7 | Knowledge + Reporter | Knowledge Sync persistence, weekly audit reports |
| S8 | Integration tests | End-to-end: evidence → gates → SEADF → healing |

---

## 13. PROOF AND AUDIT ARTIFACTS

### Phase 1 Proof

```
artifacts/evidence_runs/*/metadata.json       # deterministic seeds + git commit
artifacts/evidence_runs/*/evidence.json       # stability metrics
test-results/evidence_determinism.xml         # determinism test passed
```

### Phase 2 Proof

```
artifacts/quality_gate_*/verdict.json         # gates passed with P0 values
config/ai_drift/trinity_v*.exs                # version-controlled configs
config/ai_drift/CHANGELOG.md                  # change history with run_ids
.gitlab-ci.yml                                # CI integration
```

### Phase 3 Proof

```
.claude/quality-dna/ai_drift/runs.json        # knowledge persistence
reports/ai_drift_weekly_*.md                  # generated reports
logs/seadf_healing_actions.log                # healing audit trail
.claude/quality-dna/ai_drift/fitness.json     # fitness score history
```

---

## 14. NEXT SESSION PROMPT — S1 BOOTSTRAP EVALUATOR

```
Working from docs/AI_DRIFT_EVIDENCE_INVARIANTS_SEADF_PLAN.md Section 3.

Produce technical specification for bootstrap_evaluator.ex ONLY.
Required content:
  - @moduledoc contract statement
  - All public function signatures with @spec
  - seed_i derivation: SHA256(baseline_hash || current_hash || config_hash || i) mod 2^32
  - bootstrap loop: N=100, with-replacement using :rand.uniform_s/2 with :exsss, local state only
  - stability_entropy: -Σ(p_i × ln(p_i)) / ln(4) with p_i == 0 → 0
  - stability_score: 1.0 - stability_entropy
  - expected_level: mode with tie-break critical > high > low > none
  - determinism_hash: SHA256(canonical_json(evidence_struct))
  - canonical_json: lexicographic keys, UTF-8, no whitespace, 9 decimal places with IEEE-754 half-to-even
Output: technical specification only. No implementation. Alpine style.
```

---

*Normative specification — 2026-02-18 — Supersedes all prior versions*
*No code modified. No runtime behavior changed. Pure governance document.*