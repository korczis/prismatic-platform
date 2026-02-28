# Center Manifold Theory

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Mathematical Framework
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

The **center manifold** is an invariant manifold tangent to the center eigenspace at a non-hyperbolic equilibrium. It captures the essential dynamics near bifurcation points, allowing reduction of high-dimensional systems to lower-dimensional ones.

### Motivation

At a bifurcation, the Jacobian has eigenvalues on the imaginary axis (center eigenvalues). The dynamics in directions corresponding to stable/unstable eigenvalues are "fast" and quickly contract/expand. The "slow" dynamics on the center manifold determine the qualitative behavior.

---

## Mathematical Framework

### Spectral Decomposition

At equilibrium `x* = 0` with Jacobian `J`, decompose ℝⁿ:

```
ℝⁿ = Eˢ ⊕ Eᶜ ⊕ Eᵘ
```

where:
- **Eˢ** = stable eigenspace (eigenvalues with Re(λ) < 0)
- **Eᶜ** = center eigenspace (eigenvalues with Re(λ) = 0)
- **Eᵘ** = unstable eigenspace (eigenvalues with Re(λ) > 0)

### Center Manifold Theorem

**Theorem**: There exists a local invariant manifold `Wᶜ` tangent to `Eᶜ` at the origin:

1. `Wᶜ` is locally invariant under the flow
2. `T₀Wᶜ = Eᶜ` (tangent space equals center eigenspace)
3. `Wᶜ` is as smooth as the vector field (Cᵏ)
4. `Wᶜ` contains all bounded trajectories near the origin

### Reduction Principle

**Key Result**: The qualitative dynamics near a non-hyperbolic equilibrium are determined by the flow restricted to the center manifold.

- If dim(Eᶜ) = 1: Reduces to 1D analysis
- If dim(Eᶜ) = 2: Reduces to 2D analysis (Hopf case)

---

## Center Manifold Computation

### Standard Form

Transform the system to block-diagonal form:

```
dx/dt = Ax + f(x, y)
dy/dt = By + g(x, y)
```

where:
- `x ∈ ℝᶜ` (center variables)
- `y ∈ ℝˢ⁺ᵘ` (stable/unstable variables)
- `A` has eigenvalues on imaginary axis
- `B` has eigenvalues off imaginary axis
- `f, g` are nonlinear terms starting at order 2

### Center Manifold as Graph

The center manifold is locally a graph:
```
y = h(x)
```

where `h(0) = 0` and `Dh(0) = 0` (tangency condition).

### Invariance Equation

For `y = h(x)` to be invariant:
```
Dh(x) · [Ax + f(x, h(x))] = Bh(x) + g(x, h(x))
```

This is solved by Taylor expansion.

---

## Approximation Algorithm

```elixir
defmodule PrismaticCore.Bifurcation.CenterManifold do
  @moduledoc """
  Center manifold computation and reduction.
  """

  @doc """
  Compute center manifold approximation to given order.

  Uses Taylor series expansion to solve invariance equation.
  """
  @spec compute_manifold(
    center_dynamics :: Matrix.t(),
    hyperbolic_dynamics :: Matrix.t(),
    nonlinear_center :: (list(float()), list(float()) -> list(float())),
    nonlinear_hyperbolic :: (list(float()), list(float()) -> list(float())),
    order :: pos_integer()
  ) :: %{
    manifold_function: (list(float()) -> list(float())),
    reduced_dynamics: (list(float()) -> list(float())),
    coefficients: map()
  }
  def compute_manifold(a, b, f, g, order) do
    dim_c = Matrix.cols(a)
    dim_h = Matrix.cols(b)

    # Initialize: h(x) = 0 + O(|x|²)
    coefficients = %{}

    # Iteratively solve for coefficients
    coefficients = solve_order_by_order(a, b, f, g, coefficients, 2, order)

    # Construct manifold function
    manifold_fn = fn x ->
      evaluate_polynomial(coefficients, x, dim_h)
    end

    # Reduced dynamics on center manifold
    reduced_fn = fn x ->
      y = manifold_fn.(x)
      # dx/dt = Ax + f(x, h(x))
      matrix_vector_add(
        Matrix.multiply_vector(a, x),
        f.(x, y)
      )
    end

    %{
      manifold_function: manifold_fn,
      reduced_dynamics: reduced_fn,
      coefficients: coefficients
    }
  end

  defp solve_order_by_order(a, b, f, g, coeffs, current_order, max_order) when current_order > max_order do
    coeffs
  end

  defp solve_order_by_order(a, b, f, g, coeffs, current_order, max_order) do
    # At each order k, solve:
    # B · h_k - Dh_{<k} · A · x^{k} = (terms from f, g at order k)
    #
    # This is a linear system for the coefficients of h at order k

    new_coeffs = solve_homological_equation(a, b, f, g, coeffs, current_order)
    updated = Map.merge(coeffs, new_coeffs)

    solve_order_by_order(a, b, f, g, updated, current_order + 1, max_order)
  end

  @doc """
  Apply center manifold reduction to analyze bifurcation.
  """
  @spec analyze_bifurcation_on_manifold(
    reduced_dynamics :: (list(float()), float() -> list(float())),
    param_range :: Range.t()
  ) :: %{
    bifurcation_type: atom(),
    critical_parameter: float(),
    normal_form_coefficients: map()
  }
  def analyze_bifurcation_on_manifold(reduced, param_range) do
    # Now working in low dimension (typically 1 or 2)
    # Apply standard local bifurcation analysis

    # Find equilibria as parameter varies
    equilibrium_branches = trace_equilibria(reduced, param_range)

    # Detect bifurcation points
    bifurcations = detect_local_bifurcations(equilibrium_branches, reduced)

    # Classify and compute normal form
    case bifurcations do
      [{mu_c, type, x_c} | _] ->
        nf_coeffs = compute_normal_form_coefficients(reduced, x_c, mu_c, type)
        %{
          bifurcation_type: type,
          critical_parameter: mu_c,
          normal_form_coefficients: nf_coeffs
        }

      [] ->
        %{bifurcation_type: :none, critical_parameter: nil, normal_form_coefficients: %{}}
    end
  end
end
```

---

## Example: Saddle-Node Computation

Consider:
```
dx/dt = μ - x² + xy
dy/dt = -y + x²
```

At (0, 0, 0): `A = [0]`, `B = [-1]`, center is 1D.

### Step 1: Assume `y = h(x) = ax² + bx³ + ...`

### Step 2: Invariance equation
```
h'(x) · (μ - x² + xh(x)) = -h(x) + x²
```

### Step 3: Collect terms

Order 2: `0 = -a + 1` → `a = 1`
Order 3: `2a · (-x²) = -b` → `b = -2`

So `h(x) = x² - 2x³ + O(x⁴)`.

### Step 4: Reduced dynamics
```
dx/dt = μ - x² + x · h(x) = μ - x² + x³ - 2x⁴ + O(5)
```

To leading order: `dx/dt = μ - x²` (saddle-node normal form).

---

## Prismatic Platform Integration

### Agent Coordination Reduction

```elixir
defmodule PrismaticAgents.Coordination.CenterManifoldReduction do
  @moduledoc """
  Center manifold reduction for multi-agent systems.

  Reduces high-dimensional agent dynamics to essential
  low-dimensional coordination modes.
  """

  @doc """
  Reduce N-agent system to center manifold near consensus bifurcation.

  For coupled oscillators:
  dθ_i/dt = ω_i + (K/N) Σⱼ sin(θⱼ - θ_i)

  Near synchronization threshold, reduce to order parameter dynamics.
  """
  @spec reduce_to_order_parameter(
    natural_frequencies :: list(float()),
    coupling_strength :: float()
  ) :: %{
    center_dimension: pos_integer(),
    reduced_dynamics: (Complex.t() -> Complex.t()),
    stability_on_manifold: :stable | :unstable
  }
  def reduce_to_order_parameter(omegas, k) do
    n = length(omegas)

    # Order parameter r·e^{iψ} = (1/N) Σ e^{iθⱼ}
    # Ott-Antonsen reduction gives low-dimensional dynamics

    # For Lorentzian frequency distribution:
    # dr/dt = -Δr + (K/2)r(1 - r²)
    # where Δ = width of frequency distribution

    delta = estimate_distribution_width(omegas)

    reduced = fn r ->
      -delta * r + (k / 2) * r * (1 - r * r)
    end

    # Fixed points: r = 0 or r = √(1 - 2Δ/K)
    r_star = if k > 2 * delta, do: :math.sqrt(1 - 2 * delta / k), else: 0.0

    %{
      center_dimension: 1,
      reduced_dynamics: reduced,
      stability_on_manifold: if(r_star > 0, do: :stable, else: :unstable)
    }
  end

  @doc """
  Extract slow modes from agent dynamics.
  """
  @spec extract_slow_modes(
    jacobian :: Matrix.t(),
    threshold :: float()
  ) :: %{
    slow_eigenvalues: list(Complex.t()),
    slow_eigenvectors: Matrix.t(),
    projection_matrix: Matrix.t()
  }
  def extract_slow_modes(j, threshold \\ 0.1) do
    {eigenvalues, eigenvectors} = Matrix.eigen(j)

    # Identify slow modes (eigenvalues close to imaginary axis)
    slow_indices = eigenvalues
    |> Enum.with_index()
    |> Enum.filter(fn {λ, _} -> abs(Complex.real(λ)) < threshold end)
    |> Enum.map(fn {_, i} -> i end)

    slow_evs = Enum.map(slow_indices, &Enum.at(eigenvalues, &1))
    slow_vecs = extract_columns(eigenvectors, slow_indices)

    # Projection onto slow subspace
    projection = compute_projection(eigenvectors, slow_indices)

    %{
      slow_eigenvalues: slow_evs,
      slow_eigenvectors: slow_vecs,
      projection_matrix: projection
    }
  end
end
```

### OSINT Belief Model Reduction

```elixir
defmodule PrismaticOsint.Beliefs.CenterManifoldAnalysis do
  @moduledoc """
  Center manifold reduction for multi-source belief dynamics.

  Reduces complex source-belief networks to essential
  modes at decision thresholds.
  """

  @doc """
  Reduce belief network dynamics near decision threshold.

  Multiple sources update beliefs with different timescales.
  Near threshold, fast sources equilibrate; slow modes dominate.
  """
  @spec reduce_belief_network(
    source_timescales :: list(float()),
    interaction_matrix :: Matrix.t(),
    threshold_params :: map()
  ) :: %{
    effective_dimension: pos_integer(),
    reduced_belief_dynamics: (list(float()) -> list(float())),
    critical_sources: list(pos_integer())
  }
  def reduce_belief_network(timescales, interactions, params) do
    n = length(timescales)

    # Identify slow sources (large timescale)
    mean_timescale = Enum.sum(timescales) / n
    slow_mask = Enum.map(timescales, &(&1 > 2 * mean_timescale))

    slow_indices = slow_mask
    |> Enum.with_index()
    |> Enum.filter(fn {is_slow, _} -> is_slow end)
    |> Enum.map(fn {_, i} -> i end)

    # Fast sources equilibrate to slow ones
    # Compute quasi-steady state for fast sources

    reduced_dim = length(slow_indices)

    reduced_dynamics = fn slow_beliefs ->
      # Fast sources at quasi-equilibrium
      fast_eq = compute_fast_equilibrium(slow_beliefs, slow_indices, interactions)

      # Full state
      full_state = reconstruct_full_state(slow_beliefs, fast_eq, slow_indices, n)

      # Dynamics for slow sources only
      full_dynamics = belief_dynamics(full_state, interactions, params)
      extract_at_indices(full_dynamics, slow_indices)
    end

    %{
      effective_dimension: reduced_dim,
      reduced_belief_dynamics: reduced_dynamics,
      critical_sources: slow_indices
    }
  end
end
```

---

## Non-Uniqueness and Regularity

### Important Caveats

1. **Non-uniqueness**: Center manifold may not be unique (but dynamics on any center manifold give correct qualitative behavior)

2. **Smoothness**: Center manifold is Cᵏ if vector field is Cᵏ, but may not be C^∞ even if vector field is analytic

3. **Local nature**: Center manifold is only guaranteed locally near equilibrium

### Practical Implications

- Compute to sufficient order for desired analysis
- Check convergence of approximation
- Verify results with numerical simulation

---

## Extended Center Manifolds

### Parameter-Dependent Case

For `dx/dt = f(x, μ)`, treat `μ` as slow variable:
```
dx/dt = f(x, μ)
dμ/dt = 0
```

Extended center manifold includes parameter direction.

### Time-Dependent Case

For periodically forced systems, use stroboscopic map and discrete-time center manifold theory.

---

## Related Articles

- [Normal Forms](./09-normal-forms.kb.md)
- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Numerical Continuation Methods](./10-continuation-methods.kb.md)

---

## References

1. Carr, J. (1981). *Applications of Centre Manifold Theory*
2. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*, Chapter 5
3. Wiggins, S. (2003). *Introduction to Applied Nonlinear Dynamical Systems and Chaos*, Chapter 18

---

**Tags**: `center-manifold`, `dimension-reduction`, `bifurcation-analysis`, `invariant-manifold`, `slow-dynamics`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
