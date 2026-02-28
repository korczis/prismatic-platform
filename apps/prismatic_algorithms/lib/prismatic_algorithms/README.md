# prismatic_algorithms - Implementation Modules

All algorithm implementations organized by domain. Each subdirectory or module handles a specific class of mathematical computation.

## Domains

### Data Preparation
| Module | Purpose |
|--------|---------|
| `preprocessing/` | Data normalization (z-score, robust, minmax) and embedding (one-hot, positional) |
| `core/` | Foundational utilities: input validation, vector operations, matrix operations |

### Model Analysis
| Module | Purpose |
|--------|---------|
| `reduction/` | Dimensionality reduction via SVD and PCA with variance tracking |
| `calibration/` | Probability calibration via Platt scaling and Isotonic regression |
| `uncertainty/` | Uncertainty quantification via Bootstrap and epistemic/aleatoric decomposition |

### Decision Support
| Module | Purpose |
|--------|---------|
| `aggregation.ex` | Multi-criteria aggregation: Pareto, Veto, Weighted, OWA |
| `integrity.ex` | Decision stability analysis: threshold robustness, margin metrics |
| `sensitivity.ex` | Sensitivity analysis via finite differences (forward, backward, central) |
| `attribution.ex` | Feature attribution via leave-one-out ablation and additive methods |
| `counterfactual.ex` | Constrained counterfactual generation with plausibility checking |

### Monitoring
| Module | Purpose |
|--------|---------|
| `drift.ex` | Distribution drift detection: PSI, KL divergence, JS divergence, Wasserstein, time decay |

### Infrastructure
| Module | Purpose |
|--------|---------|
| `backend/` | Computational backend switching between pure Nx and EXLA JIT |
| `adapters/` | Integration adapters for bifurcation, blackboard, and streaming systems |

## API Pattern

All public functions follow:

```elixir
@spec function(Nx.t(), keyword()) :: {:ok, result()} | {:error, String.t()}
def function(input, opts \\ []) do
  with {:ok, input} <- Validate.tensor(input),
       {:ok, input} <- Validate.tensor_finite(input) do
    {:ok, compute(input, opts)}
  end
end
```

## Error Handling

- Input validation runs first (shape, finite, range)
- All errors are `{:error, String.t()}` with actionable messages
- No exceptions escape public API boundaries
