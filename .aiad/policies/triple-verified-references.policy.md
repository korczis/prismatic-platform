# Politika trojnásobně ověřených referencí (Triple-Verified References Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: MANDATORY ENFORCEMENT
**Created**: 2025-12-14
**Authority**: ARCHER SUPREME COSMIC CLEARANCE

## 🇨🇿 Manažerské shrnutí

Tato politika nařizuje, že **každý claim, implementace nebo tvrzení v dokumentaci, kódu i reportech musí obsahovat trojnásobně ověřené reference** s přesnými cestami k souborům a čísly řádků. Cílem je nulová tolerance vůči neověřitelným tvrzením — pokud agent (lidský i AI) napíše "platforma podporuje feature X", musí ihned doložit zdrojový soubor, test verifikující chování a dokumentační odkaz. Politika přímo implementuje pilíř NCLB (No Claim Left Behind) na granularitě jednotlivých vět a odstavců.

Tři úrovně ověření jsou povinné. **Level 1 — Source Reference**: přesná cesta k souboru (`/apps/module/lib/file.ex`), číslo řádku (`:123`), název modulu/funkce. **Level 2 — Verification Reference**: odkaz na test soubor (pokud existuje), metoda verifikace (manuál/automatizovaná), ISO 8601 timestamp ověření. **Level 3 — Cross-Reference**: odkaz na související dokumentaci, řetězec závislostí, integrační bod. Standardizovaný formát zápisu vypadá takto: každý claim má pod sebou tři očíslované odrážky (Source, Test, Documentation), pak řádek s metodou + timestamp ověření a confidence procentem. Příklad: claim "Prolog knowledge base supports backtracking inference" je doložen souborem `apps/prismatic_logic_prolog/lib/prismatic_logic_prolog.ex:78-92` (funkce `query/3`), testem `apps/prismatic/test/.../prolog_lean4_kuzudb_integration_test.exs:52-78` ("Rule-based inference with backtracking") a sekcí "Resolution Engine" v CLAUDE.md.

Vynucování probíhá automaticky i manuálně. **Automatické**: pre-commit hook validuje formát referencí, AIAD agenti musí zahrnout reference do všech outputů, CI/CD pipeline kontroluje validitu odkazů (existence souborů, validní čísla řádků). **Manuální**: code reviews ověřují reference, dokumentační updaty vyžadují validation, technické reporty procházejí reference auditem. Penalizace jsou striktní — chybějící reference blokuje commit/merge, neplatné reference vyžadují korekci před pokračováním, neověřené claims jsou flagovány jako UNVERIFIED.

Politika integruje s celou AIAD infrastrukturou (`.aiad/agents/`, `.aiad/commands/`, `.claude/protocols/`, `.claude/workflows/`) a všichni AIAD-kompatibilní agenti musí: (1) přečíst tuto politiku při inicializaci, (2) zahrnout triple-verified reference do outputů, (3) reportovat neověřitelné claims jako warningy a (4) udržovat reference accuracy nad 99%. V kontextu české Prismatic platformy to znamená, že každé tvrzení o glossary článku, kompendium kapitole nebo OSINT adapteru musí ukazovat na konkrétní řádek konkrétního souboru — bez výjimky. Bez triple-verified reference není claim kompletní a politika autorizuje jeho odmítnutí.

## Original English specification

## Purpose

This policy mandates that ALL claims, implementations, and assertions in documentation, code, and reports MUST include triple-verified references with exact file paths and line numbers.

## Scope

- All AIAD agents
- All Claude Code sessions
- All documentation updates
- All technical reports
- All code reviews
- All integration verifications

## Requirements

### Level 1: Source Reference (MANDATORY)
Every claim MUST include:
- Exact file path: `/apps/module/lib/file.ex`
- Line number reference: `:123`
- Module/function name when applicable

### Level 2: Verification Reference (MANDATORY)
Every claim MUST include:
- Test file reference if tested
- Verification method (manual/automated)
- Verification timestamp (ISO 8601)

### Level 3: Cross-Reference (MANDATORY)
Every claim MUST include:
- Related documentation links
- Dependency chain verification
- Integration point confirmation

## Format

```markdown
**Claim**: [Description of claim]

**Triple-Verified References**:
1. **Source**: `path/to/file.ex:line_number` - [function/module]
2. **Test**: `path/to/test.exs:line_number` - [test description]
3. **Documentation**: `path/to/doc.md` - [section reference]

**Verification**: [automated|manual] at [ISO timestamp]
**Confidence**: [percentage]
```

## Example

**Claim**: Prolog knowledge base supports backtracking inference.

**Triple-Verified References**:
1. **Source**: `apps/prismatic_logic_prolog/lib/prismatic_logic_prolog.ex:78-92` - `query/3` function
2. **Test**: `apps/prismatic/test/prismatic/formal/prolog_lean4_kuzudb_integration_test.exs:52-78` - "Rule-based inference with backtracking"
3. **Documentation**: `apps/prismatic_logic_prolog/CLAUDE.md:94-107` - "Resolution Engine" section

**Verification**: automated at 2025-12-14T01:50:37Z
**Confidence**: 100%

## Enforcement

### Automatic Enforcement
- Pre-commit hooks validate reference format
- AIAD agents MUST include references in all outputs
- CI/CD pipelines check reference validity

### Manual Enforcement
- Code reviews MUST verify references
- Documentation updates require reference validation
- Technical reports need reference audit

## Penalties

- Missing references: Block commit/merge
- Invalid references: Require correction before proceed
- Unverified claims: Flag as UNVERIFIED

## Agent Instructions

When generating any output containing claims or assertions:

1. **ALWAYS** include file path with line number
2. **ALWAYS** cite test verification if exists
3. **ALWAYS** link to relevant documentation
4. **NEVER** make claims without verification
5. **FLAG** any assertion that cannot be triple-verified

## Integration with AIAD

This policy integrates with:
- `.aiad/agents/` - All agent specifications
- `.aiad/commands/` - All command definitions
- `.claude/protocols/` - All protocols
- `.claude/workflows/` - All workflows

## Compliance

All AIAD-compatible agents MUST:
1. Read this policy on initialization
2. Include triple-verified references in outputs
3. Report unverifiable claims as warnings
4. Maintain reference accuracy above 99%

---

**Enforcement Date**: 2025-12-14
**Reviewed By**: ARCHER SUPREME Authority
**Classification**: COSMIC CLEARANCE - ABSOLUTE ENFORCEMENT

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
