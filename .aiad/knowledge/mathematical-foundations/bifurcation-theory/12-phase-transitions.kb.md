# Phase Transitions

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Applied Theory
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **phase transition** is a qualitative change in the macroscopic state of a system as a control parameter (temperature, pressure, coupling strength) passes through a critical value. Phase transitions are bifurcations in statistical mechanics and many-body systems.

### Connection to Bifurcation Theory

| Bifurcation Concept | Phase Transition Analog |
|---------------------|------------------------|
| Equilibrium | Thermodynamic phase |
| Bifurcation parameter | Temperature, field, etc. |
| Order parameter | Magnetization, density, etc. |
| Pitchfork bifurcation | Second-order transition |
| Saddle-node bifurcation | First-order transition |
| Critical point | Bifurcation point |

---

## Classification of Phase Transitions

### First-Order (Discontinuous)

- **Order parameter jumps** at transition
- **Latent heat** released/absorbed
- **Coexistence** of phases at transition
- **Hysteresis** possible
- **Bifurcation analog**: Saddle-node

**Examples**: Water boiling, melting, gas-liquid transition below critical point

### Second-Order (Continuous)

- **Order parameter continuous** but derivative discontinuous
- **No latent heat**
- **Diverging correlation length** at critical point
- **Critical fluctuations** and power-law behavior
- **Bifurcation analog**: Pitchfork, transcritical

**Examples**: Ferromagnetic transition, superconductivity, superfluidity

### Infinite-Order (Kosterlitz-Thouless)

- **Essential singularity** in free energy
- **No local order parameter**
- **Topological nature**

**Example**: 2D XY model vortex unbinding

---

## Landau Theory

Landau's phenomenological theory describes phase transitions via an **order parameter** expansion of free energy.

### Free Energy Expansion

For order parameter `m`:
```
F(m, T) = F₀ + a(T)m² + b(T)m⁴ + ...
```

where typically:
```
a(T) = a₀(T - Tc)
b(T) = b > 0 (for stability)
```

### Second-Order Transition

Minimizing `F`:
```
∂F/∂m = 2am + 4bm³ = 0
```

Solutions:
- `m = 0` for `T > Tc` (high-temperature phase)
- `m = ±√(-a/2b) = ±√(a₀(Tc-T)/2b)` for `T < Tc` (ordered phase)

**This is exactly the supercritical pitchfork bifurcation!**

### First-Order Transition

Add cubic term (requires broken symmetry):
```
F(m) = am² + cm³ + bm⁴
```

Or include sixth-order with negative quartic:
```
F(m) = am² - bm⁴ + cm⁶
```

**Corresponds to subcritical pitchfork or saddle-node.**

---

## Critical Exponents and Universality

### Critical Exponents

Near critical point `T → Tc`:

| Exponent | Definition | Quantity |
|----------|------------|----------|
| β | `m ~ |T - Tc|^β` | Order parameter |
| γ | `χ ~ |T - Tc|^{-γ}` | Susceptibility |
| ν | `ξ ~ |T - Tc|^{-ν}` | Correlation length |
| α | `C ~ |T - Tc|^{-α}` | Specific heat |
| δ | `m ~ |H|^{1/δ}` at Tc | Critical isotherm |
| η | `G(r) ~ r^{-(d-2+η)}` at Tc | Correlation function |

### Mean-Field Values

From Landau theory:
```
β = 1/2,  γ = 1,  ν = 1/2,  α = 0,  δ = 3,  η = 0
```

### Universality

Systems with same:
- Dimension
- Order parameter symmetry
- Range of interactions

have **identical critical exponents** regardless of microscopic details.

---

## Prismatic Platform Integration

### Agent Phase Transitions

```elixir
defmodule PrismaticAgents.Collective.PhaseTransitions do
  @moduledoc """
  Phase transition analysis for agent collectives.

  Models order-disorder transitions in agent behavior.
  """

  @doc """
  Analyze synchronization transition in oscillator network.

  Kuramoto model exhibits continuous phase transition
  from incoherent to synchronized state.
  """
  @spec synchronization_transition(
    natural_frequencies :: list(float()),
    coupling_range :: Range.t(),
    num_samples :: pos_integer()
  ) :: %{
    critical_coupling: float(),
    order_parameter_curve: list({float(), float()}),
    critical_exponent_beta: float()
  }
  def synchronization_transition(omegas, k_range, samples) do
    n = length(omegas)

    # Sample order parameter vs coupling
    curve = k_range
    |> linspace(samples)
    |> Enum.map(fn k ->
      r = compute_steady_state_order_parameter(omegas, k)
      {k, r}
    end)

    # Find critical coupling (where r becomes nonzero)
    k_c = find_critical_coupling(curve)

    # Fit critical exponent
    beta = fit_critical_exponent(curve, k_c)

    %{
      critical_coupling: k_c,
      order_parameter_curve: curve,
      critical_exponent_beta: beta
    }
  end

  @doc """
  Detect phase in current agent state.
  """
  @spec detect_phase(
    agent_states :: list(float()),
    thresholds :: keyword()
  ) :: %{
    phase: :disordered | :ordered | :critical,
    order_parameter: float(),
    susceptibility: float()
  }
  def detect_phase(states, thresholds \\ []) do
    order_threshold = Keyword.get(thresholds, :order, 0.5)
    fluctuation_threshold = Keyword.get(thresholds, :fluctuation, 0.3)

    r = compute_order_parameter(states)
    chi = compute_susceptibility(states)

    phase = cond do
      r > order_threshold -> :ordered
      chi > fluctuation_threshold -> :critical
      true -> :disordered
    end

    %{
      phase: phase,
      order_parameter: r,
      susceptibility: chi
    }
  end

  @doc """
  Finite-size scaling analysis.

  Extract infinite-system behavior from finite agent simulations.
  """
  @spec finite_size_scaling(
    system_sizes :: list(pos_integer()),
    transition_curves :: list(list({float(), float()}))
  ) :: %{
    critical_point: float(),
    critical_exponents: map(),
    scaling_function: (float(), pos_integer() -> float())
  }
  def finite_size_scaling(sizes, curves) do
    # Find crossing points (size-independent at Tc)
    k_c = find_crossing_point(sizes, curves)

    # Extract exponents from data collapse
    exponents = fit_exponents(sizes, curves, k_c)

    %{
      critical_point: k_c,
      critical_exponents: exponents,
      scaling_function: build_scaling_function(exponents)
    }
  end

  defp compute_order_parameter(states) do
    # For oscillators: r = |Σ e^{iθ}| / N
    n = length(states)
    {sum_cos, sum_sin} = Enum.reduce(states, {0.0, 0.0}, fn theta, {c, s} ->
      {c + :math.cos(theta), s + :math.sin(theta)}
    end)
    :math.sqrt(sum_cos * sum_cos + sum_sin * sum_sin) / n
  end

  defp compute_susceptibility(states) do
    # χ = N · Var(r)
    # Requires time series of order parameter
    n = length(states)
    r = compute_order_parameter(states)
    # Simplified: variance of states as proxy
    mean = Enum.sum(states) / n
    variance = states
    |> Enum.map(&((&1 - mean) * (&1 - mean)))
    |> Enum.sum()
    |> Kernel./(n)

    n * variance
  end
end
```

### OSINT Information Phase Transitions

```elixir
defmodule PrismaticOsint.Dynamics.InformationPhases do
  @moduledoc """
  Phase transitions in information spreading and belief formation.
  """

  @doc """
  Analyze epidemic threshold as phase transition.

  SIS model: transcritical bifurcation = second-order transition
  Bistable model: saddle-node = first-order transition
  """
  @spec analyze_spreading_transition(
    network :: Graph.t(),
    model :: :sis | :bistable,
    param_range :: Range.t()
  ) :: %{
    transition_type: :first_order | :second_order,
    critical_parameter: float(),
    phase_diagram: list(map())
  }
  def analyze_spreading_transition(network, model, param_range) do
    spectral_radius = Graph.spectral_radius(network)

    case model do
      :sis ->
        # Transcritical at β/γ = 1/λ_max
        %{
          transition_type: :second_order,
          critical_parameter: 1.0 / spectral_radius,
          phase_diagram: build_sis_phase_diagram(network, param_range)
        }

      :bistable ->
        # Saddle-node creates hysteresis
        %{
          transition_type: :first_order,
          critical_parameter: find_bistable_threshold(network, param_range),
          phase_diagram: build_bistable_phase_diagram(network, param_range)
        }
    end
  end

  @doc """
  Detect critical slowing down approaching information transition.

  Near phase transition, system responds slowly to perturbations.
  """
  @spec detect_critical_slowing(
    time_series :: list(float()),
    window_size :: pos_integer()
  ) :: %{
    approaching_transition: boolean(),
    autocorrelation_trend: :increasing | :decreasing | :stable,
    variance_trend: :increasing | :decreasing | :stable,
    estimated_distance_to_critical: float()
  }
  def detect_critical_slowing(series, window) do
    # Compute autocorrelation and variance in sliding windows
    windows = Enum.chunk_every(series, window, div(window, 2), :discard)

    autocorrs = Enum.map(windows, &compute_autocorrelation(&1, 1))
    variances = Enum.map(windows, &compute_variance/1)

    ac_trend = trend(autocorrs)
    var_trend = trend(variances)

    approaching = ac_trend == :increasing and var_trend == :increasing

    %{
      approaching_transition: approaching,
      autocorrelation_trend: ac_trend,
      variance_trend: var_trend,
      estimated_distance_to_critical: estimate_distance(autocorrs)
    }
  end

  @doc """
  Compute phase coexistence for first-order transition.
  """
  @spec phase_coexistence(
    free_energy :: (float() -> float()),
    param :: float()
  ) :: %{
    coexisting_phases: list(float()),
    maxwell_construction: {float(), float()},
    spinodal_points: list(float())
  }
  def phase_coexistence(f, mu) do
    # Find local minima (stable phases)
    minima = find_local_minima(f)

    # Maxwell construction: equal-area rule
    maxwell = if length(minima) >= 2 do
      compute_maxwell_tie_line(f, minima)
    else
      nil
    end

    # Spinodal points (stability limits)
    spinodals = find_inflection_points(f)

    %{
      coexisting_phases: minima,
      maxwell_construction: maxwell,
      spinodal_points: spinodals
    }
  end
end
```

### Graph Database Percolation

```elixir
defmodule PrismaticStorageKuzudb.Percolation.PhaseTransition do
  @moduledoc """
  Percolation phase transition in graph databases.

  Models connectivity phase transitions as edges/nodes
  are added or removed.
  """

  @doc """
  Analyze site percolation on graph.

  At critical occupation probability p_c, giant
  connected component emerges (second-order transition).
  """
  @spec site_percolation(
    graph :: Graph.t(),
    probability_range :: Range.t(),
    samples_per_point :: pos_integer()
  ) :: %{
    percolation_threshold: float(),
    order_parameter_curve: list({float(), float()}),
    susceptibility_peak: {float(), float()}
  }
  def site_percolation(graph, p_range, samples) do
    n = Graph.num_nodes(graph)

    curve = p_range
    |> linspace(50)
    |> Enum.map(fn p ->
      # Monte Carlo sampling
      gcc_sizes = 1..samples
      |> Enum.map(fn _ ->
        occupied = random_occupation(n, p)
        subgraph = Graph.induced_subgraph(graph, occupied)
        Graph.largest_component_size(subgraph) / n
      end)

      mean_gcc = Enum.sum(gcc_sizes) / samples
      {p, mean_gcc}
    end)

    # Find threshold (steepest rise)
    p_c = find_steepest_point(curve)

    # Susceptibility (variance of GCC size)
    susceptibility = compute_susceptibility_curve(graph, p_range, samples)
    chi_peak = Enum.max_by(susceptibility, fn {_, chi} -> chi end)

    %{
      percolation_threshold: p_c,
      order_parameter_curve: curve,
      susceptibility_peak: chi_peak
    }
  end

  @doc """
  Analyze bond percolation (edge removal).
  """
  @spec bond_percolation(
    graph :: Graph.t(),
    edge_prob_range :: Range.t()
  ) :: %{
    percolation_threshold: float(),
    critical_exponents: map(),
    universality_class: atom()
  }
  def bond_percolation(graph, p_range) do
    # Similar analysis but for edge occupation
    result = analyze_bond_percolation_monte_carlo(graph, p_range)

    # Determine universality class from lattice structure
    class = determine_universality_class(graph)

    %{
      percolation_threshold: result.threshold,
      critical_exponents: result.exponents,
      universality_class: class
    }
  end

  @doc """
  Compute cluster size distribution at criticality.

  At p = p_c, cluster sizes follow power law.
  """
  @spec critical_cluster_distribution(
    graph :: Graph.t(),
    at_threshold :: float(),
    num_samples :: pos_integer()
  ) :: %{
    size_distribution: list({pos_integer(), float()}),
    power_law_exponent: float(),
    scaling_relation_satisfied: boolean()
  }
  def critical_cluster_distribution(graph, p_c, samples) do
    # Generate many realizations at criticality
    all_clusters = 1..samples
    |> Enum.flat_map(fn _ ->
      occupied = random_occupation(Graph.num_nodes(graph), p_c)
      subgraph = Graph.induced_subgraph(graph, occupied)
      Graph.connected_component_sizes(subgraph)
    end)

    # Bin into distribution
    distribution = histogram(all_clusters)

    # Fit power law: P(s) ~ s^{-τ}
    tau = fit_power_law(distribution)

    # Check scaling relation: τ = 1 + d/d_f
    expected_tau = theoretical_tau(graph)
    scaling_ok = abs(tau - expected_tau) < 0.1

    %{
      size_distribution: distribution,
      power_law_exponent: tau,
      scaling_relation_satisfied: scaling_ok
    }
  end
end
```

---

## Renormalization Group Perspective

### Basic Idea

Phase transitions are characterized by **scale invariance** at the critical point. The renormalization group (RG) formalizes this by studying how effective theories change under coarse-graining.

### Fixed Points

- **Trivial fixed points**: High-T (disordered) and low-T (ordered) phases
- **Critical fixed point**: Unstable, controls transition behavior
- **Eigenvalues** of RG transformation determine critical exponents

### Universality from RG

Systems flow to same critical fixed point → same critical exponents

---

## Scaling Relations

Critical exponents satisfy constraints from scaling theory:

### Rushbrooke
```
α + 2β + γ = 2
```

### Widom
```
γ = β(δ - 1)
```

### Fisher
```
γ = ν(2 - η)
```

### Josephson (Hyperscaling)
```
νd = 2 - α
```

(where d = spatial dimension)

---

## Related Articles

- [Pitchfork Bifurcation](./05-pitchfork-bifurcation.kb.md)
- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Catastrophe Theory](./11-catastrophe-theory.kb.md)
- [Transcritical Bifurcation](./04-transcritical-bifurcation.kb.md)

---

## References

1. Goldenfeld, N. (1992). *Lectures on Phase Transitions and the Renormalization Group*
2. Yeomans, J. M. (1992). *Statistical Mechanics of Phase Transitions*
3. Stanley, H. E. (1971). *Introduction to Phase Transitions and Critical Phenomena*
4. Sethna, J. P. (2006). *Statistical Mechanics: Entropy, Order Parameters, and Complexity*

---

**Tags**: `phase-transition`, `critical-phenomena`, `universality`, `order-parameter`, `landau-theory`, `scaling`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
