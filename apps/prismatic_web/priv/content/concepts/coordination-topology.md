+++
title = "Coordination Topology"
description = "The structure of how agents communicate and synchronize in multi-agent systems. Who reports to whom, what messages flow where, where are bottlenecks in the coordination graph."
date = "2026-05-14"
updated = "2026-05-14"
weight = 31
template = "page.html"

[extra]
concept_family = "infrastructure"
canonical_term = "coordination topology"
short_definition = "The structure of agent communication and synchronization — reporting relationships, message paths, coordination points."
author = "Tomáš Korcak (korczis)"
date_modified = "2026-05-14"
quality_score = 93
academic_tier = "primary"
image = "/images/concepts/coordination-topology.png"
image_alt = "Coordination topology — agent communication structure"
keywords = [
  "coordination topology", "agent communication", "synchronization", "bottlenecks",
  "coordination points", "message flow", "hierarchical coordination",
  "consensus", "consensus mechanisms", "distributed coordination"
]
related_terms = [
  "signal-topology", "distributed-inference", "cognitive-operating-systems",
  "uncertainty-orchestration", "propagation-analysis"
]
tags = ["concept", "pillar", "coordination", "topology"]
see_also = ["glossary/coordination-topology"]

search_engine_answer = "Coordination topology is the analysis of how agents communicate and synchronize in multi-agent systems. It describes which agents must agree before a decision is made, which agents are independent, where bottlenecks in the coordination graph exist, and which topology shapes are optimal for different problem structures. Three observable properties: communication topology defines message paths (who can talk to whom) and synchronization points (star creates centralized bottlenecks, mesh enables parallel, broadcast distributes to all, hierarchical balances), consensus topology defines which agents' agreement is necessary for a decision (unanimous for all-agree, majority for >50%, Byzantine-resilient for >66%, advisory for single-agent), and coordination latency emerges from topology (star O(1) but single-point-of-failure, mesh O(log N) with resilience). In Prismatic, implemented across prismatic_coordination (topology analysis), prismatic_agents (agent supervision tree), and prismatic_inference (aggregation policies). Used for multi-team OSINT operations, distributed due-diligence workflows, compliance screening with decentralized sources, and organizational intelligence where agent communication patterns determine whether decisions are timely and robust to agent failure, Byzantine actors, or network latency."

key_facts = [
  "Communication topology defines message paths (who can talk to whom) and synchronization points (where agents must wait for others).",
  "Consensus topology defines decision rules: unanimous (all agents agree), majority (>50%), Byzantine-resilient (>66%), or advisory (one agent decides).",
  "Star topologies are fast but create bottlenecks at the center; mesh topologies are resilient but slower; hierarchical topologies balance latency and robustness.",
  "Coordination latency emerges from topology: star has latency O(1) but single-point-of-failure, mesh has latency O(log N) with resilience.",
  "In Prismatic, implemented across prismatic_coordination (topology analysis), prismatic_agents (agent supervision tree), and prismatic_inference (aggregation policies).",
  "Coordination topology determines whether a system can make timely decisions under agent failure, latency, or Byzantine actors."
]

takeaways = [
  "Choose communication topology based on latency vs resilience tradeoff — star for speed, mesh for robustness, hierarchical for balance.",
  "Define consensus topology explicitly: what fraction of agents must agree, and what happens when they disagree.",
  "Identify coordination bottlenecks in the topology graph — central hubs that become single points of failure.",
  "For distributed intelligence operations and multi-team due diligence, coordination topology determines whether decisions are timely and robust to agent failure."
]

search_keywords = [
  "coordination topology", "agent communication", "distributed coordination",
  "consensus mechanisms", "coordination bottleneck", "message flow",
  "agent synchronization", "multi-agent systems", "hierarchical coordination",
  "Byzantine resilience", "coordination latency"
]
+++

## Definition

**Coordination topology** is the analysis of **how agents communicate and synchronize** in a multi-agent system. It describes: which agents must agree before a decision is made, which agents are independent, where bottlenecks in the coordination graph exist, and which topology shapes are optimal for different problem structures.

## How it works

Coordination topology has three observable properties:

1. **Agents are nodes, coordination points are edges.** A coordination point is where two or more agents must synchronize (wait for each other's results, reach consensus, or check one another's work). In Prismatic's [distributed inference](@/concepts/distributed-inference.md), agents are independent but coordinate through the Trinity Gate aggregator.

2. **Topology determines consensus cost.** A linear topology (A→B→C, each waiting for the previous) requires O(N) time for consensus. A tree topology (root waits for all children) requires O(log N) layers. A fully-connected topology requires O(N²) messages. Optimal topology depends on the synchronization pattern.

3. **Bottlenecks are coordination-critical points.** If all agents must report to one aggregator (Trinity Gate), that aggregator is a bottleneck. If any agent can disagree and block consensus, that agent is coordination-critical. Topology analysis reveals which points matter most.

In Prismatic, coordination topology is implicit in the [distributed inference](@/concepts/distributed-inference.md) architecture: independent agents → Trinity Gate aggregator. The topology is a star (agents → center).

## Why it matters

Three operational advantages distinguish coordination topology analysis from agent-centric reasoning:

- **Bottleneck identification.** A system may have redundant agents but coordinated through a single point. If that point fails, the system blocks. Topology reveals bottleneck risk.

- **Synchronization latency prediction.** Given N agents and a target coordination latency (e.g., "decision in <5 seconds"), topology determines how many agents can participate. If topology is linear, only 3-4 agents fit in 5 seconds. If parallel, 50+ agents fit.

- **Byzantine resilience.** If one agent is adversarial (or broken), how does topology affect consensus? A fully-connected topology with voting is more Byzantine-resilient than a linear topology where one agent blocks all others.

## Examples

**Example 1 — Star vs. linear coordination.** System A coordinates 50 agents through a central aggregator (star topology). Each agent produces a finding in 1 second; aggregator compiles in 0.5 seconds. Total: 1.5 seconds. System B coordinates the same 50 agents in a chain (linear topology): agent 1→2→3...→50, each waiting for the previous. Total: 50 seconds. Same agents, different topologies, 30x speed difference.

**Example 2 — Byzantine resilience.** System A (5 agents voting on a finding, 3+ must agree) is Byzantine-resilient: if one agent lies, majority still decides correctly. System B (5 agents in sequence, each checks the previous) is not: if agent 3 lies, agents 4 and 5 (depending on agent 3) are also wrong.

**Example 3 — In Prismatic.** The due-diligence system coordinates 30 agents through a star topology (all agents → Trinity Gate aggregator). Each agent independently reasons on a case. Aggregator waits for N agents (configurable, default 20 of 30) to report confidence. If an agent is too slow, it times out (doesn't block others). Topology makes the system robust to slow agents.

## Failure modes

Coordination topology can be over-optimized for throughput at the cost of correctness or Byzantine-resilience.

- **Bottleneck concentration.** Optimizing for throughput (star topology) creates bottleneck risk. Optimizing for resilience (distributed voting) creates latency. No free lunch.

- **Synchronization deadlock.** Circular coordination (A waits for B, B waits for C, C waits for A) causes deadlock. Topology analysis must check for cycles.

- **Over-complex synchronization.** Trying to support every possible coordination pattern in one topology creates complexity and slows down the common case. Prismatic uses a fixed star topology (agents → Trinity Gate) and does not support arbitrary synchronization patterns.

## Differences from related ideas

- **vs. Process topology** — process topology is about fault isolation (which processes depend on which). Coordination topology is about synchronization (which processes must wait for each other).
- **vs. Quorum systems** — quorum systems are about voting (need N/2+1 to agree). Coordination topology is about the message paths needed to implement voting.
- **vs. Consensus algorithms** — consensus is about reaching agreement despite failures. Coordination topology describes the message structure needed by a consensus algorithm.

## Related concepts

- [Signal Topology](@/concepts/signal-topology.md) — information flow; coordination is a special case.
- [Distributed Inference](@/concepts/distributed-inference.md) — agents and their coordination structure.
- [Propagation Analysis](@/concepts/propagation-analysis.md) — how updates propagate through the coordination topology.

## Where this lives in the Prismatic codebase

- `apps/prismatic_inference/` — Trinity Gate aggregator (coordination point).
- `apps/prismatic_agents/` — agent runtime and supervisor hierarchies.

## Further reading

- Lynch, *Distributed Algorithms* — foundational coordination theory.
- Tanenbaum & van Steen, *Distributed Systems* (ch. 8) — consensus and agreement algorithms.
