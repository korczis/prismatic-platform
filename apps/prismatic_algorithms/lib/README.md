# prismatic_algorithms/lib

Source code root for the Prismatic Algorithms library.

## Structure

| Path | Description |
|------|-------------|
| `prismatic_algorithms.ex` | Main facade module providing unified API for all algorithm domains |
| `prismatic_algorithms/` | Algorithm implementation modules organized by domain |

## Design Philosophy

All algorithms follow lambda-calculus principles:

- **Pure Functions** -- Input to Output, no side effects
- **Deterministic** -- Same input always produces same output
- **No I/O** -- No database, no network, no filesystem
- **Explicit State** -- No global state; all configuration passed explicitly
- **Backend Agnostic** -- Nx tensors as primary substrate, optional EXLA JIT compilation

## Module Map

```
prismatic_algorithms.ex          # Unified API facade
prismatic_algorithms/
  backend/                       # Computational backend management (Nx / EXLA)
  core/                          # Foundational utilities (validation, vector, matrix ops)
  preprocessing/                 # Data normalization and embedding
  reduction/                     # Dimensionality reduction (SVD, PCA)
  calibration/                   # Probability calibration (Platt, Isotonic)
  uncertainty/                   # Uncertainty quantification (Bootstrap, Decomposition)
  sensitivity.ex                 # Sensitivity analysis (finite differences)
  counterfactual.ex              # Counterfactual generation
  integrity.ex                   # Decision stability and threshold analysis
  aggregation.ex                 # Multi-criteria aggregation (Pareto, Veto, OWA)
  drift.ex                       # Distribution drift detection (PSI, KL, JS, Wasserstein)
  attribution.ex                 # Feature attribution (leave-one-out, additive)
  adapters/                      # Integration adapters for external systems
```
