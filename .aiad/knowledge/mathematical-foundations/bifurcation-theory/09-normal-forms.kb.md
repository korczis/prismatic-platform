# Normal Forms

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Mathematical Framework
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

A **normal form** is the simplest possible representation of a dynamical system near a bifurcation point. Through coordinate transformations, nonessential terms are eliminated, leaving only terms that determine the qualitative behavior.

### Goal

Transform:
```
dx/dt = f(x, μ)  (complicated)
```

into:
```
dy/dt = g(y, μ)  (simplest possible)
```

where `g` contains only **resonant** (essential) terms.

---

## Mathematical Framework

### Near-Identity Transformation

Use coordinate change `x = y + h(y)` where `h` is small:
```
dy/dt = [I + Dh(y)]⁻¹ · f(y + h(y), μ)
```

### Lie Bracket and Homological Equation

The key tool is the **Lie bracket** (adjoint operator):
```
ad_L(h) = Dh · Ly - L · h
```

where `L` is the linear part of the vector field.

### Resonance Conditions

A monomial `y^α` is **resonant** if:
```
(α, λ) = λⱼ
```

where `λ` are eigenvalues of the linear part. Resonant terms cannot be eliminated.

---

## Standard Normal Forms

### Saddle-Node (Codimension 1)

Original: `dx/dt = μ + ax² + bx³ + ...`

**Normal form**: `dy/dt = μ ± y²`

(Sign determined by sign of `a`)

### Transcritical (Codimension 1)

Original: `dx/dt = μx + ax² + bx³ + ...`

**Normal form**: `dy/dt = μy ± y²`

### Pitchfork (Codimension 1)

Supercritical: `dy/dt = μy - y³`
Subcritical: `dy/dt = μy + y³`

### Hopf (Codimension 1)

In complex form `z = x + iy`:

**Normal form**: `dz/dt = (μ + iω)z + c|z|²z`

where:
- `μ` = bifurcation parameter
- `ω` = frequency
- `c = a + ib` is the first Lyapunov coefficient
- `a < 0`: supercritical, `a > 0`: subcritical

### Higher Codimension

| Bifurcation | Codimension | Normal Form |
|-------------|-------------|-------------|
| Cusp | 2 | `μ₁ + μ₂y ± y³` |
| Bogdanov-Takens | 2 | `y₁' = y₂`, `y₂' = μ₁ + μ₂y₁ + y₁² ± y₁y₂` |
| Hopf-Hopf | 2 | Two complex equations with resonance terms |
| Generalized Hopf | 2 | `(μ + iω)z + c₁|z|²z + c₂|z|⁴z` |

---

## Normal Form Computation Algorithm

```elixir
defmodule PrismaticCore.Bifurcation.NormalForm do
  @moduledoc """
  Normal form computation for bifurcation analysis.
  """

  @doc """
  Compute normal form for a vector field near equilibrium.
  """
  @spec compute(
    vector_field :: (list(float()) -> list(float())),
    jacobian :: Matrix.t(),
    order :: pos_integer()
  ) :: %{
    normal_form: (list(float()) -> list(float())),
    transformation: (list(float()) -> list(float())),
    resonant_terms: list(term()),
    coefficients: map()
  }
  def compute(f, j, order) do
    eigenvalues = Matrix.eigenvalues(j)

    # Transform to Jordan form
    {p, j_form, p_inv} = jordan_decomposition(j)

    # Compute normal form order by order
    {normal_form_coeffs, transformation_coeffs} =
      compute_order_by_order(f, j_form, eigenvalues, p, p_inv, order)

    # Identify resonant terms
    resonant = identify_resonant_terms(eigenvalues, order)

    %{
      normal_form: build_vector_field(normal_form_coeffs),
      transformation: build_transformation(transformation_coeffs),
      resonant_terms: resonant,
      coefficients: normal_form_coeffs
    }
  end

  @doc """
  Compute normal form specifically for Hopf bifurcation.
  """
  @spec hopf_normal_form(
    vector_field :: (list(float()), float() -> list(float())),
    equilibrium :: list(float()),
    critical_param :: float()
  ) :: %{
    omega: float(),
    first_lyapunov: float(),
    type: :supercritical | :subcritical,
    normal_form: (Complex.t(), float() -> Complex.t())
  }
  def hopf_normal_form(f, x_star, mu_c) do
    # Compute Jacobian at bifurcation
    j = numerical_jacobian(fn x -> f.(x, mu_c) end, x_star)
    eigenvalues = Matrix.eigenvalues(j)

    # Find purely imaginary pair
    hopf_ev = Enum.find(eigenvalues, fn λ ->
      abs(Complex.real(λ)) < 1.0e-10 and abs(Complex.imag(λ)) > 1.0e-10
    end)

    omega = abs(Complex.imag(hopf_ev))

    # Compute first Lyapunov coefficient
    l1 = compute_first_lyapunov(f, x_star, mu_c, j)

    %{
      omega: omega,
      first_lyapunov: l1,
      type: if(l1 < 0, do: :supercritical, else: :subcritical),
      normal_form: fn z, mu ->
        # dz/dt = (mu + i*omega)*z + l1*|z|²*z
        Complex.add(
          Complex.multiply(%Complex{re: mu, im: omega}, z),
          Complex.multiply(%Complex{re: l1, im: 0}, Complex.multiply(z, Complex.abs_squared(z)))
        )
      end
    }
  end

  defp compute_order_by_order(f, j, eigenvalues, p, p_inv, order) do
    # Initialize
    normal_coeffs = %{1 => j}
    transform_coeffs = %{}

    2..order
    |> Enum.reduce({normal_coeffs, transform_coeffs}, fn k, {nc, tc} ->
      # Get k-th order terms from original system
      original_k = extract_order_k_terms(f, p, p_inv, k)

      # Solve homological equation
      # L_J h_k = original_k - normal_k
      # where L_J is the adjoint operator

      {resonant, non_resonant} = split_by_resonance(original_k, eigenvalues, k)

      # Resonant terms go to normal form
      new_nc = Map.put(nc, k, resonant)

      # Non-resonant terms determine transformation
      h_k = solve_homological(j, non_resonant, eigenvalues)
      new_tc = Map.put(tc, k, h_k)

      {new_nc, new_tc}
    end)
  end

  defp split_by_resonance(terms, eigenvalues, k) do
    # Split terms into resonant and non-resonant
    # A term y^α e_j is resonant if (α, λ) = λ_j

    Enum.split_with(terms, fn {alpha, j, coeff} ->
      inner_product = Enum.zip(alpha, eigenvalues)
      |> Enum.map(fn {a, λ} -> a * λ end)
      |> Enum.sum()

      # Resonance condition
      abs(inner_product - Enum.at(eigenvalues, j)) < 1.0e-10
    end)
  end
end
```

---

## Prismatic Platform Integration

### Agent Dynamics Simplification

```elixir
defmodule PrismaticAgents.Dynamics.NormalFormReduction do
  @moduledoc """
  Normal form reduction for agent dynamics.

  Simplifies agent interaction models to canonical forms
  for bifurcation analysis.
  """

  @doc """
  Reduce agent coupling model to normal form.

  For N agents with pairwise interactions:
  dx_i/dt = f(x_i) + Σⱼ g(x_i, x_j)

  Near bifurcation, reduce to normal form on slow manifold.
  """
  @spec reduce_agent_model(
    single_agent_dynamics :: (float() -> float()),
    coupling_function :: (float(), float() -> float()),
    num_agents :: pos_integer(),
    coupling_strength :: float()
  ) :: %{
    normal_form_type: atom(),
    collective_mode_dynamics: (float() -> float()),
    critical_coupling: float()
  }
  def reduce_agent_model(f, g, n, k) do
    # Mean-field reduction for large N
    # Mean-field equation: dX/dt = f(X) + k * g_mf(X)

    mean_field_dynamics = fn x ->
      f.(x) + k * mean_field_coupling(g, x)
    end

    # Linearize at equilibrium
    x_star = find_equilibrium(mean_field_dynamics)
    jacobian = numerical_derivative(mean_field_dynamics, x_star)

    # Determine bifurcation type from eigenvalue behavior
    bifurcation_type = classify_bifurcation_type(jacobian, k)

    # Compute critical coupling
    k_c = find_critical_coupling(f, g, n)

    %{
      normal_form_type: bifurcation_type,
      collective_mode_dynamics: mean_field_dynamics,
      critical_coupling: k_c
    }
  end

  @doc """
  Extract universal scaling near agent bifurcation.
  """
  @spec universal_scaling(
    normal_form_type :: atom(),
    distance_from_critical :: float()
  ) :: %{
    order_parameter_scaling: float(),
    relaxation_time_scaling: float(),
    susceptibility_scaling: float()
  }
  def universal_scaling(type, epsilon) do
    case type do
      :saddle_node ->
        %{
          order_parameter_scaling: :math.sqrt(abs(epsilon)),
          relaxation_time_scaling: 1 / :math.sqrt(abs(epsilon)),
          susceptibility_scaling: 1 / abs(epsilon)
        }

      :transcritical ->
        %{
          order_parameter_scaling: abs(epsilon),
          relaxation_time_scaling: 1 / abs(epsilon),
          susceptibility_scaling: 1 / abs(epsilon)
        }

      :pitchfork ->
        %{
          order_parameter_scaling: :math.sqrt(abs(epsilon)),
          relaxation_time_scaling: 1 / abs(epsilon),
          susceptibility_scaling: 1 / :math.sqrt(abs(epsilon))
        }

      :hopf ->
        %{
          order_parameter_scaling: :math.sqrt(abs(epsilon)),  # amplitude
          relaxation_time_scaling: 1 / abs(epsilon),
          susceptibility_scaling: 1 / abs(epsilon)
        }
    end
  end
end
```

### OSINT Model Classification

```elixir
defmodule PrismaticOsint.Models.NormalFormClassification do
  @moduledoc """
  Classify OSINT dynamics models by their normal forms.

  Different information dynamics have characteristic
  bifurcation structures.
  """

  @doc """
  Classify information spreading model.
  """
  @spec classify_spreading_model(
    model_type :: atom(),
    parameters :: map()
  ) :: %{
    normal_form: atom(),
    threshold_type: atom(),
    hysteresis: boolean()
  }
  def classify_spreading_model(:sis, params) do
    # SIS: dI/dt = β(N-I)I - γI
    # Near threshold: transcritical bifurcation
    %{
      normal_form: :transcritical,
      threshold_type: :continuous,
      hysteresis: false
    }
  end

  def classify_spreading_model(:bistable, params) do
    # Bistable: dI/dt = βI(I-θ)(1-I) - γI
    # Two saddle-node bifurcations
    %{
      normal_form: :cusp,
      threshold_type: :discontinuous,
      hysteresis: true
    }
  end

  def classify_spreading_model(:oscillatory, params) do
    # SIR with demographics: Hopf bifurcation possible
    %{
      normal_form: :hopf,
      threshold_type: :oscillatory,
      hysteresis: false
    }
  end

  @doc """
  Predict dynamics from normal form type.
  """
  @spec predict_dynamics(
    normal_form :: atom(),
    parameter_regime :: :subcritical | :critical | :supercritical
  ) :: %{
    expected_behavior: atom(),
    transient_characteristics: map(),
    sensitivity_to_noise: float()
  }
  def predict_dynamics(normal_form, regime) do
    behavior = case {normal_form, regime} do
      {:transcritical, :subcritical} -> :decay_to_zero
      {:transcritical, :supercritical} -> :endemic_steady_state
      {:hopf, :supercritical} -> :sustained_oscillations
      {:cusp, :critical} -> :bistable_switching
      _ -> :unknown
    end

    sensitivity = case regime do
      :critical -> 1.0  # Maximum sensitivity at bifurcation
      _ -> 0.3
    end

    %{
      expected_behavior: behavior,
      transient_characteristics: compute_transients(normal_form, regime),
      sensitivity_to_noise: sensitivity
    }
  end
end
```

---

## Symmetry and Normal Forms

### Equivariant Normal Forms

If the system has symmetry group `G`:
```
f(gx) = g · f(x)  for all g ∈ G
```

Then the normal form preserves this symmetry. Additional resonance conditions arise from group structure.

### Example: Z₂ Symmetry (x → -x)

Only odd powers of x appear:
- Saddle-node: Not compatible with Z₂
- Pitchfork: Natural normal form
- Hopf: Normal form has Z₂ × S¹ symmetry

---

## Truncation and Validity

### Truncation Order

Normal form truncated at order `k` is valid when:
- Higher-order terms are smaller than included terms
- Near bifurcation point
- For sufficiently small amplitudes

### Range of Validity

For normal form `dy/dt = μy - y³`:
- Valid when `|y| << 1` and `|μ| << 1`
- Quantitative predictions require careful bounds

---

## Related Articles

- [Center Manifold Theory](./08-center-manifold.kb.md)
- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Hopf Bifurcation](./06-hopf-bifurcation.kb.md)
- [Catastrophe Theory](./11-catastrophe-theory.kb.md)

---

## References

1. Guckenheimer, J., & Holmes, P. (1983). *Nonlinear Oscillations*, Chapter 3
2. Kuznetsov, Y. A. (2004). *Elements of Applied Bifurcation Theory*, Chapter 2
3. Arnold, V. I. (1988). *Geometrical Methods in the Theory of Ordinary Differential Equations*

---

**Tags**: `normal-form`, `bifurcation`, `resonance`, `coordinate-transformation`, `canonical-form`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
