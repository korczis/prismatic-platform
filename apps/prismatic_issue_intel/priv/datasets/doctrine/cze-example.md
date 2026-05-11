# Doctrine: CZE — Czech-Language Excellence violation + remediation

> 🇨🇿 **Manažerské shrnutí**: Klíčový governance dokument neobsahuje českou hlavičku ani manažerské shrnutí. CZE pilíř (Level 3 STRICT pro P0 cesty) blokuje commit. Remediation: doplnit `🇨🇿 Manažerské shrnutí:` na vrchol.

**Pillar**: CZE (Czech-Language Excellence, #19)
**Severity**: high (Level 3 STRICT for P0 paths)
**Status**: violation + remediation
**Policy**: `.aiad/policies/cze-czech-language-excellence.policy.md`

---

## Violation

P0 path `CLAUDE.md` updated with new doctrine section that contains ONLY
English text. Bash pre-commit hook `44-cze-language-check` blocks the
commit.

## Evidence

* `.githooks/pre-commit.d/44-cze-language-check` matches `CLAUDE.md` against
  P0 path regex and finds no `🇨🇿` marker in changed hunks
* Commit message lacks `[skip-cze]` (which would be advisory-only anyway)

## Remediation

Add CZ exec summary at top of changed section:

```markdown
> 🇨🇿 **Manažerské shrnutí**: <2-3 sentence summary in Czech of the
> change purpose and impact>.

## <Original English heading>

<Original English technical body — UNCHANGED>
```

Technical identifiers (`mix`, `Plug`, `LiveView`, `:gen_server`,
conventional commit prefixes) stay English per CZE policy.

## Validation

```bash
bash .githooks/pre-commit.d/44-cze-language-check CLAUDE.md
git diff --cached CLAUDE.md | grep -q "🇨🇿"
mix check.doctrines cze  # full pillar check
```

## Why this matters

CZE codifies the dual-language discipline: Czech for human governance
prose, English for machine-readable identifiers. Mixed P0 docs cause
confusion for Czech-speaking team + customers.

## Severity rationale

* **high (Level 3 STRICT)** for: CLAUDE.md, AGENTS.md, README.md, AGENT_REGISTRY.md
* **medium (Level 2 MODERATE)** for: ADRs, policies, governance docs
* **advisory (Level 1)** for: technical specs, code-adjacent docs

## Bypass mechanisms (use sparingly)

* Per-commit: append `[skip-cze]` to commit message
* Per-file: add `<!-- cze-skip -->` HTML comment
* Emergency: `CZE_BYPASS=1 git commit ...` + audit follow-up
