# Povinné regresní testy (Mandatory Regression Tests) — Enforcement Policy

**Policy ID**: `regression-tests-mandatory-v1`
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: MANDATORY
**Autorita**: ABSOLUTE SUPREME
**Last Updated**: 2026-01-30
**Sig Nihl Classification**: L3 (Publicly Shareable)
**Bypass**: NONE - NO EXCEPTIONS

---

## 🇨🇿 Manažerské shrnutí

Doktrína povinných regresních testů zní jednoduše: každá oprava chyby musí přidat regresní test, který selhával před opravou a prochází po opravě. Bez regresního testu není oprava platná — žádný `fix:` commit nesmí být přijat, dokud test neprokáže, že problém je skutečně vyřešen a v budoucnu se nemůže vrátit. Politika je nebypassovatelná, vždy aktivní a absolutní. Žádné výjimky, žádné odložení na "později", žádné "doplníme to v dalším sprintu".

**Proč je to nepřekročitelné pravidlo.** Citát z politiky: *"A bug fixed without a regression test is a bug waiting to return."* Bez regresního testu je oprava jen domněnka — kdokoli později refaktoruje dotčený kód, může chybu omylem znovu zavést a nikdo si toho nevšimne. Regresní test plní pět funkcí současně: (1) brání opětovnému výskytu chyby, (2) dokumentuje povahu chyby pro budoucí čtenáře, (3) validuje, že oprava skutečně funguje, (4) buduje sebevědomí v codebase v čase, (5) tvoří živou dokumentaci historických problémů.

**Protokol má tři fáze.** Před opravou: identifikuj root cause, zdokumentuj failure mode, naplánuj test, který by chybu zachytil. Během opravy: napiš regresní test JAKO PRVNÍ, ověř, že selhává s nezopraveným kódem (tím dokážeš, že test je správný), aplikuj opravu, ověř, že test nyní prochází. Po opravě: vygeneruj povinný report ve standardním formátu (Bug Fixed / Root Cause / Test Added / Validation / Coverage), zdokumentuj v commit message, informuj uživatele.

**Vynucovací úrovně.** Oprava chyby bez regresního testu = BLOCKED. Test, který neselhává před opravou = INVALID (test neprokazuje, že chytá chybu). Test, který neprochází po opravě = INCOMPLETE (oprava není hotová). Pokus o bypass = REJECTED (protokol je nebypassovatelný). Politika se vztahuje na všechny opravy: bug fixes, hotfixes, error corrections, fix porušení kvality, jakákoli změna kódu opravující neočekávané chování. Vyňato je pouze nové funkce bez existující chyby, refaktoring bez změny chování a změny pouze v dokumentaci.

**Praktický dopad pro vývojáře.** Když opravuješ bug, neotevírej rovnou opravený kód. Otevři nejprve test soubor, napiš test reprodukující bug, spusť ho a ujisti se, že selhává s konkrétní chybovou hláškou. Teprve pak oprav production kód. Spusť test znovu — musí projít. Tento workflow tě donutí pochopit chybu před tím, než ji opravíš, což výrazně snižuje riziko, že "opravíš" symptom místo příčiny.

## Original English specification

## Policy Statement

EVERY bug fix operation MUST include regression tests that prevent the bug from recurring.
This policy is:
- **NON-BYPASSABLE**: No mechanism exists to skip this requirement
- **ALWAYS ACTIVE**: Enforced on every session, every fix, every commit
- **ABSOLUTE**: No exceptions, no overrides, no "later"
- **MANDATORY REPORTING**: User must be informed of test creation

---

## Protocol Requirements

### Before Fixing

1. **Identify root cause** of the bug
2. **Document failure mode** (how the bug manifests)
3. **Plan regression test** that would have caught this bug

### During Fixing

1. **Create regression test(s)** first
2. **Verify test FAILS** with unfixed code (validates test correctness)
3. **Apply the fix** to the codebase
4. **Verify test PASSES** with fixed code (validates fix works)

### After Fixing

1. **Generate report** in mandatory format
2. **Inform user** of test creation
3. **Document** in commit message

---

## Mandatory Report Format

```
🔧 REGRESSION TEST REPORT
━━━━━━━━━━━━━━━━━━━━━━━━━
Bug Fixed: [brief description of the bug]
Root Cause: [what caused the bug]
Test Added: [test file path and test name]
Validation: ✅ Test fails before fix, passes after fix
Coverage: [what scenarios the test covers]
```

---

## Enforcement Levels

| Violation | Consequence | Recovery |
|-----------|-------------|----------|
| Bug fix without regression test | ❌ BLOCKED | Create test before proceeding |
| Test doesn't fail before fix | ❌ INVALID | Test must prove it catches the bug |
| Test doesn't pass after fix | ❌ INCOMPLETE | Fix is not complete |
| Missing report to user | ⚠️ WARNING | Generate and deliver report |
| Attempted bypass | ❌ REJECTED | Protocol is non-bypassable |

---

## Scope

### Affected Operations

| Operation | Enforcement |
|-----------|-------------|
| Bug fixes | MANDATORY |
| Hotfixes | MANDATORY |
| Error corrections | MANDATORY |
| Quality violations fixes | MANDATORY |
| Any code change fixing unexpected behavior | MANDATORY |

### Exclusions

| Operation | Status |
|-----------|--------|
| New features (no existing bug) | Not applicable |
| Refactoring (no behavior change) | Not applicable |
| Documentation-only changes | Not applicable |

---

## Integration Points

### AIAD Compliance Block

```yaml
enforcement:
  policy: "regression-tests-mandatory"
  version: "1.0.0"
  compliance: mandatory
  bypass: none
  report_required: true
```

### Pre-Commit Hook Integration

This policy integrates with:
- `.githooks/pre-commit-quality-protection`
- Quality Floor Guardian
- CI/CD pipeline quality gates

---

## Rationale

> *"A bug fixed without a regression test is a bug waiting to return."*

Regression tests:
1. **Prevent recurrence** of the same bug
2. **Document** the bug for future reference
3. **Validate** that the fix actually works
4. **Build confidence** in the codebase over time
5. **Create living documentation** of past issues

---

## Authority Chain

- **Created by**: ARCHER SUPREME / Platform Evolution
- **Enforced by**: All agents, Quality Floor Guardian, CI/CD
- **Overridden by**: NONE (no override mechanism exists)

---

**This policy is effective immediately and applies to all platform operations.**

*Last Updated: 2026-01-30*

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
