# Numerical Continuation Methods

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Computational Methods
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

**Numerical continuation** (path-following) methods trace solution curves of parameterized equations as parameters vary. They are essential tools for:

- Computing bifurcation diagrams
- Tracking equilibrium branches
- Following periodic orbits
- Detecting and classifying bifurcation points

---

## Basic Problem

Given: `F(x, μ) = 0` where `x ∈ ℝⁿ`, `μ ∈ ℝ`

Goal: Trace the solution curve `{(x, μ) : F(x, μ) = 0}` starting from known solution `(x₀, μ₀)`.

### Challenge

- Solution curves can turn back (fold points)
- Multiple branches can meet (bifurcation points)
- Curves can have complex geometry

---

## Continuation Algorithms

### Natural Parameter Continuation

Simplest approach: increment `μ` and solve `F(x, μ) = 0` for each `μ`.

**Limitation**: Fails at fold points where `dx/dμ → ∞`.

### Pseudo-Arc Length Continuation

Parameterize curve by arc length `s` instead of `μ`.

**Augmented system**:
```
F(x, μ) = 0
N(x, μ, s) = (x - x₀)ᵀ ẋ₀ + (μ - μ₀) μ̇₀ - Δs = 0
```

where `(ẋ₀, μ̇₀)` is the tangent direction.

### Predictor-Corrector Scheme

1. **Predictor** (Euler step along tangent):
   ```
   x_pred = x₀ + Δs · ẋ₀
   μ_pred = μ₀ + Δs · μ̇₀
   ```

2. **Corrector** (Newton iteration):
   Solve augmented system starting from prediction.

---

## Implementation

```elixir
defmodule PrismaticCore.Bifurcation.Continuation do
  @moduledoc """
  Numerical continuation for bifurcation analysis.
  """

  @type solution_point :: %{
    x: list(float()),
    mu: float(),
    tangent: {list(float()), float()},
    stability: :stable | :unstable | :unknown
  }

  @doc """
  Pseudo-arc length continuation of equilibrium branch.
  """
  @spec continue(
    system :: (list(float()), float() -> list(float())),
    jacobian :: (list(float()), float() -> Matrix.t()),
    initial :: {list(float()), float()},
    opts :: keyword()
  ) :: {:ok, list(solution_point())} | {:error, term()}
  def continue(f, df_dx, {x0, mu0}, opts \\ []) do
    step_size = Keyword.get(opts, :step_size, 0.01)
    max_steps = Keyword.get(opts, :max_steps, 1000)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-10)
    max_mu = Keyword.get(opts, :max_mu, 10.0)
    min_mu = Keyword.get(opts, :min_mu, -10.0)

    # Compute initial tangent
    tangent0 = compute_tangent(f, df_dx, x0, mu0)

    # Initialize
    state = %{
      x: x0,
      mu: mu0,
      tangent: tangent0,
      step_size: step_size
    }

    do_continuation(f, df_dx, state, [], max_steps, tolerance, {min_mu, max_mu})
  end

  defp do_continuation(_f, _df, _state, acc, 0, _tol, _bounds) do
    {:ok, Enum.reverse(acc)}
  end

  defp do_continuation(f, df_dx, state, acc, steps, tol, {min_mu, max_mu}) do
    # Check bounds
    if state.mu > max_mu or state.mu < min_mu do
      {:ok, Enum.reverse(acc)}
    else
      # Predictor step
      {x_pred, mu_pred} = predictor(state)

      # Corrector step
      case corrector(f, df_dx, x_pred, mu_pred, state, tol) do
        {:ok, x_new, mu_new} ->
          # Compute new tangent
          tangent_new = compute_tangent(f, df_dx, x_new, mu_new)

          # Orient tangent consistently
          tangent_oriented = orient_tangent(tangent_new, state.tangent)

          # Compute stability
          stability = compute_stability(df_dx, x_new, mu_new)

          # Record point
          point = %{
            x: x_new,
            mu: mu_new,
            tangent: tangent_oriented,
            stability: stability
          }

          # Adaptive step size
          new_step = adapt_step_size(state.step_size, x_new, state.x)

          new_state = %{
            x: x_new,
            mu: mu_new,
            tangent: tangent_oriented,
            step_size: new_step
          }

          do_continuation(f, df_dx, new_state, [point | acc], steps - 1, tol, {min_mu, max_mu})

        {:error, :no_convergence} ->
          # Try smaller step
          if state.step_size > 1.0e-6 do
            new_state = %{state | step_size: state.step_size / 2}
            do_continuation(f, df_dx, new_state, acc, steps, tol, {min_mu, max_mu})
          else
            {:ok, Enum.reverse(acc)}
          end
      end
    end
  end

  defp predictor(%{x: x, mu: mu, tangent: {dx, dmu}, step_size: ds}) do
    x_new = vector_add(x, scale_vector(dx, ds))
    mu_new = mu + dmu * ds
    {x_new, mu_new}
  end

  defp corrector(f, df_dx, x_pred, mu_pred, state, tol) do
    # Newton iteration for augmented system
    max_iter = 20

    newton_iterate(f, df_dx, x_pred, mu_pred, state, tol, max_iter)
  end

  defp newton_iterate(_f, _df, _x, _mu, _state, _tol, 0) do
    {:error, :no_convergence}
  end

  defp newton_iterate(f, df_dx, x, mu, state, tol, iter) do
    # Evaluate F(x, mu)
    fx = f.(x, mu)

    # Arc-length constraint
    arc_constraint = arc_length_equation(x, mu, state)

    residual = fx ++ [arc_constraint]

    if vector_norm(residual) < tol do
      {:ok, x, mu}
    else
      # Jacobian of augmented system
      j_aug = augmented_jacobian(df_dx, x, mu, state)

      # Solve for correction
      case solve_linear_system(j_aug, negate(residual)) do
        {:ok, delta} ->
          {delta_x, delta_mu} = split_delta(delta, length(x))
          x_new = vector_add(x, delta_x)
          mu_new = mu + delta_mu
          newton_iterate(f, df_dx, x_new, mu_new, state, tol, iter - 1)

        {:error, _} ->
          {:error, :no_convergence}
      end
    end
  end

  defp compute_tangent(f, df_dx, x, mu) do
    # Tangent is in null space of [F_x | F_μ]
    # Solve [F_x | F_μ] · [dx; dmu] = 0 with ||[dx; dmu]|| = 1

    j_x = df_dx.(x, mu)
    f_mu = numerical_derivative_mu(f, x, mu)

    # Form augmented matrix [F_x | F_μ]
    aug = augment_column(j_x, f_mu)

    # Find null vector
    null_vec = compute_null_vector(aug)
    {dx, dmu} = split_delta(null_vec, length(x))

    # Normalize
    norm = :math.sqrt(dot_product(dx, dx) + dmu * dmu)
    {scale_vector(dx, 1/norm), dmu/norm}
  end

  defp orient_tangent({dx_new, dmu_new}, {dx_old, dmu_old}) do
    # Ensure tangent points in consistent direction
    inner = dot_product(dx_new, dx_old) + dmu_new * dmu_old

    if inner >= 0 do
      {dx_new, dmu_new}
    else
      {scale_vector(dx_new, -1), -dmu_new}
    end
  end

  defp compute_stability(df_dx, x, mu) do
    j = df_dx.(x, mu)
    eigenvalues = Matrix.eigenvalues(j)

    real_parts = Enum.map(eigenvalues, &Complex.real/1)

    cond do
      Enum.all?(real_parts, &(&1 < -1.0e-10)) -> :stable
      Enum.any?(real_parts, &(&1 > 1.0e-10)) -> :unstable
      true -> :unknown
    end
  end
end
```

---

## Bifurcation Detection

```elixir
defmodule PrismaticCore.Bifurcation.Detection do
  @moduledoc """
  Automatic detection of bifurcation points during continuation.
  """

  @doc """
  Detect bifurcations from continuation data.
  """
  @spec detect_bifurcations(
    solution_curve :: list(Continuation.solution_point())
  ) :: list(%{
    type: atom(),
    location: {list(float()), float()},
    critical_eigenvalue: Complex.t()
  })
  def detect_bifurcations(curve) do
    curve
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.flat_map(&detect_crossing/1)
  end

  defp detect_crossing([p1, p2]) do
    # Detect eigenvalue crossings
    bifurcations = []

    # Stability change = bifurcation
    if p1.stability != p2.stability do
      type = classify_bifurcation(p1, p2)
      location = interpolate_location(p1, p2)
      [{%{type: type, location: location, critical_eigenvalue: nil} | bifurcations}]
    else
      bifurcations
    end
  end

  defp classify_bifurcation(p1, p2) do
    # Based on eigenvalue behavior
    # Real crossing zero: fold, transcritical, or pitchfork
    # Complex crossing imaginary axis: Hopf
    :unknown  # Requires eigenvalue tracking for precise classification
  end

  @doc """
  Branch switching at bifurcation point.
  """
  @spec branch_switch(
    system :: (list(float()), float() -> list(float())),
    jacobian :: (list(float()), float() -> Matrix.t()),
    bifurcation_point :: {list(float()), float()},
    switch_direction :: :positive | :negative
  ) :: {:ok, {list(float()), float()}} | {:error, term()}
  def branch_switch(f, df_dx, {x_bif, mu_bif}, direction) do
    # Compute null vectors at bifurcation
    j = df_dx.(x_bif, mu_bif)
    {right_null, left_null} = compute_null_vectors(j)

    # Perturbation in new branch direction
    epsilon = 1.0e-4
    sign = if direction == :positive, do: 1.0, else: -1.0

    x_new = vector_add(x_bif, scale_vector(right_null, sign * epsilon))

    # Correct back to solution curve
    case newton_correct(f, df_dx, x_new, mu_bif) do
      {:ok, x_corr, mu_corr} -> {:ok, {x_corr, mu_corr}}
      error -> error
    end
  end
end
```

---

## Periodic Orbit Continuation

```elixir
defmodule PrismaticCore.Bifurcation.PeriodicContinuation do
  @moduledoc """
  Continuation of periodic orbits for Hopf bifurcation analysis.
  """

  @doc """
  Continue periodic orbit branch emanating from Hopf bifurcation.
  """
  @spec continue_periodic(
    vector_field :: (list(float()), float() -> list(float())),
    hopf_point :: {list(float()), float()},
    initial_period :: float(),
    opts :: keyword()
  ) :: {:ok, list(periodic_solution())} | {:error, term()}
  def continue_periodic(f, {x_hopf, mu_hopf}, t_hopf, opts \\ []) do
    # Collocation or shooting method for periodic orbits

    # Initial guess: small amplitude orbit near Hopf
    amplitude = Keyword.get(opts, :initial_amplitude, 0.01)
    init_orbit = hopf_initial_orbit(f, x_hopf, mu_hopf, t_hopf, amplitude)

    # Continue using shooting + continuation
    shooting_continuation(f, init_orbit, opts)
  end

  defp hopf_initial_orbit(f, x0, mu, period, amp) do
    # Linearized periodic orbit near Hopf
    # Based on center eigenspace oscillation
    j = numerical_jacobian(fn x -> f.(x, mu) end, x0)
    {eigenvalues, eigenvectors} = Matrix.eigen(j)

    # Find Hopf eigenvector
    hopf_idx = Enum.find_index(eigenvalues, fn λ ->
      abs(Complex.real(λ)) < 1.0e-8 and abs(Complex.imag(λ)) > 1.0e-8
    end)

    hopf_vec = Matrix.column(eigenvectors, hopf_idx)

    # Generate orbit as x0 + amp * Re(e^{iωt} * v_hopf)
    n_points = 100
    0..(n_points - 1)
    |> Enum.map(fn k ->
      t = k * period / n_points
      omega = abs(Complex.imag(Enum.at(eigenvalues, hopf_idx)))
      phase = omega * t

      perturbation = hopf_vec
      |> Enum.map(fn v_i ->
        amp * (Complex.real(v_i) * :math.cos(phase) - Complex.imag(v_i) * :math.sin(phase))
      end)

      vector_add(x0, perturbation)
    end)
  end
end
```

---

## Prismatic Platform Integration

### Agent Dynamics Continuation

```elixir
defmodule PrismaticAgents.Analysis.ContinuationAnalysis do
  @moduledoc """
  Continuation analysis for agent system dynamics.
  """

  alias PrismaticCore.Bifurcation.Continuation

  @doc """
  Trace agent equilibrium states as coupling varies.
  """
  @spec trace_equilibrium_branch(
    agent_dynamics :: (list(float()), float() -> list(float())),
    initial_state :: list(float()),
    coupling_range :: {float(), float()}
  ) :: %{
    equilibrium_curve: list(map()),
    bifurcation_points: list(map()),
    stability_regions: list(map())
  }
  def trace_equilibrium_branch(dynamics, x0, {k_min, k_max}) do
    jacobian = fn x, k ->
      numerical_jacobian(fn y -> dynamics.(y, k) end, x)
    end

    {:ok, curve} = Continuation.continue(
      dynamics,
      jacobian,
      {x0, k_min},
      max_mu: k_max,
      min_mu: k_min
    )

    bifurcations = Detection.detect_bifurcations(curve)

    stability_regions = partition_by_stability(curve)

    %{
      equilibrium_curve: curve,
      bifurcation_points: bifurcations,
      stability_regions: stability_regions
    }
  end

  @doc """
  Construct complete bifurcation diagram for agent model.
  """
  @spec bifurcation_diagram(
    model :: atom(),
    parameters :: map(),
    scan_param :: atom(),
    scan_range :: {float(), float()}
  ) :: %{
    branches: list(list(map())),
    bifurcations: list(map()),
    diagram_data: list(map())
  }
  def bifurcation_diagram(model, params, scan_param, {p_min, p_max}) do
    # Get dynamics function for model
    dynamics = get_model_dynamics(model, params, scan_param)

    # Find initial equilibrium
    initial = find_initial_equilibrium(dynamics, p_min)

    # Trace main branch
    {:ok, main_branch} = trace_branch(dynamics, initial, p_min, p_max)

    # Find and switch at bifurcations
    bifurcations = detect_all_bifurcations(main_branch)

    # Trace secondary branches
    secondary_branches = Enum.flat_map(bifurcations, fn bif ->
      trace_secondary_branch(dynamics, bif)
    end)

    all_branches = [main_branch | secondary_branches]

    %{
      branches: all_branches,
      bifurcations: bifurcations,
      diagram_data: format_for_visualization(all_branches)
    }
  end
end
```

### OSINT Threshold Analysis

```elixir
defmodule PrismaticOsint.Analysis.ThresholdContinuation do
  @moduledoc """
  Continuation analysis for OSINT threshold detection.
  """

  @doc """
  Trace information spreading threshold.
  """
  @spec trace_spreading_threshold(
    network_model :: atom(),
    network_params :: map(),
    spreading_param_range :: {float(), float()}
  ) :: %{
    threshold_curve: list(map()),
    critical_spreading_rate: float(),
    endemic_equilibria: list(float())
  }
  def trace_spreading_threshold(model, params, {r_min, r_max}) do
    # SIS/SIR type model dynamics
    dynamics = build_spreading_dynamics(model, params)

    # Start from disease-free equilibrium
    dfe = disease_free_equilibrium(model, params)

    # Trace endemic branch (may not exist for r < r_c)
    {:ok, curve} = attempt_continuation(dynamics, dfe, r_min, r_max)

    # Find transcritical bifurcation (threshold)
    threshold = find_transcritical(curve)

    %{
      threshold_curve: curve,
      critical_spreading_rate: threshold.mu,
      endemic_equilibria: extract_endemic_states(curve)
    }
  end
end
```

---

## Software Tools

### Established Packages

| Software | Language | Features |
|----------|----------|----------|
| **AUTO** | Fortran | Industry standard, all bifurcation types |
| **MATCONT** | MATLAB | Interactive, educational |
| **PyDSTool** | Python | Integrates with SciPy |
| **Continuation.jl** | Julia | Modern, fast |
| **COCO** | MATLAB | Toolbox framework |

### Prismatic Integration

```elixir
defmodule PrismaticCore.Bifurcation.ExternalTools do
  @moduledoc """
  Integration with external continuation software.
  """

  @doc """
  Export system for AUTO-07p analysis.
  """
  @spec export_for_auto(
    system :: (list(float()), float() -> list(float())),
    dimension :: pos_integer(),
    parameters :: list(atom())
  ) :: {:ok, String.t()} | {:error, term()}
  def export_for_auto(system, dim, params) do
    # Generate Fortran code for AUTO
    fortran_code = generate_auto_equations(system, dim, params)
    constants_file = generate_auto_constants(dim, params)

    {:ok, %{equations: fortran_code, constants: constants_file}}
  end
end
```

---

## Related Articles

- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Center Manifold Theory](./08-center-manifold.kb.md)
- [Normal Forms](./09-normal-forms.kb.md)

---

## References

1. Doedel, E. J., et al. (2007). AUTO-07P: Continuation and Bifurcation Software
2. Seydel, R. (2010). *Practical Bifurcation and Stability Analysis*
3. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*, Chapter 10

---

**Tags**: `continuation`, `numerical-methods`, `bifurcation-diagram`, `path-following`, `pseudo-arc-length`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
