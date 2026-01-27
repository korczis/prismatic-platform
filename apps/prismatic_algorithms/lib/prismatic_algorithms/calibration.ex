defmodule PrismaticAlgorithms.Calibration do
  @moduledoc """
  Model calibration algorithms for probability adjustment.

  Provides methods to calibrate probabilistic predictions to better reflect true likelihood.
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Platt scaling calibration using logistic regression.

  Fits a sigmoid function: p_calibrated = 1 / (1 + exp(A * score + B))

  ## Parameters

  - `scores` - Raw model scores/logits [n_samples]
  - `labels` - Binary labels (0 or 1) [n_samples]
  - `opts` - Options:
    - `:max_iterations` - Maximum optimization iterations (default: 100)
    - `:tolerance` - Convergence tolerance (default: 1e-6)
    - `:regularization` - L2 regularization strength (default: 1e-6)

  ## Returns

  `{:ok, %{a: a, b: b, calibrated_probs: probs}}` where `a` and `b` are sigmoid parameters

  """
  @spec platt_scaling(Nx.t(), Nx.t(), keyword()) ::
          {:ok, %{a: number(), b: number(), calibrated_probs: Nx.t()}} | {:error, String.t()}
  def platt_scaling(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        max_iter = Keyword.get(opts, :max_iterations, 100)
        tolerance = Keyword.get(opts, :tolerance, 1.0e-6)
        regularization = Keyword.get(opts, :regularization, 1.0e-6)

        try do
          # Use Newton-Raphson optimization for Platt scaling
          {a, b} = fit_platt_parameters(scores, labels, max_iter, tolerance, regularization)

          # Compute calibrated probabilities
          calibrated_probs = apply_platt_scaling(scores, a, b)

          {:ok, %{a: a, b: b, calibrated_probs: calibrated_probs}}
        rescue
          e -> {:error, "Platt scaling failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc """
  Apply pre-fitted Platt scaling parameters to new scores.

  ## Parameters

  - `scores` - New scores to calibrate
  - `a` - Platt scaling parameter A
  - `b` - Platt scaling parameter B

  """
  @spec apply_platt_scaling(Nx.t(), number(), number()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_platt_scaling(scores, a, b) do
    with {:ok, scores} <- validate_scores(scores) do
      try do
        # p = 1 / (1 + exp(a * score + b))
        logits = Nx.add(Nx.multiply(scores, a), b)
        probabilities = Nx.sigmoid(Nx.negate(logits))
        {:ok, probabilities}
      rescue
        e -> {:error, "Platt scaling application failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Isotonic regression calibration using Pool Adjacent Violators Algorithm.

  Finds a non-decreasing function that best fits the data in least squares sense.

  ## Parameters

  - `scores` - Model scores [n_samples]
  - `labels` - Binary labels (0 or 1) [n_samples]
  - `opts` - Options:
    - `:increasing` - Whether function should be increasing (default: true)

  ## Returns

  `{:ok, %{thresholds: thresholds, values: values, calibrated_probs: probs}}`

  """
  @spec isotonic_regression(Nx.t(), Nx.t(), keyword()) ::
          {:ok, %{thresholds: Nx.t(), values: Nx.t(), calibrated_probs: Nx.t()}} | {:error, String.t()}
  def isotonic_regression(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        increasing = Keyword.get(opts, :increasing, true)

        try do
          # Convert to lists for PAV algorithm
          scores_list = Nx.to_list(scores)
          labels_list = Nx.to_list(labels)

          # Sort by scores
          sorted_pairs = Enum.zip(scores_list, labels_list)
                        |> Enum.sort_by(&elem(&1, 0))

          {sorted_scores, sorted_labels} = Enum.unzip(sorted_pairs)

          # Apply Pool Adjacent Violators algorithm
          {thresholds, values} = pool_adjacent_violators(sorted_scores, sorted_labels, increasing)

          # Convert back to tensors
          thresholds_tensor = Nx.tensor(thresholds)
          values_tensor = Nx.tensor(values)

          # Apply isotonic mapping to get calibrated probabilities
          calibrated_probs = apply_isotonic_mapping(scores, thresholds_tensor, values_tensor)

          {:ok, %{
            thresholds: thresholds_tensor,
            values: values_tensor,
            calibrated_probs: calibrated_probs
          }}
        rescue
          e -> {:error, "Isotonic regression failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc """
  Apply pre-fitted isotonic regression mapping to new scores.

  ## Parameters

  - `scores` - New scores to calibrate
  - `thresholds` - Isotonic regression thresholds
  - `values` - Isotonic regression values

  """
  @spec apply_isotonic_mapping(Nx.t(), Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_isotonic_mapping(scores, thresholds, values) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, thresholds} <- Validate.tensor(thresholds),
         {:ok, values} <- Validate.tensor(values) do
      try do
        # Use searchsorted-like functionality to map scores
        calibrated = interpolate_isotonic(scores, thresholds, values)
        {:ok, calibrated}
      rescue
        e -> {:error, "Isotonic mapping application failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Expected Calibration Error (ECE) metric.

  Measures the difference between predicted probabilities and actual outcomes across bins.

  ## Parameters

  - `y_true` - True binary labels [n_samples]
  - `y_prob` - Predicted probabilities [n_samples]
  - `n_bins` - Number of bins for calibration evaluation (default: 10)

  ## Returns

  `{:ok, %{ece: ece_value, bin_boundaries: boundaries, bin_accuracies: accuracies, bin_confidences: confidences}}`

  """
  @spec expected_calibration_error(Nx.t(), Nx.t(), pos_integer()) ::
          {:ok, %{ece: number(), bin_boundaries: Nx.t(), bin_accuracies: Nx.t(), bin_confidences: Nx.t()}}
          | {:error, String.t()}
  def expected_calibration_error(y_true, y_prob, n_bins \\ 10) do
    with {:ok, y_true} <- validate_binary_labels(y_true),
         {:ok, y_prob} <- validate_probabilities(y_prob),
         {:ok, n_bins} <- Validate.positive_integer(n_bins) do
      if Nx.axis_size(y_true, 0) == Nx.axis_size(y_prob, 0) do
        try do
          n_samples = Nx.axis_size(y_true, 0)

          # Create bin boundaries
          bin_boundaries = Nx.linspace(0.0, 1.0, n_bins + 1)

          # Compute ECE
          {ece, accuracies, confidences} = compute_ece_bins(
            Nx.to_list(y_true),
            Nx.to_list(y_prob),
            Nx.to_list(bin_boundaries),
            n_samples
          )

          {:ok, %{
            ece: ece,
            bin_boundaries: bin_boundaries,
            bin_accuracies: Nx.tensor(accuracies),
            bin_confidences: Nx.tensor(confidences)
          }}
        rescue
          e -> {:error, "ECE computation failed: #{Exception.message(e)}"}
        end
      else
        {:error, "y_true and y_prob must have same length"}
      end
    end
  end

  # Private helper functions

  defp validate_scores(scores) do
    with {:ok, scores} <- Validate.tensor(scores),
         {:ok, scores} <- Validate.tensor_rank(scores, 1),
         {:ok, scores} <- Validate.tensor_finite(scores) do
      {:ok, scores}
    end
  end

  defp validate_binary_labels(labels) do
    with {:ok, labels} <- Validate.tensor(labels),
         {:ok, labels} <- Validate.tensor_rank(labels, 1),
         {:ok, labels} <- Validate.tensor_finite(labels),
         {:ok, labels} <- Validate.tensor_range(labels, 0, 1) do
      # Check if labels are actually binary (0 or 1)
      unique_values = labels |> Nx.to_list() |> Enum.uniq() |> Enum.sort()
      if Enum.all?(unique_values, &(&1 in [0, 1])) do
        {:ok, labels}
      else
        {:error, "Labels must be binary (0 or 1), got unique values: #{inspect(unique_values)}"}
      end
    end
  end

  defp validate_probabilities(probs) do
    with {:ok, probs} <- Validate.tensor(probs),
         {:ok, probs} <- Validate.tensor_rank(probs, 1),
         {:ok, probs} <- Validate.tensor_finite(probs),
         {:ok, probs} <- Validate.tensor_range(probs, 0.0, 1.0) do
      {:ok, probs}
    end
  end

  # Platt scaling optimization using Newton-Raphson
  defp fit_platt_parameters(scores, labels, max_iter, tolerance, reg) do
    scores_list = Nx.to_list(scores)
    labels_list = Nx.to_list(labels)

    # Initialize parameters
    initial_a = 1.0
    initial_b = 0.0

    # Newton-Raphson optimization
    newton_raphson_platt(scores_list, labels_list, initial_a, initial_b, max_iter, tolerance, reg)
  end

  defp newton_raphson_platt(scores, labels, a, b, max_iter, tolerance, reg) do
    Enum.reduce_while(1..max_iter, {a, b}, fn _iter, params ->
      # Compute gradient and Hessian
      {grad_a, grad_b, hess_aa, hess_ab, hess_bb} =
        compute_platt_derivatives(scores, labels, elem(params, 0), elem(params, 1), reg)

      grads = %{a: grad_a, b: grad_b}
      hessians = %{aa: hess_aa, ab: hess_ab, bb: hess_bb}

      # Newton step
      newton_step_result(params, grads, hessians, tolerance)
    end)
  end

  defp newton_step_result(params, grads, hessians, tolerance) do
    det = hessians.aa * hessians.bb - hessians.ab * hessians.ab

    if abs(det) < 1.0e-12 do
      {:halt, params}
    else
      newton_update(params, grads, hessians, det, tolerance)
    end
  end

  defp newton_update({curr_a, curr_b}, grads, hessians, det, tolerance) do
    delta_a = -(hessians.bb * grads.a - hessians.ab * grads.b) / det
    delta_b = -(hessians.aa * grads.b - hessians.ab * grads.a) / det

    new_a = curr_a + delta_a
    new_b = curr_b + delta_b

    converged = abs(delta_a) < tolerance and abs(delta_b) < tolerance

    if converged, do: {:halt, {new_a, new_b}}, else: {:cont, {new_a, new_b}}
  end

  defp compute_platt_derivatives(scores, labels, a, b, reg) do
    Enum.reduce(Enum.zip(scores, labels), {0.0, 0.0, 0.0, 0.0, 0.0},
      fn {score, label}, {ga, gb, haa, hab, hbb} ->
        z = a * score + b
        p = 1.0 / (1.0 + :math.exp(z))

        # Gradient
        grad_a_i = (p - label) * score
        grad_b_i = p - label

        # Hessian
        pp = p * (1.0 - p)
        hess_aa_i = pp * score * score
        hess_ab_i = pp * score
        hess_bb_i = pp

        {
          ga + grad_a_i,
          gb + grad_b_i,
          haa + hess_aa_i,
          hab + hess_ab_i,
          hbb + hess_bb_i
        }
      end)
    |> then(fn {ga, gb, haa, hab, hbb} ->
      # Add L2 regularization
      {ga + reg * a, gb + reg * b, haa + reg, hab, hbb + reg}
    end)
  end

  # Pool Adjacent Violators Algorithm
  defp pool_adjacent_violators(scores, labels, increasing) do
    # Convert to weighted pairs (score, label_sum, weight)
    weighted_data = Enum.zip(scores, labels)
                   |> Enum.map(fn {score, label} -> {score, label, 1} end)

    # Apply PAV algorithm
    pooled = if increasing do
      pav_increasing(weighted_data)
    else
      pav_decreasing(weighted_data)
    end

    # Extract thresholds and values
    {thresholds, values} = Enum.unzip(pooled)
    |> then(fn {scores_vals, label_sums_weights} ->
      values = Enum.map(label_sums_weights, fn {label_sum, weight} ->
        label_sum / weight
      end)
      {scores_vals, values}
    end)

    {thresholds, values}
  end

  defp pav_increasing(data) do
    data
    |> Enum.reduce([], fn {score, label, weight}, acc ->
      pav_add_point(acc, score, label, weight)
    end)
    |> Enum.reverse()
  end

  defp pav_add_point([], score, label, weight) do
    [{score, {label, weight}}]
  end

  defp pav_add_point([{prev_score, {prev_sum, prev_weight}} | rest] = acc, score, label, weight) do
    new_value = label / weight
    prev_value = prev_sum / prev_weight

    if new_value >= prev_value do
      [{score, {label, weight}} | acc]
    else
      # Pool with previous
      merged_sum = prev_sum + label
      merged_weight = prev_weight + weight
      # Use max score for threshold
      merged_score = max(prev_score, score)

      pav_increasing_merge([{merged_score, {merged_sum, merged_weight}} | rest])
    end
  end

  defp pav_increasing_merge([]), do: []
  defp pav_increasing_merge([single]), do: [single]
  defp pav_increasing_merge([{score1, {sum1, w1}}, {score2, {sum2, w2}} | rest]) do
    val1 = sum1 / w1
    val2 = sum2 / w2

    if val1 >= val2 do
      [{score1, {sum1, w1}}, {score2, {sum2, w2}} | rest]
    else
      # Pool and recurse
      merged_sum = sum1 + sum2
      merged_weight = w1 + w2
      merged_score = max(score1, score2)
      pav_increasing_merge([{merged_score, {merged_sum, merged_weight}} | rest])
    end
  end

  defp pav_decreasing(data) do
    # For decreasing, negate labels, apply increasing, then negate back
    negated_data = Enum.map(data, fn {score, label, weight} -> {score, -label, weight} end)
    pav_increasing(negated_data)
    |> Enum.map(fn {score, {sum, weight}} -> {score, {-sum, weight}} end)
  end

  defp interpolate_isotonic(scores, thresholds, values) do
    scores_list = Nx.to_list(scores)
    thresholds_list = Nx.to_list(thresholds)
    values_list = Nx.to_list(values)

    interpolated = Enum.map(scores_list, fn score ->
      interpolate_single_score(score, thresholds_list, values_list)
    end)

    Nx.tensor(interpolated)
  end

  defp interpolate_single_score(score, thresholds, values) do
    # Find the appropriate bin using binary search-like approach
    case find_bin_index(score, thresholds) do
      0 -> hd(values)
      idx when idx >= length(values) -> List.last(values)
      idx ->
        # Linear interpolation between adjacent points
        x0 = Enum.at(thresholds, idx - 1)
        x1 = Enum.at(thresholds, idx)
        y0 = Enum.at(values, idx - 1)
        y1 = Enum.at(values, idx)

        if x1 == x0 do
          y1
        else
          y0 + (y1 - y0) * (score - x0) / (x1 - x0)
        end
    end
  end

  defp find_bin_index(score, thresholds) do
    thresholds
    |> Enum.with_index()
    |> Enum.find_value(length(thresholds), fn {threshold, idx} ->
      if score <= threshold, do: idx
    end)
  end

  # ECE computation
  defp compute_ece_bins(y_true, y_prob, bin_boundaries, n_samples) do
    bins = create_calibration_bins(y_true, y_prob, bin_boundaries)

    {total_ece, accuracies, confidences} =
      Enum.reduce(bins, {0.0, [], []}, fn bin, {ece_acc, acc_list, conf_list} ->
        case bin do
          [] ->
            {ece_acc, [0.0 | acc_list], [0.0 | conf_list]}
          bin_data ->
            {true_labels, probs} = Enum.unzip(bin_data)
            bin_size = length(bin_data)

            accuracy = Enum.sum(true_labels) / bin_size
            confidence = Enum.sum(probs) / bin_size
            weight = bin_size / n_samples

            bin_ece = weight * abs(accuracy - confidence)

            {ece_acc + bin_ece, [accuracy | acc_list], [confidence | conf_list]}
        end
      end)

    {total_ece, Enum.reverse(accuracies), Enum.reverse(confidences)}
  end

  defp create_calibration_bins(y_true, y_prob, bin_boundaries) do
    # Create n_bins empty lists
    n_bins = length(bin_boundaries) - 1
    empty_bins = for _ <- 1..n_bins, do: []

    # Assign each sample to a bin
    Enum.zip(y_true, y_prob)
    |> Enum.reduce(empty_bins, fn {label, prob}, bins ->
      bin_idx = find_probability_bin(prob, bin_boundaries, n_bins)
      List.update_at(bins, bin_idx, fn bin -> [{label, prob} | bin] end)
    end)
  end

  defp find_probability_bin(prob, bin_boundaries, n_bins) do
    # Find which bin this probability belongs to
    last_bin = n_bins - 1

    bin_idx = Enum.reduce_while(0..last_bin, last_bin, fn idx, _acc ->
      left_boundary = Enum.at(bin_boundaries, idx)
      right_boundary = Enum.at(bin_boundaries, idx + 1)

      if prob >= left_boundary and (prob < right_boundary or idx == last_bin) do
        {:halt, idx}
      else
        {:cont, idx}
      end
    end)

    max(0, min(bin_idx, last_bin))
  end
end
