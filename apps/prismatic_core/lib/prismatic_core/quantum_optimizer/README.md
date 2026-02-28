# quantum_optimizer/ - Quantum-Inspired Optimization

Optimization algorithms inspired by quantum mechanical principles, applied to combinatorial and continuous optimization problems within the platform.

## Modules

| Module | Purpose |
|--------|---------|
| `quantum_state.ex` | Quantum state representation -- superposition of candidate solutions with amplitudes |
| `quantum_annealing.ex` | Simulated quantum annealing -- uses thermal+quantum fluctuations to escape local minima |
| `quantum_tunneling.ex` | Quantum tunneling -- probabilistic barrier penetration for escaping energy wells |
| `superposition_search.ex` | Parallel search via superposition -- evaluates multiple candidates simultaneously |
| `hamiltonian.ex` | Hamiltonian formulation -- encodes optimization problems as energy minimization |
| `entangled_coordination.ex` | Entanglement-inspired coordination between dependent optimization variables |

## Conceptual Model

```
Problem ──▶ Hamiltonian ──▶ Quantum Annealing ──▶ Measurement ──▶ Solution
                 │                  │
                 ├── Tunneling      ├── Superposition Search
                 └── Entanglement   └── Temperature Schedule
```

## Application to Prismatic Platform

| Application | How Quantum Optimizer Helps |
|-------------|---------------------------|
| **Agent Task Assignment** | Optimal allocation of 530+ agents to concurrent tasks |
| **OSINT Source Selection** | Selecting best combination of 127 OSINT tools for a query |
| **Risk Portfolio Optimization** | Finding optimal risk-return tradeoffs in multi-objective space |
| **Decision Threshold Calibration** | Escaping local optima in FPR/TPR optimization landscape |

## Key Properties

- Classical algorithms, quantum-inspired heuristics (no quantum hardware required)
- Provably better than greedy for certain combinatorial landscapes
- Integrates with Monte Carlo for stochastic evaluation
- Entangled coordination enables multi-variable joint optimization
