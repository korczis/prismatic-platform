
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/quality-enforce`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /quality-enforce - Mandatory Progressive Quality Debt Elimination

**MANDATORY command for progressive quality debt elimination and regression test enforcement**

**Enforcement Level**: P0 - ABSOLUTE MANDATORY **Authority**: Platform-wide quality governance

## Machine-Readable Specification

`command-spec yaml id: "quality-enforce" version: "1.0.0" name: "/quality-enforce" description: "Mandatory progressive quality debt elimination with regression test enforcement" usage: "/quality-enforce [phase] [scope]" parameters: - name: "phase" type: "string" required: false description: "Quality enforcement phase (assessment|elimination|verification)" default: "full" values: ["assessment", "elimination", "verification", "full"] - name: "scope" type: "string" required: false description: "Enforcement scope (todos|warnings|all)" default: "all" values: ["todos", "warnings", "static_analysis", "all"] agent: "quality-enforcement-commander.v1" pipeline: "pipelines/quality-enforcement.pipe.md" policies: ["policies/quality.md"] quality_gates: ["progressive_elimination", "regression_tests", "zero_warnings"] metadata: priority: 1 enforcement: "mandatory" escalation: "supreme_command"`

## Command Overview

**PRIMARY FUNCTION**: Execute mandatory progressive quality debt elimination

**OPERATIONAL MODES**: - **Assessment**: Calculate current Quality Debt Points (QDP) and determine
required elimination quota - **Elimination**: Implement fixes for selected quality debt items with
regression tests - **Verification**: Verify all quality gates pass and document results - **Full**:
Complete end-to-end progressive elimination workflow

## Usage Examples

### Complete Progressive Elimination

```bash
# Execute full progressive elimination workflow
/quality-enforce

# Same as:
/quality-enforce full all

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

### Targeted Quality Operations

```bash
# Focus on TODO elimination only
/quality-enforce elimination todos

# Focus on static analysis warnings
/quality-enforce elimination warnings

# Assessment only (calculate QDP and quota)
/quality-enforce assessment

# Verification only (check quality gates)
/quality-enforce verification
```

### Emergency Quality Operations

```bash
# Crisis phase elimination (>500 QDP)
/quality-enforce elimination all --crisis

# Final push (eliminate ALL remaining debt)
/quality-enforce elimination all --final-push
```

## Progressive Elimination Workflow

### Phase 1: Assessment

**Automatic QDP calculation**:

```
1. Scan for TODOs: find . -name "*.ex" | xargs grep -n "# TODO"
2. Run static analysis: mix credo --strict
3. Calculate QDP: (todos × 2) + (violations × 1.5)
4. Determine phase and quota based on total QDP
```

### Phase 2: Elimination

**Adaptive scaling application**: - **>500 QDP**: Crisis phase → eliminate 30 QDP minimum -
**300-500 QDP**: Aggressive phase → eliminate 20 QDP minimum - **150-300 QDP**: Accelerated phase →
eliminate 15 QDP minimum - **75-150 QDP**: Standard phase → eliminate 10 QDP minimum - **<75 QDP**:
Final push → eliminate ALL remaining

### Phase 3: Verification

**Mandatory quality gate verification**:

```bash
# Compilation verification
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors

# Quality gate verification
mix credo --strict
mix quality.gates
mix test --cover
```

## Regression Test Enforcement

**MANDATORY for ALL quality debt elimination**:

1. ✅ Create failing test reproducing any eliminated issue 2. ✅ Implement comprehensive test coverage
3. ✅ Include edge cases and boundary conditions 4. ✅ Verify test fails before fix, passes after fix
5. ✅ Add to CI/CD pipeline for regression prevention

## Output & Reporting

**Generated artifacts**: - **Elimination Report**:
`.claude/quality-debt-eliminations/YYYY-MM-DD-quality-enforce-eliminations.md` - **QDP Calculation
Log**: Detailed before/after QDP calculations - **Test Coverage Report**: Evidence of regression
test implementation - **Quality Metrics**: Platform quality score progression

## Integration with Platform

**ENFORCES**: - Progressive elimination requirements from `policies/quality.md` - Regression test
requirements for ALL fixes - Platform-wide quality score progression

**ESCALATES TO**: - `archer-supreme` for impossible quality missions - `supreme-command` for
platform-wide quality violations

**COORDINATES WITH**: - `qa-testing-specialist` for comprehensive testing strategy -
`code-review-specialist` for code quality assessment

## Error Handling

**Command Failures**: - **Quality gates fail**: Task marked INCOMPLETE, escalation to Supreme
Command - **Regression tests missing**: MANDATORY implementation before continuation - **QDP quota
not met**: Task marked INCOMPLETE until quota satisfied

**Critical Violations**: - **Quality debt increases**: IMMEDIATE escalation to Supreme Command -
**Regression detected**: MANDATORY root cause analysis and enhanced coverage

## Compliance & Audit

**MANDATORY compliance**: - ALL tasks using this command MUST complete progressive elimination - NO
exceptions for quality requirements - ABSOLUTE enforcement of regression test coverage

**Audit trail**: - Complete QDP calculations with timestamps - Evidence of eliminated debt items -
Proof of regression test implementation - Quality gate verification results

---

**ENFORCEMENT NOTICE**: This command enforces ABSOLUTE quality requirements. NO task is complete
without satisfying progressive elimination and regression test requirements. Quality violations will
be escalated to Supreme Command.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
