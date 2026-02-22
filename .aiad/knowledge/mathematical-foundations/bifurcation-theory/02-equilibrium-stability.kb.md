# Equilibrium Points and Stability

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Foundational Concept
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

An **equilibrium point** (also called fixed point, critical point, or stationary point) of a dynamical system `dx/dt = f(x)` is a state `x*` where:

```
f(x*) = 0
```

At equilibrium, the system remains stationary - no change occurs over time.

---

## Stability Classifications

### Lyapunov Stability

An equilibrium `x*` is **Lyapunov stable** if solutions starting near `x*` remain near `x*` for all time:

```
∀ε > 0, ∃δ > 0: ||x(0) - x*|| < δ ⟹ ||x(t) - x*|| < ε ∀t > 0
```

### Asymptotic Stability

An equilibrium is **asymptotically stable** if it is Lyapunov stable AND nearby solutions converge to it:

```
lim_{t→∞} x(t) = x*
```

### Exponential Stability

An equilibrium is **exponentially stable** if convergence is exponential:

```
||x(t) - x*|| ≤ M·e^{-αt}·||x(0) - x*||
```

for some constants `M > 0` and `α > 0`.

### Instability

An equilibrium is **unstable** if it is not Lyapunov stable - arbitrarily small perturbations can grow.

---

## Linear Stability Analysis

For a nonlinear system near equilibrium, linearize:

```
dx/dt = f(x) ≈ f(x*) + Df(x*)·(x - x*) = J·(x - x*)
```

where `J = Df(x*)` is the **Jacobian matrix**.

### Eigenvalue Classification

Stability determined by eigenvalues `λ` of the Jacobian:

| Eigenvalue Condition | Stability | Phase Portrait |
|---------------------|-----------|----------------|
| All `Re(λ) < 0` | Asymptotically stable | Stable node/spiral |
| Any `Re(λ) > 0` | Unstable | Unstable node/spiral/saddle |
| All `Re(λ) ≤ 0`, some `Re(λ) = 0` | Inconclusive | Center (nonlinear terms decide) |

### Hyperbolic vs Non-Hyperbolic

- **Hyperbolic equilibrium**: No eigenvalues on imaginary axis (`Re(λ) ≠ 0` for all `λ`)
- **Non-hyperbolic equilibrium**: At least one eigenvalue has `Re(λ) = 0`

**Bifurcations occur at non-hyperbolic equilibria.**

---

## 2D Phase Portrait Classification

For 2D systems with eigenvalues `λ₁, λ₂`:

### Real Eigenvalues

| `λ₁` | `λ₂` | Type | Stability |
|------|------|------|-----------|
| `−` | `−` | Stable node | Asymptotically stable |
| `+` | `+` | Unstable node | Unstable |
| `−` | `+` | Saddle | Unstable |
| `0` | `−` | Non-hyperbolic | Bifurcation point |
| `0` | `+` | Non-hyperbolic | Bifurcation point |

### Complex Eigenvalues `λ = α ± iω`

| `α` | Type | Stability |
|-----|------|-----------|
| `−` | Stable spiral (focus) | Asymptotically stable |
| `+` | Unstable spiral | Unstable |
| `0` | Center | Marginally stable (nonlinear decides) |

---

## Lyapunov Functions

A **Lyapunov function** `V(x)` proves stability without solving the system:

### Definition

`V: ℝⁿ → ℝ` is a Lyapunov function if:
1. `V(x*) = 0` and `V(x) > 0` for `x ≠ x*`
2. `V̇(x) = ∇V · f(x) ≤ 0` along trajectories

### Lyapunov Stability Theorem

- If `V̇ ≤ 0`: equilibrium is Lyapunov stable
- If `V̇ < 0` for `x ≠ x*`: equilibrium is asymptotically stable

### Finding Lyapunov Functions

Common choices:
- **Quadratic**: `V(x) = x^T P x` where `P` is positive definite
- **Energy-like**: Physical energy or its analog
- **Sum of squares**: Constructed via SOS programming

---

## Prismatic Platform Integration

### Agent Equilibrium Analysis

```elixir
defmodule PrismaticAgents.Stability.EquilibriumAnalyzer do
  @moduledoc """
  Analyzes equilibrium states in multi-agent systems.

  Determines when agent configurations are stable and
  characterizes their stability properties.
  """

  alias PrismaticCore.LinearAlgebra.Matrix

  @type equilibrium :: %{
    state: list(float()),
    eigenvalues: list(Complex.t()),
    stability: stability_type(),
    type: equilibrium_type()
  }

  @type stability_type ::
    :asymptotically_stable | :stable | :unstable | :saddle

  @type equilibrium_type ::
    :node | :spiral | :center | :saddle | :degenerate

  @doc """
  Find and classify all equilibria of an agent system.
  """
  @spec find_equilibria(
    dynamics :: (list(float()) -> list(float())),
    jacobian :: (list(float()) -> Matrix.t()),
    search_region :: {list(float()), list(float())},
    opts :: keyword()
  ) :: list(equilibrium())
  def find_equilibria(dynamics, jacobian, {lower, upper}, opts \\ []) do
    tolerance = Keyword.get(opts, :tolerance, 1.0e-10)
    grid_resolution = Keyword.get(opts, :resolution, 20)

    # Grid search for equilibrium candidates
    candidates = grid_search(dynamics, lower, upper, grid_resolution, tolerance)

    # Refine each candidate with Newton-Raphson
    equilibria = Enum.map(candidates, &refine_equilibrium(dynamics, &1, tolerance))
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq_by(&round_state(&1, 8))

    # Classify each equilibrium
    Enum.map(equilibria, fn x_star ->
      j = jacobian.(x_star)
      eigenvalues = Matrix.eigenvalues(j)

      %{
        state: x_star,
        eigenvalues: eigenvalues,
        stability: classify_stability(eigenvalues),
        type: classify_type(eigenvalues)
      }
    end)
  end

  @doc """
  Compute stability margin (distance to instability).
  """
  @spec stability_margin(eigenvalues :: list(Complex.t())) :: float()
  def stability_margin(eigenvalues) do
    eigenvalues
    |> Enum.map(&(-Complex.real(&1)))
    |> Enum.min()
  end

  defp classify_stability(eigenvalues) do
    real_parts = Enum.map(eigenvalues, &Complex.real/1)

    cond do
      Enum.all?(real_parts, &(&1 < -1.0e-10)) -> :asymptotically_stable
      Enum.any?(real_parts, &(&1 > 1.0e-10)) -> :unstable
      Enum.all?(real_parts, &(abs(&1) < 1.0e-10)) -> :center_or_bifurcation
      true -> :saddle
    end
  end

  defp classify_type(eigenvalues) do
    has_complex = Enum.any?(eigenvalues, fn λ ->
      abs(Complex.imag(λ)) > 1.0e-10
    end)

    real_signs = eigenvalues
    |> Enum.map(&Complex.real/1)
    |> Enum.map(&sign/1)
    |> Enum.uniq()

    cond do
      has_complex and length(real_signs) == 1 -> :spiral
      has_complex -> :spiral_saddle
      length(real_signs) == 1 -> :node
      0 in real_signs -> :degenerate
      true -> :saddle
    end
  end
end
```

### OSINT Confidence Stability

```elixir
defmodule PrismaticOsint.Stability.ConfidenceAnalysis do
  @moduledoc """
  Stability analysis of intelligence confidence levels.

  Determines if confidence assessments are stable against
  contradictory information or source uncertainty.
  """

  @doc """
  Analyze stability of confidence equilibrium.

  Models confidence dynamics as:
  dC/dt = f(C, evidence_rate, source_reliability)

  Stable equilibria represent robust assessments.
  """
  @spec analyze_confidence_stability(
    confidence_model :: (float(), map() -> float()),
    current_confidence :: float(),
    evidence_params :: map()
  ) :: %{
    equilibrium: float(),
    stability: atom(),
    perturbation_response: float(),
    convergence_rate: float()
  }
  def analyze_confidence_stability(model, c0, params) do
    # Find equilibrium confidence level
    c_star = find_confidence_equilibrium(model, c0, params)

    # Compute stability via local derivative
    dc_dc = numerical_derivative(fn c -> model.(c, params) end, c_star)

    %{
      equilibrium: c_star,
      stability: if(dc_dc < 0, do: :stable, else: :unstable),
      perturbation_response: abs(dc_dc),
      convergence_rate: if(dc_dc < 0, do: -dc_dc, else: 0.0)
    }
  end

  @doc """
  Compute basin of attraction for confidence levels.

  Returns the range of initial confidences that converge
  to a given stable equilibrium.
  """
  @spec confidence_basin(
    model :: (float(), map() -> float()),
    equilibrium :: float(),
    params :: map()
  ) :: {float(), float()}
  def confidence_basin(model, c_star, params) do
    # Integrate backwards and forwards to find basin boundaries
    # Basin bounded by unstable equilibria or domain boundaries [0, 1]
    lower = find_basin_boundary(model, c_star, params, :backward)
    upper = find_basin_boundary(model, c_star, params, :forward)
    {max(0.0, lower), min(1.0, upper)}
  end
end
```

### Storage Layer Consistency

```elixir
defmodule PrismaticStorageCore.Stability.ConsistencyAnalysis do
  @moduledoc """
  Stability analysis for distributed storage consistency.

  Models eventual consistency as a dynamical system where
  replicas converge to consistent state.
  """

  @doc """
  Analyze convergence of replica states.

  Models replica synchronization as:
  dx_i/dt = Σⱼ K_ij · (x_j - x_i)

  where K_ij is sync rate between replicas i and j.
  """
  @spec analyze_sync_stability(
    num_replicas :: pos_integer(),
    sync_matrix :: Matrix.t()
  ) :: %{
    convergence_rate: float(),
    is_connected: boolean(),
    consensus_state: list(float())
  }
  def analyze_sync_stability(n, sync_matrix) do
    # Laplacian matrix L = D - K where D is degree matrix
    laplacian = compute_laplacian(sync_matrix)
    eigenvalues = Matrix.eigenvalues(laplacian)

    # Sort eigenvalues
    sorted = Enum.sort_by(eigenvalues, &Complex.real/1)

    # Second smallest eigenvalue (algebraic connectivity)
    lambda_2 = Enum.at(sorted, 1) |> Complex.real()

    %{
      convergence_rate: lambda_2,
      is_connected: lambda_2 > 1.0e-10,
      consensus_state: if(lambda_2 > 0, do: compute_consensus(sync_matrix), else: nil)
    }
  end
end
```

---

## Connection to Bifurcations

Equilibrium stability is central to bifurcation theory:

1. **Bifurcation condition**: Equilibrium becomes non-hyperbolic (eigenvalue crosses imaginary axis)
2. **Stability exchange**: Bifurcations often involve transfer of stability between branches
3. **Creation/annihilation**: Bifurcations can create or destroy equilibria
4. **Branching**: New equilibrium branches emerge at bifurcation points

### Pre-Bifurcation Indicators

Watch for these signs approaching a bifurcation:
- Eigenvalues approaching imaginary axis
- Slowing response to perturbations (critical slowing down)
- Increased sensitivity to noise
- Longer transients

---

## Related Articles

- [Dynamical Systems](./01-dynamical-systems.kb.md)
- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Center Manifold Theory](./08-center-manifold.kb.md)

---

## References

1. Khalil, H. K. (2002). *Nonlinear Systems*
2. Wiggins, S. (2003). *Introduction to Applied Nonlinear Dynamical Systems and Chaos*
3. Slotine, J. J. E., & Li, W. (1991). *Applied Nonlinear Control*

---

**Tags**: `stability`, `equilibrium`, `eigenvalues`, `lyapunov`, `bifurcation-foundation`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
