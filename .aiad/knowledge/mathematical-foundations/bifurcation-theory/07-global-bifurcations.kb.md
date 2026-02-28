# Global Bifurcations (Homoclinic and Heteroclinic)

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Global Bifurcation
**Codimension**: 1+
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

**Global bifurcations** involve changes to the global structure of phase space that cannot be detected by local analysis near equilibria. They involve objects like homoclinic orbits, heteroclinic connections, and their interactions with the global phase portrait.

### Key Distinction from Local Bifurcations

| Property | Local Bifurcation | Global Bifurcation |
|----------|-------------------|-------------------|
| Detection | Eigenvalue analysis | Global phase space exploration |
| Objects involved | Equilibria | Orbits, invariant manifolds |
| Analysis method | Taylor expansion | Numerical continuation, Melnikov |
| Examples | Saddle-node, Hopf | Homoclinic, heteroclinic, SNIPER |

---

## Homoclinic Bifurcation

### Definition

A **homoclinic orbit** is a trajectory that:
- Starts at a saddle point as t → -∞
- Returns to the same saddle point as t → +∞
- Lies in both the stable and unstable manifolds of the saddle

### Homoclinic to a Saddle

When a homoclinic orbit exists:

```
         Unstable manifold
              ↗
     ────────○────────
             │ ↖
             │   Homoclinic loop
             │ ↙
     ────────○────────
              ↘
         Stable manifold
```

### Consequences of Homoclinic Bifurcation

1. **Saddle-Homoclinic (Andronov-Leontovich)**
   - As homoclinic orbit appears/disappears, a limit cycle is created/destroyed
   - Period of nearby periodic orbit → ∞ as homoclinic is approached
   - Period scales as `T ≈ -ln|μ - μ_c| / λ_s` where λ_s is stable eigenvalue

2. **Shilnikov Chaos**
   - If saddle has complex unstable eigenvalues with |Re(λ_u)| < |λ_s|
   - Infinitely many periodic orbits accumulate on homoclinic
   - **Horseshoe dynamics** → chaos

---

## Heteroclinic Bifurcation

### Definition

A **heteroclinic orbit** connects two different equilibria:
- Leaves saddle A as t → -∞
- Arrives at saddle B as t → +∞

### Heteroclinic Cycle

Multiple heteroclinic connections forming a cycle:

```
     ○─────────→○
     ↑           │
     │           ↓
     ○←─────────○
```

### Robust Heteroclinic Cycles

In systems with symmetry, heteroclinic cycles can be **structurally stable**:
- Preserved under small perturbations
- Lead to intermittent dynamics
- Switching between saddle neighborhoods

---

## SNIPER (SNIC) Bifurcation

### Saddle-Node on Invariant Circle

Special global bifurcation where:
- Saddle-node bifurcation occurs on a limit cycle
- Limit cycle exists for all parameter values
- At bifurcation: saddle-node creates/destroys flow on circle

### Behavior

```
Before:                    At bifurcation:           After:
   ╭────╮                     ╭────╮                   ╭────╮
   │    │ ← periodic          │  * │ ← saddle-node     │    │ ← flow stops
   │    │                     │    │                   │  ● │ ← stable node
   ╰────╯                     ╰────╯                   ╰────╯
```

### Period Scaling

Near SNIPER bifurcation:
```
T ≈ 2π / √|μ - μ_c|
```

Period diverges with **square-root scaling** (vs logarithmic for homoclinic).

---

## Prismatic Platform Integration

### Agent Network Switching

```elixir
defmodule PrismaticAgents.Network.HeteroclinicSwitching do
  @moduledoc """
  Heteroclinic dynamics in agent network states.

  Models intermittent switching between quasi-stable
  network configurations.
  """

  @doc """
  Analyze heteroclinic-like switching in agent networks.

  Networks can exhibit winnerless competition where
  different coalition patterns are visited in sequence.
  """
  @spec analyze_switching_dynamics(
    network_state_history :: list(map()),
    saddle_configurations :: list(map())
  ) :: %{
    heteroclinic_detected: boolean(),
    cycle_order: list(pos_integer()),
    average_dwell_times: list(float()),
    switching_reliability: float()
  }
  def analyze_switching_dynamics(history, saddles) do
    # Identify visits to saddle neighborhoods
    visits = identify_saddle_visits(history, saddles)

    # Check for cyclic pattern
    cycle = detect_cyclic_pattern(visits)

    dwell_times = compute_dwell_times(visits)

    %{
      heteroclinic_detected: cycle != nil,
      cycle_order: cycle || [],
      average_dwell_times: dwell_times,
      switching_reliability: compute_reliability(visits, cycle)
    }
  end

  @doc """
  Design robust heteroclinic network for sequential computation.

  Heteroclinic dynamics can implement:
  - Sequence generation
  - Central pattern generators
  - Decision sequences
  """
  @spec design_heteroclinic_network(
    num_states :: pos_integer(),
    cycle_structure :: list(tuple()),
    stability_margin :: float()
  ) :: %{
    connection_matrix: Matrix.t(),
    saddle_configurations: list(map()),
    expected_dynamics: atom()
  }
  def design_heteroclinic_network(n, cycle_struct, margin) do
    # Design system with robust heteroclinic cycle
    # Generalized Lotka-Volterra form often used:
    # dx_i/dt = x_i(1 - Σⱼ ρ_ij x_j)

    connection_matrix = build_gLV_matrix(n, cycle_struct, margin)

    %{
      connection_matrix: connection_matrix,
      saddle_configurations: enumerate_saddles(n, connection_matrix),
      expected_dynamics: :heteroclinic_cycling
    }
  end

  defp build_gLV_matrix(n, cycle_struct, margin) do
    # Build generalized Lotka-Volterra interaction matrix
    # that supports desired heteroclinic structure
    base = Matrix.identity(n)

    # Add connections for heteroclinic cycle
    Enum.reduce(cycle_struct, base, fn {from, to}, acc ->
      # ρ_{to, from} > 1 for heteroclinic from → to
      Matrix.put(acc, to, from, 1.0 + margin)
    end)
  end
end
```

### OSINT Information Cascades

```elixir
defmodule PrismaticOsint.Cascades.HomoclinicAnalysis do
  @moduledoc """
  Homoclinic bifurcation in information cascade models.

  Models how information spreading can undergo global
  bifurcations leading to chaotic dynamics.
  """

  @doc """
  Analyze information cascade for homoclinic dynamics.

  Model: Information with confirmation bias and forgetting

  dI/dt = spread_rate · I · (1-I) · (I - threshold) - decay · I

  This can exhibit homoclinic orbits to the intermediate
  equilibrium, leading to irregular epidemic-like bursts.
  """
  @spec analyze_cascade_dynamics(
    spread_rate :: float(),
    threshold :: float(),
    decay_rate :: float()
  ) :: %{
    has_homoclinic: boolean(),
    chaotic_regime: boolean(),
    burst_characteristics: map() | nil
  }
  def analyze_cascade_dynamics(spread, threshold, decay) do
    # Find equilibria
    equilibria = find_cubic_equilibria(spread, threshold, decay)

    # Check for saddle
    saddle = Enum.find(equilibria, &is_saddle?(&1, spread, threshold, decay))

    if saddle do
      # Numerical check for homoclinic
      homoclinic_exists = detect_homoclinic_numerically(saddle, spread, threshold, decay)

      %{
        has_homoclinic: homoclinic_exists,
        chaotic_regime: check_shilnikov_condition(saddle, spread, threshold, decay),
        burst_characteristics: if(homoclinic_exists, do: characterize_bursts(saddle), else: nil)
      }
    else
      %{has_homoclinic: false, chaotic_regime: false, burst_characteristics: nil}
    end
  end

  @doc """
  Compute Melnikov function for homoclinic bifurcation detection.

  For periodically forced systems, Melnikov analysis
  predicts when homoclinic tangle and chaos occur.
  """
  @spec melnikov_analysis(
    unperturbed_system :: (list(float()) -> list(float())),
    perturbation :: (list(float()), float() -> list(float())),
    homoclinic_orbit :: list(list(float())),
    forcing_frequency :: float()
  ) :: %{
    melnikov_zeros: list(float()),
    chaos_predicted: boolean(),
    tangle_width: float()
  }
  def melnikov_analysis(f0, f1, gamma0, omega) do
    # Melnikov integral along unperturbed homoclinic
    # M(t0) = ∫_{-∞}^{∞} f0(γ0(t)) ∧ f1(γ0(t), t + t0) dt

    melnikov_fn = fn t0 ->
      integrate_melnikov(f0, f1, gamma0, t0)
    end

    # Find simple zeros of Melnikov function
    zeros = find_zeros(melnikov_fn, 0, 2 * :math.pi / omega)

    %{
      melnikov_zeros: zeros,
      chaos_predicted: length(zeros) > 0,
      tangle_width: estimate_tangle_width(melnikov_fn)
    }
  end
end
```

### Graph Database Percolation Dynamics

```elixir
defmodule PrismaticStorageKuzudb.Percolation.GlobalBifurcations do
  @moduledoc """
  Global bifurcations in graph percolation dynamics.

  Models sudden changes in connectivity when
  percolation thresholds are crossed.
  """

  @doc """
  Analyze percolation dynamics for SNIPER-like behavior.

  In directed networks, percolation can exhibit
  saddle-node on invariant circle dynamics.
  """
  @spec analyze_directed_percolation(
    adjacency_matrix :: Matrix.t(),
    infection_rate_range :: Range.t()
  ) :: %{
    critical_rate: float(),
    bifurcation_type: :transcritical | :sniper | :subcritical,
    giant_component_emergence: :continuous | :discontinuous
  }
  def analyze_directed_percolation(adj, rate_range) do
    # Compute spectral properties
    spectral_radius = Matrix.spectral_radius(adj)

    # Critical rate for percolation
    r_c = 1.0 / spectral_radius

    # Check for SNIPER-like dynamics in directed case
    # (when there's a cycle structure in the network)
    has_cycles = detect_strongly_connected_components(adj)
    |> length() > 1

    bifurcation_type = cond do
      not has_cycles -> :transcritical
      detect_saddle_on_cycle(adj, r_c) -> :sniper
      true -> :subcritical
    end

    %{
      critical_rate: r_c,
      bifurcation_type: bifurcation_type,
      giant_component_emergence: if(bifurcation_type == :sniper, do: :discontinuous, else: :continuous)
    }
  end

  @doc """
  Compute percolation cascade dynamics.
  """
  @spec simulate_cascade(
    adjacency_matrix :: Matrix.t(),
    seed_nodes :: list(pos_integer()),
    infection_rate :: float(),
    recovery_rate :: float()
  ) :: %{
    final_infected: list(pos_integer()),
    cascade_size: pos_integer(),
    dynamics_type: :endemic | :epidemic | :extinction
  }
  def simulate_cascade(adj, seeds, beta, gamma) do
    # SIS dynamics on network
    final_state = run_sis_dynamics(adj, seeds, beta, gamma)

    infected = Enum.filter(0..(Matrix.rows(adj)-1), fn i ->
      Enum.at(final_state, i) > 0.5
    end)

    dynamics = cond do
      length(infected) == 0 -> :extinction
      length(infected) < Matrix.rows(adj) / 10 -> :endemic
      true -> :epidemic
    end

    %{
      final_infected: infected,
      cascade_size: length(infected),
      dynamics_type: dynamics
    }
  end
end
```

---

## Detection Methods

### Numerical Continuation

```elixir
defmodule PrismaticCore.Bifurcation.GlobalBifurcationDetector do
  @moduledoc """
  Detection of global bifurcations via numerical methods.
  """

  @doc """
  Detect homoclinic orbit by tracking saddle manifolds.
  """
  @spec detect_homoclinic(
    system :: (list(float()), float() -> list(float())),
    saddle_finder :: (float() -> list(float())),
    param_range :: Range.t(),
    opts :: keyword()
  ) :: list(%{
    parameter: float(),
    saddle: list(float()),
    orbit_approximation: list(list(float()))
  })
  def detect_homoclinic(system, saddle_fn, param_range, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 100)
    manifold_length = Keyword.get(opts, :manifold_length, 10.0)

    params = linspace(param_range, resolution)

    Enum.flat_map(params, fn mu ->
      saddle = saddle_fn.(mu)
      if saddle do
        # Compute unstable manifold
        unstable = compute_unstable_manifold(system, saddle, mu, manifold_length)

        # Check if it returns to saddle (within tolerance)
        if returns_to_saddle?(unstable, saddle) do
          [%{parameter: mu, saddle: saddle, orbit_approximation: unstable}]
        else
          []
        end
      else
        []
      end
    end)
  end

  @doc """
  Detect heteroclinic connections between saddles.
  """
  @spec detect_heteroclinic(
    system :: (list(float()), float() -> list(float())),
    saddle_pair :: {list(float()), list(float())},
    param_range :: Range.t()
  ) :: list(%{parameter: float(), connection: list(list(float()))})
  def detect_heteroclinic(system, {saddle_a, saddle_b}, param_range) do
    params = linspace(param_range, 100)

    Enum.flat_map(params, fn mu ->
      # Compute unstable manifold of A
      unstable_a = compute_unstable_manifold(system, saddle_a, mu, 20.0)

      # Check if it reaches neighborhood of B
      if reaches_neighborhood?(unstable_a, saddle_b, 0.01) do
        [%{parameter: mu, connection: unstable_a}]
      else
        []
      end
    end)
  end
end
```

---

## Chaos Routes via Global Bifurcations

### Period-Doubling Cascade
- Not strictly global, but involves global reorganization
- Infinite sequence of local bifurcations

### Intermittency
- Type I: Saddle-node (tangent) bifurcation of periodic orbit
- Type II: Subcritical Hopf of periodic orbit
- Type III: Inverse period-doubling

### Homoclinic Tangle
- Transverse intersection of stable/unstable manifolds
- Creates horseshoe dynamics
- Sensitive dependence on initial conditions

---

## Related Articles

- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Center Manifold Theory](./08-center-manifold.kb.md)
- [Catastrophe Theory](./11-catastrophe-theory.kb.md)
- [Phase Transitions](./12-phase-transitions.kb.md)

---

## References

1. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*, Chapters 6-7
2. Wiggins, S. (2003). *Introduction to Applied Nonlinear Dynamical Systems and Chaos*, Chapters 4, 20
3. Guckenheimer, J., & Holmes, P. (1983). *Nonlinear Oscillations*, Chapters 4, 6

---

**Tags**: `global-bifurcation`, `homoclinic`, `heteroclinic`, `sniper`, `chaos`, `manifolds`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
