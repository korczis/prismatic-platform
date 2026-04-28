# CZE Czech-Language Excellence Policy

**Full Name**: Czech-Language Excellence — Native-First Governance
**Acronym**: CZE
**Authority Level**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: ADVISORY (Level 2 MODERATE) — Pre-commit non-blocking + CI advisory
**Version**: 1.0.0
**Created**: 2026-04-28
**Author**: Tomáš Korčák (korczis)
**Motto**: *"Mateřský jazyk pro lidi, anglický pro stroje"* — Czech for humans, English for machines

---

## Doctrine Statement (česky)

**Veškerá lidsky-čitelná governance dokumentace v Prismatic Platform MUSÍ být napsaná česky (cs-CZ) jako prvořadý jazyk; anglická technická tělová část je povolena pro interoperabilitu. Identifikátory v kódu, idiomy Elixir/Phoenix a programové konstrukty MUSÍ vždy zůstat v angličtině.**

CZE je 19. doktrínní pilíř: **3NL+NMND+NWB+FLLM+M5M+NCLB+TACH+ZERO+PERF+SEAL+DEPS+DOCS+OTEL+GITL+KNOW+RDME+NLLB+HYGIENE+CZE**

## Doctrine Statement (English mirror)

**All human-readable governance documentation in Prismatic Platform MUST be primarily Czech (cs-CZ); bilingual headers and English technical body are permitted for interoperability. Code identifiers, Elixir/Phoenix idioms, and programmatic constructs MUST always remain English.**

---

## Hard Invariants (NIKDY NEPORUŠITELNÉ)

Toto MUSÍ vždy zůstat **anglicky** — bez výjimky:

1. **Code identifiers** — názvy modulů, funkcí, atomů, proměnných, struktur, behavior callbacks
2. **Elixir/Phoenix idioms** — `defmodule`, `use`, `import`, `alias`, `require`, `@spec`, `@moduledoc`, `@doc`, `iex>`
3. **Mix tasks** — `mix.something.something` schémata
4. **Package names** — hex.pm package names, `mix.exs` dependencies
5. **Log severity tokens** — `Logger.info/warn/error`, `:info`, `:warning`, `:error`
6. **Configuration keys** — `config :app, :key, ...` keys
7. **Conventional commit prefixes** — `feat:`, `fix:`, `docs:`, `chore:`, `test:`, `refactor:`, `perf:`, `build:`, `ci:`, `style:`, `revert:`
8. **Markdown code fences** — kód uvnitř ` ``` ` zůstává v originálním jazyce zdroje
9. **URL/path patterns** — žádný překlad cest, URL, file paths
10. **HTML/Tailwind classes** — Flowbite tokens, CSS class names
11. **Markdown link syntax** — `[text](url)` může mít CZ text ale URL je technické

---

## Scope Tiers

CZE má 3 úrovně přísnosti. Aktuálně platí **Level 2 MODERATE**.

### Level 1 — MINIMAL (baseline)

**Scope**: AI conversational responses, end-of-turn summaries, status updates, briefy, debriefy, session reports.

**Files modified**: 0 (jen runtime AI behavior).

**Enforcement**: Žádný hook. AI agenti dostanou v system promptu instrukci `default human-facing language: Czech`.

### Level 2 — MODERATE ⭐ (aktuální)

**Scope**: Level 1 + governance docs:
- `CLAUDE.md`, `AGENTS.md`, `README.md` (root) — bilingual header CZ + EN technical body
- `.aiad/policies/*.policy.md` — Doctrine Statement bilingual; Core Principles CZ headlines
- `.claude/modules/core/*.md` — Rationale CZ, technical EN
- `.claude/modules/domains/*.md` — Section headers CZ, body bilingual
- `sites/promo/**/*.md` — marketing CZ-first
- README.md per umbrella app — title + purpose CZ; technical EN
- Commit messages: `docs:`/`chore:`/`session:` → CZ preferred; `feat:`/`fix:` → EN technical (mirror standard convention)

**Enforcement**:
- Pre-commit hook **advisory** (varuje, neblokuje)
- CI integration: `mix doctrine.validate --pillar cze --report` (info-only, exit 0)
- Whitelist tokenů: `TODO|FIXME|WARNING|NOTE|HACK|BUG|XXX|DEPRECATED|@moduledoc|@doc|@spec|defmodule|conventional commit prefixes|markdown code fences|URLs|backticks|HTML/Tailwind classes`
- Opt-out: `<!-- cze-skip -->` magic comment v hlavičce souboru

### Level 3 — AGGRESSIVE (budoucí, opt-in)

**Scope**: Level 2 + ALL `.md` v repo + Czech comments v `lib/` + ALL commit messages CZ + all `.claude/agents/*.md` translated.

**Enforcement**: Level 2 + pre-commit BLOCKING + GITL CZ commit format alternative.

> ⚠️ Level 3 se aktivuje jen na explicitní pokyn uživatele. Default je Level 2.

---

## Detection Algorithm (Pseudocode)

```python
def is_czech_compliant(file_path: str) -> tuple[bool, float, str]:
    text = read_file(file_path)

    # Skip if opted out
    if "<!-- cze-skip -->" in text[:500]:
        return (True, 1.0, "opted-out")

    # Strip non-prose tokens
    prose = strip_code_fences(text)
    prose = strip_inline_backticks(prose)
    prose = strip_urls_and_paths(prose)
    prose = strip_html_tags(prose)
    prose = strip_markdown_links(prose)  # keep link text, drop URL
    prose = strip_whitelist_tokens(prose, WHITELIST)

    total_words = count_words(prose)
    if total_words < 50:
        return (True, 1.0, "too-short")

    # Czech indicators
    cz_diacritic_chars = count_chars(prose, "áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ")
    cz_stop_words = count_words(prose, ["a", "na", "se", "že", "je",
                                         "být", "který", "pro", "do", "od",
                                         "při", "však", "tedy", "nebo", "ale", "aby"])

    # Score: weighted blend of diacritics + stop words / total words
    score = (cz_diacritic_chars + cz_stop_words * 2) / total_words

    # Threshold: < 0.05 = EN-dominant, advisory warning
    return (score >= 0.05, score, "ok" if score >= 0.05 else "en-dominant")
```

---

## Whitelist Paths (excluded from CZE check)

These paths NEVER trigger CZE advisory (technical/code/3rd-party):

```
^lib/.*\.exs?$              # Elixir source
^test/.*\.exs?$             # Elixir tests
^config/.*\.exs?$           # Elixir config
^assets/.*$                 # JS/CSS frontend
^priv/static/.*$            # Static assets
^deps/.*$                   # Dependencies
^_build/.*$                 # Build artifacts
^node_modules/.*$           # JS deps
^\.git/.*$                  # Git internals
^\.elixir_ls/.*$            # IDE state
^.*\.lock$                  # Lock files
^.*\.md\.bak$               # Backup files
```

---

## Whitelist Files (also excluded)

- `mix.exs` (technical config)
- `package.json`, `yarn.lock`, `package-lock.json`
- `Dockerfile`, `docker-compose.yml`
- `.gitignore`, `.gitattributes`
- `LICENSE`, `LICENSE.md` (legal text often EN-canonical)

---

## Path Globs Subject to CZE Advisory

CZE advisory **runs** on these paths (Level 2):

```
^CLAUDE\.md$
^AGENTS\.md$
^README\.md$
^AGENT_REGISTRY\.md$
^\.aiad/policies/.*\.policy\.md$
^\.aiad/policies/.*\.doctrine\.md$
^\.claude/modules/core/.*\.md$
^\.claude/modules/domains/.*\.md$
^\.claude/modules/reference/protocols/.*\.md$
^sites/promo/.*\.md$
^apps/[^/]+/README\.md$    # Per-app READMEs
```

---

## Hook Implementation

### Pre-commit hook script

Cesta: `.githooks/cze-language-check.sh`

```bash
#!/usr/bin/env bash
# CZE pillar #19 — Czech Language Excellence (Level 2 advisory)
# Returns 0 always (advisory). Sets warnings to stderr.
set -euo pipefail

WHITELIST_PATHS='^(CLAUDE\.md|AGENTS\.md|README\.md|AGENT_REGISTRY\.md|\.aiad/policies/.*\.md|\.claude/modules/core/.*\.md|\.claude/modules/domains/.*\.md|\.claude/modules/reference/protocols/.*\.md|sites/promo/.*\.md|apps/[^/]+/README\.md)$'

STAGED=$(git diff --cached --name-only --diff-filter=ACM | grep -E "$WHITELIST_PATHS" || true)
[ -z "$STAGED" ] && exit 0

advisory_count=0
for f in $STAGED; do
    [ -f "$f" ] || continue
    head -3 "$f" | grep -q '<!-- cze-skip -->' && continue

    # Strip code fences, backticks, URLs
    prose=$(awk '
        /^```/ { skip = !skip; next }
        !skip { print }
    ' "$f" | sed -E '
        s/`[^`]*`//g
        s|https?://[^[:space:])"]+||g
        s|`[^`]+`||g
    ')

    total=$(echo "$prose" | wc -w | tr -d ' ')
    [ "$total" -lt 50 ] && continue

    cz_diacritic=$(echo "$prose" | grep -oE '[áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ]' | wc -l | tr -d ' ')
    cz_stops=$(echo "$prose" | grep -oiwE '\b(a|na|se|že|je|být|který|pro|do|od|při|však|tedy|nebo|ale|aby)\b' | wc -l | tr -d ' ')

    score=$(awk -v c="$cz_diacritic" -v s="$cz_stops" -v t="$total" 'BEGIN{print (c+s*2)/t}')
    is_low=$(awk -v r="$score" 'BEGIN{exit !(r<0.05)}' && echo "yes" || echo "no")

    if [ "$is_low" = "yes" ]; then
        echo "[CZE advisory] $f appears EN-dominant (score=$score < 0.05)" >&2
        echo "                Add '<!-- cze-skip -->' to opt out, or translate headlines/rationale to Czech." >&2
        advisory_count=$((advisory_count + 1))
    fi
done

if [ "$advisory_count" -gt 0 ]; then
    echo "" >&2
    echo "[CZE] $advisory_count file(s) flagged as EN-dominant. Advisory only — commit pokračuje." >&2
fi

exit 0
```

### CI integration

V `lib/mix/tasks/doctrine.validate.ex` (nebo equivalent):

```elixir
# Add to @doctrine_pillars list:
{"CZE", "Czech-Language Excellence (governance docs)"}

# Add validate_cze/1 function calling cze-language-check.sh equivalent
# in pure Elixir or via System.cmd("bash", [".githooks/cze-language-check.sh"])
```

---

## Opt-Out Mechanism

### Per-file opt-out

Vložit do prvních 3 řádků souboru:

```markdown
<!-- cze-skip -->
```

Použij když:
- Soubor je technicky-only (např. CHANGELOG.md s commit hashes a EN tickety)
- Soubor je generated (z templating skriptu)
- Soubor je vendored (3rd-party originál)

### Per-section opt-out

Není podporováno v Level 2. (Eskalace na Level 3 později.)

---

## AGENTS.md Insert (LLM Agent Instructions)

Všichni agenti dostanou v system prompt:

```
## Language Doctrine (CZE pillar #19)
**Default human-facing language**: Czech (cs-CZ).
- Conversational replies, summaries, status updates, end-of-turn reports → Czech.
- Code, identifiers, log messages, Elixir idioms → English (always).
- When user writes English, mirror English.
- Bilingual governance docs: CZ headline/rationale, EN technical body.
- Override: user-supplied language directive in turn always wins.
```

---

## Commit Message Conventions

| Prefix | Language | Example |
|--------|----------|---------|
| `feat:` | EN technical | `feat(auth): add JWT token refresh` |
| `fix:` | EN technical | `fix(parser): handle empty input` |
| `refactor:` | EN technical | `refactor(api): extract validator` |
| `perf:` | EN technical | `perf(db): add index on users.email` |
| `build:` | EN technical | `build(deps): bump phoenix to 1.7.10` |
| `ci:` | EN technical | `ci: enable parallel test runner` |
| `style:` | EN technical | `style: format with mix format` |
| `test:` | EN technical | `test(auth): cover token expiry edge cases` |
| `docs:` | **CZ preferred** | `docs(playbook): aktualizovat REDACTED Q&A` |
| `chore:` | **CZ preferred** | `chore: smazat zbytky po Pass-11` |
| `session:` | **CZ preferred** | `session: pass-12 konsolidace + production drive` |
| `revert:` | EN technical | `revert: feat(auth) due to regression` |

---

## Examples

### ✅ Good (Level 2 compliant)

```markdown
# DD REDACTED → REDACTED — Hlavní index

Centrální navigace pro DD pracovní prostor. Tento dokument odkazuje na všechny klíčové memory + interaktivní dashboardy.

## Transakce

| Pole | Hodnota |
|------|---------|
| Cíl | Nový Zeleneč a.s. (IČO 27825981) |
| Aktivum | 42 ha orné půdy |

## Technical commands

Run `mix prismatic.stats.validate` to refresh statistics.
```

CZ headline + CZ table content + EN technical commands → ✅ MIXED-OK.

### ❌ Bad (Level 2 advisory triggered)

```markdown
# Master Index for DD REDACTED

This document is the central navigation hub for the DD workspace.

## Transaction

| Field | Value |
|-------|-------|
| Target | Nový Zeleneč a.s. |
| Asset | 42 ha arable land |

## Technical commands

Run `mix prismatic.stats.validate` to refresh.
```

ALL EN prose, žádný CZ → CZE advisory triggers. Add `<!-- cze-skip -->` if intentional.

---

## Migration Path Level 2 → Level 3

Postupný refactor (per-tree, never big-bang):

1. Q3 2026: 80 % governance docs CZE-compliant
2. Q4 2026: 95 % governance docs CZE-compliant + Level 3 trial on `sites/promo/`
3. Q1 2027: Level 3 on `.aiad/policies/` (blocking)
4. Q2 2027: Level 3 on `.claude/modules/` (blocking)
5. Per-file: Czech comments in `lib/` only when business logic is CZ-business-specific (DD memos, OSINT adapters for CZ sources). Generic infrastructure stays EN.

---

## Cross-References

- **CLAUDE.md** — pillar block insertion point: po HYGIENE pillaru
- **AGENTS.md** — Language Doctrine header
- **.aiad/registries/doctrine-enforcement.json** — pillar registration
- **.githooks/cze-language-check.sh** — pre-commit advisory hook
- **lib/mix/tasks/doctrine.validate.ex** — CI integration

## Related Pillars

- **DOCS** (Documentation Standard): @moduledoc/@doc remain EN per hard invariant
- **NLLB** (No Link Left Behind): independent — link integrity vs. language
- **RDME** (README Documentation): CZE applies to per-app READMEs
- **GITL** (GitLab Traceability): commit prefix conventions remain EN

---

## Acceptance Criteria

- [ ] Policy file exists at `.aiad/policies/cze-czech-language-excellence.policy.md`
- [ ] CLAUDE.md updated with CZE pillar block + version bump 18.4.0 → 18.5.0
- [ ] AGENTS.md Language Doctrine header inserted
- [ ] `.aiad/registries/doctrine-enforcement.json` includes CZE entry
- [ ] `.githooks/cze-language-check.sh` exists, executable, tested on dirty workspace
- [ ] CI integration via `mix doctrine.validate --pillar cze --report` (or equivalent)
- [ ] Baseline measurement: % governance docs currently CZE-compliant (likely <5 %)
- [ ] User CLAUDE.md (`~/.claude/CLAUDE.md`) updated with CZE preference

---

*Pilíř #19 CZE — pragmatický kompromis mezi mateřským jazykem pro lidi a technickou interoperabilitou pro stroje. Level 2 advisory; Level 3 opt-in později.*
