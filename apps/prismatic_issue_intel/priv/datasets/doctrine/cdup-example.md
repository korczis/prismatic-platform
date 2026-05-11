# Doctrine: CDUP — Component Duplication Prevention violation + remediation

> 🇨🇿 **Manažerské shrnutí**: Tři varianty stejné LiveView komponenty (`cases_list`, `cases_list_v2`, `cases_list_new`) představují porušení CDUP. Remediation: dedup, ponechat jednu canonical, smazat ostatní.

**Pillar**: CDUP (Component Duplication Prevention)
**Severity**: medium
**Status**: violation + remediation
**Policy**: `.aiad/policies/cdup-component-duplication-prevention.policy.md`

---

## Violation

```
apps/prismatic_dd/lib/prismatic_dd_web/components/cases_list.ex
apps/prismatic_dd/lib/prismatic_dd_web/components/cases_list_v2.ex
apps/prismatic_dd/lib/prismatic_dd_web/components/cases_list_new.ex
```

Three components rendering the same case list with slightly different
column orders, all called from different LiveViews.

## Evidence

* `mix component_dedup.scan` reports 3 components @ similarity > 0.85
* Pre-commit hook 49-cdup-component-duplication flags new component defs

## Remediation

1. Pick canonical: `cases_list.ex` (most callers)
2. Extract column-order variants as `assigns.columns` parameter
3. Migrate `cases_list_v2` callers + delete file
4. Migrate `cases_list_new` callers + delete file
5. Verify `mix component_dedup.scan` returns 0 duplicates

```elixir
# Canonical signature:
def cases_list(assigns) do
  # assigns.columns: [:id, :title, :status] (default) | [:title, :status, :id] (alt)
  ...
end
```

## Validation

```bash
mix component_dedup.scan
bash .githooks/pre-commit.d/49-cdup-component-duplication apps/prismatic_dd
mix test apps/prismatic_dd --only liveview
```

## Why this matters

Three near-duplicate components fragment maintenance: any bug fix needs
to be applied 3x, any new feature must consider 3 implementations.
CDUP pillar prevents the drift.

## Severity rationale

* **medium**: degrades maintainability, no immediate runtime impact
* **escalates to high** if components handle: PII rendering, security
  context display, or audit-log entries
