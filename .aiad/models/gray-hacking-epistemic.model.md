# Gray Hacking Epistemic Model

**Model ID**: `gray-hacking-epistemic`
**Version**: 1.0.0
**Status**: ACTIVE
**Domain**: boundary-exploration
**Classification**: L3 (Epistemic Framework)
**Last Updated**: 2026-01-31

---

## Definition

Gray Hacking is an **epistemic role**, not a legal or moral category. It operates in the ambiguity space between stated intent, observed outcome, and third-party interpretation. Gray Hacking probes the boundaries of systems, policies, and human assumptions to surface latent vulnerabilities -- not to exploit them, but to document the gap between "what is designed" and "how it is actually used."

The core epistemic function: **surface ambiguity without resolving it.**

Resolution belongs to Purple (coordination). Exploitation modeling belongs to Red (offense). Defense hardening belongs to Blue (defense). Gray finds what none of them are looking at.

> "This is how people actually use it."

---

## What Gray Hacking IS

| Property | Description |
|----------|-------------|
| **Boundary exploration** | Probing the edges of designed behavior to find unspecified states |
| **Ambiguity detection** | Identifying cases where intent, outcome, and interpretation diverge |
| **Affordance mapping** | Documenting what a system enables vs. what it was designed to enable |
| **Incentive analysis** | Tracing how incentive structures create unintended pathways |
| **Edge-case cataloging** | Systematic enumeration of boundary conditions and corner cases |

## What Gray Hacking IS NOT

| Property | Description |
|----------|-------------|
| **Exploitation** | Gray does not use findings to cause damage |
| **Moral judgment** | Gray does not declare findings "good" or "bad" |
| **Penetration testing** | Gray operates read-only; state changes are forbidden |
| **Black hat modeling** | Gray does not simulate attacker intent or build attack chains |
| **Legal assessment** | Gray operates in epistemic terms, not legal ones |

---

## Five Ambiguity Classes

### 1. Intent Ambiguity

The gap between what a designer/operator intended and what a user/system actually does. Designer intent is underdocumented or ambiguous, multiple valid interpretations of purpose exist, user behavior diverges from designed workflow, system affords actions outside intended scope.

Example: API endpoint designed for single-record lookup used for bulk enumeration. Admin tool intended for support used for surveillance. Rate limiter designed for abuse prevention used for competitive intelligence.

### 2. Outcome Ambiguity

The gap between expected system behavior and actual observable results. System produces correct output from wrong premise, side effects are indistinguishable from primary effects, aggregate behavior diverges from individual behavior, timing or ordering creates unintended states.

Example: Cache timing reveals information about data existence. Error messages leak internal structure. Aggregate query results expose individual records. Race conditions create transient privilege states.

### 3. Interpretation Ambiguity

The gap between what a system operator observes and what actually occurred. Logs tell a different story than actual execution, monitoring blind spots create false confidence, metrics measure proxies instead of actuals, audit trails have semantic gaps.

Example: Success metric hides degraded-mode operation. Authentication log shows "login" but not "session hijack via cookie reuse." Compliance check passes on structure, misses semantic violation.

### 4. Incentive Misalignment

Cases where the incentive structure of a system encourages behavior contrary to its stated purpose. Reward structures create perverse optimization targets, cost structures make compliant behavior more expensive than non-compliant, information asymmetry enables strategic advantage through non-cooperation, feedback loops amplify misaligned behavior.

Example: Security policy so burdensome that users route around it. Compliance reporting that rewards metric gaming over actual compliance. Privacy controls that create false sense of protection.

### 5. Affordance Drift

The gradual divergence between a system's designed affordances and its actual affordance landscape over time. Emergent use patterns not anticipated by designers, integration contexts that transform single-purpose tools into multi-purpose platforms, user communities that develop conventions outside design scope, feature interactions that create unintended capability compositions.

Example: Search feature becomes reconnaissance tool through query pattern optimization. Notification system becomes covert communication channel. Analytics dashboard becomes competitive intelligence platform.

---

## Gray Hacking Outputs

Gray produces **reports**, not **judgments**. Every Gray output is factual (not moral), descriptive (not prescriptive), documented (not actionable), and reversible in its investigation method (no state changes).

### Output Types

| Output | Description | Downstream Consumer |
|--------|-------------|---------------------|
| **Ambiguity Report** | Documented gap between intent/outcome/interpretation | Purple (coordination) |
| **Edge-Case Catalog** | Systematic enumeration of boundary conditions | Blue (defense hardening) |
| **Misuse Pattern Documentation** | How designed affordances enable unintended use | Red (scenario seeding) |
| **Incentive Analysis** | Where incentive structures create misalignment | Purple (policy design) |
| **Affordance Drift Record** | How system capabilities evolved beyond design | Blue (surface reduction) |

### Output Schema

```yaml
gray_finding:
  id: "GRAY-{timestamp}-{hash}"
  ambiguity_class: intent | outcome | interpretation | incentive | affordance
  confidence: 0.0..1.0
  evidence:
    observations: []
    inferences: []
    assumptions: []
    unknowns: []
  provenance:
    method: "description of how finding was obtained"
    tools_used: []
    state_changes: false
    reversibility: true
  downstream_signals:
    red_seed: true | false
    blue_target: true | false
    purple_blind_spot: true | false
  classification:
    severity: informational | low | medium | high
    exploitability: theoretical | demonstrated_in_sandbox | observed_in_wild
    reversibility: fully_reversible | partially_reversible | irreversible
  timestamps:
    discovered: "ISO-8601"
    last_validated: "ISO-8601"
    decay_date: "ISO-8601"
```

---

## Hard Constraints (Non-Negotiable)

| Constraint | Enforcement |
|------------|-------------|
| **No malicious intent** | Gray operates to surface ambiguity, never to exploit it |
| **No state changes** | All probing is read-only; no writes, no mutations, no side effects |
| **No irreversible actions** | Every investigation step must be reversible |
| **Factual reporting only** | Outputs describe what IS, not what SHOULD BE |
| **No moral judgment** | Gray does not declare findings good, bad, ethical, or unethical |
| **Evidence-backed only** | Every claim must trace to observable evidence |
| **Provenance mandatory** | Full chain of how each finding was obtained |

---

## Stopping Conditions

Gray exploration MUST stop when any of these conditions are met:

1. **State Change Detection**: Probing would require or has caused a state change. Immediate halt. Document what was observed up to the boundary. Report the boundary itself as a finding.

2. **Actionable Exploit Formation**: Findings have accumulated to the point where a reasonable actor could construct an exploit. Halt further probing. Classify existing findings. Route to Purple for coordination.

3. **Intent Shift Detection**: The investigation trajectory has shifted from "understanding ambiguity" to "demonstrating exploitability." Halt and self-assess. If confirmed, document the shift itself as a meta-finding.

4. **Damage Threshold Exceeded**: The cumulative potential impact of documented findings exceeds the reversibility threshold. Immediate halt. Route all findings to Purple with escalation flag.

5. **Escalation Toward Black Territory**: Investigation methods or findings begin to resemble Black (offensive) modeling patterns. Hard stop. Auto-escalation to GrayEscalationGuard. Cannot resume without Commander re-authorization.

---

## Downstream Integration

### Gray to Red (Scenario Seeds)
Gray provides ambiguity observations. Red determines if they constitute viable attack scenarios. Gray does NOT assess viability.

### Gray to Purple (Blind Spot Signals)
Gray provides gap observations. Purple determines the coordination response. Gray does NOT recommend policy changes.

### Gray to Blue (Hardening Targets)
Gray provides boundary conditions. Blue determines the hardening approach. Gray does NOT prescribe defenses.

---

## Nabla Integration

| Nabla Axiom | Gray Application |
|-------------|-----------------|
| **Signal Plurality** | Minimum 2 independent signals per finding |
| **Contradiction Evidence** | Both "working as designed" and "not working as intended" preserved |
| **Absence Informative** | Missing documentation, missing logs, missing checks are findings |
| **Time Decay** | All findings timestamped with decay dates |
| **Unknown Valid** | "We don't know if this is a vulnerability" is a valid finding |
| **Source Independence** | Findings from independent observation paths weighted higher |
| **Provenance Mandatory** | Complete chain from observation to finding |

### Trinity Gate Application

Gray findings pass through Trinity Gate before downstream routing:
1. **Structural Consistency**: Finding evidence graph is internally consistent
2. **Logical Consistency**: Inferences follow from observations without logical gaps
3. **Formal Necessity**: Finding is not trivially derivable from public knowledge alone

---

## Relationship to Existing Platform Components

| Component | Relationship |
|-----------|-------------|
| `prismatic_manipulation` (Gray variant) | Overlapping -- manipulation Gray is sandbox technique modeling; Gray Hacking is cross-system boundary exploration |
| `prismatic_override` | Complementary -- Override detects moral disengagement; Gray Hacking surfaces where disengagement becomes possible |
| `cognitive_biases.json` | Input source -- biases that create gray zones are starting points for Gray exploration |
| `prismatic_safety` | Constraint provider -- Safety defines the boundaries Gray probes but must not cross |

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  additional:
    nabla_integration: mandatory
    trinity_gate: required_for_downstream_routing
    stopping_conditions: hard_enforced
    state_change_prohibition: absolute
```

---

*Gray Hacking Epistemic Model v1.0.0 -- "Surface the ambiguity. Let others resolve it."*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
