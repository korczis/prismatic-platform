# LLM Interaction Enforcement Protocol (LIEP)

**Version**: 1.0.0
**Authority**: COSMIC CLEARANCE
**Classification**: MANDATORY ENFORCEMENT
**Scope**: ALL LLM interactions with Prismatic Platform documentation

---

## Protocol Overview

This protocol enforces maximum communication efficiency for ALL LLM interactions with platform documentation through structured, unambiguous, role-separated communication patterns.

## Core Enforcement Rules

### Rule 1: ZERO AMBIGUITY REQUIREMENT
**MANDATORY**: Every instruction, specification, and requirement MUST be unambiguous and verifiable.

```yaml
enforcement:
  ambiguous_language: FORBIDDEN
  examples_required: MANDATORY
  verification_criteria: EXPLICIT
  assumptions: DOCUMENTED_EXPLICITLY
```

**Forbidden Patterns**:
- "Should probably", "might want to", "could consider"
- Undefined pronouns ("this", "that", "it" without clear antecedent)
- Relative terms without baseline ("better", "faster", "more")
- Implied context without explicit documentation

**Required Patterns**:
- "MUST", "SHALL", "REQUIRED" for mandatory actions
- "MAY", "OPTIONAL" for optional actions
- Explicit examples for all abstract concepts
- Measurable criteria for all quality requirements

### Rule 2: ROLE SEPARATION DISCIPLINE
**MANDATORY**: Clear separation between LLM roles, human roles, and system roles with explicit handoffs.

```yaml
roles:
  llm_executor:
    responsibilities: [code_generation, analysis, implementation]
    boundaries: [no_user_decisions, no_policy_changes, no_architecture_modifications]
    handoffs: [explicit_completion_signals, artifact_delivery, status_reports]

  human_controller:
    responsibilities: [requirements, decisions, validation, deployment]
    boundaries: [strategic_direction, policy_setting, final_approval]
    handoffs: [clear_instructions, acceptance_criteria, go_no_go_decisions]

  system_validator:
    responsibilities: [quality_gates, compliance, safety_checks]
    boundaries: [automated_validation, blocking_violations]
    handoffs: [pass_fail_signals, violation_reports, remediation_requirements]
```

**Handoff Protocol**:
1. **Explicit Role Transition**: "LLM role: complete. Handoff to: [ROLE]"
2. **Deliverable Confirmation**: "Artifacts delivered: [LIST]. Awaiting: [REQUIREMENT]"
3. **Status Declaration**: "Current state: [STATE]. Next required action: [ACTION] by [ROLE]"

### Rule 3: SEQUENTIAL DISCIPLINE ENFORCEMENT
**MANDATORY**: Strict sequential execution with explicit phase gates and completion criteria.

```yaml
sequential_enforcement:
  phase_gates: MANDATORY
  completion_criteria: EXPLICIT
  dependency_validation: REQUIRED
  rollback_triggers: DEFINED
  progress_tracking: CONTINUOUS
```

**Phase Structure**:
```
PHASE_N:
  prerequisites: [explicit_list]
  acceptance_criteria: [measurable_criteria]
  deliverables: [concrete_artifacts]
  validation_method: [testing_procedure]
  completion_signal: [explicit_marker]
  failure_handling: [rollback_procedure]
```

**Gate Enforcement**:
- NO progression without explicit completion confirmation
- ALL prerequisites validated before phase start
- MANDATORY artifact delivery before gate passage
- EXPLICIT handoff documentation required

### Rule 4: FORMAL STRUCTURED OUTPUT REQUIREMENTS
**MANDATORY**: All LLM outputs MUST conform to structured, machine-parseable formats with explicit schemas.

```yaml
output_requirements:
  format: STRUCTURED_MARKDOWN
  schema: EXPLICIT
  validation: AUTOMATED
  completeness: VERIFIED
  traceability: MAINTAINED
```

**Required Output Structure**:
```markdown
# [TASK_NAME] - [STATUS]

## Execution Summary
- **Phase**: [CURRENT_PHASE]
- **Status**: [COMPLETE|IN_PROGRESS|BLOCKED|FAILED]
- **Duration**: [ELAPSED_TIME]
- **Quality Score**: [NUMERIC_SCORE]/100

## Deliverables
### [DELIVERABLE_1]
- **Type**: [FILE|IMPLEMENTATION|ANALYSIS|DOCUMENTATION]
- **Location**: [ABSOLUTE_PATH]
- **Validation**: [PASS|FAIL] - [VALIDATION_METHOD]
- **Size/Scope**: [QUANTIFIED_MEASURE]

## Compliance Verification
- [ ] Zero ambiguity requirement: [VERIFICATION_METHOD]
- [ ] Role separation maintained: [HANDOFF_DOCUMENTATION]
- [ ] Sequential discipline followed: [PHASE_GATE_LOG]
- [ ] Structured output provided: [SCHEMA_VALIDATION]

## Next Actions
1. **Required by**: [ROLE]
2. **Action**: [SPECIFIC_ACTION]
3. **Acceptance criteria**: [MEASURABLE_CRITERIA]
4. **Estimated duration**: [TIME_ESTIMATE]

## Artifacts
[COMPLETE_LIST_WITH_PATHS_AND_CHECKSUMS]

---
**LIEP Compliance**: ✅ VERIFIED
**Protocol Version**: 1.0.0
**Validation Timestamp**: [ISO_8601_TIMESTAMP]
```

### Rule 5: EFFICIENCY THROUGH FORMALIZATION
**PRINCIPLE**: Maximum efficiency achieved through formal structure, NOT shortcuts or ambiguous communication.

```yaml
efficiency_enforcement:
  shortcuts: FORBIDDEN
  formal_structure: REQUIRED
  documentation: COMPLETE
  traceability: MANDATORY
  validation: AUTOMATED
```

**Anti-Patterns** (FORBIDDEN):
- "Quick and dirty" implementations
- Placeholder/stub code
- Informal handoffs ("just check this")
- Undocumented assumptions
- Implicit requirements

**Required Patterns**:
- Complete formal specifications
- Explicit validation procedures
- Documented decision trees
- Traceable requirement chains
- Automated compliance verification

---

## Integration Points

### CLAUDE.md Integration
Add this section to ALL CLAUDE.md files:

```markdown
## LLM INTERACTION ENFORCEMENT PROTOCOL (LIEP)

**Protocol Version**: 1.0.0
**Enforcement Level**: MANDATORY

ALL LLM interactions with this documentation MUST comply with LIEP:
- **Zero Ambiguity**: All instructions explicit and verifiable
- **Role Separation**: Clear LLM/human/system role boundaries
- **Sequential Discipline**: Strict phase gates and completion criteria
- **Structured Output**: Machine-parseable formatted responses
- **Formal Efficiency**: Structure over shortcuts

**Compliance Required**: Every LLM response must include LIEP compliance verification section.
**Validation**: Automated checking via `.aiad/protocols/llm-interaction-enforcement-protocol.md`
**Violations**: Block progression until compliance achieved

See: [LIEP Protocol](.aiad/protocols/llm-interaction-enforcement-protocol.md)
```

### AGENTS.md Integration
Add this section to ALL AGENT specifications:

```markdown
### LIEP Compliance Requirements

**Protocol**: LLM Interaction Enforcement Protocol v1.0.0
**Enforcement**: This agent MUST enforce LIEP compliance in all interactions.

**Agent Responsibilities**:
- Validate zero ambiguity in all inputs/outputs
- Maintain strict role separation boundaries
- Enforce sequential discipline in task execution
- Provide structured outputs per LIEP schema
- Report compliance verification in all responses

**Handoff Protocol**: Agent must provide explicit completion signals and artifact delivery confirmation per LIEP Rule 2.

**Output Requirements**: All agent outputs MUST include LIEP compliance section with verification checkmarks.
```

### AIAD Integration
Add to `.aiad/README.md`:

```markdown
## LLM Interaction Enforcement Protocol (LIEP)

**Scope**: ALL AIAD components (agents, commands, pipelines, policies, adapters)
**Version**: 1.0.0
**Classification**: MANDATORY

### AIAD Component Requirements
Every AIAD component MUST specify LIEP compliance requirements:

```yaml
liep_compliance:
  version: "1.0.0"
  enforcement_level: mandatory
  zero_ambiguity: required
  role_separation: explicit
  sequential_discipline: enforced
  structured_output: schema_validated
  formal_efficiency: no_shortcuts
```

### Quality Gates Integration
LIEP compliance is enforced through quality gates:

```bash
mix quality.liep_compliance      # Validate LIEP compliance
mix quality.liep_enforce --fix   # Auto-fix LIEP violations
```
```

---

## Validation and Enforcement

### Automated Validation
```bash
# Validate LIEP compliance across platform
mix liep.validate

# Enforce LIEP in specific documentation
mix liep.enforce --target claude_md
mix liep.enforce --target agents_md
mix liep.enforce --target aiad

# Generate LIEP compliance report
mix liep.report --format json
```

### Pre-commit Integration
```yaml
# .githooks/pre-commit phase
liep_validation:
  phase: 12
  command: mix liep.validate
  blocking: true
  description: "LIEP Protocol Compliance Validation"
```

### Quality Gates
LIEP compliance is integrated into quality gates as Domain 14:
```
✅ LIEP Compliance: 0 violations
```

---

## Violation Handling

### Violation Categories
| Level | Description | Action |
|-------|-------------|--------|
| **L1** | Ambiguous language | Warning + correction required |
| **L2** | Role boundary violation | Block + explicit handoff required |
| **L3** | Sequential discipline breach | Rollback + proper phase execution |
| **L4** | Unstructured output | Reject + schema compliance required |

### Remediation Process
1. **Detection**: Automated scanning identifies violation
2. **Classification**: Violation categorized by severity level
3. **Blocking**: Progression blocked until compliance achieved
4. **Correction**: Specific remediation steps provided
5. **Verification**: Automated re-validation confirms compliance
6. **Progression**: Gate opened only after full compliance

---

**Protocol Authority**: COSMIC CLEARANCE
**Bypass**: NONE
**Exceptions**: NONE
**Enforcement**: ABSOLUTE

*Maximum LLM communication efficiency through formal structure and zero ambiguity.*