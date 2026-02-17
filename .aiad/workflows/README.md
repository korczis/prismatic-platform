# Workflows Directory

This directory contains workflow specifications for AIAD multi-step operations.

**Doctrine**: All workflows operate under **NO MERCY, NO DOUBTS** enforcement.

---

## NO MERCY, NO DOUBTS Requirement

Every workflow MUST:
- Execute without mercy (each step complete before next, no shortcuts)
- Act without doubt (quality gates at every transition, full verification)
- Include the enforcement block in workflow-spec

---

## Structure

Each workflow is defined in a `.workflow.md` file with the following structure:

```markdown
# Workflow Name

Human-readable description of what this workflow does.

\```workflow-spec yaml
id: "workflow-name"
version: "1.0.0"
name: "Workflow Name"
description: "Short description"
steps:
  - id: "step-1"
    name: "Step One"
    action: "action_to_perform"

  - id: "step-2"
    name: "Step Two"
    action: "action_to_perform"
    depends_on: ["step-1"]

# MANDATORY: NO MERCY, NO DOUBTS enforcement
enforcement:
  doctrine: "no-mercy-no-doubts"
  step_validation: mandatory
  partial_completion: rejected
  quality_gates_per_step: true
\```

## Execution

Details about workflow execution here.
```

---

## Enforcement Mantras

**Pre-Execution**: "I will execute without mercy. I will act without doubt."
**During Execution**: "No shortcuts. No compromises. No excuses."
**Post-Execution**: "Verified. Validated. Victorious."

---

## Workflow Execution Protocol

```yaml
no_doubts_workflow_protocol:
  step_execution:
    - Validate step prerequisites
    - Execute step completely
    - Verify step outputs
    - Quality gate check
    - Proceed to next step only on success

  failure_handling:
    - No partial completion allowed
    - Failed step = failed workflow
    - Full restart required after failure
    - Root cause analysis mandatory
```

---

## Adding New Workflows

1. Create a new `.workflow.md` file
2. Include the `workflow-spec` code block with required fields
3. **MANDATORY**: Include `enforcement` block with `doctrine: "no-mercy-no-doubts"`
4. Define all steps with clear dependencies
5. Run `aiad index` to rebuild the registry
6. Verify with `aiad doctor`

---

**[NO MERCY | NO DOUBTS] CERTIFIED**

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
