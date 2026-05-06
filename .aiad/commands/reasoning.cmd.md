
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

**MANDATORY FIRST ACTION** (binding for `/reasoning`):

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


# /reasoning - Command Specification

**Command**: `/reasoning` **Agent**: `reasoning-coordinator` **Category**: analysis **Priority**:
high

## Description

Multi-paradigm reasoning command for complex analysis combining Bayesian probabilistic inference,
Prolog logical derivation, and Lean4 formal verification through the NABLA Reasoning System.

## Command Specification

`command-spec yaml command-spec: id: "reasoning" name: "/reasoning" version: "1.0.0" agent: "reasoning-coordinator" invocation: prefix: "/" argument_hint: "[PROBLEM or CLAIM to analyze]" model: "claude-opus-4.5" tools: [Task, Read, Write, Edit, Bash, Grep, Glob] parameters: - name: "problem" position: 1 required: true type: "string" description: "The problem, claim, or question to analyze" - name: "--paradigms" required: false type: "array" default: ["bayesian", "logical"] values: ["bayesian", "logical", "formal", "all"] description: "Reasoning paradigms to employ" - name: "--confidence" required: false type: "float" default: 0.9 range: [0.5, 0.999] description: "Required confidence threshold" - name: "--formal" required: false type: "boolean" default: false description: "Enable formal verification for critical paths" - name: "--explain" required: false type: "boolean" default: true description: "Generate reasoning explanations" - name: "--trace" required: false type: "boolean" default: false description: "Include detailed proof traces" - name: "--timeout" required: false type: "integer" default: 30000 description: "Timeout in milliseconds" - name: "--output" required: false type: "string" values: ["json", "markdown", "summary"] default: "markdown" description: "Output format" metadata: category: "analysis" priority: "high" source: ".aiad/commands/reasoning.cmd.md" created_at: "2025-12-18" aiad_version: "2.0.0"`

## Agent Association

This command invokes the **reasoning-coordinator** agent (L2), which orchestrates: -
**bayesian-analyst** (L3) - Probabilistic reasoning - **prolog-reasoner** (L3) - Logical inference -
**formal-validator** (L3) - Formal verification

## Command Workflow


  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```
USER INPUT (Problem/Claim)
    |
PHASE 1: PROBLEM CLASSIFICATION
    |-- Analyze problem structure
    |-- Identify required paradigms
    |-- Assess complexity level
    |-- Determine confidence requirements
    |-- Route to appropriate agents
    |
PHASE 2: PARALLEL REASONING DISPATCH
    |
    +-- BAYESIAN ANALYST (if selected)
    |   |-- Prior estimation
    |   |-- Evidence weighting
    |   |-- Posterior calculation
    |   `-- Confidence intervals
    |
    +-- PROLOG REASONER (if selected)
    |   |-- Knowledge base query
    |   |-- Logical derivation
    |   |-- Constraint solving
    |   `-- Proof trace
    |
    +-- FORMAL VALIDATOR (if formal=true)
        |-- Specification generation
        |-- Theorem proving
        |-- Type checking
        `-- Certificate emission
    |
PHASE 3: RESULT FUSION
    |-- Combine paradigm results
    |-- Cross-validate conclusions
    |-- Propagate confidence
    |-- Resolve conflicts
    |
PHASE 4: EXPLANATION GENERATION
    |-- Generate unified explanation
    |-- Document reasoning path
    |-- Highlight key evidence
    |-- Present confidence breakdown
    |
PHASE 5: OUTPUT DELIVERY
    |-- Format results
    |-- Include traces if requested
    |-- Emit telemetry
    `-- Return to user
```

## Output Format

### Markdown Output (default)

```markdown
# Reasoning Analysis Results

## Summary
**Conclusion**: [conclusion statement]
**Confidence**: 94.2%
**Cross-Validated**: Yes

## Paradigm Contributions

### Bayesian Analysis
- **Posterior Probability**: 0.87
- **Confidence Interval**: [0.82, 0.92]
- **Key Evidence**:
  - Evidence A: +0.15 (high confidence)
  - Evidence B: +0.08 (medium confidence)

### Logical Derivation
- **Conclusion**: Valid
- **Proof Steps**: 5
- **Derivation**:
  1. From premise P1...
  2. Apply rule R1...
  3. Therefore...

### Formal Verification (if enabled)
- **Status**: Verified
- **Certificate ID**: CERT-xxx-xxx
- **Proof**: Machine-checked

## Reasoning Explanation
[Detailed explanation of how conclusion was reached]

## Confidence Breakdown
| Source | Contribution | Weight |
|--------|-------------|--------|
| Bayesian | 0.45 | 0.50 |
| Logical | 0.40 | 0.35 |
| Formal | 0.15 | 0.15 |
```

### JSON Output

```json
{
  "conclusion": "statement",
  "confidence": 0.942,
  "cross_validated": true,
  "paradigm_results": {
    "bayesian": {
      "posterior": 0.87,
      "confidence_interval": [0.82, 0.92],
      "evidence": [...]
    },
    "logical": {
      "valid": true,
      "proof_steps": 5,
      "trace": [...]
    },
    "formal": {
      "verified": true,
      "certificate_id": "CERT-xxx",
      "proof_hash": "..."
    }
  },
  "explanation": "...",
  "metadata": {
    "duration_ms": 245,
    "paradigms_used": ["bayesian", "logical"],
    "timestamp": "2025-12-18T10:00:00Z"
  }
}
```

## Usage Examples

### Example 1: Risk Assessment Analysis

```bash
/reasoning "Assess the fraud risk for entity with score 75 and threshold 80"

# Output:
# Reasoning Analysis Results
# ==========================
#
# Summary
# -------
# Conclusion: Entity is at elevated but compliant risk level
# Confidence: 91.3%
# Cross-Validated: Yes
#
# Paradigm Contributions
# ----------------------
# Bayesian: P(fraud | score=75) = 0.23 [0.18, 0.28]
# Logical: score(75) < threshold(80) => compliant
#
# Explanation: The entity's risk score of 75 falls below the
# threshold of 80, indicating technical compliance. Bayesian
# analysis suggests a 23% fraud probability, which is elevated
# but within acceptable bounds...
```

### Example 2: Compliance Verification with Formal Proof

```bash
/reasoning "Verify that risk score calculation satisfies non-negativity" --formal --confidence 0.999

# Output:
# Reasoning Analysis Results
# ==========================
#
# Summary
# -------
# Conclusion: Property VERIFIED with formal proof
# Confidence: 100% (formally verified)
# Certificate: CERT-2025-12-18-001
#
# Formal Verification
# -------------------
# Theorem: forall x : RiskScore, x.value >= 0
# Status: PROVEN
# Proof: By construction of RiskScore type
# Certificate Hash: SHA256:a1b2c3...
```

### Example 3: Multi-Paradigm Evidence Analysis

```bash
/reasoning "Analyze evidence for entity connection to sanctioned party" \
  --paradigms all \
  --explain \
  --trace

# Output includes full Bayesian posterior, logical derivation,
# and if critical, formal verification of the conclusion
```

### Example 4: Quick Probabilistic Assessment

```bash
/reasoning "What is the probability of insolvency given negative cash flow for 3 quarters?" \
  --paradigms bayesian \
  --output json

# Returns JSON with posterior probability and confidence intervals
```

## Success Criteria

| Criterion | Requirement | |-----------|-------------| | **Conclusion Delivery** | Clear,
actionable conclusion | | **Confidence Level** | Meets specified threshold | | **Cross-Validation**
| Results consistent across paradigms | | **Explanation Quality** | Comprehensive, interpretable | |
**Performance** | <5s for standard, <30s with formal | | **Auditability** | Complete trace available
|

## Error Handling

| Error | Cause | Resolution | |-------|-------|------------| | `PARADIGM_UNAVAILABLE` | Agent not
responding | Fallback to available paradigms | | `CONFIDENCE_UNMET` | Cannot achieve threshold |
Report best achievable confidence | | `FORMAL_TIMEOUT` | Proof too complex | Provide partial
verification | | `CROSS_VALIDATION_FAILED` | Paradigms disagree | Report conflict with details | |
`INSUFFICIENT_EVIDENCE` | Not enough data | Request additional evidence |

## Integration with NABLA

The `/reasoning` command is the primary interface to the NABLA Reasoning System:

```
/reasoning
    |
    v
reasoning-coordinator (L2)
    |
    +-- bayesian-analyst (L3) --> Bayesian.Engine
    +-- prolog-reasoner (L3) --> Prolog.Engine
    +-- formal-validator (L3) --> Lean4.Integration
    |
    v
Prismatic.Reasoning.Server (GenServer)
    |
    v
ETS Cache + Telemetry
```

## Quality Metrics

- **Command Latency**: <5s P99 (standard), <30s P99 (formal) - **Confidence Accuracy**: >95%
calibration - **Cross-Validation Rate**: 100% when multiple paradigms - **Explanation Coverage**:
100% of conclusions explained - **Formal Certificate Rate**: 100% when formal enabled

---

**Classification**: ANALYSIS | **Priority**: HIGH | **Agent**: reasoning-coordinator

*Multi-paradigm reasoning command for the NABLA Reasoning System - combining probabilistic, logical,
and formal verification for comprehensive analysis.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
