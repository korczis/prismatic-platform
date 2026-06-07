# SKIP_QUALITY_GATES — Absolutní zákaz obcházení kvalitativních kontrol (Absolute Prohibition Policy)

**Klasifikace**: KRITICKÁ BEZPEČNOST
**Autorita**: NEJVYŠŠÍ VELENÍ
**Doktrína**: ŽÁDNÁ MILOST, ŽÁDNÉ POCHYBY
**Verze**: 1.1.0 (CZE bilingual upgrade 2026-04-28)
**Datum účinnosti**: 2025-12-27

## 🇨🇿 Manažerské shrnutí

Tato politika je absolutním zákazem všech mechanismů obcházení kvalitativních kontrol napříč Prismatic Platform. Vyjmenovává zakázané praktiky: použití `git commit --no-verify`, nastavení `SKIP_QUALITY_GATES=1` proměnné prostředí, modifikace pre-commit hook souborů s cílem oslabit jejich kontrolu, použití `chmod -x` na hook soubor, dočasné zakomentování validačních volání v CI yaml.

Princip: pokud quality gate selhává, je to **signál**, ne otravnost. Selhání pre-commit hooku znamená, že některý invariant je porušen — `String.to_atom` se vplížil do produkčního kódu, hardcoded secret unikl, formátování driftuje, doctrine pillar je porušen. Reakcí MUSÍ být fix toho invariantu, ne bypass kontroly.

Bypass mechanismy existují (`<!-- cze-skip -->`, `[skip-cze]`, `[skip-gitl]`, `CZE_BYPASS=1`) ale slouží pouze pro legitimní situace s přesně definovaným scope (vendored content, generated files, emergency rollback). Použití bypass mechanismu mimo tento scope je porušením této politiky.

V praxi politika znamená: každý developer dostává v onboarding tutoriálu zákaz `--no-verify`. CI gate scanuje commit history a flaguje commits, které nesou indicie bypass (mimořádné velikosti, neobvyklé rychlosti, autoři s nízkou track record). Repository hooks se nesmí v commit-time měnit — pre-commit-bypass-guard hook tuto manipulaci detekuje a blokuje.

Kontext: tato politika vznikla po post-mortem analýze incidentů, kdy bypass quality gates vedl k production outage. Cílem je strukturní zábrana, která dělá bypass technicky obtížným, ne jen sociálně nepopulárním.

## Original English specification

---

## Executive Summary

This policy establishes the **ABSOLUTE PROHIBITION** of all quality gate bypass mechanisms across the Prismatic Platform. The `SKIP_QUALITY_GATES=1` environment variable and all related bypass flags are **BANNED** without exception.

---

## Policy Statement

### 1. Banned Environment Variables

The following environment variables are **ABSOLUTELY PROHIBITED**:

| Variable | Status | Enforcement |
|----------|--------|-------------|
| `SKIP_QUALITY_GATES` | **BANNED** | Hard Block + Audit |
| `SKIP_PRE_COMMIT` | **BANNED** | Hard Block + Audit |
| `SKIP_QUALITY` | **BANNED** | Hard Block + Audit |
| `SKIP_SIX_SIGMA` | **BANNED** | Hard Block + Audit |
| `NO_VERIFY` | **BANNED** | Hard Block + Audit |
| `ALLOW_QUALITY_BYPASS` | **BANNED** | Hard Block + Audit |
| `BYPASS_QUALITY` | **BANNED** | Hard Block + Audit |
| `SKIP_HOOKS` | **BANNED** | Hard Block + Audit |
| `SKIP_ALL_CHECKS` | **BANNED** | Hard Block + Audit |
| `NO_QUALITY_CHECK` | **BANNED** | Hard Block + Audit |
| `DISABLE_QUALITY_GATES` | **BANNED** | Hard Block + Audit |
| `SKIP_CREDO` | **BANNED** | Hard Block + Audit |
| `SKIP_DIALYZER` | **BANNED** | Hard Block + Audit |
| `SKIP_TESTS` | **BANNED** | Hard Block + Audit |

### 2. Banned Values

The following values trigger prohibition enforcement:
- `1`
- `true`
- `yes`
- `on`
- `enabled`

(Case-insensitive matching)

---

## Enforcement Mechanisms

### 1. Pre-Commit Hook Enforcement

**Location**: `.githooks/pre-commit-unified`

**Behavior**:
- Detects all banned environment variables
- Logs violation to audit trail
- Blocks commit with security violation message
- No bypass mechanism available

### 2. Elixir Runtime Enforcement

**Module**: `Prismatic.AIAD.SkipQualityGatesEnforcer`

**Usage**:
```elixir
# Enforce (raises on violation)
Prismatic.AIAD.SkipQualityGatesEnforcer.enforce!()

# Check without raising
case Prismatic.AIAD.SkipQualityGatesEnforcer.check() do
  {:ok, :clean} -> proceed()
  {:error, {:bypass_detected, vars}} -> handle_violation(vars)
end
```

### 3. Mix Task Enforcement

**Location**: `lib/mix/tasks/aiad/six_sigma.ex`

**Behavior**:
- Checks all banned variables on task execution
- Blocks execution with audit logging
- No bypass mechanism available

### 4. CI/CD Pipeline Enforcement

**Location**: `.gitlab-ci/skip-quality-gates-enforcer.yml`

**Behavior**:
- Pre-stage bypass detection
- Pipeline failure on violation
- Explicit variable unsetting

---

## Audit Trail

### Audit File Location

`.aiad/audit/skip_quality_gates_violations.jsonl`

### Audit Entry Format

```json
{
  "timestamp": "2025-12-27T10:30:00Z",
  "event_type": "bypass_attempt",
  "violations": {"SKIP_QUALITY_GATES": "1"},
  "user": "developer",
  "hostname": "workstation",
  "git_branch": "feature/xyz",
  "ci_job_id": null,
  "enforcement_action": "blocked"
}
```

### Audit Retention

- **Minimum Retention**: 365 days
- **Access Level**: Security team and above
- **Immutability**: Append-only file

---

## Incident Response

### L1 Violation (First Occurrence)

1. Automatic block of operation
2. Audit log entry created
3. User notified with resolution steps
4. No escalation required

### L2 Violation (Repeated Attempts)

1. Automatic block of operation
2. Audit log entry created
3. Notification to security team
4. Review of user activity

### L3 Violation (Circumvention Attempt)

1. Automatic block of operation
2. Immediate security team notification
3. Investigation initiated
4. Potential access review

---

## Resolution Guidance

When a bypass attempt is blocked, developers should:

1. **Unset banned variables**:
   ```bash
   unset SKIP_QUALITY_GATES SKIP_PRE_COMMIT SKIP_QUALITY
   ```

2. **Run quality gates properly**:
   ```bash
   mix quality.gates
   ```

3. **Fix identified quality issues**

4. **Commit again after fixes**

---

## Exceptions

**There are no exceptions to this policy.**

The NO MERCY, NO DOUBTS doctrine requires absolute enforcement. Quality gates exist to protect platform integrity and must never be bypassed.

---

## Rationale

### Why Bypass Flags Are Dangerous

1. **Quality Debt Accumulation**: Bypassed checks allow technical debt to enter the codebase
2. **Security Vulnerabilities**: Skipped checks may miss security issues
3. **Production Incidents**: Untested code increases production risk
4. **Culture Erosion**: Allowing bypasses normalizes cutting corners

### Why Absolute Prohibition

1. **Zero Tolerance**: Partial enforcement creates loopholes
2. **Consistency**: Same rules apply to all developers
3. **Trust**: Audit trail provides accountability
4. **Quality**: 100/100 quality score requires 100% enforcement

---

## References

- [NO MERCY, NO DOUBTS Doctrine](.aiad/doctrine/no-mercy-no-doubts.doctrine.md)
- [PSYCHO MODE Enforcement](.aiad/documentation/SIX_SIGMA_PSYCHO_MODE.md)
- [TamperGuard Protection](apps/prismatic/lib/prismatic/aiad/tamper_guard.ex)
- [Quality Gates Documentation](../../docs/AIAD_SIX_SIGMA.md)

---

## Approval

| Role | Name | Date |
|------|------|------|
| Supreme Command | ARCHER SUPREME | 2025-12-27 |
| Security Authority | PSYCHO MODE | 2025-12-27 |

---

*NO MERCY, NO DOUBTS - Quality gates are non-negotiable.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
