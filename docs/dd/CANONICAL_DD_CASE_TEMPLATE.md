# Canonical DD Case Template

**Schema version**: `1.0`
**Module**: `PrismaticDd.CanonicalCase`
**Created**: 2026-05-05
**Updated**: 2026-05-05

> 🇨🇿 **Souhrn**: Sjednocený union model pro DD případy. Reprezentuje superset všech polí ze statických `manifest.json` souborů a dynamického `PrismaticDd.Case` strukturu, bez ztráty dat. Vytváří se přes `from_struct/1` nebo `from_manifest/2`; validuje se přes `validate/1`.

---

## Top-level shape

```elixir
%{
  schema_version: "1.0",                     # always "1.0" for now
  source_format: :static_manifest |          # full manifest, real findings
                 :stub_manifest |            # status ∈ {research_only, stub, demo} OR all-empty findings
                 :dynamic_struct,            # built from PrismaticDd.Case

  case_id: String.t(),                       # matches the slug (cases/<slug>/)
  title: String.t(),                         # human-readable headline
  status: atom(),                            # see status section below
  subject: %{...},                           # see subject section below
  context: String.t(),                       # one-paragraph case description
  doctrine: String.t(),                      # default "AIAD-DD"
  language: String.t(),                      # default "cs-CZ"

  created_at: nil | String.t(),              # ISO date or datetime
  updated_at: nil | String.t(),              # ISO date or datetime

  # Optional / populated when present
  version: nil | String.t(),                 # e.g. "v4 (network expansion depth+4 + corrections)"
  verdict: nil | String.t(),                 # e.g. "GREEN_WITH_CONDITIONS"
  risk_level: atom(),                        # :unknown | :low | :medium | :high | :critical
  risk_score: nil | number(),                # 0.0–10.0 scale (case-specific)

  display: %{...},                           # see display section
  key_findings: %{...},                      # see findings section
  deliverables: map(),                       # arbitrary case-specific links
  tags: [String.t()],                        # case-level taxonomy (e.g. ["uhnw", "REDACTED", ...])

  # Specialized fields (only populated when source manifest provides them)
  steps: [map()],                            # ordered workflow checklist
  candidates_disambiguation: [map()],        # subject identification candidates
  key_corrections: [String.t()],             # merged from key_corrections_v2/v3/v4
  graph: nil | %{nodes: integer(), edges: integer()},
  tools_count: nil | integer(),

  # Forward-compatibility
  extras: map(),                             # any unknown manifest keys preserved verbatim
  migration_metadata: %{
    canonicalized_at: String.t(),            # ISO datetime
    schema_version: String.t(),              # "1.0"
    unsupported_legacy_fields: [String.t()], # keys the canonical model didn't consume
    source: atom()                           # mirrors source_format
  }
}
```

---

## subject

The subject describes the entity under investigation. Czech key names are normalized to English; original keys are preserved in `subject.extras`.

```elixir
%{
  name: String.t(),                          # mandatory, non-empty
  type: nil | :person | :organization | :cluster | :ma_target,
  ico: nil | String.t(),                     # Czech business ID (8 digits)
  dic: nil | String.t(),                     # Czech VAT ID
  address: nil | String.t(),                 # was: "sidlo"
  branch_office: nil | String.t(),           # was: "pobocka"
  established_date: nil | String.t(),        # was: "datum_vzniku" (YYYY-MM-DD)
  data_box_id: nil | String.t(),             # was: "datova_schranka"
  court_file: nil | String.t(),              # was: "spis_zn"
  contact: nil | map(),                      # was: "kontakt"
  founder: nil | map(),                      # was: "zakladatel"
  extras: map()                              # any subject keys not listed above
}
```

### Czech → English key map

Implemented at `apps/prismatic_dd/lib/prismatic_dd/canonical_case.ex` (see `@czech_subject_keys`):

| Czech key (manifest) | English key (canonical) |
|----------------------|-------------------------|
| `sidlo` | `address` |
| `kontakt` | `contact` |
| `zakladatel` | `founder` |
| `datum_vzniku` | `established_date` |
| `datova_schranka` | `data_box_id` |
| `pobocka` | `branch_office` |
| `spis_zn` | `court_file` |

Any subject key not in this map and not in `{name, type, ico, dic}` lands in `subject.extras` and is also listed under `migration_metadata.unsupported_legacy_fields`.

---

## status

Atom, normalized from string. Accepted values:

| Atom | When |
|------|------|
| `:draft` | Default for new dynamic structs |
| `:active` | Default if status absent in manifest (Kellner, REDACTED) |
| `:review` | In review |
| `:research_only` | Stub manifest, OSINT discovery only |
| `:ready_for_client_action` | DD complete, awaiting client (AK REDACTED) |
| `:closed` | Investigation closed |
| `:archived` | Permanently archived |
| `:stub` | Explicit stub |
| `:demo` | Demonstration case |

Unknown strings are passed through unchanged (string, not atom). `validate/1` requires status to be an atom.

---

## risk_level

Normalized from string variants:

| Manifest value | Canonical |
|----------------|-----------|
| `"LOW_TO_MEDIUM"` | `:low` (lower bound wins) |
| `"MEDIUM_TO_HIGH"` | `:medium` (lower bound wins) |
| `"LOW"`, `"MEDIUM"`, `"HIGH"`, `"CRITICAL"`, `"UNKNOWN"` | `:low`, `:medium`, `:high`, `:critical`, `:unknown` |
| `nil` (missing) | `:unknown` |

Letter grades (`A`-`E`) are NOT mapped to risk_level — they live in `display.risk_grade` (cosmetic, not load-bearing).

---

## display

Cosmetic block consumed by case detail UIs.

```elixir
%{
  headline: String.t(),
  tagline: String.t(),
  risk_grade: nil | String.t(),              # "A" | "B" | "C" | "D" | "E"
  color: nil | String.t(),                   # "emerald" | "amber" | "red" | ...
  entity_count: integer(),
  graph_depth: integer(),
  verification_status: nil | String.t(),
  dashboard_path: String.t()                 # always set, defaults to "index.html"
}
```

`validate/1` requires `display.dashboard_path` to be a string.

---

## key_findings

Always shaped as three lists. Empty lists are valid.

```elixir
%{
  positive: [String.t()],
  yellow_flags: [String.t()],
  red_flags_blocking: [String.t()]
}
```

If all three lists are empty AND status is in `{research_only, stub, demo}`, `source_format` flips to `:stub_manifest`.

---

## key_corrections

Some manifests version their corrections (`key_corrections_v2`, `***REMOVED***`). The canonical map merges all versions plus a base `key_corrections` (if present) into a single de-duplicated list. Source ordering is `base ++ v2 ++ v3 ++ v4`.

---

## migration_metadata

Provenance + forward-compatibility ledger.

```elixir
%{
  canonicalized_at: String.t(),               # when from_struct/from_manifest ran
  schema_version: String.t(),                 # always "1.0" right now
  unsupported_legacy_fields: [String.t()],    # keys preserved in `extras` but not consumed
  source: atom()                              # mirrors source_format
}
```

Future schema bumps (`"1.1"`, `"2.0"`) read this to plan migration. Today, every static manifest validates clean — no unsupported fields appear at the manifest top level (only inside `subject.extras` for the AK REDACTED founder/contact maps).

---

## Examples

### Stub manifest → canonical

Input (`cases/2026-03-07-REDACTED-background-investigation/manifest.json`):

```json
{
  "case_id": "2026-03-07-REDACTED-background-investigation",
  "title": "REDACTED — Background Investigation",
  "subject": { "name": "REDACTED — Background Investigation" },
  "status": "research_only",
  "key_findings": { "positive": [], "yellow_flags": [], "red_flags_blocking": [] },
  ...
}
```

Output (excerpt):

```elixir
%{
  schema_version: "1.0",
  source_format: :stub_manifest,
  case_id: "2026-03-07-REDACTED-background-investigation",
  status: :research_only,
  subject: %{name: "REDACTED — Background Investigation", type: nil, ...},
  ...
}
```

### Dynamic struct → canonical

```elixir
case_struct = PrismaticDd.Case.new("Acme Probe", entity_ids: ["e-1"])
canonical = PrismaticDd.CanonicalCase.from_struct(case_struct)
# canonical.source_format == :dynamic_struct
# canonical.display.entity_count == 1
# canonical.extras.entity_ids == ["e-1"]
```

---

## See also

- `docs/dd/CASE_INVENTORY.md` — what cases exist
- `docs/dd/canonical_dd_case.schema.json` — machine-readable JSON Schema
- `docs/dd/CASE_MIGRATION_REPORT.md` — per-case audit (which fields land in `extras`)
- `apps/prismatic_dd/lib/prismatic_dd/canonical_case.ex` — implementation
- `apps/prismatic_dd/test/prismatic_dd/canonical_case_test.exs` — 14 tests
