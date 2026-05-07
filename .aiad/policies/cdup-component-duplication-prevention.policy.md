---
name: CDUP — Component Duplication Prevention
pillar: CDUP
authority: P1 (BLOCKING — pre-commit)
scope: apps/prismatic_web/lib/prismatic_web/{live,components}/**/*.ex
created: 2026-05-05
last_updated: 2026-05-05
related_pillars: [HYGIENE, RDME]
related_policies:
  - .aiad/policies/burl-base-url-hygiene.policy.md
enforcement:
  - shared-module: apps/prismatic_web/lib/prismatic_web/components/case_badges.ex
  - pre-commit: .githooks/pre-commit.d/48-cdup-component-duplication (BLOCKING)
  - regression-test: apps/prismatic_web/test/prismatic_web/components/case_badges_test.exs
---

# CDUP — Component Duplication Prevention

> 🇨🇿 **Manažerské shrnutí**: Stejné UI helpery (status_badge_class/1,
> priority_badge_class/1, risk_color/1) byly před konsolidací definovány
> doslovně byte-identicky ve 3+ LiveViews + 4+ variantách napříč Phoenix
> aplikací. Každá nová varianta drift-uje barevné konvence a vede k
> nekonzistenci. CDUP zakazuje znovu-definovat tyto funkce mimo sdílený
> modul `PrismaticWeb.Components.CaseBadges`.

## Proclaimed Claim

> Five UI-helper function names are RESERVED for the canonical shared
> module `PrismaticWeb.Components.CaseBadges`. Defining them as `defp`
> (or `def`) elsewhere under `apps/prismatic_web/lib/prismatic_web/{live,components}/**`
> is FORBIDDEN. New states must be added by extending the canonical
> module, not by forking it.

## Reserved function names

| Function | Owner module | Inputs |
|----------|--------------|--------|
| `status_badge_class/1` | `PrismaticWeb.Components.CaseBadges` | atom (`:active`, `:completed`, etc.) or string variant |
| `priority_badge_class/1` | `PrismaticWeb.Components.CaseBadges` | atom (`:low`, `:normal`, `:high`, `:urgent`, `:critical`) |
| `status_class/1` | `PrismaticWeb.Components.CaseBadges` | (alias for `status_badge_class/1`) |
| `risk_color/1` | `PrismaticWeb.Components.CaseBadges` | atom risk level |
| `risk_level_color/1` | `PrismaticWeb.Components.CaseBadges` | atom risk level |
| `risk_badge_class/1` | `PrismaticWeb.Components.CaseBadges` | atom or letter grade ("A"-"E") |

## Why this matters

Pre-consolidation drift catalogued 2026-05-04:
- `defp status_badge_class/1` redefined byte-identically in 3 files
  (`live/investigation/cases_live.ex`, `live/investigation/case_detail_live.ex`,
  `live/eliminator_live.ex` — eliminator uses string variant)
- `defp status_class/1` separately at `live/cases/unified_cases_live.ex` +
  `components/orchestrator_components.ex` with diverging values
- `defp risk_color/1` and `defp risk_level_color/1` 2 more variants in
  `live/cer/cer_dashboard_live.ex` + `live/cer/cer_results_live.ex`
- Total: 6 distinct color conventions for the same conceptual badge.

When QA reports "the in-progress badge is yellow on /cases but orange on
/investigations/cases", the bug is structural — fixing both sites
requires editing 3 files. CDUP makes the inconsistency unmergeable.

## Banned patterns (regex — canonical, cited by hook)

The pre-commit hook fails on any of these patterns inside files matching
`apps/prismatic_web/lib/prismatic_web/{live,components}/**/*.ex` UNLESS the
file path is the canonical module itself:

| # | Pattern | Example violation |
|---|---------|-------------------|
| 1 | `^\s*defp?\s+status_badge_class\s*\(` | `defp status_badge_class(:active), do: ...` |
| 2 | `^\s*defp?\s+priority_badge_class\s*\(` | `defp priority_badge_class(:high), do: ...` |
| 3 | `^\s*defp?\s+status_class\s*\(` | (alias variant) |
| 4 | `^\s*defp?\s+risk_color\s*\(` | (legacy CER variant) |
| 5 | `^\s*defp?\s+risk_level_color\s*\(` | (legacy CER variant) |
| 6 | `^\s*defp?\s+risk_badge_class\s*\(` | |

**Whitelisted file** (the only legal home):
`apps/prismatic_web/lib/prismatic_web/components/case_badges.ex`

## Allowed patterns

```elixir
# Top of LiveView
import PrismaticWeb.Components.CaseBadges,
  only: [status_badge_class: 1, priority_badge_class: 1]

# In template
<span class={status_badge_class(@case.status)}>{@case.status}</span>

# Or with HEEx component
<.status_badge value={@case.status} />
```

## Whitelist annotation

For genuinely-different domain semantics that cannot reuse the canonical
function (e.g. system-health badge with completely different states):

- Add `# CDUP_OK: <reason ≥10 chars explaining domain difference>` on the
  same line as the offending `defp` declaration, **OR** on the
  immediately preceding line. Both placements are accepted because
  `mix format` rewrites trailing `# comment` annotations onto a dedicated
  line above the `defp` — without dual placement, the `mix format` and
  CDUP doctrines would conflict and one or the other would have to be
  bypassed on every formatted file.
- Reason MUST NOT contain `TODO`, `FIXME`, `TBD`, `LATER`
- Hook accepts the line; doctrine review may still question the choice

Existing legitimate exceptions (already CDUP_OK):
- `system_status_component.ex` — `:healthy/:degraded/:warning/:offline`
  is system-monitoring vocabulary, not case-lifecycle
- `orchestrator_components.ex` — adds `:paused`, `:cancelled`, `:critical`
  for pipeline orchestration (multi-state machine)
- `eliminator_live.ex` — string-keyed `"running"/"completed"/"failed"/
  "timeout"` for legacy run-tracker

These can be progressively migrated to the canonical module by adding
their states to the union, but doing so is OUT OF SCOPE for CDUP enforcement.

## Enforcement

### 1. Pre-commit hook (BLOCKING)

`.githooks/pre-commit.d/48-cdup-component-duplication` greps STAGED files
for the banned patterns. Fails commit on any unannotated violation.

### 2. Regression test

`apps/prismatic_web/test/prismatic_web/components/case_badges_test.exs`
covers all recognized states + fallback + cross-representation
equivalence. Runs in `mix test`.

### 3. Code review

PRs touching badge-class functions MUST justify the choice in the commit
message body if extending the canonical module (new state vocabulary) or
mark `CDUP_OK` with reason if domain-specific.

## Migration path (tracked separately)

Future Tier B work may migrate the 3 currently-CDUP_OK exceptions to the
canonical module:

1. Add `:healthy`, `:degraded`, `:warning`, `:offline` to status_badge_class/1
2. Add `:paused`, `:cancelled` to priority_badge_class/1 (or new
   pipeline_status_badge_class/1)
3. Coalesce eliminator_live string variants into the existing string
   clauses (already covered for "running", "completed", "failed", "timeout")

Once done, the CDUP_OK whitelist can be eliminated entirely and the hook
becomes absolute.

## See Also

- Source-of-truth module: `apps/prismatic_web/lib/prismatic_web/components/case_badges.ex`
- Sibling pillar: `.aiad/policies/burl-base-url-hygiene.policy.md` (BURL —
  same enforcement architecture, different scope)
- Pre-commit dispatcher: `.githooks/pre-commit` (Layer 6 = CDUP)
