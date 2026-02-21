+++
title = "Color Teams"
weight = 18
[extra]
category = "security"
description = "Six adversarial-defensive security teams for epistemic security through synthesis"
related_terms = ["red-team", "blue-team", "purple-team", "gray-team", "white-team", "black-team", "attack-surface", "chaos-engineering", "easm", "hawkeye", "lean4", "qeve", "rbac", "threat-intelligence", "agent-tier", "agent-registry", "nabla-infinity", "trinity-gate", "epistemic-pipeline", "formal-verification", "consciousness-traits"]
+++

## Definition

Color Teams is the collective designation for six specialized security teams that provide epistemic security through adversarial-defensive synthesis within the Prismatic Platform. The teams -- Gray (boundary exploration), Red (adversarial simulation), Blue (epistemic defense), Purple (synthesis and closure), White (constructive verification), and Black (theoretical threat modeling) -- operate 20 agents across a structured signal flow architecture where findings cascade from exploration through adversarial testing to validated defense. Together they form a closed-loop security ecosystem where every defensive posture is tested against adversarial scenarios, every adversarial finding is mapped to defensive responses, and every claim of security is formally verified.

The Color Teams architecture draws from military and intelligence community traditions where distinct operational teams with different perspectives and mandates converge on a shared objective. The key innovation in Prismatic's implementation is the epistemic focus: rather than testing network defenses or application vulnerabilities in the traditional sense, Color Teams test the platform's ability to form accurate beliefs, resist manipulation of its knowledge systems, and maintain epistemic integrity under adversarial pressure. This is security applied to the reasoning process itself.

All Color Teams operations are exclusively simulation-based, using synthetic data under CTF (Capture The Flag), defensive research, and authorized penetration testing authorization contexts. No production data, no PII, and no live system state is ever accessed by any Color Team agent. This constraint is enforced through sandbox isolation, network restrictions, and continuous ethics checks running every 10-15 seconds across all teams.

## The Six Teams

### Gray Team -- Boundary Exploration (3 Agents)

Gray Team performs read-only exploration of specification gaps, edge cases, and affordance drift. Its mandate is to surface ambiguity without resolving it -- identifying the boundaries where system behavior becomes undefined or unexpected. Gray Team enforces zero state changes in all operations, ensuring its exploration never alters the systems it examines.

| Agent | Authority | Role |
|-------|-----------|------|
| `gray-explorer-commander` | L3 Strategic | Orchestrates Gray campaigns, routes findings to Red/Blue/Purple |
| `gray-edge-finder` | L4 Specialist | Boundary value analysis, specification gap identification |
| `gray-escalation-guard` | L4 Safety-Critical | Prevents Gray-to-Black escalation, override authority to halt operations |

The `gray-escalation-guard` is particularly critical -- it prevents Gray Team's boundary exploration from inadvertently entering [Black Team](@/glossary/black-team.md) territory, maintaining the isolation boundary between exploratory and theoretical threat domains.

### Red Team -- Adversarial Simulation (4 Agents)

[Red Team](@/glossary/red-team.md) simulates epistemic attacks using five defined primitives: truth distortion, confidence manipulation, signal poisoning, drift induction, and salience hijacking. All execution is sandboxed with synthetic data only, and every scenario is logged in an immutable audit trail. Red Team's findings flow to [Purple Team](@/glossary/purple-team.md) for synthesis and to [Blue Team](@/glossary/blue-team.md) for defensive response.

| Agent | Authority | Role |
|-------|-----------|------|
| `red-commander` | L3 Strategic | Orchestrates adversarial scenarios, emits findings to Purple/Blue |
| `red-epistemic-attacker` | L2 Tactical | Truth distortion and source poisoning simulation |
| `red-drift-inducer` | L2 Tactical | Sub-threshold drift attacks, cascade propagation analysis |
| `red-scenario-generator` | L2 Tactical | Composes multi-technique scenarios from 329-entry taxonomy |

### Blue Team -- Epistemic Defense (4 Agents)

[Blue Team](@/glossary/blue-team.md) maintains the platform's defensive posture through evidence synthesis. Unlike traditional Blue Teams that respond to active threats, Prismatic's Blue Team produces structured evidence assessments grounded in [NABLA Infinity](@/glossary/nabla-infinity.md) axioms. It aggregates signals from multiple domains, detects behavioral and configuration drift, and maintains a continuously updated defensive posture.

| Agent | Authority | Role |
|-------|-----------|------|
| `blue-commander` | L3 Strategic | Synthesizes evidence from specialists into unified defensive posture |
| `blue-auth-sentinel` | L2 Operational | Authentication boundary monitoring, privilege escalation detection |
| `blue-drift-detector` | L2 Operational | Behavioral, configuration, dependency, and performance drift detection |
| `blue-signal-aggregator` | L2 Operational | Cross-domain signal correlation with NABLA plurality enforcement |

### Purple Team -- Synthesis and Closure (4 Agents)

[Purple Team](@/glossary/purple-team.md) serves as the central hub for Red-Blue loop closure. It is the sole authority for closure state transitions -- determining when a security finding has been adequately addressed by defensive measures. Purple Team embodies the principle that "Purple is the property of the system when it stops lying to itself."

| Agent | Authority | Role |
|-------|-----------|------|
| `purple-coordinator` | L3 Strategic | Synthesis hub, closure authority, anti-metric enforcement |
| `purple-mapper` | L4 Operational | Bidirectional Red finding to Blue defense mapping |
| `purple-closure-analyst` | L4 Operational | 4-condition closure evaluation, false closure detection |
| `purple-regression-guard` | L4 Safety-Critical | Regression trap management, deployment gate enforcement |

Purple Team's `purple-regression-guard` prevents a particularly dangerous failure mode: false closure, where a security finding appears resolved but the underlying vulnerability persists in a different form.

### White Team -- Constructive Verification (3 Agents)

White Team proves that systems hold through progressive methodology spanning levels L0 through L5 of verification rigor. The team produces evidence artifacts using [formal verification](@/glossary/formal-verification.md) techniques including [Lean4](@/glossary/lean4.md) proofs, property-based testing, and contract validation. All White Team output passes through [Trinity Gate](@/glossary/trinity-gate.md).

| Agent | Authority | Role |
|-------|-----------|------|
| `white-verifier-commander` | L3 Strategic | Orchestrates verification campaigns, composite proof construction |
| `white-contract-validator` | L4 Operational | Interface contract testing, behaviour/protocol/API validation |
| `white-invariant-prover` | L4 Operational | Property-based testing, formal Lean4 proofs, fault injection analysis |

### Black Team -- Theoretical Threat Modeling (2 Agents)

[Black Team](@/glossary/black-team.md) operates under MAXIMUM isolation constraints, performing pure epistemic simulation of worst-case adversarial optimization. It produces abstract threat models only -- never executable content. All output is filtered through L1-L4 AbstractionFilter, and the team has zero network connectivity.

| Agent | Authority | Role |
|-------|-----------|------|
| `black-theorist-commander` | L3 Strategic (ISOLATED) | Abstract threat models, malicious optimization analysis |
| `black-abstraction-enforcer` | L3 Safety-Critical (ISOLATED) | L1-L4 output abstraction enforcement, executable content detection |

## Signal Flow Architecture

The signal flow between teams follows a structured cascade pattern where findings propagate from exploration through adversarial testing to validated defense. This flow is not arbitrary -- it is designed to ensure that every defensive claim is adversarially tested and every adversarial finding receives a defensive response.

```
Gray (boundary seeds) --> Red (adversarial scenarios) --> Purple (synthesis) --> Blue (defense)
                                    ^                          |       ^           |
                                    |                          v       |           v
                               Black (threat models)     White (proofs)    Platform Defense
```

The flow operates in cycles:

1. **Seeding**: Gray Team identifies boundary conditions and specification gaps, feeding these as seeds to Red Team
2. **Attack Simulation**: Red Team constructs adversarial scenarios from Gray seeds and Black Team abstract threat models
3. **Synthesis**: Purple Team maps Red Team findings to Blue Team defensive capabilities, identifying gaps
4. **Defense**: Blue Team updates its defensive posture based on Purple Team synthesis, producing structured evidence
5. **Verification**: White Team formally verifies that defensive measures satisfy their stated properties
6. **Closure**: Purple Team evaluates whether the Red-Blue loop can be closed for each finding, using 4-condition evaluation

This cycle operates continuously, with each iteration potentially generating new boundary conditions for Gray Team to explore, creating a self-reinforcing security improvement loop.

## Agent Composition Summary

| Team | Agents | L2 | L3 | L4 | Safety-Critical |
|------|--------|----|----|----|-----------------|
| Gray | 3 | 0 | 1 | 2 | 1 (escalation-guard) |
| Red | 4 | 3 | 1 | 0 | 0 |
| Blue | 4 | 3 | 1 | 0 | 0 |
| Purple | 4 | 0 | 1 | 3 | 1 (regression-guard) |
| White | 3 | 0 | 1 | 2 | 0 |
| Black | 2 | 0 | 2 | 0 | 1 (abstraction-enforcer) |
| **Total** | **20** | **6** | **7** | **7** | **3** |

All agents are registered in the [Agent Registry](@/glossary/agent-registry.md) with their full capability specifications, [Agent Tier](@/glossary/agent-tier.md) classifications, and domain assignments.

## Safety Protocols

Color Teams operations are governed by comprehensive safety protocols that prevent misuse, data leakage, and scope creep:

| Protocol | Enforcement | Scope |
|----------|-------------|-------|
| **Sandbox Isolation** | All Red/Black operations execute in PrismaticDark.Sandbox only | Red, Black |
| **Synthetic Data Only** | No real data, no PII, no production state in any simulation | All teams |
| **No Network Access** | Zero network connectivity for isolated operations | Red, Black |
| **Ethics Checks** | Automated validation every 10-15 seconds across all teams | All teams |
| **Escalation Guards** | Gray Escalation Guard and Black Abstraction Enforcer prevent scope creep | Gray, Black |
| **Audit Logging** | Immutable audit trail for every operation across all teams | All teams |
| **No Executable Output** | Black domain never produces executable code or exploit instructions | Black |
| **Abstraction Filtering** | All Black output filtered through L1-L4 AbstractionFilter | Black |
| **Closure Authority** | Only Purple Team can declare a finding closed; false closure detection active | Purple |
| **Regression Prevention** | Purple regression-guard blocks deployment on security regression | Purple |

## Epistemic Security Model

The Color Teams architecture implements a novel approach to platform security that operates at the epistemic level rather than the traditional network or application level. The core premise is that a platform capable of autonomous reasoning must secure not just its data and infrastructure but its reasoning process itself.

[NABLA Infinity](@/glossary/nabla-infinity.md) axioms govern how beliefs are formed. [Trinity Gate](@/glossary/trinity-gate.md) governs how beliefs are accepted. Color Teams govern how those mechanisms are tested under adversarial conditions. This layered approach ensures that:

- Signal manipulation attacks are detected by Blue Team's signal aggregator
- Confidence manipulation is tested by Red Team's epistemic attacker
- Drift attacks are monitored by Blue Team's drift detector and tested by Red Team's drift inducer
- Formal properties are proven by White Team's invariant prover
- Theoretical worst-cases are modeled by Black Team's theorist-commander
- All findings are synthesized by Purple Team into actionable defensive posture

The result is a security architecture where the platform's epistemic capabilities are continuously stress-tested, validated, and improved through structured adversarial-defensive interaction.

## Related Terms

- [Red Team](@/glossary/red-team.md) -- Adversarial simulation team with 4 agents and 5 attack primitives
- [Blue Team](@/glossary/blue-team.md) -- Epistemic defense team producing structured evidence
- [Purple Team](@/glossary/purple-team.md) -- Synthesis and closure authority mediating Red-Blue loop
- [Gray Team](@/glossary/gray-team.md) -- Boundary exploration team seeding the signal flow
- [White Team](@/glossary/white-team.md) -- Constructive verification team using formal proofs
- [Black Team](@/glossary/black-team.md) -- Maximum isolation theoretical threat modeling team
- [Agent Tier](@/glossary/agent-tier.md) -- L1-L5 authority classification for all Color Team agents
- [Agent Registry](@/glossary/agent-registry.md) -- Central catalog tracking all 20 Color Team agents
- [NABLA Infinity](@/glossary/nabla-infinity.md) -- Epistemic framework that Color Teams test and defend
- [Trinity Gate](@/glossary/trinity-gate.md) -- Verification gate validated by White Team proofs
- [Formal Verification](@/glossary/formal-verification.md) -- Techniques used by White Team
- [Lean4](@/glossary/lean4.md) -- Theorem prover used in White Team formal proofs
- [Epistemic Pipeline](@/glossary/epistemic-pipeline.md) -- 16-level pipeline that Color Teams protect
- [Attack Surface](@/glossary/attack-surface.md) -- External surface monitored alongside epistemic surface
- [EASM](@/glossary/easm.md) -- External attack surface management complementing Color Teams
- [Consciousness Traits](@/glossary/consciousness-traits.md) -- Platform traits requiring epistemic security protection

## See Also

- [Architecture](@/architecture/_index.md) -- Platform architecture overview
- [Technologies](@/technologies/_index.md) -- Technology stack details
- [Capabilities](@/capabilities/_index.md) -- Platform capability catalog
- [Agents](@/agents/_index.md) -- Full agent catalog including all Color Team agents

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)