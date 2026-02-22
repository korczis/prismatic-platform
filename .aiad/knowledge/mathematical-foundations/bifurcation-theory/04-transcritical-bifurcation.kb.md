# Transcritical Bifurcation

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Local Bifurcation
**Codimension**: 1
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **transcritical bifurcation** is characterized by an exchange of stability between two equilibria as a parameter varies. Unlike saddle-node, equilibria are neither created nor destroyed - they simply swap stability.

### Normal Form

```
dx/dt = μx - x²
```

or equivalently:
```
dx/dt = x(μ - x)
```

### Behavior

| Parameter | Equilibria | Stability of x=0 | Stability of x=μ |
|-----------|------------|------------------|------------------|
| `μ < 0` | `x* = 0, μ` | Stable | Unstable |
| `μ = 0` | `x* = 0` (double) | Half-stable | Coincident |
| `μ > 0` | `x* = 0, μ` | Unstable | Stable |

---

## Mathematical Analysis

### Equilibria

Setting `dx/dt = 0`:
```
x(μ - x) = 0  →  x* = 0  or  x* = μ
```

Two equilibria exist for all μ, intersecting at μ = 0.

### Stability

Jacobian: `df/dx = μ - 2x`

At `x* = 0`: `df/dx = μ`
- μ < 0: stable
- μ > 0: unstable

At `x* = μ`: `df/dx = -μ`
- μ < 0: unstable
- μ > 0: stable

### Bifurcation Diagram

```
         x
         |        x* = μ (stable for μ > 0)
         |       /
         |      /
         |     /
    -----+----*-----------> μ
         |   / x* = 0
         |  /  (stable for μ < 0)
         | /
```

The two branches cross at the origin, exchanging stability.

---

## General Conditions

For `dx/dt = f(x, μ)`, a transcritical bifurcation at `(x*, μ*)` requires:

1. **Equilibrium**: `f(x*, μ*) = 0`
2. **Singularity**: `∂f/∂x(x*, μ*) = 0`
3. **Transcritical condition**: `∂f/∂μ(x*, μ*) = 0` (both branches pass through)
4. **Transversality**: `∂²f/∂x∂μ(x*, μ*) ≠ 0`
5. **Non-degeneracy**: `∂²f/∂x²(x*, μ*) ≠ 0`

### Key Difference from Saddle-Node

- **Saddle-node**: `∂f/∂μ ≠ 0` (branches don't cross)
- **Transcritical**: `∂f/∂μ = 0` (branches cross at bifurcation)

---

## Canonical Example: Epidemic Model

The **SIS epidemic model** exhibits transcritical bifurcation:

```
dI/dt = βSI - γI = β(N-I)I - γI = (βN - γ)I - βI²
```

where:
- `I` = infected population
- `S = N - I` = susceptible population
- `β` = infection rate
- `γ` = recovery rate
- `R₀ = βN/γ` = basic reproduction number

### Bifurcation Parameter

Let `μ = R₀ - 1`:
- `μ < 0` (R₀ < 1): Disease-free equilibrium `I = 0` is stable
- `μ > 0` (R₀ > 1): Endemic equilibrium `I = N(1 - 1/R₀)` is stable

The transcritical bifurcation at R₀ = 1 determines epidemic threshold.

---

## Prismatic Platform Integration

### Agent Activation Thresholds

```elixir
defmodule PrismaticAgents.Activation.TranscriticalAnalysis do
  @moduledoc """
  Transcritical bifurcation in agent activation dynamics.

  Models transitions where inactive agents become active
  (and vice versa) based on environmental parameters.
  """

  @doc """
  Analyze agent activation model.

  Model: dA/dt = r·A·(μ - A/K)

  where:
  - A = active agents
  - r = activation rate
  - μ = activation parameter (resource availability, task demand)
  - K = carrying capacity

  At μ = 0, exchange between:
  - A = 0 (inactive state)
  - A = μK (active state)
  """
  @spec analyze_activation_threshold(
    activation_rate :: float(),
    carrying_capacity :: float(),
    resource_range :: Range.t()
  ) :: %{
    critical_resource: float(),
    inactive_stable_region: {float(), float()},
    active_stable_region: {float(), float()},
    transition_sharpness: float()
  }
  def analyze_activation_threshold(r, k, resource_range) do
    # Transcritical bifurcation at μ = 0
    %{
      critical_resource: 0.0,
      inactive_stable_region: {resource_range.first, 0.0},
      active_stable_region: {0.0, resource_range.last},
      transition_sharpness: r * k  # How quickly transition occurs
    }
  end

  @doc """
  Compute critical mass for agent activation cascade.

  In networks, activation can spread - this finds the
  threshold where individual activation leads to collective.
  """
  @spec critical_mass(
    network_degree :: float(),
    activation_threshold :: float()
  ) :: float()
  def critical_mass(k_avg, theta) do
    # From network epidemic threshold
    # R₀ = k_avg · β / γ = 1 at transcritical
    theta / k_avg
  end
end
```

### OSINT Source Reliability Threshold

```elixir
defmodule PrismaticOsint.Sources.ReliabilityThreshold do
  @moduledoc """
  Transcritical bifurcation in source reliability dynamics.

  Models when sources transition from unreliable to reliable
  based on verification and confirmation patterns.
  """

  @doc """
  Model source reliability evolution.

  dR/dt = confirmation_rate · R · (quality - R)

  where:
  - R = reliability score
  - quality = intrinsic source quality parameter

  Transcritical at quality = 0:
  - quality < 0: unreliable (R → 0) stable
  - quality > 0: reliable (R → quality) stable
  """
  @spec analyze_source_transition(
    source_id :: String.t(),
    confirmation_history :: list(boolean()),
    quality_estimate :: float()
  ) :: %{
    reliability_equilibrium: float(),
    stability: :reliable | :unreliable,
    transition_proximity: float()
  }
  def analyze_source_transition(source_id, confirmations, quality) do
    confirmation_rate = Enum.count(confirmations, & &1) / max(length(confirmations), 1)

    equilibrium = if quality > 0, do: quality, else: 0.0

    %{
      reliability_equilibrium: equilibrium,
      stability: if(quality > 0, do: :reliable, else: :unreliable),
      transition_proximity: abs(quality)  # Distance to bifurcation
    }
  end

  @doc """
  Compute verification effort needed to cross threshold.
  """
  @spec verification_effort_to_transition(
    current_quality :: float(),
    target_reliability :: :reliable | :unreliable
  ) :: float()
  def verification_effort_to_transition(quality, :reliable) when quality < 0 do
    # Need to increase quality past 0
    abs(quality)
  end
  def verification_effort_to_transition(quality, :unreliable) when quality > 0 do
    # Need to decrease quality past 0
    quality
  end
  def verification_effort_to_transition(_quality, _target), do: 0.0
end
```

### Knowledge Propagation in Graph Database

```elixir
defmodule PrismaticStorageKuzudb.Propagation.TranscriticalAnalysis do
  @moduledoc """
  Transcritical bifurcation in knowledge propagation on graphs.

  Models when information spreading transitions from
  dying out to persisting in the network.
  """

  @doc """
  Analyze knowledge persistence threshold.

  Knowledge spreading model:
  dK_i/dt = Σⱼ A_ij · β · K_j · (1 - K_i) - γ · K_i

  where:
  - K_i = knowledge level at node i
  - A_ij = adjacency matrix
  - β = spreading rate
  - γ = forgetting rate

  Transcritical at β·λ_max = γ where λ_max is largest
  eigenvalue of adjacency matrix.
  """
  @spec knowledge_persistence_threshold(
    adjacency_matrix :: Matrix.t(),
    forgetting_rate :: float()
  ) :: %{
    critical_spreading_rate: float(),
    network_susceptibility: float(),
    hub_influence: list({node_id :: term(), float()})
  }
  def knowledge_persistence_threshold(adj_matrix, gamma) do
    lambda_max = Matrix.spectral_radius(adj_matrix)

    %{
      critical_spreading_rate: gamma / lambda_max,
      network_susceptibility: lambda_max,
      hub_influence: compute_hub_influence(adj_matrix)
    }
  end

  @doc """
  Compute endemic knowledge level above threshold.
  """
  @spec endemic_knowledge_level(
    spreading_rate :: float(),
    forgetting_rate :: float(),
    spectral_radius :: float()
  ) :: float()
  def endemic_knowledge_level(beta, gamma, lambda_max) do
    r0 = beta * lambda_max / gamma

    if r0 > 1 do
      # Endemic equilibrium (approximate for heterogeneous networks)
      1 - 1/r0
    else
      0.0
    end
  end
end
```

---

## Structural Instability

Unlike saddle-node, transcritical bifurcation is **structurally unstable**:
- Small perturbations can break the exact crossing
- Requires special structure (e.g., x = 0 always equilibrium)
- Often occurs due to physical constraints (e.g., population ≥ 0)

### Unfolding

Adding a constant term `ε`:
```
dx/dt = μx - x² + ε
```

For `ε ≠ 0`, the transcritical unfolds into:
- Two saddle-node bifurcations (for small `ε`)
- Or an imperfect bifurcation with avoided crossing

---

## Comparison with Other Codimension-1 Bifurcations

| Property | Saddle-Node | Transcritical | Pitchfork |
|----------|-------------|---------------|-----------|
| Equilibria created/destroyed | Yes | No | Yes |
| Stability exchange | N/A | Yes | Yes |
| Structural stability | Yes | No | No |
| Requires symmetry | No | Yes (trivial eq.) | Yes |
| Normal form | μ - x² | μx - x² | μx - x³ |

---

## Detection Algorithm

```elixir
defmodule PrismaticCore.Bifurcation.TranscriticalDetector do
  @moduledoc """
  Detection of transcritical bifurcations.
  """

  @doc """
  Detect transcritical bifurcations by tracking equilibrium branches.
  """
  @spec detect(
    dynamics :: (float(), float() -> float()),
    param_range :: Range.t(),
    opts :: keyword()
  ) :: list(%{
    parameter: float(),
    crossing_state: float(),
    branches: {list(float()), list(float())}
  })
  def detect(f, param_range, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 500)

    params = linspace(param_range, resolution)

    # Trace all equilibrium branches
    branches = trace_all_branches(f, params)

    # Find crossings (same state, different branches)
    find_branch_crossings(branches)
    |> Enum.filter(&verify_stability_exchange(f, &1))
  end

  defp verify_stability_exchange(f, {mu, x, branch1, branch2}) do
    # Check that stability switches between branches
    # df/dx changes sign on each branch as crossing is traversed
    eps = 0.01

    stab1_before = stability_at(f, mu - eps, branch1)
    stab1_after = stability_at(f, mu + eps, branch1)
    stab2_before = stability_at(f, mu - eps, branch2)
    stab2_after = stability_at(f, mu + eps, branch2)

    stab1_before != stab1_after and stab2_before != stab2_after
  end
end
```

---

## Related Articles

- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Pitchfork Bifurcation](./05-pitchfork-bifurcation.kb.md)
- [Equilibrium Points and Stability](./02-equilibrium-stability.kb.md)
- [Phase Transitions](./12-phase-transitions.kb.md)

---

## References

1. Strogatz, S. H. (2018). *Nonlinear Dynamics and Chaos*, Chapter 3
2. Pastor-Satorras, R., & Vespignani, A. (2001). Epidemic spreading in scale-free networks. *Physical Review Letters*
3. Anderson, R. M., & May, R. M. (1991). *Infectious Diseases of Humans*

---

**Tags**: `transcritical`, `bifurcation`, `epidemic-threshold`, `stability-exchange`, `codimension-1`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
