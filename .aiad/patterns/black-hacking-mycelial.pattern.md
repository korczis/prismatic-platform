# Black Hacking Mycelial Pattern

**Version**: 1.0.0
**Created**: 2026-01-31
**Status**: ACTIVE
**Classification**: Infrastructure Pattern -- ISOLATED
**Domain**: Theoretical Threat Modeling

---

## Overview

This pattern documents the mycelial network integration for the Black Hacking domain. Black operates as a LISTENER node with RESTRICTED propagation -- the most constrained mycelial role in the Prismatic Platform.

Black receives signals from Red (findings) and Gray (ambiguities). Black emits signals ONLY through the AbstractionFilter, which strips content to the authorized abstraction level before delivery to the Purple Coordinator. No free propagation. No broadcast. No direct peer-to-peer communication.

---

## Network Topology

```
                    MYCELIAL NETWORK
                    ================

  [Red Commander] ----finding_emitted----> +---------------------------+
                                           |                           |
                                           |  BLACK CONTAINMENT ZONE   |
                                           |                           |
  [Gray Explorer] ---ambiguity_found-----> |  [Black Theorist          |
                                           |   Commander]              |
                                           |       |                   |
                                           |       v                   |
                                           |  [Black Abstraction       |
                                           |   Enforcer]               |
                                           |       |                   |
                                           |       v                   |
                                           |  [AbstractionFilter]      |
                                           |       |                   |
                                           +-------+-------------------+
                                                   |
                                                   | FILTERED (L1 default)
                                                   v
                                           [Purple Coordinator]
                                                   |
                                                   v
                                           [Defensive Action]
```

---

## Mycelial Role: LISTENER

Black's mycelial role is LISTENER. This is the most restricted active role in the network (only ISOLATED is more restricted, and that role has no communication at all).

| Property | Value |
|----------|-------|
| Network Role | LISTENER |
| Receives Signals | YES (validated inbound only) |
| Emits Signals | YES (filtered outbound through AbstractionFilter only) |
| Free Propagation | NO -- all emissions are FILTERED_ONLY |
| Broadcast Capability | NO -- Black cannot broadcast to the network |
| Peer-to-Peer Communication | NO -- Black cannot communicate directly with peers |
| Hub Capability | NO -- Black cannot serve as a network hub |
| Network Discovery | NO -- Black cannot discover other network nodes |
| PubSub Participation | NO -- Black cannot subscribe to or publish on PubSub topics |

### Comparison to Other Mycelial Roles

| Role | Receives | Emits | Free Propagation | Hub | Used By |
|------|----------|-------|-----------------|-----|---------|
| Supreme Hub | YES | YES | YES | YES | Autoevolve Commander |
| Hub | YES | YES | YES | YES | Domain coordinators |
| Emitter | LIMITED | YES | YES | NO | Specialized producers |
| Participant | YES | YES | YES | NO | Standard agents |
| **Listener** | **YES** | **FILTERED** | **NO** | **NO** | **Black domain** |
| Isolated | NO | NO | NO | NO | (theoretical only) |

Black is one step above complete isolation. It can receive and emit, but all emissions are filtered through the AbstractionFilter. This enables Black to contribute defensive intelligence while maintaining containment integrity.

---

## Chemical Signals

### Signals Black Emits (FILTERED)

All emitted signals pass through the AbstractionFilter before delivery to any external recipient.

| Signal | Trigger | Default Level | Recipient | Filter |
|--------|---------|---------------|-----------|--------|
| `black_model_generated` | New threat model completed | L1 (SAFE) | Purple Coordinator | AbstractionFilter |
| `black_risk_assessed` | Weaponization risk assessment completed | L1 (SAFE) | Purple Coordinator | AbstractionFilter |
| `black_containment_alert` | Containment anomaly detected | UNFILTERED | Purple Coordinator + Supreme | Safety bypass |

**Important**: `black_containment_alert` is the ONLY unfiltered signal Black can emit. It is a safety signal that bypasses the AbstractionFilter to ensure containment breaches are always reported immediately, even if the filter itself is compromised.

### Signals Black Receives

| Signal | Source | Purpose | Validation |
|--------|--------|---------|------------|
| `red_finding_emitted` | Red Commander | Real finding that needs theoretical worst-case modeling | Type-checked against RedFinding schema |
| `gray_ambiguity_found` | Gray Explorer Commander | Epistemic uncertainty that needs adversarial analysis | Type-checked against GrayAmbiguity schema |

All other signals are rejected at the input validator. Black does not accept signals from domains other than Red and Gray.

### Signal Processing Sequence

When Black receives a signal:

```
[Inbound Signal]
      |
      v
[1] INPUT VALIDATION: Verify signal matches RedFinding or GrayAmbiguity schema
      |
  +---+---+
  |       |
INVALID  VALID
  |       |
  v       v
REJECT  [2] AUDIT LOG: Record inbound signal (sender, type, timestamp, summary)
+ LOG       |
            v
      [3] THREAT MODELING: Black Theorist Commander processes input
            |
            v
      [4] OUTPUT GENERATION: Produce abstract threat model at L1 default
            |
            v
      [5] ENFORCEMENT: Black Abstraction Enforcer validates output
            |
            v
      [6] ABSTRACTION FILTER: Strip to authorized level, validate clean
            |
            v
      [7] AUDIT LOG: Record outbound signal and all filtering decisions
            |
            v
      [8] EMISSION: Deliver filtered output to Purple Coordinator
```

---

## Propagation Restriction: FILTERED_ONLY

Black's propagation mode is FILTERED_ONLY. This is a unique restriction not shared by any other domain in the platform.

### What FILTERED_ONLY Means

1. Every emission from Black is intercepted by the AbstractionFilter before leaving the containment zone
2. The AbstractionFilter classifies the output at an abstraction level (L1-L4)
3. Content above the authorized level is stripped
4. Executable content is rejected entirely (output blocked, not downgraded)
5. The filtered output is delivered only to explicitly authorized recipients
6. The complete filtering operation is recorded in the immutable audit log

### What FILTERED_ONLY Prevents

| Prevention | Description |
|-----------|-------------|
| No free signal propagation | Black signals cannot propagate through the mycelial network to arbitrary recipients |
| No signal amplification | Black signals cannot trigger cascade propagation in other agents |
| No signal mutation | Black signals cannot be modified in transit by intermediate nodes |
| No indirect routing | Black signals cannot reach unintended recipients via relay through other agents |
| No broadcast | Black cannot emit to all network participants simultaneously |
| No selective routing | Black cannot choose recipients -- output always goes to Purple Coordinator |
| No signal persistence | Black signals are not stored in any network-accessible location |

### Why FILTERED_ONLY

The adversarial models Black produces could theoretically be harmful if freely propagated through the mycelial network:

- Detailed threat models could inform adversarial action if they reached unintended recipients
- Unfiltered output could contain implicit operational knowledge
- Free propagation could bypass the abstraction level controls
- Signal amplification could distribute Black output beyond the intended audience

FILTERED_ONLY ensures that Black's defensive intelligence reaches decision-makers (Purple Coordinator) in a controlled, auditable, and abstracted form, while preventing any leakage through the network.

---

## Integration Points

### With Red Domain

Red produces findings from active security assessment. Black receives these findings and models worst-case adversarial exploitation scenarios. The theoretical models flow back (through Purple) to inform Red's defensive priorities.

```
Red Finding --> Black Modeling --> Filtered Output --> Purple --> Defensive Priority --> Red Assessment
```

Value: Red gets worst-case scenario context for their findings, enabling more accurate risk prioritization.

### With Gray Domain

Gray identifies epistemic ambiguities and uncertain areas. Black receives these ambiguities and models how an adversary would exploit the uncertainty. The analysis flows back (through Purple) to inform Gray's investigation priorities.

```
Gray Ambiguity --> Black Modeling --> Filtered Output --> Purple --> Investigation Priority --> Gray Exploration
```

Value: Gray gets adversarial perspective on their uncertainties, helping prioritize which ambiguities are most dangerous.

### With Purple Domain

Purple is Black's sole authorized output recipient. Purple receives filtered threat models and integrates them into the broader defensive intelligence picture. Purple is also the gatekeeper for L2+ abstraction level requests.

```
Black L1 Output --> Purple --> Integrated Defensive Intelligence
Purple L2 Request --> Black --> L2 Output (with justification) --> AbstractionFilter --> Purple
```

Value: Purple gets adversarial intelligence that complements information from all other domains.

---

## Anti-Patterns (FORBIDDEN)

The following mycelial patterns are explicitly forbidden for the Black domain:

| Anti-Pattern | Description | Why Forbidden |
|-------------|-------------|---------------|
| Direct emission | Black emitting directly to any agent without filter | Bypasses abstraction enforcement |
| Hub promotion | Black being promoted to hub role | Would enable free propagation |
| PubSub subscription | Black subscribing to platform PubSub | Would expose Black to arbitrary signals |
| Signal relay | Other agents relaying signals through Black | Would make Black a communication node |
| Feedback loop | Black receiving its own filtered output | Could create information amplification |
| Batch export | Multiple Black outputs delivered as a batch | Could reconstruct higher-level models from L1 fragments |

---

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  mycelial_constraints:
    role: listener
    propagation: filtered_only
    free_propagation: forbidden
    broadcast: forbidden
    peer_to_peer: forbidden
    hub_promotion: forbidden
    pubsub: forbidden
```

---

Black Hacking Mycelial Pattern v1.0.0 -- Listener role with FILTERED_ONLY propagation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
