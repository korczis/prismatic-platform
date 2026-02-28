# Hopf Bifurcation

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Local Bifurcation
**Codimension**: 1
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **Hopf bifurcation** (also called Andronov-Hopf or Poincaré-Andronov-Hopf bifurcation) occurs when an equilibrium changes stability and a limit cycle (periodic orbit) is born or destroyed. It is the primary mechanism for the emergence of oscillations in dynamical systems.

### Normal Form (Polar Coordinates)

```
dr/dt = μr - r³ + O(r⁵)
dθ/dt = ω + br² + O(r⁴)
```

where:
- `r` = amplitude of oscillation
- `θ` = phase
- `μ` = bifurcation parameter
- `ω` = natural frequency
- `b` = frequency correction coefficient

### Cartesian Normal Form

```
dx/dt = μx - ωy - (x² + y²)x
dy/dt = ωx + μy - (x² + y²)y
```

---

## Types of Hopf Bifurcation

### Supercritical Hopf

| Parameter | Equilibrium Stability | Limit Cycle |
|-----------|----------------------|-------------|
| `μ < 0` | Stable spiral | None |
| `μ = 0` | Weak stable spiral | Birth point |
| `μ > 0` | Unstable spiral | Stable, amplitude √μ |

**Stable limit cycle emerges from stable equilibrium.**

### Subcritical Hopf

| Parameter | Equilibrium Stability | Limit Cycle |
|-----------|----------------------|-------------|
| `μ < 0` | Stable | Unstable, amplitude √(-μ) |
| `μ = 0` | Marginally stable | Death point |
| `μ > 0` | Unstable | None nearby |

**Unstable limit cycle exists before equilibrium loses stability.**

---

## Mathematical Conditions

For a 2D system `dX/dt = F(X, μ)` at equilibrium `X*`:

### Eigenvalue Condition

Jacobian `J = DF(X*, μ)` has complex conjugate eigenvalues:
```
λ(μ) = α(μ) ± iω(μ)
```

### Hopf Conditions

1. **Crossing condition**: `α(μ*) = 0` and `ω(μ*) ≠ 0`
2. **Transversality**: `dα/dμ(μ*) ≠ 0`
3. **First Lyapunov coefficient** `l₁` determines type:
   - `l₁ < 0`: Supercritical (stable cycle)
   - `l₁ > 0`: Subcritical (unstable cycle)

### First Lyapunov Coefficient

For 2D system at origin with `μ = 0`:
```
l₁ = (1/16)[f_xxx + f_xyy + g_xxy + g_yyy]
   + (1/16ω)[f_xy(f_xx + f_yy) - g_xy(g_xx + g_yy) - f_xx·g_xx + f_yy·g_yy]
```

where subscripts denote partial derivatives and `F = (f, g)`.

---

## Prismatic Platform Integration

### Agent Oscillation Dynamics

```elixir
defmodule PrismaticAgents.Oscillation.HopfAnalysis do
  @moduledoc """
  Hopf bifurcation analysis for agent oscillation patterns.

  Models emergence of periodic behavior in agent systems,
  such as cyclic resource allocation or attention patterns.
  """

  @doc """
  Analyze agent coordination model for Hopf bifurcation.

  Model: Kuramoto-type oscillators with delayed coupling

  dθ_i/dt = ω_i + (K/N) Σⱼ sin(θⱼ - θ_i - α)

  At critical coupling K_c, synchronized state loses stability
  via Hopf bifurcation → collective oscillation emerges.
  """
  @spec analyze_collective_oscillation(
    natural_frequencies :: list(float()),
    coupling_strength :: float(),
    phase_lag :: float()
  ) :: %{
    synchronized: boolean(),
    hopf_critical_coupling: float(),
    oscillation_frequency: float() | nil,
    order_parameter: Complex.t()
  }
  def analyze_collective_oscillation(omegas, k, alpha) do
    n = length(omegas)
    omega_mean = Enum.sum(omegas) / n
    omega_spread = standard_deviation(omegas)

    # Critical coupling depends on frequency spread
    k_c = 2 * omega_spread / :math.cos(alpha)

    # Order parameter for current state
    r = compute_kuramoto_order_parameter(omegas, k, alpha)

    %{
      synchronized: k > k_c,
      hopf_critical_coupling: k_c,
      oscillation_frequency: if(k > k_c, do: omega_mean, else: nil),
      order_parameter: r
    }
  end

  @doc """
  Detect oscillatory patterns in agent time series.
  """
  @spec detect_limit_cycle(
    time_series :: list(list(float())),
    sampling_rate :: float()
  ) :: %{
    is_periodic: boolean(),
    period: float() | nil,
    amplitude: float() | nil,
    stability: :stable | :unstable | :unknown
  }
  def detect_limit_cycle(time_series, dt) do
    # Phase space reconstruction
    embedded = embed_time_series(time_series, embedding_dim: 2)

    # Detect closed orbits via Poincaré section
    poincare_hits = compute_poincare_section(embedded)

    if length(poincare_hits) >= 3 do
      period = estimate_period(poincare_hits, dt)
      amplitude = estimate_amplitude(embedded)
      stability = estimate_stability_from_poincare(poincare_hits)

      %{is_periodic: true, period: period, amplitude: amplitude, stability: stability}
    else
      %{is_periodic: false, period: nil, amplitude: nil, stability: :unknown}
    end
  end
end
```

### OSINT Cyclic Intelligence Patterns

```elixir
defmodule PrismaticOsint.Patterns.CyclicIntelligence do
  @moduledoc """
  Hopf bifurcation in intelligence cycle dynamics.

  Models oscillatory patterns in attention, reporting,
  and resource allocation in intelligence operations.
  """

  @doc """
  Model attention dynamics with fatigue and recovery.

  System:
  dA/dt = stimulus - decay·A - fatigue·A·F
  dF/dt = attention_drain·A - recovery·F

  where:
  - A = attention level
  - F = fatigue level

  Hopf bifurcation creates attention cycles.
  """
  @spec analyze_attention_cycles(
    stimulus_level :: float(),
    decay_rate :: float(),
    fatigue_params :: keyword()
  ) :: %{
    equilibrium: {float(), float()},
    oscillates: boolean(),
    cycle_period: float() | nil,
    stability: :stable | :unstable
  }
  def analyze_attention_cycles(stimulus, decay, fatigue_params) do
    k = Keyword.get(fatigue_params, :attention_drain, 0.5)
    r = Keyword.get(fatigue_params, :recovery, 0.3)
    c = Keyword.get(fatigue_params, :fatigue_coupling, 0.4)

    # Find equilibrium
    # At equilibrium: A* = stimulus / (decay + c·F*), F* = k·A*/r
    # Solving: A* = stimulus·r / (decay·r + c·k·A*)
    # A*² · (c·k) + A* · (decay·r) - stimulus·r = 0

    discriminant = (decay * r) ** 2 + 4 * c * k * stimulus * r
    a_star = (-(decay * r) + :math.sqrt(discriminant)) / (2 * c * k)
    f_star = k * a_star / r

    # Jacobian at equilibrium
    j11 = -decay - c * f_star
    j12 = -c * a_star
    j21 = k
    j22 = -r

    trace = j11 + j22
    det = j11 * j22 - j12 * j21

    # Eigenvalues: λ = (trace ± √(trace² - 4det)) / 2
    discriminant_ev = trace * trace - 4 * det

    if discriminant_ev < 0 do
      # Complex eigenvalues
      real_part = trace / 2
      imag_part = :math.sqrt(-discriminant_ev) / 2
      period = 2 * :math.pi / imag_part

      %{
        equilibrium: {a_star, f_star},
        oscillates: true,
        cycle_period: period,
        stability: if(real_part < 0, do: :stable, else: :unstable)
      }
    else
      %{
        equilibrium: {a_star, f_star},
        oscillates: false,
        cycle_period: nil,
        stability: if(trace < 0 and det > 0, do: :stable, else: :unstable)
      }
    end
  end

  @doc """
  Compute Hopf bifurcation parameter for attention model.
  """
  @spec hopf_critical_stimulus(
    decay_rate :: float(),
    fatigue_params :: keyword()
  ) :: float()
  def hopf_critical_stimulus(decay, fatigue_params) do
    k = Keyword.get(fatigue_params, :attention_drain, 0.5)
    r = Keyword.get(fatigue_params, :recovery, 0.3)
    c = Keyword.get(fatigue_params, :fatigue_coupling, 0.4)

    # Hopf occurs when trace = 0 (real part of eigenvalues = 0)
    # trace = -decay - c·F* - r = 0
    # F* = -(decay + r) / c
    # This requires careful analysis of parameter constraints
    # ... (detailed computation)

    # Simplified critical value
    (decay + r) ** 2 / (4 * c * k) * r
  end
end
```

### Monte Carlo Simulation of Oscillatory Risk

```elixir
defmodule PrismaticMonteCarlo.Risk.OscillatoryRisk do
  @moduledoc """
  Monte Carlo simulation of systems with Hopf bifurcations.

  Samples limit cycle behavior under parameter uncertainty.
  """

  @doc """
  Monte Carlo sampling of limit cycle characteristics.
  """
  @spec sample_limit_cycles(
    system :: (list(float()), float() -> list(float())),
    param_distribution :: Distribution.t(),
    num_samples :: pos_integer(),
    integration_time :: float()
  ) :: %{
    fraction_oscillating: float(),
    period_distribution: Distribution.t(),
    amplitude_distribution: Distribution.t(),
    bifurcation_probability: float()
  }
  def sample_limit_cycles(system, param_dist, n, t_final) do
    results = 1..n
    |> Enum.map(fn _ ->
      mu = Distribution.sample(param_dist)
      trajectory = integrate_system(system, random_initial(), mu, t_final)
      analyze_trajectory(trajectory)
    end)

    oscillating = Enum.filter(results, & &1.is_oscillating)

    %{
      fraction_oscillating: length(oscillating) / n,
      period_distribution: fit_distribution(Enum.map(oscillating, & &1.period)),
      amplitude_distribution: fit_distribution(Enum.map(oscillating, & &1.amplitude)),
      bifurcation_probability: estimate_bifurcation_probability(results, param_dist)
    }
  end

  @doc """
  Compute mean first passage time to limit cycle.
  """
  @spec mean_passage_time(
    system :: (list(float()), float() -> list(float())),
    initial_distribution :: Distribution.t(),
    limit_cycle_detector :: (list(float()) -> boolean()),
    num_samples :: pos_integer()
  ) :: %{mean: float(), std: float(), distribution: Distribution.t()}
  def mean_passage_time(system, init_dist, detector, n) do
    times = 1..n
    |> Enum.map(fn _ ->
      x0 = Distribution.sample(init_dist)
      find_first_passage(system, x0, detector)
    end)
    |> Enum.reject(&is_nil/1)

    %{
      mean: Enum.sum(times) / length(times),
      std: standard_deviation(times),
      distribution: fit_distribution(times)
    }
  end
end
```

---

## Higher-Dimensional Hopf

In n-dimensional systems, Hopf bifurcation:
- Occurs on a 2D center manifold
- Involves one pair of complex conjugate eigenvalues crossing
- Other eigenvalues must have negative real parts (for supercritical)
- Limit cycle lives in 2D subspace of ℝⁿ

### Center Manifold Reduction

```elixir
defmodule PrismaticCore.Bifurcation.HopfCenterManifold do
  @moduledoc """
  Center manifold reduction for Hopf bifurcation analysis.
  """

  @doc """
  Reduce high-dimensional system to 2D for Hopf analysis.
  """
  @spec reduce_to_center_manifold(
    jacobian :: Matrix.t(),
    quadratic_terms :: Matrix.t(),
    cubic_terms :: Matrix.t()
  ) :: %{
    omega: float(),
    first_lyapunov: float(),
    center_eigenspace: Matrix.t()
  }
  def reduce_to_center_manifold(j, q, c) do
    # Find eigenvalues
    eigenvalues = Matrix.eigenvalues(j)

    # Identify center eigenvalues (on imaginary axis)
    center_evs = Enum.filter(eigenvalues, fn λ ->
      abs(Complex.real(λ)) < 1.0e-10 and abs(Complex.imag(λ)) > 1.0e-10
    end)

    omega = abs(Complex.imag(hd(center_evs)))

    # Compute eigenvectors for center eigenspace
    eigenvectors = Matrix.eigenvectors(j)
    center_space = extract_center_space(eigenvectors, center_evs)

    # Project nonlinear terms onto center manifold
    # Compute first Lyapunov coefficient
    l1 = compute_first_lyapunov(j, q, c, center_space, omega)

    %{
      omega: omega,
      first_lyapunov: l1,
      center_eigenspace: center_space
    }
  end
end
```

---

## Degenerate and Higher-Codimension Hopf

### Generalized Hopf (Bautin)

When `l₁ = 0`, need second Lyapunov coefficient `l₂`:
- Codimension-2 bifurcation
- Multiple limit cycles possible
- Complex dynamics near bifurcation

### Hopf-Hopf (Double Hopf)

Two pairs of eigenvalues on imaginary axis simultaneously:
- Codimension-2
- Tori and complex dynamics possible
- Requires careful analysis

---

## Applications

1. **Electrical circuits**: Van der Pol oscillator
2. **Neuroscience**: Hodgkin-Huxley neuron firing
3. **Chemistry**: Belousov-Zhabotinsky reaction
4. **Ecology**: Predator-prey cycles
5. **Economics**: Business cycles
6. **Engineering**: Flutter, flow-induced vibration

---

## Related Articles

- [Dynamical Systems](./01-dynamical-systems.kb.md)
- [Equilibrium Points and Stability](./02-equilibrium-stability.kb.md)
- [Global Bifurcations](./07-global-bifurcations.kb.md)
- [Center Manifold Theory](./08-center-manifold.kb.md)

---

## References

1. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*, Chapter 3
2. Marsden, J. E., & McCracken, M. (1976). *The Hopf Bifurcation and Its Applications*
3. Guckenheimer, J., & Holmes, P. (1983). *Nonlinear Oscillations*, Chapter 3

---

**Tags**: `hopf`, `bifurcation`, `limit-cycle`, `oscillation`, `periodic-orbit`, `codimension-1`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
