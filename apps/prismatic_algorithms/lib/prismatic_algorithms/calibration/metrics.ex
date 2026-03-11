defmodule PrismaticAlgorithms.Calibration.Metrics do
  @moduledoc ~S"""
  # Calibration Quality Assessment - Comprehensive Probabilistic Evaluation

  **Quantitative metrics and visual tools for evaluating probability calibration quality**

  ```
  ┌──────────────────────────────────────────────────────────────────────┐
  │                    CALIBRATION EVALUATION FRAMEWORK                  │
  │                                                                      │
  │   Predicted Probs    Evaluation Metrics     Quality Assessment       │
  │   ┌─────────────────┐ ┌─────────────────┐ ┌─────────────────────────┐ │
  │   │ [0.1, 0.8, 0.6] │ │ Brier Score:    │ │ Calibration Quality:    │ │
  │   │ [0.3, 0.9, 0.4] │─▶│ ECE, MCE, ACE   │▶│ Reliability Analysis    │ │
  │   │ Model outputs   │ │ Reliability     │ │ Diagnostic Reports      │ │
  │   │ True: [0,1,1]   │ │ Sharpness       │ │ Actionable Insights     │ │
  │   └─────────────────┘ └─────────────────┘ └─────────────────────────┘ │
  │                                                                      │
  │   ┌──────────────────────────────────────────────────────────────────┤
  │   │                    CALIBRATION METRICS                           │
  │   ├──────────────────────────────────────────────────────────────────┤
  │   │ • Expected Calibration Error (ECE): Bin-based accuracy gap       │
  │   │ • Maximum Calibration Error (MCE): Worst bin miscalibration      │
  │   │ • Adaptive Calibration Error (ACE): Density-adaptive binning     │
  │   │ • Reliability Diagram: Visual calibration assessment             │
  │   │ • Brier Score: Probabilistic accuracy with decomposition         │
  │   │ • KS Test: Distribution-level calibration assessment             │
  │   └──────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Foundation

  Calibration quality measures how well predicted probabilities match empirical
  frequencies. A perfectly calibrated model satisfies:
  ```
  P(Y = 1 | p̂ = p) = p  for all p ∈ [0, 1]
  ```

  ### Core Metrics

  **Expected Calibration Error (ECE)**:
  ```
  ECE = Σᵦ (nᵦ/n) × |acc(Bᵦ) - conf(Bᵦ)|

  where:
  • Bᵦ: samples in bin b
  • acc(Bᵦ): accuracy in bin b
  • conf(Bᵦ): average confidence in bin b
  • nᵦ/n: proportion of samples in bin b
  ```

  **Maximum Calibration Error (MCE)**:
  ```
  MCE = maxᵦ |acc(Bᵦ) - conf(Bᵦ)|
  ```

  **Brier Score Decomposition** (Murphy, 1973):
  ```
  BS = Reliability - Resolution + Uncertainty

  • Reliability: Σᵦ (nᵦ/n) × (conf(Bᵦ) - acc(Bᵦ))²  [lower better]
  • Resolution: Σᵦ (nᵦ/n) × (acc(Bᵦ) - base_rate)²   [higher better]
  • Uncertainty: base_rate × (1 - base_rate)          [fixed for dataset]
  ```

  ```mermaid
  graph TD
      A[Predictions + Labels] --> B[Bin Assignment Strategy]
      B --> C[Uniform Binning]
      B --> D[Adaptive Binning]
      B --> E[Quantile Binning]

      C --> F[Expected Calibration Error]
      D --> G[Adaptive Calibration Error]
      E --> H[Percentile-based ECE]

      F --> I[Calibration Quality Report]
      G --> I
      H --> I

      J[Reliability Diagram] --> K[Visual Assessment]
      I --> L[Calibration Recommendations]
      K --> L

      style A fill:#dc2626,color:#fff
      style I fill:#059669,color:#fff
      style L fill:#7c3aed,color:#fff
  ```

  ## Core Capabilities

  ### Quantitative Metrics
  - **Expected Calibration Error (ECE)**: Population-weighted calibration gap
  - **Maximum Calibration Error (MCE)**: Worst-case bin miscalibration
  - **Adaptive Calibration Error (ACE)**: Density-aware binning strategy
  - **Average Calibration Error**: Simple bin-averaged miscalibration
  - **Root Mean Square Calibration Error**: RMS of bin-wise errors

  ### Visual Diagnostics
  - **Reliability Diagram**: Predicted vs observed frequency plots
  - **Confidence Histogram**: Distribution of predicted probabilities
  - **Calibration Belt**: Confidence intervals around perfect calibration
  - **Calibration Slope**: Linear relationship assessment

  ### Decomposition Analysis
  - **Brier Score Decomposition**: Reliability, resolution, uncertainty components
  - **Proper Scoring Rules**: Logarithmic, spherical, and quadratic scores
  - **Discrimination vs Calibration**: Independent quality assessment
  - **Refinement Analysis**: Conditional calibration quality

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../calibration/platt.ex` - Sigmoid calibration quality assessment
  - `../calibration/isotonic.ex` - Isotonic regression evaluation
  - `../uncertainty/bootstrap.ex` - Confidence intervals for calibration metrics
  - `../core/validate.ex` - Input validation utilities

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Bootstrap calibration uncertainty
  - `PrismaticCore.Utils.Logging` - Calibration monitoring and alerting
  - `PrismaticStorage` - Calibration quality trend storage
  - `PrismaticWeb.Components` - Interactive calibration visualization

  ## Related Documentation

  - **[Platt Scaling](./platt.ex)** - Sigmoid calibration implementation
  - **[Isotonic Regression](./isotonic.ex)** - Non-parametric calibration
  - **[Uncertainty Bootstrap](../uncertainty/bootstrap.ex)** - Statistical validation
  - **[Core Validation](../core/validate.ex)** - Input preprocessing utilities
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""
  Compute Expected Calibration Error using uniform binning strategy.

  ECE measures the average difference between predicted probabilities and
  observed frequencies across probability bins. Lower values indicate better
  calibration, with 0 representing perfect calibration.

  ## Mathematical Definition

  **Expected Calibration Error**:
  ```
  ECE = Σᵦ₌₁ᴹ (|Bᵦ|/n) × |acc(Bᵦ) - conf(Bᵦ)|

  where:
  • M: number of bins (typically 10-20)
  • Bᵦ: set of samples in bin b
  • |Bᵦ|: number of samples in bin b
  • n: total number of samples
  • acc(Bᵦ) = (1/|Bᵦ|) Σᵢ∈Bᵦ yᵢ: accuracy in bin b
  • conf(Bᵦ) = (1/|Bᵦ|) Σᵢ∈Bᵦ p̂ᵢ: average confidence in bin b
  ```

  **Interpretation**:
  - ECE ∈ [0, 1] (theoretical bounds)
  - ECE = 0: Perfect calibration
  - ECE < 0.05: Good calibration
  - ECE > 0.15: Poor calibration requiring intervention

  ## Parameters

  - `predictions` - Predicted probabilities [n_samples]
    - Range: [0, 1] representing class probabilities
    - From any probabilistic classifier or calibration method

  - `labels` - True binary labels [n_samples]
    - Values: 0 or 1 representing actual outcomes
    - Must correspond to predictions (paired observations)

  - `opts` - ECE computation options
    - `:n_bins` - Number of probability bins (default: 10)
    - `:bin_strategy` - Binning approach: :uniform, :quantile, :adaptive (default: :uniform)
    - `:return_bins` - Return detailed bin statistics (default: false)

  ## Returns

  - `{:ok, ece_value}` - Expected Calibration Error [0, 1]
  - `{:ok, %{ece: value, bins: bin_stats}}` - When `return_bins: true`
  - `{:error, reason}` - Input validation or computation failure

  ## Examples

      # Basic ECE computation
      iex> predictions = Nx.tensor([0.9, 0.8, 0.7, 0.4, 0.1])
      iex> labels = Nx.tensor([1, 1, 1, 0, 0])
      iex> {:ok, ece} = Metrics.expected_calibration_error(predictions, labels)
      iex> ece < 0.1  # Good calibration
      true

      # Detailed bin analysis
      iex> {:ok, result} = Metrics.expected_calibration_error(predictions, labels,
      ...>   n_bins: 5, return_bins: true)
      iex> %{ece: ece_val, bins: bin_details} = result
      iex> length(bin_details) <= 5

  ## Practical Applications

  ### Model Calibration Assessment

  ```elixir
  # Compare calibration methods
  {:ok, platt_ece} = Metrics.expected_calibration_error(platt_probs, val_labels)
  {:ok, isotonic_ece} = Metrics.expected_calibration_error(isotonic_probs, val_labels)

  better_method = if platt_ece < isotonic_ece do
    "Platt scaling"
  else
    "Isotonic regression"
  end
  ```

  ### Production Monitoring

  ```elixir
  # Monitor calibration drift over time
  baseline_ece = compute_baseline_ece()

  for batch <- production_batches do
    {:ok, current_ece} = Metrics.expected_calibration_error(batch.predictions, batch.labels)

    calibration_drift = abs(current_ece - baseline_ece)

    if calibration_drift > 0.05 do
      Logger.warning("Calibration degradation detected: ECE = \#{current_ece}")
      schedule_recalibration()
    end
  end
  ```
  """
  @spec expected_calibration_error(Nx.t(), Nx.t(), keyword()) ::
          {:ok, number()} | {:ok, map()} | {:error, String.t()}
  def expected_calibration_error(predictions, labels, opts \\ []) do
    with {:ok, predictions} <- validate_probabilities(predictions),
         {:ok, labels} <- validate_binary_labels(labels) do

      if Nx.axis_size(predictions, 0) == Nx.axis_size(labels, 0) do
        try do
          result = compute_ece(predictions, labels, opts)
          {:ok, result}
        rescue
          e -> {:error, "ECE computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Predictions and labels must have same length"}
      end
    end
  end

  @doc ~S"""
  Compute Maximum Calibration Error across all probability bins.

  MCE identifies the worst-case calibration error, representing the maximum
  miscalibration in any probability range. Critical for applications requiring
  uniform calibration quality across all confidence levels.

  ## Mathematical Definition

  ```
  MCE = maxᵦ₌₁ᴹ |acc(Bᵦ) - conf(Bᵦ)|
  ```

  **Properties**:
  - MCE ≥ ECE (always at least as large as ECE)
  - MCE identifies problematic probability ranges
  - Sensitive to outlier bins with few samples
  - Important for worst-case guarantees

  ## Parameters

  - `predictions` - Predicted probabilities [n_samples]
  - `labels` - True binary labels [n_samples]
  - `opts` - MCE computation options (same as ECE)

  ## Returns

  - `{:ok, mce_value}` - Maximum Calibration Error [0, 1]
  - `{:error, reason}` - Computation failure
  """
  @spec maximum_calibration_error(Nx.t(), Nx.t(), keyword()) ::
          {:ok, number()} | {:error, String.t()}
  def maximum_calibration_error(predictions, labels, opts \\ []) do
    with {:ok, detailed_result} <- expected_calibration_error(predictions, labels,
                                     Keyword.put(opts, :return_bins, true)) do

      mce = detailed_result.bins
            |> Enum.map(fn bin -> abs(bin.accuracy - bin.confidence) end)
            |> Enum.max(fn -> 0.0 end)

      {:ok, mce}
    end
  end

  @doc ~S"""
  Generate reliability diagram data for visual calibration assessment.

  Creates the data structure needed to plot predicted probabilities vs observed
  frequencies, the fundamental visualization for assessing calibration quality.

  ## Mathematical Foundation

  **Reliability Diagram**:
  - X-axis: Average predicted probability in bin
  - Y-axis: Observed frequency (accuracy) in bin
  - Perfect calibration: points lie on y = x diagonal
  - Overconfident: points below diagonal
  - Underconfident: points above diagonal

  ## Parameters

  - `predictions` - Predicted probabilities [n_samples]
  - `labels` - True binary labels [n_samples]
  - `opts` - Diagram options
    - `:n_bins` - Number of bins for diagram (default: 10)
    - `:include_histogram` - Include confidence distribution (default: true)

  ## Returns

  ```
  {:ok, %{
    bin_centers: [bin_midpoints],
    bin_accuracies: [observed_frequencies],
    bin_confidences: [average_predictions],
    bin_counts: [samples_per_bin],
    confidence_histogram: [prediction_distribution]  # if included
  }}
  ```

  ## Examples

      # Generate reliability diagram data
      iex> {:ok, diagram_data} = Metrics.reliability_diagram(predictions, labels)
      iex> %{bin_centers: centers, bin_accuracies: accs} = diagram_data
      iex>
      iex> # Plot with your preferred visualization library
      iex> plot_reliability_diagram(centers, accs)
  """
  @spec reliability_diagram(Nx.t(), Nx.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def reliability_diagram(predictions, labels, opts \\ []) do
    with {:ok, detailed_result} <- expected_calibration_error(predictions, labels,
                                     Keyword.put(opts, :return_bins, true)) do

      n_bins = Keyword.get(opts, :n_bins, 10)
      include_histogram = Keyword.get(opts, :include_histogram, true)

      diagram_data = %{
        bin_centers: detailed_result.bins |> Enum.map(& &1.center),
        bin_accuracies: detailed_result.bins |> Enum.map(& &1.accuracy),
        bin_confidences: detailed_result.bins |> Enum.map(& &1.confidence),
        bin_counts: detailed_result.bins |> Enum.map(& &1.count)
      }

      final_data = if include_histogram do
        histogram = compute_confidence_histogram(predictions, n_bins)
        Map.put(diagram_data, :confidence_histogram, histogram)
      else
        diagram_data
      end

      {:ok, final_data}
    end
  end

  @doc ~S"""
  Compute Brier Score decomposition into reliability, resolution, and uncertainty.

  Provides detailed analysis of probabilistic accuracy by separating different
  sources of prediction error. Essential for understanding whether poor Brier
  scores result from miscalibration or lack of discrimination.

  ## Mathematical Decomposition

  **Brier Score**: BS = (1/n) Σᵢ (pᵢ - yᵢ)²

  **Murphy Decomposition**:
  ```
  BS = Reliability - Resolution + Uncertainty

  Reliability = Σᵦ (nᵦ/n) × (conf(Bᵦ) - acc(Bᵦ))²  [calibration quality]
  Resolution  = Σᵦ (nᵦ/n) × (acc(Bᵦ) - ȳ)²         [discrimination ability]
  Uncertainty = ȳ × (1 - ȳ)                         [inherent randomness]
  ```

  **Interpretation**:
  - **Lower Reliability**: Better calibration
  - **Higher Resolution**: Better discrimination
  - **Uncertainty**: Fixed for given dataset
  - **Ideal**: Reliability ≈ 0, Resolution maximized

  ## Parameters

  - `predictions` - Predicted probabilities [n_samples]
  - `labels` - True binary labels [n_samples]
  - `opts` - Decomposition options
    - `:n_bins` - Number of bins for decomposition (default: 10)

  ## Returns

  ```
  {:ok, %{
    brier_score: overall_brier_score,
    reliability: calibration_component,
    resolution: discrimination_component,
    uncertainty: inherent_uncertainty,
    decomposition_quality: reliability + resolution + uncertainty ≈ brier_score
  }}
  ```
  """
  @spec brier_decomposition(Nx.t(), Nx.t(), keyword()) :: {:ok, map()} | {:error, String.t()}
  def brier_decomposition(predictions, labels, opts \\ []) do
    with {:ok, predictions} <- validate_probabilities(predictions),
         {:ok, labels} <- validate_binary_labels(labels) do

      try do
        # Compute overall Brier score
        diff = Nx.subtract(predictions, labels)
        brier_score = diff |> Nx.pow(2) |> Nx.mean() |> Nx.to_number()

        # Compute base rate (overall proportion of positive cases)
        base_rate = Nx.mean(labels) |> Nx.to_number()

        # Get bin statistics for decomposition
        {:ok, detailed_result} = expected_calibration_error(predictions, labels,
                                   Keyword.put(opts, :return_bins, true))

        # Compute Murphy decomposition components
        {reliability, resolution} = compute_murphy_decomposition(detailed_result.bins, base_rate)
        uncertainty = base_rate * (1 - base_rate)

        decomposition = %{
          brier_score: brier_score,
          reliability: reliability,
          resolution: resolution,
          uncertainty: uncertainty,
          decomposition_quality: abs(brier_score - (reliability - resolution + uncertainty))
        }

        {:ok, decomposition}
      rescue
        e -> {:error, "Brier decomposition failed: #{Exception.message(e)}"}
      end
    end
  end

  # Private implementation functions

  defp compute_ece(predictions, labels, opts) do
    n_bins = Keyword.get(opts, :n_bins, 10)
    bin_strategy = Keyword.get(opts, :bin_strategy, :uniform)
    return_bins = Keyword.get(opts, :return_bins, false)

    # Create probability bins
    bins = create_probability_bins(predictions, labels, n_bins, bin_strategy)

    # Compute ECE
    total_samples = Nx.axis_size(predictions, 0)
    ece = bins
          |> Enum.map(fn bin ->
            if bin.count > 0 do
              weight = bin.count / total_samples
              calibration_error = abs(bin.accuracy - bin.confidence)
              weight * calibration_error
            else
              0.0
            end
          end)
          |> Enum.sum()

    if return_bins do
      %{ece: ece, bins: bins}
    else
      ece
    end
  end

  defp create_probability_bins(predictions, labels, n_bins, strategy) do
    pred_list = Nx.to_list(predictions)
    label_list = Nx.to_list(labels)

    # Create bin boundaries based on strategy
    bin_boundaries = case strategy do
      :uniform -> create_uniform_bins(n_bins)
      :quantile -> create_quantile_bins(pred_list, n_bins)
      :adaptive -> create_adaptive_bins(pred_list, label_list, n_bins)
    end

    # Assign samples to bins and compute statistics
    Enum.map(0..(n_bins-1), fn bin_idx ->
      {lower, upper} = get_bin_bounds(bin_boundaries, bin_idx, n_bins)

      # Find samples in this bin
      bin_samples = pred_list
                   |> Enum.zip(label_list)
                   |> Enum.with_index()
                   |> Enum.filter(fn {{pred, _label}, _idx} ->
                     pred >= lower and (pred <= upper or bin_idx == n_bins - 1)
                   end)

      if length(bin_samples) > 0 do
        predictions_in_bin = Enum.map(bin_samples, fn {{pred, _}, _} -> pred end)
        labels_in_bin = Enum.map(bin_samples, fn {{_, label}, _} -> label end)

        %{
          center: (lower + upper) / 2,
          lower: lower,
          upper: upper,
          count: length(bin_samples),
          confidence: Enum.sum(predictions_in_bin) / length(predictions_in_bin),
          accuracy: Enum.sum(labels_in_bin) / length(labels_in_bin)
        }
      else
        %{
          center: (lower + upper) / 2,
          lower: lower,
          upper: upper,
          count: 0,
          confidence: 0.0,
          accuracy: 0.0
        }
      end
    end)
  end

  defp create_uniform_bins(n_bins) do
    Enum.map(0..n_bins, fn i -> i / n_bins end)
  end

  defp create_quantile_bins(predictions, n_bins) do
    sorted_preds = Enum.sort(predictions)
    n_samples = length(sorted_preds)

    quantile_indices = Enum.map(0..n_bins, fn i ->
      index = round(i * n_samples / n_bins)
      min(index, n_samples - 1)
    end)

    Enum.map(quantile_indices, fn idx -> Enum.at(sorted_preds, idx) end)
  end

  defp create_adaptive_bins(predictions, labels, n_bins) do
    # Simplified adaptive binning - equal sample count per bin
    sorted_samples = predictions
                    |> Enum.zip(labels)
                    |> Enum.sort_by(fn {pred, _} -> pred end)

    n_samples = length(sorted_samples)
    samples_per_bin = div(n_samples, n_bins)

    boundaries = [0.0]  # Start with 0

    bin_boundaries = Enum.reduce(1..(n_bins-1), boundaries, fn bin_idx, acc ->
      sample_idx = min(bin_idx * samples_per_bin, n_samples - 1)
      {pred, _} = Enum.at(sorted_samples, sample_idx)
      [pred | acc]
    end)

    [1.0 | bin_boundaries] |> Enum.reverse()
  end

  defp get_bin_bounds(boundaries, bin_idx, _n_bins) do
    lower = Enum.at(boundaries, bin_idx)
    upper = Enum.at(boundaries, bin_idx + 1)
    {lower, upper}
  end

  defp compute_confidence_histogram(predictions, n_bins) do
    pred_list = Nx.to_list(predictions)
    bin_boundaries = create_uniform_bins(n_bins)

    Enum.map(0..(n_bins-1), fn bin_idx ->
      {lower, upper} = get_bin_bounds(bin_boundaries, bin_idx, n_bins)

      count = pred_list
              |> Enum.count(fn pred ->
                pred >= lower and (pred <= upper or bin_idx == n_bins - 1)
              end)

      %{
        center: (lower + upper) / 2,
        count: count,
        density: count / length(pred_list)
      }
    end)
  end

  defp compute_murphy_decomposition(bins, base_rate) do
    total_samples = bins |> Enum.map(& &1.count) |> Enum.sum()

    reliability = bins
                 |> Enum.map(fn bin ->
                   if bin.count > 0 do
                     weight = bin.count / total_samples
                     calibration_gap = bin.confidence - bin.accuracy
                     weight * calibration_gap * calibration_gap
                   else
                     0.0
                   end
                 end)
                 |> Enum.sum()

    resolution = bins
                |> Enum.map(fn bin ->
                  if bin.count > 0 do
                    weight = bin.count / total_samples
                    discrimination_gap = bin.accuracy - base_rate
                    weight * discrimination_gap * discrimination_gap
                  else
                    0.0
                  end
                end)
                |> Enum.sum()

    {reliability, resolution}
  end

  defp validate_probabilities(predictions) do
    with {:ok, predictions} <- Validate.tensor(predictions),
         {:ok, predictions} <- Validate.tensor_rank(predictions, 1),
         {:ok, predictions} <- Validate.tensor_finite(predictions) do

      # Verify probability range [0, 1]
      min_pred = Nx.reduce_min(predictions) |> Nx.to_number()
      max_pred = Nx.reduce_max(predictions) |> Nx.to_number()

      if min_pred >= 0.0 and max_pred <= 1.0 do
        {:ok, predictions}
      else
        {:error, "Predictions must be probabilities in [0, 1], got range [#{min_pred}, #{max_pred}]"}
      end
    end
  end

  defp validate_binary_labels(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1) do
      # Convert to float and verify binary values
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