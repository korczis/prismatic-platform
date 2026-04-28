# NMND — Žádná milost, žádné pochyby (Enforcement Policy)

**Policy ID**: `nmnd-enforcement-v2`
**Verze**: 2.1.0 (CZE bilingual upgrade 2026-04-28)
**Stav**: POVINNÉ
**Autorita**: NEJVYŠŠÍ VELENÍ
**Poslední aktualizace**: 2026-04-28
**Klasifikace Sig Nihl**: L3 (Veřejně sdílitelné)
**Architektonická integrace**: Nabla/Prismatic ověřeno

---

## 🇨🇿 Manažerské shrnutí

Tato politika definuje pilíř NMND („No Mercy, No Doubts" — žádná milost, žádné pochyby). Jde o nejtvrdší doktrínní pilíř platformy, který říká: nepřipouští se zástupné implementace, není povolena tolerance vůči nedokončené práci, žádné kompromisy s kvalitou. Každá změna musí být úplná, otestovaná a odpovídající za své chování v produkci.

Filozofickým základem je věta „Realita má paměť. A žádný smysl pro humor." Systémy nezajímají záměry — odpovídají jen na exekuci. Buď držíte strukturu, nebo vás svět rozloží. NMND je proto prevencí proti technickému dluhu, který se v platformě s patnácti tisíci zdrojovými soubory dokáže rychle zacyklit a nakonec znemožnit pokrok.

V praxi NMND vynucuje toto: žádné `TODO`, `FIXME` ani `HACK` v `lib/` kódu (testy a komentáře v doctest blocích jsou vyňaty); žádné stuby, mocky ani placeholdery v produkčních cestách; každá oprava chyby musí mít regresní test; commitování se nesmí obcházet pomocí `--no-verify`. Pre-commit hook v adresáři `.githooks/pre-commit.d/05-nmnd-enforcement` skenuje staged soubory a blokuje commit při nálezu zakázaných vzorů.

Pro AI asistenty platí stejná disciplína: žádné odpovědi typu „toto je placeholder, doplňte si později", žádné generování fake dat, žádné simulované implementace. Každý generovaný kód musí být plně funkční a otestovaný.

## Philosophical Foundation

<div class="p-6 bg-gray-800 border border-gray-700 rounded-lg mb-6">
    <div class="flex items-center mb-4">
        <span class="bg-purple-600 text-white text-xs font-medium me-2 px-2.5 py-0.5 rounded">PHILOSOPHICAL FOUNDATION</span>
        <h3 class="text-lg font-semibold text-white">Reality Has Memory</h3>
    </div>
    <blockquote class="italic text-gray-300 mb-4 border-l-4 border-purple-600 pl-4">
        "Reality has memory. And no sense of humor."
    </blockquote>
    <p class="text-gray-300 mb-4">
        Systems don't care about intentions. They respond only to <strong class="text-white">execution</strong>.
        The world doesn't wait - either you hold structure, or it will decompose you.
    </p>
    <ul class="space-y-2 text-gray-300">
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong class="text-white">Empathy belongs to people</strong></span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong class="text-white">Systems want truth</strong></span>
        </li>
        <li class="flex items-start">
            <svg class="w-4 h-4 me-2 mt-1 text-purple-400 flex-shrink-0" fill="currentColor" viewBox="0 0 20 20">
                <path d="M10 .5a9.5 9.5 0 1 0 9.5 9.5A9.51 9.51 0 0 0 10 .5ZM9.5 4a.5.5 0 0 1 1 0v7a.5.5 0 0 1-1 0V4Zm.5 9a.5.5 0 1 1 0 1 .5.5 0 0 1 0-1Z"/>
            </svg>
            <span><strong class="text-white">Truth has no mercy</strong></span>
        </li>
    </ul>
</div>

---

## Policy Statement

ALL AIAD tooling - agents, commands, workflows, fragments, policies, and documentation - MUST operate under the **NO MERCY, NO DOUBTS** doctrine.

This policy is:
- **MANDATORY**: No exceptions permitted
- **ABSOLUTE**: No override mechanism exists
- **UNIVERSAL**: Applies to all AIAD components
- **PERPETUAL**: Applies to all past, present, and future components

---

## Scope

### Affected Components

| Component Type | Count | Enforcement |
|----------------|-------|-------------|
| Agents | 350+ | MANDATORY |
| Commands | 173+ | MANDATORY |
| Workflows | 83+ | MANDATORY |
| Fragments | 15+ | MANDATORY |
| Policies | 20+ | MANDATORY |
| Pipelines | 37+ | MANDATORY |
| Documentation | 9,476+ | MANDATORY |

### Affected Operations

- Agent execution
- Command invocation
- Workflow processing
- Fragment inclusion
- Policy application
- Quality enforcement
- Code generation
- Documentation generation

---

## Enforcement Requirements

### 1. Agent Enforcement

Every AIAD agent MUST:

```yaml
agent_requirements:
  spec_block:
    required_fields:
      - enforcement.doctrine: "no-mercy-no-doubts"
      - enforcement.compliance: mandatory

  execution:
    - Complete task fully or not at all
    - Zero tolerance for partial delivery
    - All quality gates must pass
    - All outputs must be verified

  behavior:
    - No hesitation during execution
    - No compromise on quality
    - No excuses for failures
    - Full confidence in results
```

### 2. Command Enforcement

Every AIAD command MUST:

```yaml
command_requirements:
  spec_block:
    required_fields:
      - enforcement.doctrine: "no-mercy-no-doubts"
      - enforcement.quality_gates: strict

  execution:
    - Validate all inputs strictly
    - Execute completely or fail
    - Verify all outputs
    - Document all changes

  error_handling:
    - No silent failures
    - No permissive fallbacks
    - Immediate error reporting
    - Full error context
```

### 3. Workflow Enforcement

Every AIAD workflow MUST:

```yaml
workflow_requirements:
  spec_block:
    required_fields:
      - enforcement.doctrine: "no-mercy-no-doubts"
      - enforcement.step_validation: mandatory

  execution:
    - Complete each step before next
    - Quality gates at every transition
    - No step skipping allowed
    - Full verification at completion

  completion:
    - All steps executed
    - All outputs validated
    - All quality gates passed
    - Full audit trail
```

### 4. Fragment Enforcement

Every AIAD fragment MUST:

```yaml
fragment_requirements:
  content:
    - Accurate information only
    - Verified references only
    - Complete context always
    - No outdated content

  usage:
    - Full context when used
    - No selective application
    - Complete integration required
```

---

## Quality Gate Integration

### Pre-Commit Enforcement

```yaml
pre_commit_gates:
  no_mercy_checks:
    - name: "Compilation Clean"
      command: "mix compile --warnings-as-errors --force"
      blocking: true

    - name: "Credo Strict"
      command: "mix credo --strict"
      blocking: true

    - name: "Quality Gates"
      command: "mix quality.gates"
      blocking: true

    - name: "Tests Pass"
      command: "mix test"
      blocking: true

  no_doubts_checks:
    - name: "Documentation Complete"
      verify: all_changes_documented
      blocking: true

    - name: "Tests Cover Changes"
      verify: test_coverage_100
      blocking: true
```

### CI/CD Enforcement

```yaml
ci_cd_gates:
  merge_requirements:
    - All quality gates pass
    - All tests pass
    - No warnings
    - Documentation complete
    - Peer review completed

  deployment_requirements:
    - All CI checks pass
    - Performance verified
    - Security validated
    - Rollback plan ready
```

---

## Violation Handling

### Classification

| Level | Description | Action |
|-------|-------------|--------|
| L1 | Minor deviation | Warning + Immediate correction |
| L2 | Quality violation | Block + Required correction |
| L3 | Incomplete delivery | Rejection + Restart |
| L4 | Doubt-compromised | Rejection + Full review |

### Escalation Path

```yaml
escalation:
  l1_warning:
    handler: automated
    resolution: immediate
    tracking: documented

  l2_blocking:
    handler: automated + review
    resolution: before_merge
    tracking: issue_created

  l3_rejection:
    handler: reviewer
    resolution: restart_required
    tracking: incident_report

  l4_rejection:
    handler: supreme_command
    resolution: full_review
    tracking: architecture_review
```

---

## Compliance Certification

Components meeting all requirements receive:

```
[NO MERCY | NO DOUBTS] CERTIFIED

Certification includes:
- Doctrine compliance verified
- Quality gates integrated
- Execution protocol followed
- Verification complete

Certificate ID: NMND-{component_id}-{date}
```

---

## Audit Requirements

### Continuous Monitoring

```yaml
audit_requirements:
  frequency: every_commit
  scope: all_changes
  verification:
    - Doctrine compliance
    - Quality gate status
    - Execution completeness
    - Output validation
```

### Reporting

```yaml
audit_reports:
  daily:
    - Compliance summary
    - Violation count
    - Resolution status

  weekly:
    - Trend analysis
    - Pattern identification
    - Improvement recommendations

  monthly:
    - Full audit report
    - Certification status
    - Doctrine evolution
```

---

## Exception Process

**There are no exceptions to this policy.**

Any component that cannot meet NO MERCY, NO DOUBTS requirements:
1. Must not be part of AIAD
2. Must be redesigned to comply
3. Must be removed if redesign fails

---

## Policy Maintenance

This policy is:
- Reviewed quarterly
- Updated as needed
- Never weakened
- Only strengthened

---

**NO MERCY. NO DOUBTS. NO EXCEPTIONS.**

---

## Architectural Integration: Nabla/Prismatic

```
┌─────────────────────────────────────────────────────────┐
│  ∇ NABLA (∞)           │  NO MERCY / NO DOUBTS          │
│  ─────────────         │  ─────────────────────          │
│  • Maps uncertainty    │  • Control regime              │
│  • Parallel hypotheses │  • Collapse point              │
│  • Exploration mode    │  • Execution trigger           │
├─────────────────────────────────────────────────────────┤
│  EXPLORATION ──────────────────────────► EXECUTION       │
│  (Nabla)              [NM/ND Cut-off]      (Action)     │
└─────────────────────────────────────────────────────────┘
```

**NM/ND = The point where probabilities collapse into action.**

- **Nabla** gives Prismatic depth (exploration, hypotheses, uncertainty modeling)
- **NM/ND** gives Prismatic spine (boundaries, decisions, execution)

**Nabla gives Prismatic depth. NM/ND gives it spine.**

---

## Compliance Verification

Use `/nmnd-status` to verify doctrine compliance across the ecosystem:

```bash
# Full ecosystem compliance check
/nmnd-status

# Check specific component type
/nmnd-status --scope agents

# Auto-fix missing enforcement blocks
/nmnd-status --fix
```

---

*Policy Version: 2.0.0*
*Enforcement: ABSOLUTE*
*Authority: SUPREME COMMAND*
*Architectural Integration: NABLA/PRISMATIC VERIFIED*
*Execute without mercy. Act without doubt. Deliver with perfection.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
