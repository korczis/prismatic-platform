# behaviours/ - Extended Cross-Domain Behaviours

Advanced behaviour protocols that span multiple platform domains, enabling consistent patterns for cross-cutting concerns.

## Modules

| Module | Purpose |
|--------|---------|
| `blackboard_frame_protocol.ex` | Unified frame-based communication standard across all blackboard implementations |
| `health_circuit_bridge.ex` | Bridge between health checking and circuit breaker patterns |
| `universal_convergence.ex` | Domain-agnostic convergence detection for Monte Carlo, NABLA, evolutionary algorithms, and mycelial networks |

## Blackboard Frame Protocol

Standardized interface for frame-based communication across:

- Prismatic Blackboard (biological memory architecture)
- NABLA Blackboard (cognitive processing)
- Orchestrator (investigation workflows)
- MCP Coordination (tool execution)

Core frame fields: `id`, `version`, `domain`, `type`, `level`

Validation chain: structure -> type -> semantic (multi-level)

## Universal Convergence

Domain-agnostic convergence detection providing:

- **Stateful tracking** across updates
- **Confidence-based** results (0.0--1.0), not just boolean
- **Estimation**: `estimate_remaining/1` for remaining iterations
- **Diagnostics**: Full convergence state introspection

Required callbacks: `init/1`, `update/2`, `converged?/1`, `confidence/1`

## Distinction from `behaviour/`

`behaviour/` defines the three canonical contracts (Agent, LLM, Storage). This directory defines cross-domain protocols that compose across those domains.
