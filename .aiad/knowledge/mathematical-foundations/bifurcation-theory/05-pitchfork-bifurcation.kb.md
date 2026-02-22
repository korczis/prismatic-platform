# Pitchfork Bifurcation

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Local Bifurcation
**Codimension**: 1
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **pitchfork bifurcation** involves the creation of a symmetric pair of equilibria from a single equilibrium. It requires **symmetry** in the system (specifically, x → -x symmetry).

### Supercritical Normal Form

```
dx/dt = μx - x³
```

### Subcritical Normal Form

```
dx/dt = μx + x³
```

---

## Supercritical Pitchfork

### Behavior

| Parameter | Equilibria | Stability |
|-----------|------------|-----------|
| `μ < 0` | `x* = 0` only | Stable |
| `μ = 0` | `x* = 0` | Marginally stable |
| `μ > 0` | `x* = 0, ±√μ` | 0 unstable, ±√μ stable |

### Bifurcation Diagram

```
         x
         |     /  x* = +√μ (stable)
         |    /
         |   /
    =====+==*===========> μ
         |   \  x* = 0 (unstable for μ > 0)
         |    \
         |     \  x* = -√μ (stable)
```

The diagram resembles a pitchfork, hence the name.

### Physical Interpretation

**Symmetry breaking**: For μ > 0, the symmetric equilibrium x = 0 becomes unstable, and the system "chooses" one of two equivalent stable states ±√μ.

---

## Subcritical Pitchfork

### Behavior

| Parameter | Equilibria | Stability |
|-----------|------------|-----------|
| `μ < 0` | `x* = 0, ±√(-μ)` | 0 stable, ±√(-μ) unstable |
| `μ = 0` | `x* = 0` | Marginally stable |
| `μ > 0` | `x* = 0` only | Unstable |

### Bifurcation Diagram

```
         x
         |     \  x* = +√(-μ) (unstable)
         |      \
         |       \
    =====+========*======> μ
         |       / x* = 0 (stable for μ < 0)
         |      /
         |     /  x* = -√(-μ) (unstable)
```

### Dangerous Transition

Subcritical pitchfork leads to **catastrophic jumps**:
- As μ increases through 0, the only equilibrium becomes unstable
- System must jump to a distant attractor
- No gradual transition possible

---

## Mathematical Analysis

### Supercritical Equilibria

```
μx - x³ = 0  →  x(μ - x²) = 0
```

Solutions: `x* = 0` or `x* = ±√μ` (for μ > 0)

### Stability (Supercritical)

Jacobian: `df/dx = μ - 3x²`

At `x* = 0`: `df/dx = μ` → stable if μ < 0
At `x* = ±√μ`: `df/dx = μ - 3μ = -2μ` → stable if μ > 0

---

## General Conditions

For `dx/dt = f(x, μ)` with f(-x, μ) = -f(x, μ) (odd symmetry):

1. **Equilibrium**: `f(0, μ*) = 0` (automatically satisfied by symmetry)
2. **Singularity**: `∂f/∂x(0, μ*) = 0`
3. **Transversality**: `∂²f/∂x∂μ(0, μ*) ≠ 0`
4. **Determines type**:
   - `∂³f/∂x³(0, μ*) < 0`: Supercritical
   - `∂³f/∂x³(0, μ*) > 0`: Subcritical

---

## Prismatic Platform Integration

### Agent Consensus Breaking

```elixir
defmodule PrismaticAgents.Consensus.PitchforkAnalysis do
  @moduledoc """
  Pitchfork bifurcation in agent consensus dynamics.

  Models spontaneous symmetry breaking where uniform
  agent state becomes unstable and splits into two camps.
  """

  @doc """
  Analyze consensus model for pitchfork bifurcation.

  Model: dx_i/dt = f(x_i) + K/N · Σⱼ(x_j - x_i) + noise

  where f(x) = μx - x³ (symmetric single-agent dynamics)

  At high coupling K: consensus (all x_i = 0)
  At low coupling K: bifurcation to ±√μ camps
  """
  @spec analyze_consensus_bifurcation(
    coupling_strength :: float(),
    intrinsic_param :: float(),
    num_agents :: pos_integer()
  ) :: %{
    consensus_stable: boolean(),
    polarization_equilibria: list(float()),
    critical_coupling: float()
  }
  def analyze_consensus_bifurcation(k, mu, n) do
    # Effective bifurcation parameter for mean-field
    mu_eff = mu - k

    %{
      consensus_stable: mu_eff < 0,
      polarization_equilibria: if(mu_eff > 0, do: [:math.sqrt(mu_eff), -:math.sqrt(mu_eff)], else: []),
      critical_coupling: mu  # Bifurcation at K = μ
    }
  end

  @doc """
  Detect emerging polarization in agent population.
  """
  @spec detect_polarization(
    agent_states :: list(float()),
    threshold :: float()
  ) :: %{
    polarized: boolean(),
    camps: list(list(float())),
    polarization_index: float()
  }
  def detect_polarization(states, threshold \\ 0.1) do
    mean = Enum.sum(states) / length(states)
    variance = states |> Enum.map(&((&1 - mean) ** 2)) |> Enum.sum() |> Kernel./(length(states))

    # Bimodality detection
    positive = Enum.filter(states, &(&1 > threshold))
    negative = Enum.filter(states, &(&1 < -threshold))
    neutral = Enum.filter(states, &(abs(&1) <= threshold))

    %{
      polarized: length(positive) > 0 and length(negative) > 0 and length(neutral) < length(states) / 2,
      camps: [negative, neutral, positive],
      polarization_index: variance / max(mean ** 2, 0.01)
    }
  end
end
```

### OSINT Assessment Polarization

```elixir
defmodule PrismaticOsint.Assessment.PolarizationDynamics do
  @moduledoc """
  Pitchfork bifurcation in intelligence assessment.

  Models how ambiguous evidence can lead to polarized
  interpretations among analysts.
  """

  @doc """
  Model analyst opinion dynamics.

  dO/dt = bias · O - saturation · O³ + noise

  where:
  - O = opinion/assessment (negative to positive)
  - bias = confirmation bias strength
  - saturation = opinion saturation effect

  Supercritical pitchfork: as bias increases, neutral
  assessment becomes unstable → polarization
  """
  @spec analyze_opinion_polarization(
    bias_strength :: float(),
    saturation :: float(),
    analyst_opinions :: list(float())
  ) :: %{
    stable_assessments: list(float()),
    consensus_possible: boolean(),
    polarization_risk: float()
  }
  def analyze_opinion_polarization(bias, saturation, opinions) do
    # Effective parameter
    mu = bias / saturation

    stable = if mu > 0 do
      amplitude = :math.sqrt(mu)
      [-amplitude, amplitude]
    else
      [0.0]
    end

    current_spread = statistics_spread(opinions)

    %{
      stable_assessments: stable,
      consensus_possible: mu < 0,
      polarization_risk: mu / (1 + abs(mu))  # Normalized to [0, 1)
    }
  end

  @doc """
  Compute debiasing effort needed for consensus.
  """
  @spec debiasing_requirement(
    current_bias :: float(),
    saturation :: float()
  ) :: %{
    bias_reduction_needed: float(),
    intervention_difficulty: :easy | :moderate | :hard
  }
  def debiasing_requirement(bias, saturation) do
    # Need bias/saturation < 0 for stable consensus
    reduction = max(0, bias)

    difficulty = cond do
      reduction < 0.1 -> :easy
      reduction < 0.5 -> :moderate
      true -> :hard
    end

    %{
      bias_reduction_needed: reduction,
      intervention_difficulty: difficulty
    }
  end
end
```

### Storage Replication Modes

```elixir
defmodule PrismaticStorageCore.Replication.PitchforkAnalysis do
  @moduledoc """
  Pitchfork bifurcation in distributed storage replication.

  Models transitions between symmetric replication and
  asymmetric primary-secondary modes.
  """

  @doc """
  Analyze replication mode stability.

  Under symmetric load, all replicas share equally.
  Under asymmetric load, pitchfork bifurcation leads to
  primary-secondary differentiation.
  """
  @spec analyze_replication_mode(
    load_asymmetry :: float(),
    coupling_strength :: float(),
    num_replicas :: pos_integer()
  ) :: %{
    mode: :symmetric | :primary_secondary,
    primary_candidates: list(pos_integer()),
    load_distribution: list(float())
  }
  def analyze_replication_mode(asymmetry, coupling, n) do
    # Bifurcation parameter
    mu = asymmetry - coupling

    if mu < 0 do
      # Symmetric mode stable
      equal_load = 1.0 / n
      %{
        mode: :symmetric,
        primary_candidates: Enum.to_list(1..n),
        load_distribution: List.duplicate(equal_load, n)
      }
    else
      # Primary-secondary differentiation
      primary_load = 1.0 / n + :math.sqrt(mu)
      secondary_load = 1.0 / n - :math.sqrt(mu) / (n - 1)

      %{
        mode: :primary_secondary,
        primary_candidates: [1],  # Symmetry broken, one becomes primary
        load_distribution: [primary_load | List.duplicate(secondary_load, n - 1)]
      }
    end
  end
end
```

---

## Imperfect Pitchfork

Real systems rarely have perfect symmetry. Adding asymmetric perturbation:

```
dx/dt = h + μx - x³
```

where `h` is an imperfection parameter.

### Effects
- No true bifurcation for `h ≠ 0`
- "Preferred" direction for symmetry breaking
- Smooth transition instead of sudden split
- Hysteresis possible

---

## Euler Buckling Example

Classical mechanical example: a compressed column.

```
d²θ/dt² + γ·dθ/dt = (P/P_c - 1)·θ - θ³
```

where:
- θ = deflection angle
- P = applied load
- P_c = critical load
- γ = damping

At P = P_c: supercritical pitchfork bifurcation
- P < P_c: straight column stable
- P > P_c: buckled states θ = ±√(P/P_c - 1) stable

---

## Detection Algorithm

```elixir
defmodule PrismaticCore.Bifurcation.PitchforkDetector do
  @moduledoc """
  Detection of pitchfork bifurcations.
  """

  @doc """
  Detect pitchfork bifurcations in symmetric systems.
  """
  @spec detect(
    dynamics :: (float(), float() -> float()),
    param_range :: Range.t(),
    opts :: keyword()
  ) :: list(%{
    parameter: float(),
    type: :supercritical | :subcritical,
    branches: list(float())
  })
  def detect(f, param_range, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 500)

    # Verify symmetry
    unless is_symmetric?(f, Enum.random(linspace(param_range, 10))), do:
      raise "System must have x → -x symmetry for pitchfork"

    params = linspace(param_range, resolution)

    # Track x = 0 branch stability
    zero_stability = Enum.map(params, fn mu ->
      {mu, numerical_derivative(fn x -> f.(x, mu) end, 0.0)}
    end)

    # Find sign changes (bifurcation points)
    zero_stability
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [{_, s1}, {_, s2}] -> s1 * s2 < 0 end)
    |> Enum.map(fn [{mu1, s1}, {mu2, _}] ->
      mu_bif = (mu1 + mu2) / 2

      # Determine type from third derivative
      d3f = third_derivative(fn x -> f.(x, mu_bif) end, 0.0)
      type = if d3f < 0, do: :supercritical, else: :subcritical

      # Find new branches
      branches = find_nonzero_branches(f, mu_bif, type)

      %{parameter: mu_bif, type: type, branches: branches}
    end)
  end

  defp is_symmetric?(f, mu) do
    test_points = [-1.0, -0.5, 0.5, 1.0]
    Enum.all?(test_points, fn x ->
      abs(f.(x, mu) + f.(-x, mu)) < 1.0e-10
    end)
  end
end
```

---

## Related Articles

- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Transcritical Bifurcation](./04-transcritical-bifurcation.kb.md)
- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Catastrophe Theory](./11-catastrophe-theory.kb.md)

---

## References

1. Strogatz, S. H. (2018). *Nonlinear Dynamics and Chaos*, Chapter 3
2. Cross, M. C., & Hohenberg, P. C. (1993). Pattern formation outside of equilibrium. *Reviews of Modern Physics*
3. Thompson, J. M. T., & Hunt, G. W. (1973). *A General Theory of Elastic Stability*

---

**Tags**: `pitchfork`, `bifurcation`, `symmetry-breaking`, `polarization`, `buckling`, `codimension-1`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
