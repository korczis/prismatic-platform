# mycelial/ - Cross-Domain Coordination Network

Bio-inspired coordination network modeled after mycelial (fungal) networks, enabling pattern propagation and resource sharing across platform domains.

## Modules

| Module | Purpose |
|--------|---------|
| `hub.ex` | Central coordination hub -- registers domains, routes signals, manages network topology |
| `signal.ex` | Signal data structure -- typed messages with provenance, confidence, and decay |
| `signal_router.ex` | Intelligent signal routing based on domain affinity and signal type |

## Architecture

```
Monte Carlo ──┐
NABLA ────────┤── Mycelial Hub ──┬── Signal Router ──▶ Subscribers
Bifurcation ──┤                  │
Agents ───────┘                  └── Pattern Store
```

## Signal Types

Signals carry:

- **Type**: What kind of information (convergence, anomaly, resource_request)
- **Source domain**: Where it originated
- **Confidence**: Numeric confidence level (0.0--1.0)
- **Decay**: Time-based decay function for signal relevance
- **Provenance**: Full chain of transformations

## Application

- Cross-domain anomaly propagation (drift detected in one domain alerts others)
- Resource coordination (Monte Carlo engine shares idle capacity)
- Emergent pattern detection across independent subsystems
- Convergence signal sharing between NABLA and Monte Carlo
