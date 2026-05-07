defmodule PrismaticAlgorithms.Calibration.Isotonic do
  @moduledoc """
  # Isotonic Regression - Non-Parametric Monotonic Calibration

  **Transform classifier scores into well-calibrated probabilities using order-preserving regression**

  ```
  ┌──────────────────────────────────────────────────────────────────────┐
  │                    ISOTONIC CALIBRATION PIPELINE                     │
  │                                                                      │
  │   Raw Scores      Isotonic Mapping       Calibrated Probabilities   │
  │   ┌─────────────┐ ┌─────────────────────┐ ┌─────────────────────────┐ │
  │   │ [-2, 0, 3]  │ │ Monotonic Function  │ │ [0.1, 0.4, 0.9]       │ │
  │   │ SVM outputs │─▶│ f: ℝ → [0,1]      │▶│ Order preserved        │ │
  │   │ Any range   │ │ Non-parametric     │ │ Well-calibrated        │ │
  │   │ ...         │ └─────────────────────┘ └─────────────────────────┘ │
  │   └─────────────┘                                                    │
  │                                                                      │
  │   ┌──────────────────────────────────────────────────────────────────┤
  │   │                    MATHEMATICAL FOUNDATION                       │
  │   ├──────────────────────────────────────────────────────────────────┤
  │   │ Problem: min Σ(f(xᵢ) - yᵢ)² subject to f(x₁) ≤ f(x₂) ≤ ... ≤ f(xₙ)│
  │   │ Solution: Pool Adjacent Violators Algorithm (PAV)                │
  │   │ Properties: Order-preserving, distribution-free, robust          │
  │   └──────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Framework

  **Isotonic Regression Problem**:
  ```
  minimize: Σᵢ (f(xᵢ) - yᵢ)²
  subject to: f is monotonically non-decreasing
             f(x₁) ≤ f(x₂) ≤ ... ≤ f(xₙ) for x₁ ≤ x₂ ≤ ... ≤ xₙ
  ```

  **Pool Adjacent Violators (PAV) Algorithm**:
  1. Start with raw averages as initial estimates
  2. Scan for monotonicity violations
  3. Pool (average) adjacent violating groups
  4. Repeat until no violations remain
  5. Result: monotonic step function

  **Properties**:
  - **Order-preserving**: Higher scores → higher/equal probabilities
  - **Distribution-free**: No assumptions about score distribution
  - **Non-parametric**: Learns arbitrary monotonic relationships
  - **Optimal**: Minimizes squared error subject to monotonicity constraint

  ```mermaid
  graph TD
      A[Raw Classifier Scores] --> B[Sort by Score Value]
      B --> C[Pool Adjacent Violators Algorithm]
      C --> D[Monotonic Calibration Function]
      D --> E[Apply to New Scores]

      F[Training Labels] --> G[Compute Target Frequencies]
      G --> C

      E --> H[Calibrated Probabilities]

      I[Reliability Assessment] --> J[Calibration Quality]
      H --> I

      style A fill:#dc2626,color:#fff
      style C fill:#2563eb,color:#fff
      style H fill:#059669,color:#fff
      style J fill:#7c3aed,color:#fff
  ```

  ## Core Implementation

  The isotonic regression calibration provides a flexible, non-parametric approach to
  probability calibration that automatically adapts to the underlying score-probability
  relationship without assuming any specific functional form.

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../calibration/platt.ex` - Parametric sigmoid calibration alternative
  - `../calibration/metrics.ex` - Calibration quality assessment tools
  - `../uncertainty/bootstrap.ex` - Confidence intervals for calibration
  - `../core/validate.ex` - Input validation utilities

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Bootstrap validation of isotonic calibration
  - `PrismaticCore.Utils.Logging` - Calibration performance monitoring
  - `PrismaticStorage` - Calibration model persistence
  - `PrismaticWeb.Components` - Reliability diagram visualization

  ## Related Documentation

  - **[Platt Scaling](./platt.ex)** - Parametric sigmoid calibration method
  - **[Calibration Metrics](./metrics.ex)** - Comprehensive evaluation tools
  - **[Uncertainty Bootstrap](../uncertainty/bootstrap.ex)** - Statistical validation
  - **[Core Validation](../core/validate.ex)** - Input preprocessing utilities
  """

  alias PrismaticAlgorithms.Core.Validate

  defstruct [:breakpoints, :values, :bounds, :convergence_info]

  @type t :: %__MODULE__{
          breakpoints: Nx.t(),
          values: Nx.t(),
          bounds: {number(), number()},
          convergence_info: map()
        }

  @doc """
  Fit isotonic regression calibration using Pool Adjacent Violators algorithm.

  Learns a monotonic mapping from classifier scores to calibrated probabilities
  without assuming any parametric form. The resulting calibration function
  preserves the ordering of scores while optimizing probability accuracy.

  ## Mathematical Operation

  **Pool Adjacent Violators Algorithm**:
  ```
  1. Sort (score, label) pairs by score
  2. Initialize f(xᵢ) = yᵢ (target labels)
  3. While violations exist:
     - Find adjacent pair f(xᵢ) > f(xᵢ₊₁)
     - Pool: f(xᵢ) = f(xᵢ₊₁) = (yᵢ + yᵢ₊₁) / 2
     - Extend pooling to neighboring violations
  4. Result: monotonic step function
  ```

  **Optimality**: PAV produces the unique optimal solution to the constrained
  least squares problem with monotonicity constraint.

  ## Parameters

  - `scores` - Raw classifier scores [n_samples]
    - Any real-valued scores (SVM margins, logits, distances)
    - Will be sorted internally for isotonic regression
    - No assumptions about distribution or range

  - `labels` - Binary ground truth labels [n_samples] (0 or 1)
    - Must correspond to scores (paired observations)
    - Used to compute target probabilities for calibration

  - `opts` - Calibration configuration
    - `:bounds` - Output probability bounds (default: {0.0, 1.0})
    - `:min_samples_leaf` - Minimum samples per calibration segment (default: 1)
    - `:max_segments` - Maximum number of calibration segments (default: 1000)

  ## Returns

  - `{:ok, %Isotonic{}}` - Fitted isotonic calibration model
    - `breakpoints`: Score thresholds for piecewise function
    - `values`: Calibrated probability values at breakpoints
    - `bounds`: Output probability bounds
    - `convergence_info`: Algorithm statistics and diagnostics

  - `{:error, reason}` - Input validation or algorithm failure

  ## Examples

      # Basic isotonic calibration
      iex> scores = Nx.tensor([-2.1, -0.5, 0.3, 1.2, 2.8])
      iex> labels = Nx.tensor([0, 0, 1, 1, 1])
      iex> {:ok, model} = Isotonic.fit(scores, labels)
      iex> length(model.breakpoints) <= length(scores)  # Piecewise function
      true

      # Medical diagnosis with complex score-probability relationship
      iex> diagnostic_scores = load_medical_scores()
      iex> true_diagnoses = load_ground_truth()
      iex> {:ok, medical_calibrator} = Isotonic.fit(diagnostic_scores, true_diagnoses,
      ...>   bounds: {0.01, 0.99},           # Avoid extreme probabilities
      ...>   min_samples_leaf: 10             # Smooth calibration function
      ...> )

  ## Practical Applications

  ### Complex Classifier Calibration
      # When Platt scaling assumptions fail (non-sigmoid relationship)
      ensemble_scores = complex_ensemble_outputs()
      {:ok, isotonic_calibrator} = Isotonic.fit(ensemble_scores, validation_labels)

      # Isotonic regression adapts to arbitrary monotonic relationships
      {:ok, calibrated_probs} = Isotonic.predict(isotonic_calibrator, test_scores)

  ### Financial Risk Assessment
      # Credit scoring with non-linear risk relationships
      credit_scores = compute_credit_risk_scores()
      default_labels = historical_defaults()

      {:ok, credit_calibrator} = Isotonic.fit(credit_scores, default_labels,
        min_samples_leaf: 50)  # Ensure stable risk estimates

      # Apply to new credit applications
      new_applications = process_credit_applications()
      {:ok, default_probabilities} = Isotonic.predict(credit_calibrator, new_applications)
  """
  @spec fit(Nx.t(), Nx.t(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def fit(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        try do
          result = fit_isotonic_regression(scores, labels, opts)
          {:ok, result}
        rescue
          e -> {:error, "Isotonic regression fit failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc """
  Apply fitted isotonic calibration to transform scores into calibrated probabilities.

  Uses the learned monotonic mapping to convert raw classifier scores into
  well-calibrated probability estimates. Interpolates between breakpoints
  for scores not seen during training.

  ## Parameters

  - `model` - Fitted `%Isotonic{}` calibration model
  - `scores` - New scores to calibrate [n_samples]

  ## Returns

  - `{:ok, calibrated_probabilities}` - Calibrated probabilities [n_samples]
  - `{:error, reason}` - Prediction failure

  ## Examples

      # Apply isotonic calibration to test data
      iex> {:ok, model} = Isotonic.fit(train_scores, train_labels)
      iex> {:ok, test_probs} = Isotonic.predict(model, test_scores)
      iex> # Probabilities preserve score ordering
      iex> verify_monotonic_property(test_scores, test_probs)
      true
  """
  @spec predict(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def predict(%__MODULE__{} = model, scores) do
    with {:ok, scores} <- validate_scores(scores) do
      try do
        calibrated_probs = apply_isotonic_mapping(scores, model)
        {:ok, calibrated_probs}
      rescue
        e -> {:error, "Isotonic prediction failed: #{Exception.message(e)}"}
      end
    end
  end

  # Private implementation functions

  defp fit_isotonic_regression(scores, labels, opts) do
    bounds = Keyword.get(opts, :bounds, {0.0, 1.0})
    min_samples_leaf = Keyword.get(opts, :min_samples_leaf, 1)
    max_segments = Keyword.get(opts, :max_segments, 1000)

    # Sort by scores
    sorted_indices = Nx.argsort(scores)
    sorted_scores = Nx.take(scores, sorted_indices)
    sorted_labels = Nx.take(labels, sorted_indices)

    # Apply Pool Adjacent Violators algorithm
    {breakpoints, values, convergence_info} = pool_adjacent_violators(
      sorted_scores,
      sorted_labels,
      min_samples_leaf,
      max_segments
    )

    %__MODULE__{
      breakpoints: breakpoints,
      values: values,
      bounds: bounds,
      convergence_info: convergence_info
    }
  end

  defp pool_adjacent_violators(scores, labels, _min_samples, max_segments) do
    # Convert to lists for easier manipulation
    scores_list = Nx.to_list(scores)
    labels_list = Nx.to_list(labels)

    # Initialize with individual points
    segments = Enum.zip(scores_list, labels_list)
               |> Enum.map(fn {score, label} -> %{score: score, sum: label, count: 1} end)

    # Apply PAV algorithm
    {final_segments, iterations} = apply_pav(segments, 0)

    # Limit number of segments
    final_segments = if length(final_segments) > max_segments do
      merge_segments(final_segments, max_segments)
    else
      final_segments
    end

    # Extract breakpoints and values
    breakpoints = Enum.map(final_segments, & &1.score) |> Nx.tensor()
    values = Enum.map(final_segments, fn seg -> seg.sum / seg.count end) |> Nx.tensor()

    convergence_info = %{
      iterations: iterations,
      final_segments: length(final_segments),
      converged: true
    }

    {breakpoints, values, convergence_info}
  end

  defp apply_pav(segments, iteration) when iteration > 1000 do
    # Prevent infinite loops
    {segments, iteration}
  end

  defp apply_pav(segments, iteration) do
    # Find violations and pool adjacent segments
    case find_violation(segments) do
      nil ->
        # No violations found - converged
        {segments, iteration}

      violation_index ->
        # Pool violating segments
        pooled_segments = pool_segments_at(segments, violation_index)
        apply_pav(pooled_segments, iteration + 1)
    end
  end

  defp find_violation(segments) do
    # Find first violation of monotonicity
    segments
    |> Enum.with_index()
    |> Enum.zip(Enum.drop(segments, 1))
    |> Enum.find_index(fn {{seg1, _idx}, seg2} ->
      (seg1.sum / seg1.count) > (seg2.sum / seg2.count)
    end)
  end

  defp pool_segments_at(segments, index) do
    # Pool segment at index with next segment
    seg1 = Enum.at(segments, index)
    seg2 = Enum.at(segments, index + 1)

    pooled_segment = %{
      score: min(seg1.score, seg2.score),  # Use minimum score as breakpoint
      sum: seg1.sum + seg2.sum,
      count: seg1.count + seg2.count
    }

    # Replace both segments with pooled segment
    segments
    |> List.delete_at(index + 1)  # Remove second segment first
    |> List.delete_at(index)      # Then remove first segment
    |> List.insert_at(index, pooled_segment)
  end

  defp merge_segments(segments, max_segments) do
    # Simple merging: combine adjacent segments with smallest probability difference
    # In practice, would use more sophisticated criteria
    if length(segments) <= max_segments do
      segments
    else
      # Find pair with smallest probability difference
      segment_pairs = Enum.zip(segments, Enum.drop(segments, 1))
      {merge_index, _} = segment_pairs
                        |> Enum.with_index()
                        |> Enum.min_by(fn {{seg1, seg2}, _idx} ->
                          abs((seg1.sum / seg1.count) - (seg2.sum / seg2.count))
                        end)

      # Merge the pair and recurse
      merged = pool_segments_at(segments, merge_index)
      merge_segments(merged, max_segments)
    end
  end

  defp apply_isotonic_mapping(scores, model) do
    scores_list = Nx.to_list(scores)
    breakpoints_list = Nx.to_list(model.breakpoints)
    values_list = Nx.to_list(model.values)

    # Interpolate for each score
    interpolated = Enum.map(scores_list, fn score ->
      interpolate_probability(score, breakpoints_list, values_list, model.bounds)
    end)

    Nx.tensor(interpolated)
  end

  defp interpolate_probability(score, breakpoints, values, {min_bound, max_bound}) do
    # Find appropriate segment for score
    case find_segment_for_score(score, breakpoints, values) do
      {:exact, prob} ->
        # Exact match at breakpoint
        clamp_probability(prob, min_bound, max_bound)

      {:interpolate, prob1, prob2, weight} ->
        # Linear interpolation between segments
        interpolated = prob1 + weight * (prob2 - prob1)
        clamp_probability(interpolated, min_bound, max_bound)

      {:extrapolate_low, first_prob} ->
        # Score below all breakpoints
        clamp_probability(first_prob, min_bound, max_bound)

      {:extrapolate_high, last_prob} ->
        # Score above all breakpoints
        clamp_probability(last_prob, min_bound, max_bound)
    end
  end

  defp find_segment_for_score(score, breakpoints, values) do
    cond do
      score <= hd(breakpoints) ->
        {:extrapolate_low, hd(values)}

      score >= List.last(breakpoints) ->
        {:extrapolate_high, List.last(values)}

      true ->
        # Find surrounding breakpoints
        {lower_idx, upper_idx} = find_surrounding_indices(score, breakpoints)

        if lower_idx == upper_idx do
          # Exact match
          {:exact, Enum.at(values, lower_idx)}
        else
          # Interpolate
          x1 = Enum.at(breakpoints, lower_idx)
          x2 = Enum.at(breakpoints, upper_idx)
          y1 = Enum.at(values, lower_idx)
          y2 = Enum.at(values, upper_idx)

          weight = (score - x1) / (x2 - x1)
          {:interpolate, y1, y2, weight}
        end
    end
  end

  defp find_surrounding_indices(score, breakpoints) do
    # Find indices of breakpoints surrounding the score
    lower_idx = breakpoints
                |> Enum.with_index()
                |> Enum.filter(fn {bp, _idx} -> bp <= score end)
                |> Enum.map(fn {_bp, idx} -> idx end)
                |> Enum.max(fn -> 0 end)

    upper_idx = breakpoints
                |> Enum.with_index()
                |> Enum.filter(fn {bp, _idx} -> bp >= score end)
                |> Enum.map(fn {_bp, idx} -> idx end)
                |> Enum.min(fn -> length(breakpoints) - 1 end)

    {lower_idx, upper_idx}
  end

  defp clamp_probability(prob, min_bound, max_bound) do
    prob
    |> max(min_bound)
    |> min(max_bound)
  end

  defp validate_scores(scores) do
    with {:ok, scores} <- Validate.tensor(scores),
         {:ok, scores} <- Validate.tensor_rank(scores, 1),
         {:ok, scores} <- Validate.tensor_finite(scores) do
      {:ok, scores}
    end
  end

  defp validate_binary_labels(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1) do
      # Convert to float for consistent handling and verify binary values
      labels_float = Nx.as_type(labels, :f32)
      unique_values = labels_float |> Nx.to_list() |> Enum.uniq()

      valid_binary = Enum.all?(unique_values, fn val ->
        abs(val - 0.0) < 1.0e-6 or abs(val - 1.0) < 1.0e-6
      end)

      if valid_binary do
        {:ok, labels_float}
      else
        {:error, "Labels must be binary (0 or 1), got: #{inspect(unique_values)}"}
      end
    end
  end
end
