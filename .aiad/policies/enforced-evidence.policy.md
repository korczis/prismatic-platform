# Vynucené důkazy uzavření — Enforced Evidence (Enforced Evidence Policy)

**Version**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Status**: Production Ready - CRITICAL
**Scope**: All GitLab Issues (Closed Status)
**Authority**: ARCHER SUPREME + AIAD Governance
**Last Updated**: 2026-04-28
**Enforcement Level**: MANDATORY - NO EXCEPTIONS

---

## 🇨🇿 Manažerské shrnutí

Pilíř Enforced Evidence vyžaduje, aby **každá uzavřená GitLab issue měla doložený důkaz** v podobě konkrétní commit reference, která issue vyřešila. Pilíř kompletuje širší NCLB doktrínu (No Claim Left Behind) tím, že rozšiřuje princip "claim must have evidence" z platformových tvrzení na issue tracking. Bez tohoto pilíře by uzavřené issues mohly být pouhým administrativním aktem — potvrzením úmyslu řešit, nikoliv prokazatelným řešením.

Platforma tento pilíř vynucuje proto, že po stovkách commitů a tisících issues přes celý vývojový cyklus se ztrácí auditovatelnost. Bez vazby issue → commit nelze ověřit, zda byl bug skutečně opraven, kde regresní test sedí, ani jaká změna kódu skutečně dodala požadovanou funkcionalitu. To podkopává schopnost platformy odpovídat na jednoduché dotazy jako "kdy bylo toto opraveno?" nebo "co se změnilo, když jsme zavřeli #1234?". Proto pilíř zavádí povinný formát evidence komentáře u každé uzavřené issue: `**Evidence:** Fixed in commit [HASH](URL) - COMMIT_MESSAGE`.

V praxi pilíř působí přes čtyři automatické triggery: (1) **on issue close** — okamžité přidání evidence komentáře; (2) **on commit push** — automatické linkování commitů k odkazovaným issues; (3) **nightly scan** — záchyt zmeškaných důkazů; (4) **PR merge** — verifikace, že všechny linkované issues mají důkaz. Nástroje: `mix evidence.enforce --all` (force scan), `mix evidence.check --issue 945` (kontrola konkrétní issue), `mix evidence.report --format markdown` (compliance reporting). GitLab CI integrace běží v `post-deploy` stage na main branch.

Cílové metriky jsou tvrdé: 100 % issues s důkazem, 90 %+ auto-linked commitů, < 10 % vyžadujících manuální review, 99 %+ accuracy důkazů. Audit cyklus: daily automated scan, weekly compliance report, monthly full audit. Schválené výjimky pouze pro: external dependencies (vyřešeno externími aktualizacemi), won't fix (s justifikací), duplicate (link na original) — vše s povinným formátem `**Exception:** [REASON] - [JUSTIFICATION]` + approver + date. Eskalace porušení: automated warning (24h grace) → flag for review → team notification → manager → policy enforcement. Quality gate `mix quality.gates` integruje evidence check; PR nelze mergovat bez compliance.

## Original English specification

## Overview

This policy mandates that ALL closed GitLab issues MUST have commit evidence linking the issue to the specific commit(s) that resolved it. This ensures traceability, auditability, and verification that issues were actually fixed rather than just closed.

## Enforcement Rules

### Rule 1: No Closure Without Evidence

**Severity**: BLOCKING

An issue CANNOT be considered "properly closed" without:
1. At least one commit reference linking to the fix
2. A comment documenting the evidence
3. Verification that the commit actually addresses the issue

### Rule 2: Evidence Format

**Required Format**:
```
**Evidence:** Fixed in commit [COMMIT_HASH](COMMIT_URL) - COMMIT_MESSAGE
```

**Example**:
```
**Evidence:** Fixed in commit [524f51976](https://gitlab.com/korczis/prismatic-platform/-/commit/524f51976) - fix(agents): Replace mock implementations with real agent execution
```

### Rule 3: Automated Evidence Collection

The system MUST automatically:
1. Scan for recently closed issues without evidence
2. Match commits to issues based on patterns (mock, stub, placeholder, TODO)
3. Add evidence comments to issues
4. Generate audit reports

---

## Implementation Requirements

### Pre-Commit Hook Integration

```yaml
# .githooks/pre-commit additions
evidence_enforcement:
  enabled: true
  fail_on_missing: true
  auto_link: true
  patterns:
    - "mock"
    - "stub"
    - "placeholder"
    - "TODO"
    - "FIXME"
    - "Issue #\\d+"
```

### Mix Task Integration

```elixir
# mix evidence.enforce
# - Scans all closed issues
# - Adds missing evidence
# - Generates compliance report
```

### AIAD Command Integration

```yaml
command: /evidence-enforce
description: Scan and add evidence to closed GitLab issues
auto_execute: on_commit
```

---

## Compliance Metrics

### Required Metrics

| Metric | Target | Current |
|--------|--------|---------|
| Issues with evidence | 100% | MEASURING |
| Auto-linked commits | 90%+ | MEASURING |
| Manual review required | <10% | MEASURING |
| Evidence accuracy | 99%+ | MEASURING |

### Audit Schedule

- **Daily**: Automated scan for missing evidence
- **Weekly**: Compliance report generation
- **Monthly**: Full audit with accuracy verification

---

## Enforcement Triggers

### Automatic Triggers

1. **On Issue Close**: Add evidence comment immediately
2. **On Commit Push**: Link commits to referenced issues
3. **Nightly Scan**: Catch any missed evidence
4. **PR Merge**: Verify all linked issues have evidence

### Manual Triggers

```bash
# Force evidence scan
mix evidence.enforce --all

# Check specific issue
mix evidence.check --issue 945

# Generate report
mix evidence.report --format markdown
```

---

## Integration Points

### GitLab CI/CD

```yaml
evidence-enforcement:
  stage: post-deploy
  script:
    - mix evidence.enforce
  rules:
    - if: '$CI_COMMIT_BRANCH == "main"'
```

### AIAD Pipeline

```yaml
pipeline: evidence-enforcement
trigger: on_issue_close
steps:
  - scan_commits
  - match_evidence
  - add_comments
  - generate_report
```

### Quality Gates

Evidence enforcement is integrated into quality gates:
- `mix quality.gates` includes evidence check
- PR cannot merge without evidence compliance

---

## Exceptions

### Approved Exceptions

1. **External Dependencies**: Issues resolved by external updates (documented)
2. **Won't Fix**: Issues closed as won't fix (with justification)
3. **Duplicate**: Issues closed as duplicate (link to original)

### Exception Format

```
**Exception:** [REASON] - [JUSTIFICATION]
**Approved By:** [APPROVER]
**Date:** [DATE]
```

---

## Governance

### Policy Owner

- **Primary**: ARCHER SUPREME Coordinator
- **Secondary**: AIAD Governance Board

### Review Cycle

- Policy reviewed quarterly
- Metrics reviewed weekly
- Exceptions reviewed monthly

### Escalation Path

1. Automated warning (24h grace)
2. Issue flagged for review
3. Team notification
4. Manager escalation
5. Policy enforcement action

---

## Implementation Checklist

- [x] Policy documented
- [ ] Mix task created: `mix evidence.enforce`
- [ ] Pre-commit hook updated
- [ ] GitLab CI integration
- [ ] AIAD command registered
- [ ] Quality gates integration
- [ ] Dashboard metrics
- [ ] Audit reporting

---

**Policy Status**: Active
**Effective Date**: 2025-12-20
**Review Date**: 2025-01-20
**Authority**: ARCHER SUPREME + AIAD Governance Board
**Compliance**: MANDATORY for all closed issues

*"Evidence is the bridge between intention and verification. Without it, closure is just a claim."*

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
