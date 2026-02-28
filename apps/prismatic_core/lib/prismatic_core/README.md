# prismatic_core/ - Core Library Modules

Main module directory containing all `PrismaticCore.*` namespaced functionality, organized by domain.

## Domain Map

| Domain | Directory | Description |
|--------|-----------|-------------|
| **Schemas** | `schema/` | Ecto schemas for LLM, Agent, Storage, Validation, Investigation |
| **Behaviours** | `behaviour/` | Core contracts: Agent, LLM, Storage |
| **Extended Behaviours** | `behaviours/` | Cross-domain protocols: Blackboard, Convergence, Health |
| **Authentication** | `auth/` | JWT, RBAC, Rate Limiting |
| **Integration** | `integration/` | Gateway, EventBus, UnifiedTelemetry |
| **Monte Carlo** | `monte_carlo/` | Probabilistic simulation engine (25 distributions, DSL, streaming) |
| **Bifurcation** | `bifurcation/` | Dynamical systems analysis (Hopf, pitchfork, saddle-node) |
| **Quantum Optimizer** | `quantum_optimizer/` | Quantum-inspired optimization (annealing, tunneling, superposition) |
| **Mycelial** | `mycelial/` | Cross-domain coordination network (hub, signals, routing) |
| **Zero-Downtime Evolution** | `zero_downtime_evolution/` | Live system transformation without restarts |
| **Agent** | `agent/` | Agent metadata ETS storage |
| **Archer Supreme** | `archer_supreme/` | CLI bridge and reporting for supreme coordinator |
| **MCP** | `mcp/` | Model Context Protocol client and tools |
| **Runtime** | `runtime/` | Runtime adapter for step tracking |
| **Session Context** | `session_context/` | IR/PVM bridge for session persistence |
| **Telemetry** | `telemetry/` | Storage console logger |
| **Utils** | `utils/` | Config, Logging, Telemetry helpers, UUID generation |

## Top-Level Modules (not in subdirectories)

| Module | Purpose |
|--------|---------|
| `adaptive_supervisor.ex` | Self-modifying OTP supervision tree |
| `safe_atoms.ex` | Safe atom creation utilities (whitelist-based) |
| `types.ex` | Platform-wide type definitions |
| `version.ex` | Version management |

## Architecture Layers

```
Layer 4: Computation    [monte_carlo, bifurcation, quantum_optimizer]
Layer 3: Coordination   [mycelial, integration, zero_downtime_evolution]
Layer 2: Security       [auth, mcp, archer_supreme]
Layer 1: Data           [schema, behaviour, behaviours]
Layer 0: Infrastructure [utils, telemetry, runtime, agent]
```

Each layer may depend on layers below it but never above.
