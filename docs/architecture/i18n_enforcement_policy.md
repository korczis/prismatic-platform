# i18n Enforcement Policy (I18N)

**Version**: 1.0.0 (Initial — 2026-05-03)
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: AUDIT-ONLY in Phase 1 (`mix prismatic.i18n.audit`); promotion to ADVISORY/BLOCKING per phases below.
**Status**: ACTIVE (AKTIVNÍ)
**Pillar alignment**: CZE #19 (Czech-Language Excellence), NMND, DOCS, OTEL

---

## 🇨🇿 Manažerské shrnutí

Tento dokument zakazuje ruční dispečink lokalizace (`defp foo(_, "cs")` style) napříč celou platformou Prismatic a vynucuje použití standardního Elixir tooling: **Gettext** pro řetězce a **ex_cldr** pro plurály/data/čísla (až bude potřeba). Důvod není kosmetický — ruční dispatch je triple-anti-pattern: rozbíjí překladatelský workflow (žádné `.po` extrakce → překladatelé musí číst kód), znemožňuje plural-form pravidla (čeština má 3 formy: 1, 2-4, 5+), a vyrábí silent drift mezi locale větvemi (jedna větev se aktualizuje, druhá zaostává).

Politika definuje jediné povolené API: `PrismaticWeb.Gettext` backend + `gettext/1` macro v moduluLich + LiveViews. Locale je nastaveno jednou per request přes `PrismaticWeb.Plugs.Locale` a `Gettext.put_locale/2` — žádné manuální předávání `locale` parametrů přes function heads. Překladatelé pak pracují přímo nad `apps/prismatic_web/priv/gettext/{cs,en}/LC_MESSAGES/*.po` souborem standardními gettext nástroji (POEdit, Weblate, Transifex).

Politika je v Phase 1 fázi pouze **AUDIT-ONLY** — Mix task `mix prismatic.i18n.audit` spočítá a vypíše porušení, ale nezablokuje commit. Promoce na ADVISORY (`mix check.precommit` + `mix check.ci` advisory line) přijde v Phase 2 po dokončení migrace top-3 anti-pattern hot spotů (CER dashboard `risk_level_label/2` + `source_label/2`, modulový `@translations` map). Phase 3 BLOCKING pre-commit hook se aktivuje, když celkový violation count klesne pod ~50.

Aktuální stav: Gettext backend `PrismaticWeb.Gettext` existuje a je aktivně používaný v core_components / footer / layouts. Czech `.po` má správný plural-forms header (3-form rule). Známé anti-pattern hot spoty inventarizované v audit raportu (jeden CER dashboard má 26+ clauses ručního dispečinku).

---

## English specification

### 1. What counts as i18n

Any user-facing string whose value differs by locale. Examples:

- Risk-level labels in dashboards (`"Minimal"` vs `"Minimální"`)
- Verdict text in recommendation summaries
- Form labels, button text, validation errors, empty-state messages
- HEEx template strings (anything that renders to the user)

**NOT i18n** (ignore):

- Source-code identifiers (function names, atoms, module names)
- Test fixtures (Czech in `_test.exs` is OK — exempt)
- Czech proper nouns in data files (entity names, source slugs in `.json`/`.csv`)
- Code comments (developer-facing, not user-facing)

### 2. Allowed mechanisms

| Mechanism | When | Example |
|---|---|---|
| `gettext/1` macro | Single non-pluralized strings | `gettext("Minimal")` |
| `dgettext/2` | Domain-scoped strings | `dgettext("errors", "not found")` |
| `ngettext/3` | Plural forms | `ngettext("1 item", "%{count} items", count)` |
| `dngettext/4` | Plural in domain | `dngettext("errors", "1 error", "%{count} errors", n)` |
| `Gettext.put_locale/2` | Set locale once per request/process | called by `PrismaticWeb.Plugs.Locale` |
| `ex_cldr` (future) | Number / date / currency formatting, plural forms beyond Gettext | not yet a dependency |

### 3. Forbidden patterns

| # | Anti-pattern | Example | Severity |
|---|---|---|---|
| 1 | Function-head locale dispatch (string) | `defp foo(_, "cs")` | HIGH |
| 2 | Function-head locale dispatch (atom) | `defp foo(_, :cs)` | HIGH |
| 3 | Inline locale ternary | `if @locale == "cs", do: "X", else: "Y"` | MEDIUM |
| 4 | Module-scope translations map | `@translations %{"cs" => %{...}}` | MEDIUM |
| 5 | Hardcoded Czech in `.ex` / `.heex` | string with `[ČĎĚŇŘŠŤŮŽáčďéěíňóřšťúůýž]` outside `.po` | LOW |
| 6 | Bypass marker (audit log only) | `# I18N:HARDCODED_OK <reason>` | INFO |

### 4. What MAY remain local

- `.po` files themselves (those ARE the canonical source).
- Source-code identifiers — Czech atom names like `:czech_legal_proceed` are fine.
- Test fixtures with Czech strings.
- CzechLegal data files (`.json`, `.csv`, `.md`, `.yaml`) — domain data, not UI.
- Code comments / docstrings — developer-facing.
- Module attributes that are NOT user-facing (`@title`, `@description` for OTP supervisor metadata, etc.).

### 5. Compliance markers

Three line-level markers (audited but not blocked):

```elixir
# I18N:HARDCODED_OK <reason — owner — date>
defp internal_logger_message, do: "Něco se pokazilo"
# Reason: log message for ops Czech team, never rendered to UI.

# I18N:LEGACY_DISPATCH <ticket — sunset deadline>
defp legacy_label(:foo, "cs"), do: "Foo cz"
# Reason: pending migration in #PRX-123, target sunset 2026-06-30.

# I18N:EXEMPT_FILE <reason>  (line 1-3 of file)
# Reason: pure data-translation table for OSINT source slugs.
defmodule MyApp.SourceCatalog do
  ...
```

Markers are scanned by `mix prismatic.i18n.audit` and reported as `bypassed_count` separately from `violation_count`. They do NOT bypass the underlying problem — they make it auditable and trackable to a deadline.

### 6. Auto-exempted paths

The audit task automatically skips:

- `**/test/**` (test fixtures and mocks)
- `**/.aiad/**` (governance docs)
- `**/docs/**` (documentation)
- `**/priv/gettext/**` (.po files ARE the canonical source)
- `**/_build/**` (compiled artifacts)
- `**/deps/**` (third-party)
- `**/garden/**` (legacy reference repos)
- `**/prismatic_context_package/**` (snapshot artifacts)
- `**/sites/promo/**` (Hugo content, not Elixir)
- `**/notebooks/**` (Livebook fixtures)
- Files containing `@moduledoc false` for internal modules
- Files with `# I18N:EXEMPT_FILE <reason>` on lines 1-3

### 7. LiveView calling rules

LiveView modules SHOULD:

- Set locale ONCE in `mount/3` via `Gettext.put_locale(PrismaticWeb.Gettext, locale)`.
- Use `gettext("...")` macros directly in HEEx templates.
- Resolve locale via `PrismaticWeb.Locale.resolve_from_session/1` or `resolve_from_conn/1`.

LiveView modules MUST NOT:

- Define `defp some_label(_, locale)` patterns dispatching on locale.
- Use `if @locale == "cs"` inline conditionals on user-facing strings.
- Maintain module-scope `@translations` keyed by locale.

Allowed UI projection examples:

```elixir
# OK — purely cosmetic mapping of pre-decided atom to CSS class
defp risk_level_color(:minimal), do: "text-green-400"

# OK — Gettext-based localized label, locale set once per process
defp risk_level_label(:minimal), do: gettext("Minimal")
defp risk_level_label(:critical), do: gettext("Critical")
```

Forbidden:

```elixir
# FORBIDDEN — manual locale dispatch
defp risk_level_label(:minimal, "cs"), do: "Minimální"
defp risk_level_label(:minimal, _), do: "Minimal"

# FORBIDDEN — inline locale ternary
{if @locale == "cs", do: "Zavřít", else: "Close"}
```

---

## Integration

### Phase 1 (current — 2026-05-03)

```bash
# Audit-only — counts violations, exits 0
mix prismatic.i18n.audit

# JSON output
mix prismatic.i18n.audit --json

# Group by app
mix prismatic.i18n.audit --group=app

# Scope to one app
mix prismatic.i18n.audit --path=apps/prismatic_web
```

### Phase 2 (target ~2026-06)

- Add `validate-i18n-audit.sh` advisory line to `mix check.precommit` and `mix check.ci` (`|| true` non-blocking).
- Lock baseline at `.aiad/baselines/i18n-audit-violations.count`.
- Provide `mix gettext.extract && mix gettext.merge cs en` workflow doc for translators.

### Phase 3 (target ~2026-07)

- Promote ratchet to monotonic-decrease enforcement.
- Pre-commit hook `.githooks/pre-commit.d/46-i18n-enforcement` (BLOCKING for newly introduced violations).
- CI gate via `mix check.doctrines`.

---

## Migration tooling

For files with existing manual locale dispatch, use `mix prismatic.i18n.migration_helper`
to auto-generate the Gettext refactor patch. The task is read-only — it analyzes the
source file and emits the suggested Elixir clauses + cs.po entries to stdout.

```bash
# Analyze a file, print full migration patch (Elixir + .po)
mix prismatic.i18n.migration_helper apps/path/to/some_live.ex

# Just the .po entries (for direct append to cs.po)
mix prismatic.i18n.migration_helper <path> --po-only

# Just the Elixir clauses (for direct paste into the source)
mix prismatic.i18n.migration_helper <path> --clauses-only

# JSON output (CI / dashboards / tool integration)
mix prismatic.i18n.migration_helper <path> --json
```

Detected patterns:

- `@translations %{"cs" => %{atom_key: "..."}, "en" => %{atom_key: "..."}}` module attribute
- `defp some_label(:atom_key, "cs"), do: "..."` function-head locale dispatch

The task emits:

- N `defp gettext_for_key(:atom_key), do: gettext("English text")` clauses ready to paste
- N matching `msgid "English" / msgstr "Czech"` entries ready to append to cs.po

Apply the suggestions yourself via `Edit` tool, then run `mix gettext.extract && mix
gettext.merge priv/gettext --locale cs` to keep .po and .pot in sync.

---

## Translator workflow

When a developer adds a new `gettext("New string")` call:

```bash
# Extract new strings to .pot template
mix gettext.extract

# Merge into Czech locale (creates "fuzzy" or empty msgstr entries)
mix gettext.merge apps/prismatic_web/priv/gettext --locale cs

# Translator edits the .po file with POEdit / Weblate / etc., filling in:
# msgid "New string"
# msgstr "Nový řetězec"

# Recompile so new translations take effect
mix compile --force
```

The `.po` files are committed to the repo and versioned alongside the code.

---

## Glossary

- **Gettext**: Standard Erlang/Elixir i18n library. Backend module wraps `use Gettext.Backend, otp_app: :app`.
- **`.po` file**: Translator-facing locale-specific translation file at `priv/gettext/<locale>/LC_MESSAGES/<domain>.po`.
- **`.pot` file**: Translator-neutral template at `priv/gettext/<domain>.pot` (extracted from source).
- **Domain**: Logical grouping of strings (default `"default"`, errors live in `"errors"`).
- **Locale resolution**: Process by which a request's locale is determined — handled by `PrismaticWeb.Plugs.Locale`.
- **Marker**: Inline comment `# I18N:<KIND>_OK` documenting an exemption with reason and owner.

## Related

- `docs/architecture/decision_pipeline_enforcement_policy.md` (sister policy with same 3-phase model)
- `apps/prismatic_web/lib/prismatic_web/gettext.ex` (canonical backend module)
- `apps/prismatic_web/lib/prismatic_web/locale.ex` (resolver)
- `apps/prismatic_web/lib/prismatic_web/plugs/locale.ex` (Plug setting `Gettext.put_locale/2`)
- `apps/prismatic_web/priv/gettext/cs/LC_MESSAGES/default.po` (Czech translations)
- `apps/prismatic_core/lib/mix/tasks/prismatic.i18n.audit.ex` (audit task)
- `apps/prismatic_core/lib/mix/tasks/prismatic.i18n.migration_helper.ex` (migration helper task)
- `scripts/validate-i18n-audit.sh` (ratchet validator)
- `.aiad/baselines/i18n-audit-violations.count` (locked violation baseline)
