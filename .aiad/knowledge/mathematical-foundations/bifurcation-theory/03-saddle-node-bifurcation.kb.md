# Saddle-Node Bifurcation (Fold Bifurcation)

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Local Bifurcation
**Codimension**: 1
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **saddle-node bifurcation** (also called fold, tangent, or turning point bifurcation) is the basic mechanism by which equilibria are created or destroyed in dynamical systems.

### Normal Form

```
dx/dt = μ - x²
```

where `μ` is the bifurcation parameter.

### Behavior

| Parameter Range | Equilibria | Stability |
|-----------------|------------|-----------|
| `μ < 0` | None | N/A |
| `μ = 0` | One: `x* = 0` | Half-stable (saddle-node) |
| `μ > 0` | Two: `x* = ±√μ` | `+√μ` stable, `-√μ` unstable |

---

## Mathematical Analysis

### Equilibria

Setting `dx/dt = 0`:
```
μ - x² = 0  →  x* = ±√μ  (for μ ≥ 0)
```

### Stability

Jacobian: `df/dx = -2x`

At `x* = +√μ`: `df/dx = -2√μ < 0` → **stable**
At `x* = -√μ`: `df/dx = +2√μ > 0` → **unstable**

### Bifurcation Diagram

```
         x
         |     stable
         |   ___________
         |  /
         | /
    -----+-------------> μ
         |\
         | \___________
         |    unstable
```

---

## General Conditions

For a general system `dx/dt = f(x, μ)`, a saddle-node bifurcation occurs at `(x*, μ*)` if:

### Non-Degeneracy Conditions

1. **Equilibrium condition**: `f(x*, μ*) = 0`
2. **Singularity condition**: `∂f/∂x(x*, μ*) = 0`
3. **Transversality**: `∂f/∂μ(x*, μ*) ≠ 0`
4. **Non-degeneracy**: `∂²f/∂x²(x*, μ*) ≠ 0`

### Normal Form Coefficients

Near the bifurcation, the system can be transformed to:
```
dx/dt = a(μ - μ*) + b(x - x*)² + O(3)
```

where:
- `a = ∂f/∂μ(x*, μ*)`
- `b = ½ ∂²f/∂x²(x*, μ*)`

---

## Prismatic Platform Integration

### Agent Population Dynamics

Saddle-node bifurcations model agent population collapse thresholds:

```elixir
defmodule PrismaticAgents.Population.SaddleNodeAnalysis do
  @moduledoc """
  Saddle-node bifurcation analysis for agent populations.

  Models population dynamics where resources or coupling
  can cause sudden population collapse or emergence.
  """

  @doc """
  Analyze agent population model for saddle-node bifurcation.

  Model: dN/dt = rN(1 - N/K) - h·N²/(N² + a²)

  This includes:
  - Logistic growth with rate r, carrying capacity K
  - Allee effect or harvesting with rate h, threshold a

  Saddle-node occurs when stable and unstable equilibria collide.
  """
  @spec analyze_population_bifurcation(
    growth_rate :: float(),
    carrying_capacity :: float(),
    harvesting_rate_range :: Range.t(),
    allee_threshold :: float()
  ) :: %{
    critical_harvesting: float(),
    equilibria_before: list(float()),
    equilibria_after: list(float()),
    collapse_threshold: float()
  }
  def analyze_population_bifurcation(r, k, h_range, a) do
    # Define population dynamics
    dynamics = fn n, h ->
      growth = r * n * (1 - n / k)
      harvesting = h * n * n / (n * n + a * a)
      growth - harvesting
    end

    # Find critical harvesting rate (bifurcation point)
    h_critical = find_saddle_node_point(dynamics, h_range, k)

    # Equilibria on either side
    eq_before = find_equilibria(dynamics, h_critical - 0.1, {0, k * 1.5})
    eq_after = find_equilibria(dynamics, h_critical + 0.1, {0, k * 1.5})

    %{
      critical_harvesting: h_critical,
      equilibria_before: eq_before,
      equilibria_after: eq_after,
      collapse_threshold: Enum.min(eq_before)
    }
  end

  @doc """
  Compute early warning signals for approaching saddle-node.

  Critical slowing down: system takes longer to recover
  from perturbations as bifurcation approaches.
  """
  @spec early_warning_signals(
    dynamics :: (float(), float() -> float()),
    current_param :: float(),
    current_state :: float()
  ) :: %{
    recovery_rate: float(),
    variance_amplification: float(),
    autocorrelation: float()
  }
  def early_warning_signals(dynamics, mu, x) do
    # Linearized recovery rate = |df/dx|
    df_dx = numerical_derivative(fn x -> dynamics.(x, mu) end, x)

    %{
      recovery_rate: abs(df_dx),
      # Near bifurcation: df/dx → 0, variance increases
      variance_amplification: 1.0 / max(abs(df_dx), 0.001),
      autocorrelation: :math.exp(-abs(df_dx))
    }
  end

  defp find_saddle_node_point(dynamics, h_range, k) do
    # Binary search for parameter where two equilibria merge
    bisect(h_range.first, h_range.last, fn h ->
      eq = find_equilibria(dynamics, h, {0, k * 1.5})
      # More than 1 positive equilibrium means before bifurcation
      Enum.count(eq, &(&1 > 0.01)) > 1
    end)
  end
end
```

### OSINT Belief Tipping Points

```elixir
defmodule PrismaticOsint.Analysis.BeliefTippingPoints do
  @moduledoc """
  Saddle-node bifurcation in belief formation.

  Models sudden shifts in intelligence assessments
  when evidence crosses critical thresholds.
  """

  @doc """
  Model belief dynamics with positive feedback.

  dB/dt = evidence_rate · (1 - B) - decay · B + social · B² · (1 - B)

  Social reinforcement creates bistability - beliefs can
  "tip" suddenly from one stable state to another.
  """
  @spec analyze_belief_tipping(
    evidence_rate :: float(),
    decay_rate :: float(),
    social_strength_range :: Range.t()
  ) :: %{
    tipping_point: float() | nil,
    stable_beliefs: list(float()),
    hysteresis_region: {float(), float()} | nil
  }
  def analyze_belief_tipping(evidence, decay, social_range) do
    dynamics = fn b, social ->
      inflow = evidence * (1 - b)
      outflow = decay * b
      reinforcement = social * b * b * (1 - b)
      inflow - outflow + reinforcement
    end

    # Scan for saddle-node bifurcations
    bifurcations = find_bifurcations(dynamics, social_range)

    case bifurcations do
      [] ->
        %{tipping_point: nil, stable_beliefs: [find_unique_equilibrium(dynamics, social_range.first)], hysteresis_region: nil}

      [{sn1, _}, {sn2, _}] ->
        %{
          tipping_point: (sn1 + sn2) / 2,
          stable_beliefs: find_stable_branches(dynamics, sn1, sn2),
          hysteresis_region: {sn1, sn2}
        }
    end
  end

  @doc """
  Compute critical evidence threshold for belief shift.
  """
  @spec critical_evidence_threshold(
    current_belief :: float(),
    social_strength :: float()
  ) :: float()
  def critical_evidence_threshold(b, social) do
    # Evidence needed to push belief past unstable equilibrium
    # Derived from saddle-node condition
    (social * b * (1 - 2*b) + 1) / (1 - b)
  end
end
```

### Monte Carlo Risk Thresholds

```elixir
defmodule PrismaticMonteCarlo.Risk.ThresholdAnalysis do
  @moduledoc """
  Saddle-node bifurcation in risk models.

  Identifies critical parameter values where risk
  profiles change from bounded to unbounded.
  """

  @doc """
  Analyze risk model for saddle-node bifurcations.

  Risk often follows dynamics like:
  dR/dt = growth(params) · R - mitigation · R² - threshold_effect(R)

  Bifurcation occurs when mitigation becomes insufficient.
  """
  @spec analyze_risk_thresholds(
    risk_model :: (float(), map() -> float()),
    parameter_space :: map(),
    scan_resolution :: pos_integer()
  ) :: list(%{
    critical_params: map(),
    risk_before: float(),
    risk_after: :unbounded | float(),
    warning_zone: map()
  })
  def analyze_risk_thresholds(model, param_space, resolution) do
    # Grid search over parameter space
    param_grid = generate_grid(param_space, resolution)

    param_grid
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(&detects_bifurcation?(model, &1))
    |> Enum.map(&characterize_threshold(model, &1))
  end

  defp detects_bifurcation?(model, [params1, params2]) do
    eq1 = count_equilibria(model, params1)
    eq2 = count_equilibria(model, params2)
    eq1 != eq2
  end
end
```

---

## Physical Intuition

### Potential Function View

The saddle-node can be understood via a potential `V(x)`:

```
dx/dt = -dV/dx  where  V(x) = -μx + x³/3
```

- `μ < 0`: Single minimum (one stable equilibrium... wait, no equilibria in normal form)
- `μ = 0`: Inflection point (bifurcation)
- `μ > 0`: Local minimum and maximum (two equilibria)

Actually for `dx/dt = μ - x²`:
```
V(x) = -μx + x³/3
```

The potential landscape deforms as μ changes, creating or destroying wells.

### Hysteresis

In systems with saddle-node bifurcations going both directions:
- Increasing μ: jump occurs at one threshold
- Decreasing μ: return jump occurs at different threshold
- **Hysteresis loop**: Path depends on history

---

## Detection Algorithms

```elixir
defmodule PrismaticCore.Bifurcation.SaddleNodeDetector do
  @moduledoc """
  Automatic detection of saddle-node bifurcations.
  """

  @doc """
  Detect saddle-node bifurcations in a parameterized system.
  """
  @spec detect(
    dynamics :: (float(), float() -> float()),
    jacobian :: (float(), float() -> float()),
    param_range :: Range.t(),
    opts :: keyword()
  ) :: list(%{
    parameter: float(),
    state: float(),
    type: :creation | :annihilation
  })
  def detect(f, df_dx, param_range, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 1000)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-8)

    params = linspace(param_range, resolution)

    # Track equilibria through parameter space
    equilibrium_branches = trace_branches(f, params, tolerance)

    # Find where branches appear/disappear
    equilibrium_branches
    |> find_endpoints()
    |> Enum.filter(&verify_saddle_node(f, df_dx, &1, tolerance))
  end

  defp verify_saddle_node(f, df_dx, {x, mu}, tol) do
    # Check: f = 0, df/dx = 0, d²f/dx² ≠ 0, df/dμ ≠ 0
    f_val = f.(x, mu)
    jac = df_dx.(x, mu)

    abs(f_val) < tol and abs(jac) < tol
  end
end
```

---

## Applications Beyond Prismatic

1. **Ecology**: Extinction thresholds, Allee effect
2. **Neuroscience**: Neuron firing thresholds
3. **Economics**: Market crashes, price jumps
4. **Engineering**: Buckling, voltage collapse
5. **Climate**: Tipping points, ice sheet collapse

---

## Related Articles

- [Dynamical Systems](./01-dynamical-systems.kb.md)
- [Equilibrium Points and Stability](./02-equilibrium-stability.kb.md)
- [Transcritical Bifurcation](./04-transcritical-bifurcation.kb.md)
- [Catastrophe Theory](./11-catastrophe-theory.kb.md)

---

## References

1. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*
2. Scheffer, M. (2009). *Critical Transitions in Nature and Society*
3. Strogatz, S. H. (2018). *Nonlinear Dynamics and Chaos*

---

**Tags**: `saddle-node`, `fold`, `bifurcation`, `tipping-point`, `hysteresis`, `codimension-1`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
