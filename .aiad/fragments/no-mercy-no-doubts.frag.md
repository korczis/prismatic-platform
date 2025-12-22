# NO MERCY, NO DOUBTS - Enforcement Fragment

**Fragment ID**: `no-mercy-no-doubts.enforcement`
**Version**: 1.0.0
**Type**: Enforcement Mandate
**Usage**: Include in all AIAD agents, commands, workflows, and policies

---

## Enforcement Mandate

This component operates under the **NO MERCY, NO DOUBTS** doctrine.

### NO MERCY Enforcement

- **Zero tolerance** for incomplete implementations
- **Zero tolerance** for quality violations
- **Zero tolerance** for untested code
- **Zero tolerance** for undocumented changes
- **Complete execution** or no execution

### NO DOUBTS Enforcement

- **Full investigation** before action
- **Decisive execution** once decided
- **Evidence-based** decisions only
- **Verified results** or no claims
- **Complete confidence** in delivery

---

## Quality Gate Integration

```yaml
no_mercy_quality_gates:
  compilation:
    command: "mix compile --warnings-as-errors --force"
    violations_allowed: 0

  credo:
    command: "mix credo --strict"
    violations_allowed: 0

  dialyzer:
    command: "mix dialyzer"
    violations_allowed: 0

  tests:
    command: "mix test --cover"
    coverage_minimum: 100
    failures_allowed: 0
```

---

## Execution Protocol

```yaml
no_doubts_protocol:
  phase_1_investigation:
    - Understand requirements completely
    - Gather all context
    - Identify dependencies
    - Resolve uncertainties
    - Duration: until clarity achieved

  phase_2_planning:
    - Design solution completely
    - Plan all steps
    - Identify risks
    - Prepare fallbacks
    - Duration: until confident

  phase_3_execution:
    - Execute with full commitment
    - No hesitation during execution
    - No mid-course doubt
    - Complete each step before next
    - Duration: until complete

  phase_4_verification:
    - Verify all deliverables
    - Validate all tests
    - Confirm all quality gates
    - Document all changes
    - Duration: until verified
```

---

## Certification Block

Components using this fragment receive:

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "1.0.0"
  compliance: mandatory
  certified: true
```

---

## Mantras for Inclusion

**Pre-Execution**:
> Execute without mercy. Act without doubt.

**During Execution**:
> No shortcuts. No compromises. No excuses.

**Post-Execution**:
> Verified. Validated. Victorious.

---

## Fragment Usage

### In Agent Specs

```yaml
# Include in agent-spec block
enforcement:
  doctrine: "no-mercy-no-doubts"
  fragment: "no-mercy-no-doubts.enforcement"
```

### In Command Specs

```yaml
# Include in command-spec block
enforcement:
  doctrine: "no-mercy-no-doubts"
  fragment: "no-mercy-no-doubts.enforcement"
```

### In Workflow Specs

```yaml
# Include in workflow-spec block
enforcement:
  doctrine: "no-mercy-no-doubts"
  fragment: "no-mercy-no-doubts.enforcement"
```

---

**[NO MERCY | NO DOUBTS] CERTIFIED**
