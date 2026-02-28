# Counterfactual Domain

**Module**: `PrismaticAlgorithms.Counterfactual`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The counterfactual domain provides algorithms for generating actionable explanations of model decisions. Counterfactual explanations answer "what minimal changes would flip the model's decision?" - essential for explainable AI in high-stakes applications.

---

## Mathematical Foundation

### The Counterfactual Problem

Given an input $x$ with prediction $f(x)$ and a target threshold $T$, find:

$$x' = \arg\min_{x'} \|x' - x\|_p \text{ subject to } f(x') \text{ crosses } T$$

The optimization balances two objectives:
1. **Proximity**: Counterfactual should be close to original
2. **Validity**: Counterfactual must cross decision threshold

### Distance Norms

- **L1 norm**: $\|x' - x\|_1 = \sum_i |x'_i - x_i|$ (sparse changes)
- **L2 norm**: $\|x' - x\|_2 = \sqrt{\sum_i (x'_i - x_i)^2}$ (smooth changes)

### Constraints

Real-world counterfactuals must respect:
- **Immutability**: Some features cannot change (e.g., age, race)
- **Actionability**: Changes must be feasible (e.g., income can only increase)
- **Plausibility**: Result should be realistic (within data distribution)

---

## Algorithm Implementations

### Minimal Change Counterfactual

**Location**: `PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual/5`

Finds the smallest perturbation that crosses the decision threshold using projected gradient descent.

```elixir
# Define model function
model_fn = fn input ->
  weights = Nx.tensor([0.3, 0.5, 0.2, 0.4])
  Nx.sum(Nx.multiply(input, weights)) |> Nx.to_number()
end

input = Nx.tensor([0.3, 0.2, 0.4, 0.1])  # Current prediction ~0.27

# Find counterfactual to exceed threshold 0.5
{:ok, result} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
  model_fn,
  input,
  0.5,  # target threshold
  %{},  # no constraints
  direction: :increase,
  norm: :l2,
  max_iterations: 100,
  step_size: 0.01
)
# %{
#   counterfactual: #Nx.Tensor<[0.42, 0.32, 0.52, 0.22]>,
#   perturbation: #Nx.Tensor<[0.12, 0.12, 0.12, 0.12]>,
#   distance: 0.24,
#   original_score: 0.27,
#   counterfactual_score: 0.51,
#   iterations: 47,
#   converged: true
# }
```

**Constraint Options**:

```elixir
constraints = %{
  # Feature 0 cannot change
  frozen_features: [0],

  # Feature 1 must be in [0.1, 0.9]
  bounds: %{1 => {0.1, 0.9}},

  # Feature 2 can only increase, feature 3 can only decrease
  actionable_directions: %{2 => :increase, 3 => :decrease}
}

{:ok, result} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
  model_fn,
  input,
  0.5,
  constraints,
  direction: :increase
)
```

### Sparse Counterfactual

**Location**: `PrismaticAlgorithms.Counterfactual.sparse_counterfactual/4`

Generates counterfactuals that change minimal number of features using L1 regularization.

```elixir
{:ok, result} = PrismaticAlgorithms.Counterfactual.sparse_counterfactual(
  model_fn,
  input,
  0.5,
  sparsity_weight: 0.1,  # Higher = fewer features changed
  max_iterations: 100
)

# Count number of features changed
changed_features = result.perturbation
|> Nx.abs()
|> Nx.greater(1.0e-6)
|> Nx.sum()
|> Nx.to_number()
```

### Diverse Counterfactuals

**Location**: `PrismaticAlgorithms.Counterfactual.diverse_counterfactuals/5`

Generates multiple counterfactuals that differ from each other, providing alternative explanations.

```elixir
{:ok, counterfactuals} = PrismaticAlgorithms.Counterfactual.diverse_counterfactuals(
  model_fn,
  input,
  0.5,
  5,  # Generate 5 diverse counterfactuals
  diversity_weight: 0.5,
  seed: 42
)

# Analyze diversity
for {cf, idx} <- Enum.with_index(counterfactuals) do
  changed = cf.perturbation
  |> Nx.to_list()
  |> Enum.with_index()
  |> Enum.filter(fn {val, _} -> abs(val) > 0.01 end)
  |> Enum.map(fn {_val, i} -> i end)

  IO.puts("Counterfactual #{idx}: Changed features #{inspect(changed)}")
end
```

### Plausibility Score

**Location**: `PrismaticAlgorithms.Counterfactual.plausibility_score/3`

Evaluates how realistic a counterfactual is relative to reference data.

```elixir
# Reference data represents realistic feature combinations
reference_data = Nx.tensor([
  [0.3, 0.4, 0.5, 0.2],
  [0.4, 0.5, 0.4, 0.3],
  [0.2, 0.3, 0.6, 0.1],
  # ... more samples
])

{:ok, result} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
  model_fn, input, 0.5, %{}, []
)

{:ok, plausibility} = PrismaticAlgorithms.Counterfactual.plausibility_score(
  result.counterfactual,
  input,
  reference_data
)
# %{
#   plausibility: 0.78,
#   details: %{
#     distance_to_data: 0.15,
#     distance_score: 0.86,
#     features_in_range: 4,
#     range_score: 1.0,
#     relative_change: 0.3,
#     magnitude_score: 0.74
#   }
# }
```

---

## Usage Patterns

### Complete Explanation Pipeline

```elixir
defmodule MyApp.CounterfactualExplainer do
  alias PrismaticAlgorithms.Counterfactual

  @feature_names ["age", "income", "credit_score", "debt_ratio"]

  def explain_denial(model_fn, customer_features, reference_data) do
    # 1. Generate diverse counterfactuals
    {:ok, counterfactuals} = Counterfactual.diverse_counterfactuals(
      model_fn,
      customer_features,
      0.5,  # approval threshold
      3,    # generate 3 alternatives
      diversity_weight: 0.5
    )

    # 2. Score plausibility of each
    scored_counterfactuals =
      for cf <- counterfactuals do
        {:ok, plausibility} = Counterfactual.plausibility_score(
          cf.counterfactual,
          customer_features,
          reference_data
        )

        Map.put(cf, :plausibility, plausibility)
      end

    # 3. Sort by plausibility
    ranked = Enum.sort_by(scored_counterfactuals, & -&1.plausibility.plausibility)

    # 4. Generate human-readable explanations
    explanations = Enum.map(ranked, &generate_explanation/1)

    %{
      original_score: model_fn.(customer_features),
      counterfactuals: ranked,
      explanations: explanations,
      best_recommendation: hd(explanations)
    }
  end

  defp generate_explanation(cf) do
    perturbation = Nx.to_list(cf.perturbation)

    changes =
      Enum.zip(@feature_names, perturbation)
      |> Enum.filter(fn {_name, delta} -> abs(delta) > 0.01 end)
      |> Enum.map(fn {name, delta} ->
        direction = if delta > 0, do: "increase", else: "decrease"
        magnitude = abs(delta) * 100

        "#{direction} #{name} by #{Float.round(magnitude, 1)}%"
      end)

    %{
      changes: changes,
      plausibility: cf.plausibility.plausibility,
      new_score: cf.counterfactual_score,
      summary: "To improve your chances: " <> Enum.join(changes, ", ")
    }
  end
end
```

### Constrained Credit Application

```elixir
defmodule MyApp.CreditCounterfactual do
  alias PrismaticAlgorithms.Counterfactual

  # Feature indices
  @age 0
  @income 1
  @employment_years 2
  @debt_ratio 3
  @credit_score 4

  def explain_with_constraints(model_fn, input) do
    constraints = %{
      # Age cannot change
      frozen_features: [@age],

      # Income can only increase (can't lose money)
      # Credit score bounded by practical limits
      bounds: %{
        @credit_score => {300.0, 850.0}
      },

      # Realistic directions
      actionable_directions: %{
        @income => :increase,          # Can get raise
        @employment_years => :increase, # Time only goes forward
        @debt_ratio => :decrease        # Can pay down debt
      }
    }

    {:ok, result} = Counterfactual.minimal_change_counterfactual(
      model_fn,
      input,
      0.5,
      constraints,
      max_iterations: 200,
      step_size: 0.01
    )

    format_actionable_advice(input, result)
  end

  defp format_actionable_advice(original, counterfactual) do
    feature_names = ["Age", "Income", "Employment Years", "Debt Ratio", "Credit Score"]
    original_list = Nx.to_list(original)
    cf_list = Nx.to_list(counterfactual.counterfactual)

    actions =
      Enum.zip([feature_names, original_list, cf_list])
      |> Enum.filter(fn {_name, orig, cf} -> abs(cf - orig) > 0.01 end)
      |> Enum.map(fn {name, orig, cf} ->
        %{
          feature: name,
          current: orig,
          target: cf,
          action: describe_action(name, orig, cf)
        }
      end)

    %{
      current_score: counterfactual.original_score,
      target_score: counterfactual.counterfactual_score,
      required_changes: actions,
      feasibility: if(counterfactual.converged, do: :feasible, else: :may_not_be_achievable)
    }
  end

  defp describe_action("Income", orig, cf) do
    increase = (cf - orig) * 100
    "Increase income by $#{Float.round(increase, 0)}"
  end

  defp describe_action("Debt Ratio", orig, cf) do
    reduction = (orig - cf) * 100
    "Reduce debt-to-income ratio by #{Float.round(reduction, 1)}%"
  end

  defp describe_action(name, _orig, cf) do
    "Achieve #{name} of #{Float.round(cf, 2)}"
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | Best For |
|-----------|-----------------|------------------|----------|
| Minimal Change | O(iter * n * model) | O(n) | Single explanation |
| Sparse | O(iter * n * model) | O(n) | Feature-sparse explanations |
| Diverse | O(k * iter * n * model) | O(k * n) | Multiple alternatives |
| Plausibility | O(m * n) | O(m * n) | Validation |

Where: n = features, iter = iterations, k = num counterfactuals, m = reference samples

**Benchmarks** (100 features, 100 iterations):
- Minimal Change: ~50ms
- Sparse: ~60ms
- Diverse (5): ~300ms
- Plausibility (1000 reference): ~10ms

---

## Integration with Other Domains

### With Sensitivity

```elixir
# Use sensitivity to guide counterfactual search
{:ok, sensitivity} = PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity(model_fn, input)

# Focus on most sensitive features
sens_list = Nx.to_list(sensitivity)
important_features = sens_list
|> Enum.with_index()
|> Enum.sort_by(fn {s, _} -> -abs(s) end)
|> Enum.take(3)
|> Enum.map(fn {_, idx} -> idx end)

# Freeze unimportant features
n_features = length(sens_list)
frozen = Enum.reject(0..(n_features - 1), &(&1 in important_features))

{:ok, cf} = Counterfactual.minimal_change_counterfactual(
  model_fn, input, 0.5,
  %{frozen_features: frozen}
)
```

### With Attribution

```elixir
# Compare counterfactual changes with feature attributions
{:ok, cf} = Counterfactual.minimal_change_counterfactual(model_fn, input, 0.5, %{}, [])
{:ok, attr} = PrismaticAlgorithms.Attribution.leave_one_out_attribution(model_fn, input)

# Do counterfactual changes align with important features?
changes = Nx.abs(cf.perturbation) |> Nx.to_list()
importance = Nx.abs(attr.attributions) |> Nx.to_list()

alignment_score = correlation(changes, importance)
```

### With Drift Detection

```elixir
# Monitor if counterfactual quality changes over time
reference_counterfactuals = get_historical_counterfactuals()
current_counterfactuals = generate_new_counterfactuals()

# Compare distance distributions
ref_distances = Enum.map(reference_counterfactuals, & &1.distance)
current_distances = Enum.map(current_counterfactuals, & &1.distance)

{:ok, drift} = PrismaticAlgorithms.Drift.population_stability_index(
  bin_data(ref_distances),
  bin_data(current_distances)
)

if drift.interpretation == :significant_drift do
  Logger.warning("Counterfactual distances have drifted - model may have changed")
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Ignoring Actionability

**Problem**: Generating counterfactuals that are impossible to achieve.

**Solution**: Always specify actionability constraints:

```elixir
# Bad: No constraints
{:ok, cf} = Counterfactual.minimal_change_counterfactual(model_fn, input, 0.5, %{}, [])
# Might suggest: "Be 10 years younger"

# Good: Realistic constraints
constraints = %{
  frozen_features: [age_idx, gender_idx],
  actionable_directions: %{income_idx => :increase}
}
{:ok, cf} = Counterfactual.minimal_change_counterfactual(model_fn, input, 0.5, constraints, [])
```

### Pitfall 2: Not Validating Plausibility

**Problem**: Counterfactual is technically valid but unrealistic.

**Solution**: Always check plausibility against reference data:

```elixir
{:ok, cf} = Counterfactual.minimal_change_counterfactual(model_fn, input, 0.5, %{}, [])
{:ok, plausibility} = Counterfactual.plausibility_score(cf.counterfactual, input, reference_data)

if plausibility.plausibility < 0.5 do
  # Try with more restrictive constraints or generate alternatives
  {:ok, diverse_cfs} = Counterfactual.diverse_counterfactuals(model_fn, input, 0.5, 10, [])

  # Pick most plausible
  best_cf = diverse_cfs
  |> Enum.map(fn cf ->
    {:ok, p} = Counterfactual.plausibility_score(cf.counterfactual, input, reference_data)
    {cf, p.plausibility}
  end)
  |> Enum.max_by(fn {_cf, p} -> p end)
  |> elem(0)
end
```

### Pitfall 3: Single Counterfactual Bias

**Problem**: One counterfactual may not represent all paths to the desired outcome.

**Solution**: Generate diverse counterfactuals:

```elixir
# Generate multiple diverse explanations
{:ok, counterfactuals} = Counterfactual.diverse_counterfactuals(
  model_fn, input, 0.5, 5,
  diversity_weight: 0.7  # Higher = more different
)

# Present user with options
explanations = for cf <- counterfactuals do
  %{
    changes: format_changes(cf.perturbation),
    effort: estimate_effort(cf),
    plausibility: check_plausibility(cf, reference_data)
  }
end
```

### Pitfall 4: Convergence Issues

**Problem**: Optimization doesn't converge or converges to local minimum.

**Solution**: Monitor convergence and retry with different parameters:

```elixir
def robust_counterfactual(model_fn, input, target, constraints) do
  configs = [
    [step_size: 0.01, max_iterations: 100],
    [step_size: 0.005, max_iterations: 200],
    [step_size: 0.02, max_iterations: 150]
  ]

  results = for config <- configs do
    {:ok, cf} = Counterfactual.minimal_change_counterfactual(
      model_fn, input, target, constraints, config
    )
    cf
  end

  # Pick best converged result
  converged = Enum.filter(results, & &1.converged)

  if converged != [] do
    {:ok, Enum.min_by(converged, & &1.distance)}
  else
    # Return closest attempt
    {:partial, Enum.min_by(results, & &1.distance)}
  end
end
```

### Pitfall 5: Model-Specific Artifacts

**Problem**: Counterfactuals exploit model weaknesses rather than representing true data relationships.

**Solution**: Validate against ensemble or check with domain experts:

```elixir
def validated_counterfactual(model_fn, ensemble_fns, input, target, constraints) do
  # Generate counterfactual for primary model
  {:ok, cf} = Counterfactual.minimal_change_counterfactual(
    model_fn, input, target, constraints, []
  )

  # Validate against ensemble
  ensemble_scores = for model <- ensemble_fns do
    model.(cf.counterfactual)
  end

  avg_score = Enum.sum(ensemble_scores) / length(ensemble_scores)
  score_std = compute_std(ensemble_scores)

  %{
    counterfactual: cf,
    ensemble_avg_score: avg_score,
    ensemble_std: score_std,
    validated: avg_score >= target and score_std < 0.1
  }
end
```

---

## References

1. Wachter, S. et al. (2017). "Counterfactual Explanations without Opening the Black Box"
2. Mothilal, R.K. et al. (2020). "Explaining Machine Learning Classifiers through Diverse Counterfactual Explanations"
3. Karimi, A.H. et al. (2020). "A Survey of Algorithmic Recourse: Definitions, Formulations, Solutions, and Prospects"
4. Ustun, B. et al. (2019). "Actionable Recourse in Linear Classification"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
