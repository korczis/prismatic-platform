# Dynamical Systems

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Foundational Concept
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **dynamical system** is a mathematical model describing the time evolution of a point in a state space. It consists of:

1. **State space** (phase space): Set of all possible states `X`
2. **Time set**: Either continuous (`T = ℝ`) or discrete (`T = ℤ`)
3. **Evolution rule**: Function `φ: T × X → X` describing how states change

### Continuous-Time Systems

Described by ordinary differential equations (ODEs):

```
dx/dt = f(x, t)
```

where:
- `x ∈ ℝⁿ` is the state vector
- `f: ℝⁿ × ℝ → ℝⁿ` is the vector field
- `t ∈ ℝ` is time

### Discrete-Time Systems

Described by difference equations (maps):

```
x_{n+1} = g(x_n)
```

where:
- `x_n ∈ ℝⁿ` is the state at step `n`
- `g: ℝⁿ → ℝⁿ` is the iteration map

### Autonomous vs Non-Autonomous

- **Autonomous**: `f(x, t) = f(x)` - no explicit time dependence
- **Non-autonomous**: `f(x, t)` depends explicitly on time

---

## Mathematical Framework

### Phase Space Geometry

The **phase space** contains all possible states of the system. Key geometric objects:

| Object | Definition | Significance |
|--------|------------|--------------|
| **Trajectory** | Solution curve `x(t)` | System evolution path |
| **Orbit** | Image of trajectory in phase space | Geometric path without time |
| **Fixed point** | `x*` where `f(x*) = 0` | Equilibrium state |
| **Periodic orbit** | `x(t + T) = x(t)` for some `T > 0` | Recurring behavior |
| **Attractor** | Stable limiting set | Long-term behavior |
| **Basin of attraction** | Set of initial conditions leading to attractor | Catchment region |

### Existence and Uniqueness

**Picard-Lindelöf Theorem**: If `f(x, t)` is:
1. Continuous in both arguments
2. Lipschitz continuous in `x`

Then for any initial condition `x(t₀) = x₀`, there exists a unique solution on some interval `[t₀ - ε, t₀ + ε]`.

### Flow and Semiflow

The **flow** `φ_t: X → X` maps initial conditions to states at time `t`:

```
φ_t(x₀) = x(t; x₀)
```

Properties:
- `φ_0 = id` (identity)
- `φ_t ∘ φ_s = φ_{t+s}` (semigroup property)
- `φ_t⁻¹ = φ_{-t}` (for invertible flows)

---

## Classification of Dynamical Systems

### Linear Systems

```
dx/dt = Ax
```

where `A` is a constant matrix. Solution: `x(t) = e^{At} x₀`

Behavior determined by eigenvalues of `A`:

| Eigenvalue Type | Phase Portrait | Stability |
|-----------------|----------------|-----------|
| Real, both negative | Stable node | Asymptotically stable |
| Real, both positive | Unstable node | Unstable |
| Real, opposite signs | Saddle point | Unstable |
| Complex, negative real part | Stable spiral | Asymptotically stable |
| Complex, positive real part | Unstable spiral | Unstable |
| Pure imaginary | Center | Marginally stable |

### Nonlinear Systems

Behavior near equilibria approximated by linearization:

```
dx/dt ≈ Df(x*) · (x - x*)
```

where `Df(x*)` is the Jacobian matrix at the equilibrium.

**Hartman-Grobman Theorem**: Near a hyperbolic equilibrium (no eigenvalues on imaginary axis), the nonlinear flow is topologically equivalent to its linearization.

---

## Prismatic Platform Integration

### Multi-Agent Dynamics

Agent coordination in Prismatic is modeled as coupled dynamical systems:

```elixir
defmodule PrismaticAgents.Dynamics.CoupledSystem do
  @moduledoc """
  Models multi-agent systems as coupled dynamical systems.

  Each agent's state evolves according to its own dynamics
  plus coupling terms from other agents.
  """

  @type state :: list(float())
  @type coupling_matrix :: list(list(float()))

  @doc """
  Evolve a system of N coupled agents.

  dx_i/dt = f_i(x_i) + Σⱼ K_ij · g(x_i, x_j)

  where:
  - f_i is agent i's intrinsic dynamics
  - K_ij is the coupling strength from j to i
  - g is the coupling function
  """
  @spec evolve(
    states :: list(state()),
    intrinsic_dynamics :: list((state() -> state())),
    coupling_matrix :: coupling_matrix(),
    coupling_fn :: (state(), state() -> state()),
    dt :: float()
  ) :: list(state())
  def evolve(states, intrinsic, coupling_matrix, coupling_fn, dt) do
    n = length(states)

    states
    |> Enum.with_index()
    |> Enum.map(fn {x_i, i} ->
      # Intrinsic dynamics
      f_i = Enum.at(intrinsic, i).(x_i)

      # Coupling terms
      coupling_term =
        0..(n-1)
        |> Enum.map(fn j ->
          k_ij = get_coupling(coupling_matrix, i, j)
          x_j = Enum.at(states, j)
          scale(coupling_fn.(x_i, x_j), k_ij)
        end)
        |> sum_vectors()

      # Euler step
      add_vectors(x_i, scale(add_vectors(f_i, coupling_term), dt))
    end)
  end

  @doc """
  Analyze collective dynamics of agent ensemble.
  """
  @spec analyze_collective(
    agent_states :: list(state()),
    time_series :: list(list(state()))
  ) :: %{
    order_parameter: float(),
    synchronization_index: float(),
    phase_coherence: float()
  }
  def analyze_collective(states, time_series) do
    %{
      order_parameter: compute_order_parameter(states),
      synchronization_index: compute_sync_index(time_series),
      phase_coherence: compute_phase_coherence(states)
    }
  end
end
```

### OSINT Intelligence Flow

Intelligence gathering modeled as information flow dynamics:

```elixir
defmodule PrismaticOsint.Dynamics.IntelligenceFlow do
  @moduledoc """
  Models intelligence flow as a dynamical system on a network.

  Information propagates through source networks with
  reliability decay and aggregation.
  """

  @doc """
  Model confidence evolution in intelligence assessment.

  dC/dt = α·I(t) - β·C + γ·N(C)

  where:
  - C is confidence level
  - I(t) is information influx
  - β is natural decay rate
  - N(C) is nonlinear saturation
  """
  @spec confidence_dynamics(
    current_confidence :: float(),
    information_rate :: float(),
    params :: keyword()
  ) :: float()
  def confidence_dynamics(c, info_rate, params) do
    alpha = Keyword.get(params, :sensitivity, 0.5)
    beta = Keyword.get(params, :decay, 0.1)
    gamma = Keyword.get(params, :saturation_strength, 0.3)

    # Logistic saturation
    saturation = c * (1 - c)

    alpha * info_rate - beta * c + gamma * saturation
  end
end
```

### Monte Carlo State Space Exploration

```elixir
defmodule PrismaticMonteCarlo.Dynamics.StateSpaceExplorer do
  @moduledoc """
  Monte Carlo exploration of dynamical system state spaces.

  Samples trajectories to estimate:
  - Basin boundaries
  - Attractor statistics
  - Escape times
  """

  @doc """
  Sample trajectories from random initial conditions.
  """
  @spec sample_trajectories(
    vector_field :: (list(float()) -> list(float())),
    initial_distribution :: Distribution.t(),
    num_samples :: pos_integer(),
    integration_time :: float(),
    opts :: keyword()
  ) :: list(%{
    initial: list(float()),
    final: list(float()),
    trajectory: list(list(float())),
    attractor: atom()
  })
  def sample_trajectories(field, init_dist, n, t_final, opts \\ []) do
    dt = Keyword.get(opts, :dt, 0.01)

    1..n
    |> Enum.map(fn _ ->
      x0 = Distribution.sample(init_dist)
      {trajectory, final} = integrate(field, x0, t_final, dt)
      attractor = classify_attractor(final, trajectory)

      %{initial: x0, final: final, trajectory: trajectory, attractor: attractor}
    end)
  end
end
```

---

## Key Concepts for Bifurcation Theory

Understanding dynamical systems is prerequisite for bifurcation analysis:

1. **Equilibria**: Points where system stops evolving - bifurcations change their number or stability
2. **Stability**: How system responds to perturbations - bifurcations cause stability exchanges
3. **Phase portraits**: Geometric view of all trajectories - bifurcations cause topological changes
4. **Attractors**: Long-term behavior destinations - bifurcations create/destroy attractors

---

## Related Articles

- [Equilibrium Points and Stability](./02-equilibrium-stability.kb.md)
- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Phase Transitions](./12-phase-transitions.kb.md)

---

## References

1. Strogatz, S. H. (2018). *Nonlinear Dynamics and Chaos*
2. Perko, L. (2001). *Differential Equations and Dynamical Systems*
3. Hirsch, M. W., Smale, S., & Devaney, R. L. (2012). *Differential Equations, Dynamical Systems, and an Introduction to Chaos*

---

**Tags**: `dynamical-systems`, `differential-equations`, `phase-space`, `stability`, `bifurcation-foundation`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
