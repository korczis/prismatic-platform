# DOCTRINE_HOOK_HARDENING_REPORT.md

**Mise**: ARCHER SUPREME — DOCTRINE BYPASS ERADICATION
**Datum**: 2026-05-08
**Phase**: 2 — Hook Hardening
**Hook souboru**: `.githooks/pre-commit.d/47-bypass-counter` (v1.1.0)

## Manažerské shrnutí (CZ)

Hook `47-bypass-counter` byl rozšířen z v1.0 (15 marker patterns) na v1.1 (36 marker patterns) a byl přidán `--self-test` mód s **18 test scénáři**. Všech 18 self-testů prochází.

**Klíčová oprava**: regex anchor `^\+[^+]` byl rozbit pro markery začínající `#` (TODO/FIXME/HACK/XXX/PLACEHOLDER/WORKAROUND). První `#` byl konzumován `[^+]` a pak chyběl pro samotný marker pattern. Restrukturováno na `grep -E '^\+' | grep -vE '^\+\+\+' | grep -cE PATTERN`.

## Coverage matrix v1.1 vs v1.0

| Marker family | v1.0 | v1.1 | Note |
|---|---|---|---|
| `TACH:EXEMPT` / `TACH:PROPERTY_OK` | ✅ | ✅ | unchanged |
| `TACH:[A-Z_]+_OK` (generic) | ❌ | ✅ | NEW |
| `DOCS:NO_DOC_OK` / `NO_SPEC_OK` | ✅ | ✅ | unchanged |
| `OTEL:NO_LOGGING_OK` | ✅ | ✅ | unchanged |
| `SEAL:[A-Z_]+_OK` | ✅ | ✅ | unchanged |
| `ZERO:[A-Z_]+_OK` | ✅ | ✅ | unchanged |
| `PERF:[A-Z_]+_OK` | ✅ | ✅ | unchanged |
| `QDP:[A-Z_]+_OK` | ❌ | ✅ | NEW |
| `TEAM:[A-Z_]+_OK` | ❌ | ✅ | NEW |
| `ARCH:[A-Z_]+_OK` | ❌ | ✅ | NEW |
| `TEMP:[A-Z_]+_OK` | ❌ | ✅ | NEW |
| `LEGACY:[A-Z_]+_OK` | ❌ | ✅ | NEW |
| `BYPASS:[A-Z_]+` | ❌ | ✅ | NEW |
| `EXEMPT:[A-Z_]+` | ❌ | ✅ | NEW |
| `WAIVE:[A-Z_]+` | ❌ | ✅ | NEW |
| `SUPPRESS:[A-Z_]+` | ❌ | ✅ | NEW |
| `credo:disable-for-this-file` | ✅ | ✅ | unchanged |
| `credo:disable-for-next-line` | ✅ | ✅ | unchanged |
| `credo:disable-for-lines` | ✅ | ✅ | unchanged |
| `sobelow_skip` / `sobelow:skip` | ❌ | ✅ | NEW |
| `@dialyzer ... nowarn` | ❌ | ✅ | NEW |
| `coveralls-ignore` | ❌ | ✅ | NEW |
| `# TODO` | ✅ (broken regex) | ✅ (fixed) | regex bug fix |
| `# FIXME`, `# HACK`, `# STUB` | ✅ (broken regex) | ✅ (fixed) | regex bug fix |
| `# XXX` | ❌ | ✅ | NEW |
| `# PLACEHOLDER` | ❌ | ✅ | NEW |
| `# TEMPORARY` | ❌ | ✅ | NEW |
| `# WORKAROUND` | ❌ | ✅ | NEW |
| `# QUICKFIX` | ❌ | ✅ | NEW |
| `# MOCK`, `# FAKE`, `# DUMMY` | ❌ | ✅ | NEW |
| **TOTAL families** | **15** | **36** | +21 |

## Self-test corpus

```
✅ BLOCK: new ZERO:RESCUE_OK blocked
✅ BLOCK: new SEAL:HARDCODED_OK blocked
✅ BLOCK: new DOCS:NO_DOC_OK blocked
✅ BLOCK: new credo:disable-for-this-file blocked
✅ BLOCK: new TODO blocked
✅ BLOCK: new # XXX blocked
✅ BLOCK: new # PLACEHOLDER blocked
✅ BLOCK: new # WORKAROUND blocked
✅ BLOCK: new @dialyzer nowarn blocked
✅ BLOCK: new sobelow_skip blocked
✅ BLOCK: new QDP:UNSAFE_OK blocked
✅ BLOCK: new BYPASS:CRITICAL_PATH blocked
✅ ALLOW: removal of old marker allowed
✅ ALLOW: empty diff allowed
✅ ALLOW: unrelated additions allowed
✅ ALLOW: net-negative refactor allowed (add 1, remove 2 → net -1)
✅ ALLOW: narrow-case tag allowed
✅ BLOCK: TODO with ticket still counts (ticket format is separate hook)

pass: 18  fail: 0
```

## New narrow-case reason added

`skill-template-cleanup` — for clean-up commits that touch skill template
files (such as Pass 001) where the diff legitimately removes bypass
examples but may temporarily increase the marker count if the template
shows the pattern in a "before" / "anti-pattern" example. Documented in
hook source.

## Regex anchor fix detail

**Bug** (v1.0):
```bash
added=$(echo "$input" | grep -cE "^\+[^+].*${marker_pattern}")
```

For input `+# TODO add real impl` and `marker_pattern='#[[:space:]]*TODO\b'`:
- `^\+` matches `+`
- `[^+]` consumes `#`
- `.*` greedy, then backtracks
- needs `#[[:space:]]*TODO\b` — but the only `#` was eaten by `[^+]`
- ❌ no match

**Fix** (v1.1):
```bash
added=$(echo "$input" | grep -E '^\+' | grep -vE '^\+\+\+' | grep -cE "${marker_pattern}")
```

Two-stage filter:
1. Select `+` lines
2. Exclude `+++` file headers
3. Match marker pattern against full line content (incl. the `#`)

This decouples the diff-line anchor from the marker pattern.

## False-positive considerations

The hook counts marker occurrences in committed code. Three categories of
**legitimate marker presence** that the hook does NOT distinguish:

1. **Scanner definitions**: files like
   `apps/prismatic_credo/lib/credo/check/regression/forbidden_placeholder_comment.ex:11`
   contain `# FIXME` AS LITERAL STRING in a docstring describing what the
   scanner detects. Hook regex matches.
   - Mitigation: such files routinely already have
     `credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment`
     header. The hook still counts the marker but the file-level disable
     is a **legitimate single-source-of-truth definition**.

2. **Comment-in-comment**: a comment block describing markers contains
   markers as illustrative text:
   ```elixir
   # `content: "# FIXME: ..."`, `description: "# HACK: ..."` — the marker is
   ```
   The regex matches `# FIXME` and `# HACK` in this comment, even though
   the actual purpose is documentation about marker syntax.
   - Mitigation: minor — these are rare and net-zero (comments don't
     change frequently).

3. **Czech case number format strings**:
   ```elixir
   "KSXX ## XXX ####/YYYY"
   ```
   The string `# XXX` appears inside a quoted format string. Hook regex
   `#[[:space:]]*XXX\b` matches.
   - Mitigation: future enhancement — add `(?<!")` lookbehind in PCRE
     mode (`grep -P`). Not implemented in v1.1 to maintain bash 3+ compat.

These false positives are all in **scanner / documentation / format-string
contexts**. They are not actionable (cleaning them would break the
scanner). The hook's net-positive criterion handles this correctly: as
long as no NEW false positive is added, baseline count is irrelevant.

## Verification

Hook runs successfully on real staged diff (kuzu fix). Self-test passes
all 18 scenarios. v1.1 is **production-ready**.

```bash
# Local test
.githooks/pre-commit.d/47-bypass-counter --self-test

# Real pre-commit invocation
.githooks/pre-commit.d/47-bypass-counter
```

## Phase 2 verdict

✅ **PASS** — hook coverage extended from 15 → 36 marker families, regex
bug fixed for `#`-prefixed markers, self-test mode added with 18
scenarios, all passing.

**Next**: Phase 3 (refined burn-down plan with file lists per tier).

---

**References**:
- Hook source: `.githooks/pre-commit.d/47-bypass-counter`
- TEAM doctrine: `.aiad/policies/team-no-bypass-doctrine.policy.md`
- Phase 0 baseline: [DOCTRINE_BYPASS_BASELINE_CURRENT.md](DOCTRINE_BYPASS_BASELINE_CURRENT.md)
- Phase 1 audit: [DOCTRINE_NEW_DIFF_AUDIT.md](DOCTRINE_NEW_DIFF_AUDIT.md)
