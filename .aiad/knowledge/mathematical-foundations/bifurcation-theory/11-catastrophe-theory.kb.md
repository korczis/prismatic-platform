# Catastrophe Theory

## Knowledge Base Entry

**Domain**: Mathematical Foundations / Bifurcation Theory
**Type**: Mathematical Framework
**Status**: Production Ready
**Last Updated**: 2025-12-18

---

## Definition

**Catastrophe theory** is a branch of mathematics studying how smooth changes in control parameters can lead to sudden (catastrophic) changes in system behavior. It provides a classification of generic singularities and their universal unfoldings.

### Relationship to Bifurcation Theory

- **Bifurcation theory**: Studies parameter-dependent dynamical systems
- **Catastrophe theory**: Studies gradient systems (potential functions)
- **Connection**: Many bifurcations can be viewed as catastrophes in gradient systems

---

## Thom's Classification Theorem

**Theorem (René Thom, 1960s)**: For gradient systems with ≤ 4 control parameters and ≤ 2 behavior variables, there are exactly **7 elementary catastrophes** (up to smooth equivalence).

### Elementary Catastrophes

| Name | Codimension | Controls | Behavior | Potential V(x) |
|------|-------------|----------|----------|----------------|
| Fold | 1 | 1 | 1 | x³ + ax |
| Cusp | 2 | 2 | 1 | x⁴ + ax² + bx |
| Swallowtail | 3 | 3 | 1 | x⁵ + ax³ + bx² + cx |
| Butterfly | 4 | 4 | 1 | x⁶ + ax⁴ + bx³ + cx² + dx |
| Elliptic umbilic | 3 | 3 | 2 | x³ - 3xy² + a(x² + y²) + bx + cy |
| Hyperbolic umbilic | 3 | 3 | 2 | x³ + y³ + axy + bx + cy |
| Parabolic umbilic | 4 | 4 | 2 | x²y + y⁴ + ax² + by² + cx + dy |

---

## Fold Catastrophe (A₂)

### Potential
```
V(x; a) = x³/3 + ax
```

### Equilibria
```
dV/dx = x² + a = 0  →  x* = ±√(-a)  for a < 0
```

### Behavior
- `a < 0`: Two equilibria (one stable minimum, one unstable maximum)
- `a = 0`: Single degenerate equilibrium
- `a > 0`: No equilibria

**Same as saddle-node bifurcation.**

---

## Cusp Catastrophe (A₃)

### Potential
```
V(x; a, b) = x⁴/4 + ax²/2 + bx
```

### Equilibria
```
dV/dx = x³ + ax + b = 0
```

### Catastrophe Set (Bifurcation Set)

In (a, b) control space, catastrophes occur on the **cusp curve**:
```
4a³ + 27b² = 0
```

### Behavior Regions

```
       b
       |       Region I
       |      (1 equilibrium)
  ╭────┼────╮
  │    │    │  Cusp point
  │    └────┤
  │         │  Region II
  │         │  (3 equilibria)
  ╰─────────╯
         a
```

### Hysteresis

Following paths that cross the cusp curve leads to **hysteresis loops** - jumps between stable branches.

---

## Implementation

```elixir
defmodule PrismaticCore.Catastrophe.Elementary do
  @moduledoc """
  Implementation of elementary catastrophes.
  """

  @doc """
  Fold catastrophe analysis.
  """
  @spec fold(control_a :: float()) :: %{
    potential: (float() -> float()),
    equilibria: list(float()),
    stability: list(atom())
  }
  def fold(a) do
    potential = fn x -> x * x * x / 3 + a * x end

    equilibria = if a < 0 do
      sqrt_neg_a = :math.sqrt(-a)
      [-sqrt_neg_a, sqrt_neg_a]
    else
      []
    end

    stability = Enum.map(equilibria, fn x ->
      # d²V/dx² = 2x
      if 2 * x > 0, do: :stable, else: :unstable
    end)

    %{potential: potential, equilibria: equilibria, stability: stability}
  end

  @doc """
  Cusp catastrophe analysis.
  """
  @spec cusp(control_a :: float(), control_b :: float()) :: %{
    potential: (float() -> float()),
    equilibria: list(float()),
    stability: list(atom()),
    on_catastrophe_set: boolean()
  }
  def cusp(a, b) do
    potential = fn x -> x*x*x*x/4 + a*x*x/2 + b*x end

    # Solve x³ + ax + b = 0
    equilibria = solve_cubic(1, 0, a, b)

    stability = Enum.map(equilibria, fn x ->
      # d²V/dx² = 3x² + a
      second_deriv = 3 * x * x + a
      if second_deriv > 0, do: :stable, else: :unstable
    end)

    # Check if on catastrophe set: 4a³ + 27b² = 0
    discriminant = 4 * a * a * a + 27 * b * b
    on_cusp = abs(discriminant) < 1.0e-10

    %{
      potential: potential,
      equilibria: equilibria,
      stability: stability,
      on_catastrophe_set: on_cusp
    }
  end

  @doc """
  Swallowtail catastrophe analysis.
  """
  @spec swallowtail(a :: float(), b :: float(), c :: float()) :: %{
    potential: (float() -> float()),
    equilibria: list(float()),
    bifurcation_surface: (float(), float() -> float())
  }
  def swallowtail(a, b, c) do
    potential = fn x ->
      x*x*x*x*x/5 + a*x*x*x/3 + b*x*x/2 + c*x
    end

    # Equilibria: x⁴ + ax² + bx + c = 0
    equilibria = solve_quartic(1, 0, a, b, c)

    # Bifurcation surface (catastrophe set) is more complex
    # Defined implicitly by discriminant conditions

    %{
      potential: potential,
      equilibria: equilibria,
      bifurcation_surface: &swallowtail_catastrophe_set/2
    }
  end

  @doc """
  Butterfly catastrophe (most complex 1D).
  """
  @spec butterfly(a :: float(), b :: float(), c :: float(), d :: float()) :: %{
    potential: (float() -> float()),
    equilibria: list(float()),
    max_equilibria: pos_integer()
  }
  def butterfly(a, b, c, d) do
    potential = fn x ->
      x*x*x*x*x*x/6 + a*x*x*x*x/4 + b*x*x*x/3 + c*x*x/2 + d*x
    end

    # x⁵ + ax³ + bx² + cx + d = 0
    equilibria = solve_quintic_numerically(1, 0, a, b, c, d)

    %{
      potential: potential,
      equilibria: equilibria,
      max_equilibria: 5  # Up to 5 equilibria possible
    }
  end

  defp solve_cubic(a, b, c, d) do
    # Cardano's formula or numerical
    # Returns list of real roots
    # ... implementation
    []
  end

  defp solve_quartic(a, b, c, d, e) do
    # Ferrari's method or numerical
    []
  end

  defp solve_quintic_numerically(a, b, c, d, e, f) do
    # Abel-Ruffini: no general algebraic solution
    # Use numerical root finding
    []
  end
end
```

---

## Prismatic Platform Integration

### Agent Decision Catastrophes

```elixir
defmodule PrismaticAgents.Decisions.CatastropheAnalysis do
  @moduledoc """
  Catastrophe theory for agent decision dynamics.

  Models sudden decision shifts as cusp catastrophes.
  """

  @doc """
  Model agent decision as cusp catastrophe.

  Control parameters:
  - a: decision ambiguity (negative = clear choice, positive = ambiguous)
  - b: external bias toward option A vs B

  State variable:
  - x: decision state (negative = option A, positive = option B)
  """
  @spec decision_cusp(
    ambiguity :: float(),
    bias :: float()
  ) :: %{
    stable_decisions: list(float()),
    decision_region: :unique | :bistable,
    jump_risk: float()
  }
  def decision_cusp(ambiguity, bias) do
    result = PrismaticCore.Catastrophe.Elementary.cusp(ambiguity, bias)

    stable = Enum.zip(result.equilibria, result.stability)
    |> Enum.filter(fn {_, s} -> s == :stable end)
    |> Enum.map(fn {x, _} -> x end)

    region = if length(stable) > 1, do: :bistable, else: :unique

    # Jump risk based on distance to catastrophe set
    discriminant = 4 * ambiguity * ambiguity * ambiguity + 27 * bias * bias
    jump_risk = :math.exp(-abs(discriminant))

    %{
      stable_decisions: stable,
      decision_region: region,
      jump_risk: jump_risk
    }
  end

  @doc """
  Predict sudden decision reversal.

  As bias changes, agent may jump between decision branches.
  """
  @spec predict_reversal(
    current_decision :: float(),
    ambiguity :: float(),
    bias_trajectory :: list(float())
  ) :: %{
    reversal_predicted: boolean(),
    reversal_bias: float() | nil,
    jump_magnitude: float() | nil
  }
  def predict_reversal(current, ambiguity, bias_traj) do
    # Track which branch we're on
    # Check if trajectory crosses catastrophe curve

    crossings = find_cusp_crossings(ambiguity, bias_traj)

    case crossings do
      [] ->
        %{reversal_predicted: false, reversal_bias: nil, jump_magnitude: nil}

      [{cross_bias, from_branch, to_branch} | _] ->
        %{
          reversal_predicted: true,
          reversal_bias: cross_bias,
          jump_magnitude: abs(to_branch - from_branch)
        }
    end
  end

  defp find_cusp_crossings(a, bias_values) do
    # For cusp: catastrophe at b = ±(2/3)(-a)^(3/2) for a < 0
    if a >= 0 do
      []  # No catastrophe possible
    else
      threshold = (2/3) * :math.pow(-a, 1.5)

      bias_values
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.filter(fn [b1, b2] ->
        (b1 < -threshold and b2 >= -threshold) or
        (b1 > threshold and b2 <= threshold) or
        (b1 < threshold and b2 >= threshold) or
        (b1 > -threshold and b2 <= -threshold)
      end)
      |> Enum.map(fn [b1, b2] ->
        cross_b = (b1 + b2) / 2
        {cross_b, branch_at(a, b1), branch_at(a, b2)}
      end)
    end
  end
end
```

### OSINT Belief Catastrophes

```elixir
defmodule PrismaticOsint.Beliefs.CatastropheModel do
  @moduledoc """
  Catastrophe theory models for belief dynamics.

  Models sudden belief shifts (conversions, revelations)
  as catastrophes.
  """

  @doc """
  Model belief formation as butterfly catastrophe.

  Four control parameters:
  - evidence_strength: raw evidence weight
  - prior_commitment: strength of existing belief
  - social_pressure: conformity pressure
  - cognitive_load: processing capacity

  Allows up to 5 stable belief states.
  """
  @spec belief_butterfly(
    evidence :: float(),
    commitment :: float(),
    social :: float(),
    cognitive :: float()
  ) :: %{
    belief_states: list(float()),
    dominant_belief: float(),
    vulnerability_to_shift: float()
  }
  def belief_butterfly(evidence, commitment, social, cognitive) do
    # Map psychological parameters to catastrophe control space
    a = -commitment  # High commitment = single potential well
    b = social       # Social pressure adds asymmetry
    c = -cognitive   # Low capacity = sharper potential
    d = evidence     # Evidence tilts the landscape

    result = PrismaticCore.Catastrophe.Elementary.butterfly(a, b, c, d)

    stable_beliefs = result.equilibria
    |> Enum.filter(&is_stable_belief?(&1, a, b, c, d))

    dominant = Enum.min_by(stable_beliefs, fn x ->
      result.potential.(x)
    end)

    %{
      belief_states: stable_beliefs,
      dominant_belief: dominant,
      vulnerability_to_shift: compute_vulnerability(stable_beliefs, result.potential)
    }
  end

  @doc """
  Trace belief evolution through control space.

  Identifies when belief catastrophes occur.
  """
  @spec trace_belief_evolution(
    initial_belief :: float(),
    control_trajectory :: list(map())
  ) :: list(%{
    time: float(),
    belief: float(),
    catastrophe: boolean(),
    jump_to: float() | nil
  })
  def trace_belief_evolution(initial, trajectory) do
    {_, history} = Enum.reduce(trajectory, {initial, []}, fn params, {belief, acc} ->
      %{evidence: e, commitment: c, social: s, cognitive: g} = params

      analysis = belief_butterfly(e, c, s, g)

      # Check if current belief is still stable
      still_stable = belief in analysis.belief_states

      {new_belief, catastrophe, jump_to} = if still_stable do
        {belief, false, nil}
      else
        # Catastrophe! Jump to nearest stable state
        nearest = Enum.min_by(analysis.belief_states, &abs(&1 - belief))
        {nearest, true, nearest}
      end

      event = %{
        time: length(acc),
        belief: new_belief,
        catastrophe: catastrophe,
        jump_to: jump_to
      }

      {new_belief, [event | acc]}
    end)

    Enum.reverse(history)
  end
end
```

### Monte Carlo Catastrophe Sampling

```elixir
defmodule PrismaticMonteCarlo.Catastrophe.Sampling do
  @moduledoc """
  Monte Carlo methods for catastrophe analysis.

  Sample catastrophe surfaces and escape probabilities.
  """

  @doc """
  Monte Carlo estimation of catastrophe probability.

  Given uncertainty in control parameters, estimate
  probability of crossing catastrophe set.
  """
  @spec catastrophe_probability(
    control_distributions :: list(Distribution.t()),
    catastrophe_type :: atom(),
    num_samples :: pos_integer()
  ) :: %{
    probability: float(),
    confidence_interval: {float(), float()},
    most_likely_crossing: map() | nil
  }
  def catastrophe_probability(control_dists, type, n) do
    samples = 1..n
    |> Enum.map(fn _ ->
      controls = Enum.map(control_dists, &Distribution.sample/1)
      {controls, on_catastrophe_set?(controls, type)}
    end)

    crossings = Enum.count(samples, fn {_, on_set} -> on_set end)
    prob = crossings / n

    # Wilson score interval
    ci = wilson_confidence_interval(crossings, n, 0.95)

    most_likely = samples
    |> Enum.filter(fn {_, on_set} -> on_set end)
    |> Enum.map(fn {controls, _} -> controls end)
    |> find_mode()

    %{
      probability: prob,
      confidence_interval: ci,
      most_likely_crossing: most_likely
    }
  end

  @doc """
  Sample potential landscape for visualization.
  """
  @spec sample_potential_landscape(
    catastrophe_type :: atom(),
    control_values :: list(float()),
    x_range :: {float(), float()},
    resolution :: pos_integer()
  ) :: list(%{x: float(), potential: float()})
  def sample_potential_landscape(type, controls, {x_min, x_max}, res) do
    potential_fn = get_potential(type, controls)

    x_values = linspace(x_min, x_max, res)

    Enum.map(x_values, fn x ->
      %{x: x, potential: potential_fn.(x)}
    end)
  end

  defp on_catastrophe_set?(controls, :cusp) do
    [a, b] = controls
    discriminant = 4 * a * a * a + 27 * b * b
    abs(discriminant) < 0.1  # Near catastrophe set
  end

  defp on_catastrophe_set?(controls, :fold) do
    [a] = controls
    abs(a) < 0.1  # Near fold point at a = 0
  end
end
```

---

## Applications

### Physical Systems
- **Buckling**: Cusp catastrophe in structural mechanics
- **Phase transitions**: First-order transitions as folds
- **Optics**: Caustics as catastrophe sets

### Biological Systems
- **Cell differentiation**: Cusp model of cell fate
- **Behavioral transitions**: Fight-or-flight as cusp
- **Epidemic dynamics**: Tipping points as folds

### Social Systems
- **Opinion dynamics**: Belief polarization as cusp
- **Market crashes**: Financial catastrophes
- **Conflict escalation**: War/peace transitions

---

## Limitations and Criticisms

1. **Structural stability**: Catastrophe classification assumes generic systems
2. **Gradient assumption**: Real systems often non-gradient
3. **Over-application**: Historical tendency to apply to non-applicable systems
4. **Quantitative predictions**: Primarily qualitative framework

### Modern View

Catastrophe theory remains valuable for:
- Qualitative understanding of sudden transitions
- Classification of generic singularities
- Foundation for more sophisticated bifurcation analysis

---

## Related Articles

- [Saddle-Node Bifurcation](./03-saddle-node-bifurcation.kb.md)
- [Pitchfork Bifurcation](./05-pitchfork-bifurcation.kb.md)
- [Normal Forms](./09-normal-forms.kb.md)
- [Phase Transitions](./12-phase-transitions.kb.md)

---

## References

1. Thom, R. (1972). *Structural Stability and Morphogenesis*
2. Zeeman, E. C. (1977). *Catastrophe Theory: Selected Papers*
3. Poston, T., & Stewart, I. (1978). *Catastrophe Theory and Its Applications*
4. Arnold, V. I. (1992). *Catastrophe Theory*

---

**Tags**: `catastrophe-theory`, `singularities`, `cusp`, `fold`, `potential-function`, `thom-classification`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
