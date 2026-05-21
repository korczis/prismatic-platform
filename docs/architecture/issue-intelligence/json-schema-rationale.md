# JSON Schema Rationale — Prismatic Issue Intelligence v1.0.0

**Version**: 1.0.0
**Date**: 2026-05-10
**Status**: STEP 2.B design — DESIGN ONLY
**Pair-document**: `priv/schemas/issue-intelligence.json` (draft-2020-12)
**Inputs**: `canonical-schema.md` §2-3 (Elixir struct), audit-2026-05-10.md, 5 user-resolved fork-points

---

## 🇨🇿 Manažerské shrnutí (CZ)

Tento dokument vysvětluje volby učiněné při návrhu **JSON Schema draft-2020-12** pro Prismatic Issue Intelligence. Schema je strojově čitelný protějšek Elixir struktury `PrismaticIssueIntel.Issue.t()` a slouží jako:

- **kontrakt mezi adaptéry** (GitLab / GitHub / Jira / Linear) — všichni musí emitovat validní JSON
- **pre-flight validace** v `mix issue_intel.create` před voláním externí API
- **NMND brána**: schopnost odmítnout vágní `unknowns` (TBD/N/A) na úrovni schématu
- **TEAM no-bypass kotva**: `additionalProperties: false` všude, žádné "skryté" obejití

Schema záměrně **nevynucuje sémantické vztahy**, které vyžadují kódovou inspekci platformy (např. „pillar SEAL je aplikovatelný IFF data_at_risk obsahuje PII"). Tyto kontroly žijí ve `PrismaticIssueIntel.Validator` v Elixiru — schema je první obranná linie, ne jediná.

---

## 1. Why JSON Schema draft-2020-12 (not draft-07 or draft-2019-09)

### 1.1 Decision

We use `https://json-schema.org/draft/2020-12/schema` as the meta-schema.

### 1.2 Rationale

| Draft | Year | Adopted? | Reason |
|-------|------|:--------:|--------|
| draft-04 | 2013 | NO | Pre-`$id`, lacks `$ref` URI resolution we need for sub-schemas |
| draft-07 | 2018 | NO | Most popular but lacks `unevaluatedProperties` and `$dynamicRef`; `if/then/else` was draft-07 addition but constraint composition is weaker |
| draft-2019-09 | 2019 | NO | Introduces `$defs` (renamed from `definitions`), `unevaluatedProperties`, but is a transition draft — fewer validators support it |
| **draft-2020-12** | 2020 | **YES** | Stable plateau spec, broad ecosystem support (Ajv, ExJsonSchema fork, JSON Schema Validator JS, jsonschema Python). Cleaner array-vs-tuple separation (`prefixItems` vs `items`), formalized `$dynamicRef`, retains `if/then/else`, `oneOf`, `allOf`, `not`. |

**Concrete features we depend on**:

- `$defs` for sub-schema modularization (`Confidence`, `BlastRadius`, etc.) mirroring our Elixir sub-modules 1:1
- `if/then/else` composition under `allOf` for severity-conditional requirements (e.g., P0/P1 require `linked_artifacts.minItems: 1`)
- `pattern` regex for `schema_version` (`^[0-9]+\.[0-9]+\.[0-9]+$`), `kg_node_id` (UUID), commit hashes
- `format: date-time` for `created_at` / `updated_at` (RFC 3339 / ISO 8601)
- `additionalProperties: false` enforced at every level
- `enum` for closed sets (severity, status, pillar, pattern primary/category) — mirrors Elixir atoms exactly

### 1.3 Validator support matrix

| Validator | Language | draft-2020-12 |
|-----------|----------|:-------------:|
| Ajv (≥8.x) | JS | ✅ |
| jsonschema (≥4.x) | Python | ✅ |
| ExJsonSchema fork (`json_xema`) | Elixir | partial — see §5 |
| Networknt JSON Schema Validator | Java | ✅ |
| python-fastjsonschema | Python | ✅ |

---

## 2. `additionalProperties: false` — NMND alignment

### 2.1 Decision

Every `type: "object"` schema (top-level + every `$def`) sets `"additionalProperties": false`.

### 2.2 Rationale

NMND (No Mercy, No Doubts) demands deterministic acceptance/rejection. **Permissive schemas (`additionalProperties: true` or unset) hide drift**: a field misspelled as `transitive_module_count` vs `transitive_modules_count` would silently pass and live as orphan data, polluting the KG.

Strict-by-default means:

- Any field not in our taxonomy is REJECTED at schema validation — no silent data loss
- Renaming a field is a major version bump (forces clients to migrate)
- Adapters cannot "extend" the issue body with provider-specific fluff at this layer

User-extensible metadata is explicitly relegated to `:custom_metadata` (planned Phase 3.E, NOT in v1.0.0). This is the **TEAM doctrine** in schema form: no quiet bypass, no hidden coupling.

### 2.3 Anti-pattern we're refusing

Permissive fallback schemas seen in some open issue-tracker integrations:

```json
{"additionalProperties": true}
```

→ allows tools to inject `_internalDebug`, `_legacy_v1`, etc. They become permanent technical debt. We refuse this.

---

## 3. Conditional sections via `if/then/else`

### 3.1 Approach

Per `canonical-schema.md` §5.3, sections are mandatory or conditional based on severity. We encode this with `allOf` of `if/then/else` clauses at the top level:

```json
{
  "allOf": [
    {
      "if":   {"properties": {"severity": {"enum": ["p0", "p1"]}}},
      "then": {"properties": {"linked_artifacts": {"minItems": 1}}}
    },
    {
      "if":   {"properties": {"severity": {"enum": ["p0", "p1", "p2"]}}},
      "then": {"required": ["recovery_playbook"]}
    }
  ]
}
```

### 3.2 Why `allOf` of pairs (not nested)

Each conditional rule is **independent**. `allOf` lets a validator report ALL failing rules in one pass (e.g., a P0 issue missing both `linked_artifacts` AND `recovery_playbook` produces 2 violations, not 1). Better diagnostics → better operator UX.

### 3.3 What we deliberately do NOT encode

JSON Schema can express "if severity is X then field Y is required". It **cannot** express:

- "pillar SEAL is applicable IFF `affected_modules` references files under `apps/prismatic_perimeter/`"
- "`data_at_risk` must be non-empty IFF any `pillars_applicable` includes `seal`"
- "`unknowns` items must each name a real module in the platform's KG"

These cross-field, cross-system semantic checks live in `PrismaticIssueIntel.Validator` (Elixir code). The JSON Schema is a **first-line gate**; the Validator is the actual NMND-enforced quality bar.

---

## 4. Schema versioning & evolution

### 4.1 `$id` URI structure

```
https://prismatic-platform.io/schemas/issue-intelligence/v1.0.0.json
```

The `v1.0.0` segment encodes the schema major+minor+patch in the URI itself. Validators that fetch by `$id` can cache per-version. Bumping to `v1.1.0` mints a new URI; legacy issues retain pin to `v1.0.0`.

### 4.2 Per-issue `schema_version` field

Per fork-point #1, **every issue carries its own `schema_version: "1.0.0"`**. This means:

- Mixed-version issue corpus is normal and expected
- Validator dispatches per version (`ValidateV1.run/1` vs `ValidateV2.run/1`)
- Renderer dispatches per version (`RendererV1.to_markdown/2` vs future `RendererV2`)
- No forced corpus migration on schema bumps — legacy issues remain valid against their version

### 4.3 Bump policy (mirrors `canonical-schema.md` §6.1)

| Change | Bump | Schema action |
|--------|:----:|---------------|
| Add `enum` value | minor | `1.0.0` → `1.1.0`, new `$id` |
| Add optional field | minor | New `$defs` entry, `required` unchanged |
| Tighten `pattern` | major | Rejects previously-valid data → breaking |
| Remove field | major | Migration tool required |
| Loosen pattern / make required → optional | minor (compat) | Existing data still valid |
| Rename field | major | New `$id`, migration adapter |

### 4.4 Schema diff & deprecation

`mix issue_intel.schema_diff --from v1.0.0 --to v1.1.0` (planned, Phase 3.D) emits a human-readable diff and machine-readable `breaking: true|false` flag for CI gates.

---

## 5. Validator integration plan

### 5.1 Elixir runtime

**Primary candidate**: `ex_json_schema` (`https://github.com/jonasschmidt/ex_json_schema`) — supports draft-04 / 06 / 07. **NOT sufficient** for 2020-12.

**Secondary candidate**: `json_xema` (`https://github.com/hrzndhrn/xema`) — native Elixir, supports drafts up to 2020-12 (verify at integration time).

**Fallback**: NIF binding to a Rust validator (`jsonschema-rs`) or Node bridge to Ajv. Avoid if at all possible (NIF crash risk, Node bridge latency).

### 5.2 Decision tree (STEP 3 implementation)

```
1. Does json_xema fully support draft-2020-12 in our use? → use it (preferred, pure Elixir)
2. If not: write thin wrapper around ex_json_schema + manual rules for 2020-12 features we use (if/then/else, $defs)
3. If validator integration becomes a yak shave: fall back to ex_json_schema with downgraded schema (loss: $dynamicRef, unevaluatedProperties — we don't use those features in v1.0.0, so downgrade is safe)
```

### 5.3 Validation pipeline

```
JSON payload
  → JSON Schema validation (this document)        ← strict, draft-2020-12, structural
  → PrismaticIssueIntel.Validator                 ← semantic, cross-field, KG-aware
  → mix check.doctrines integration               ← pillar applicability rules
  → KuzuDB persist                                ← canonical storage
```

JSON Schema rejects malformed structure; Validator rejects semantically-wrong-but-structurally-valid issues; doctrine integration verifies pillar compliance.

### 5.4 Dual-side validation

Both **producers** and **consumers** validate:

- Producer (`mix issue_intel.create`): validates BEFORE GitLab/GitHub API call → catches bugs locally
- Consumer (KG persist): validates BEFORE writing to KuzuDB → catches schema drift across producers

This is the **NCLB pillar** in action: no claim (issue body) propagates without backing validation.

---

## 6. Known limitations

The following constraints are **out of scope for JSON Schema** and live in Elixir Validator code:

1. **Cross-field consistency**: e.g., `pillars_applicable` containing `:seal` requires `blast_radius.data_at_risk` to be non-empty. Schema can't encode "pillar X presence implies field Y constraint".

2. **KG-aware checks**: `affected_modules[].module` must resolve to a real module in `mix git_trees` output. Schema has no graph access.

3. **Reference integrity**: `linked_artifacts[].id` of type `:adr` must point to a real ADR file. Schema can't filesystem-check.

4. **Temporal logic**: `updated_at >= created_at`. Possible via `formatMinimum`/`formatMaximum` extensions but not standard 2020-12.

5. **Severity-to-quality-score gating**: P0 needing total ≥ 90. Computed at validation time, not declared statically.

6. **Pattern primary/secondary mutual exclusivity**: e.g., `:doctrine_drift` should not appear in both `primary` and `secondary`. Possible via `not` + `contains` but readability suffers — pushed to Validator.

7. **NMND unknowns specificity**: schema rejects literal "TBD"/"N/A"/"none"/"unknown" via `not: {"pattern": ...}` but **cannot** detect "this is vague" semantically (e.g., "stuff might break"). Length floor + literal blocklist is best we can do at schema layer.

8. **CZE pillar bilingual headers**: schema validates that Markdown is well-formed AT RENDER TIME (Renderer responsibility), not at JSON layer. The struct holds data; the Markdown is derived.

These boundaries are explicit by design. JSON Schema = structural correctness. Validator = semantic correctness. Doctrine = compliance correctness. **Three layers, three concerns, no overlap.**

---

## 7. Testing the schema itself

`apps/prismatic_issue_intel/test/schema_conformance_test.exs` (Phase 3.D) will:

- Load `priv/schemas/issue-intelligence.json`
- Validate the gold-standard example from `2.F` artifacts → expect `:ok`
- Validate the rejected example → expect specific violations (positive and negative tests)
- Validate every `examples` entry inside each `$def` → expect `:ok` (smoke test)
- Round-trip: render `Issue.t()` → JSON → validate → expect `:ok`
- Property test (StreamData): generate random issues from the struct, ensure JSON Schema accepts them

This protects against schema-vs-struct drift across versions.

---

## 8. Cross-references

- **Canonical schema** (this is paired with): `docs/architecture/issue-intelligence/canonical-schema.md`
- **JSON Schema file**: `priv/schemas/issue-intelligence.json`
- **Audit context**: `../audit-2026-05-10.md` (STEP 1)
- **Validator spec** (forthcoming): `docs/architecture/issue-intelligence/validator-and-scoring.md` (STEP 2.C)
- **Examples** (forthcoming): `docs/architecture/issue-intelligence/examples/` (STEP 2.F)

---

*Schema rationale complete. STEP 2.C (validator + scoring) and STEP 2.F (examples) consume this document as input.*
