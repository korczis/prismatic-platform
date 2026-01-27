defmodule PrismaticAlgorithms.Calibration.Platt do
  @moduledoc """
  Platt scaling for probability calibration using logistic regression.

  Implements the Platt scaling method that fits a sigmoid function to map
  raw scores to well-calibrated probabilities.
  """

  alias PrismaticAlgorithms.Core.Validate

  defstruct [:a, :b, :convergence_info]

  @type t :: %__MODULE__{
          a: number(),
          b: number(),
          convergence_info: map()
        }

  @doc """
  Fit Platt scaling parameters using maximum likelihood estimation.

  Uses Newton-Raphson optimization for robust convergence.

  ## Parameters

  - `scores` - Raw model scores/logits [n_samples]
  - `labels` - Binary labels (0 or 1) [n_samples]
  - `opts` - Optimization options

  ## Options

  - `:max_iterations` - Maximum iterations (default: 100)
  - `:tolerance` - Convergence tolerance (default: 1e-6)
  - `:regularization` - L2 regularization (default: 1e-6)
  - `:learning_rate` - Adaptive learning rate (default: 1.0)

  """
  @spec fit(Nx.t(), Nx.t(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def fit(scores, labels, opts \\ []) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      if Nx.axis_size(scores, 0) == Nx.axis_size(labels, 0) do
        try do
          result = fit_parameters(scores, labels, opts)
          {:ok, result}
        rescue
          e -> {:error, "Platt scaling fit failed: #{Exception.message(e)}"}
        end
      else
        {:error, "Scores and labels must have same length"}
      end
    end
  end

  @doc """
  Apply fitted Platt scaling to new scores.

  ## Parameters

  - `model` - Fitted Platt scaling model
  - `scores` - New scores to calibrate

  ## Returns

  Calibrated probabilities using sigmoid: p = 1 / (1 + exp(a * score + b))

  """
  @spec predict(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def predict(%__MODULE__{a: a, b: b}, scores) do
    with {:ok, scores} <- validate_scores(scores) do
      try do
        calibrated_probs = apply_sigmoid_transform(scores, a, b)
        {:ok, calibrated_probs}
      rescue
        e -> {:error, "Platt scaling prediction failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute log-likelihood of the fitted model on given data.

  Useful for model evaluation and comparison.

  """
  @spec log_likelihood(t(), Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def log_likelihood(%__MODULE__{a: a, b: b}, scores, labels) do
    with {:ok, scores} <- validate_scores(scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      try do
        scores_list = Nx.to_list(scores)
        labels_list = Nx.to_list(labels)

        ll = Enum.zip(scores_list, labels_list)
             |> Enum.map(fn {score, label} ->
               z = a * score + b
               log_p = if label == 1 do
                 -log_one_plus_exp(z)  # log(sigmoid(-z))
               else
                 -z - log_one_plus_exp(-z)  # log(1 - sigmoid(-z))
               end
               log_p
             end)
             |> Enum.sum()

        {:ok, ll}
      rescue
        e -> {:error, "Log-likelihood computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Compute Brier score for calibrated predictions.

  Brier score = mean((p - y)^2) where p is predicted probability and y is true label.

  """
  @spec brier_score(t(), Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def brier_score(%__MODULE__{} = model, scores, labels) do
    with {:ok, probs} <- predict(model, scores),
         {:ok, labels} <- validate_binary_labels(labels) do
      try do
        diff = Nx.subtract(probs, labels)
        brier = diff |> Nx.pow(2) |> Nx.mean() |> Nx.to_number()
        {:ok, brier}
      rescue
        e -> {:error, "Brier score computation failed: #{Exception.message(e)}"}
      end
    end
  end

  # Private implementation functions

  defp fit_parameters(scores, labels, opts) do
    max_iter = Keyword.get(opts, :max_iterations, 100)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-6)
    regularization = Keyword.get(opts, :regularization, 1.0e-6)
    learning_rate = Keyword.get(opts, :learning_rate, 1.0)

    scores_list = Nx.to_list(scores)
    labels_list = Nx.to_list(labels)

    # Check for degenerate cases where optimization would diverge
    pos_rate = Enum.sum(labels_list) / length(labels_list)

    if pos_rate >= 1.0 - 1.0e-10 or pos_rate <= 1.0e-10 do
      # Degenerate case: all same labels, skip optimization
      {initial_a, initial_b} = initialize_parameters(scores_list, labels_list)

      convergence_info = %{
        converged: true,
        iterations: 0,
        final_delta: 0.0,
        history: [],
        note: "Degenerate case: all labels are the same"
      }

      %__MODULE__{
        a: initial_a,
        b: initial_b,
        convergence_info: convergence_info
      }
    else
      # Normal case: run optimization
      {initial_a, initial_b} = initialize_parameters(scores_list, labels_list)

      {final_a, final_b, convergence_info} =
        optimize_parameters(
          scores_list,
          labels_list,
          initial_a,
          initial_b,
          max_iter,
          tolerance,
          regularization,
          learning_rate
        )

      %__MODULE__{
        a: final_a,
        b: final_b,
        convergence_info: convergence_info
      }
    end
  end

  defp initialize_parameters(scores, labels) do
    # Use logistic regression-style initialization
    mean_score = Enum.sum(scores) / length(scores)
    pos_rate = Enum.sum(labels) / length(labels)

    # Handle degenerate cases
    # predict uses: sigmoid(-(a*score + b))
    # For high probs (>0.5): need a*score + b < 0
    # For low probs (<0.5): need a*score + b > 0
    cond do
      pos_rate >= 1.0 - 1.0e-10 ->
        # All positive labels: output high probabilities
        # a*score + b should be negative for positive scores
        {-0.1, -5.0}

      pos_rate <= 1.0e-10 ->
        # All negative labels: output low probabilities
        # a*score + b should be positive for positive scores
        {0.1, 5.0}

      true ->
        # Normal case: Initialize b to achieve the right base rate
        initial_b = :math.log(pos_rate / (1 - pos_rate))
        # Initialize a based on score spread
        score_std = compute_std(scores, mean_score)
        initial_a = if score_std > 1.0e-6, do: -1.0 / score_std, else: -1.0
        {initial_a, initial_b}
    end
  end

  defp compute_std(values, mean) do
    if length(values) <= 1 do
      0.0
    else
      variance =
        values
        |> Enum.map(fn x -> (x - mean) * (x - mean) end)
        |> Enum.sum()
        |> Kernel./(length(values) - 1)

      :math.sqrt(variance)
    end
  end

  defp optimize_parameters(scores, labels, init_a, init_b, max_iter, tolerance, reg, lr) do
    Enum.reduce_while(1..max_iter, {init_a, init_b, []}, fn iter, {a, b, history} ->
      # Compute gradients and Hessian
      {grad_a, grad_b, hess_aa, hess_ab, hess_bb} = compute_derivatives(scores, labels, a, b, reg)

      # Newton-Raphson step with learning rate
      {step_a, step_b} = compute_newton_step(grad_a, grad_b, hess_aa, hess_ab, hess_bb)

      new_a = a - lr * step_a
      new_b = b - lr * step_b

      # Check convergence
      delta_a = abs(new_a - a)
      delta_b = abs(new_b - b)
      max_delta = max(delta_a, delta_b)

      convergence_step = %{
        iteration: iter,
        a: new_a,
        b: new_b,
        delta: max_delta,
        gradient_norm: :math.sqrt(grad_a * grad_a + grad_b * grad_b)
      }

      new_history = [convergence_step | history]

      if max_delta < tolerance do
        convergence_info = %{
          converged: true,
          iterations: iter,
          final_delta: max_delta,
          history: Enum.reverse(new_history)
        }
        {:halt, {new_a, new_b, convergence_info}}
      else
        {:cont, {new_a, new_b, new_history}}
      end
    end)
    |> case do
      {final_a, final_b, history} ->
        convergence_info = %{
          converged: false,
          iterations: max_iter,
          final_delta: nil,
          history: Enum.reverse(history)
        }
        {final_a, final_b, convergence_info}
    end
  end

  defp compute_derivatives(scores, labels, a, b, reg) do
    {ga, gb, haa, hab, hbb} =
      Enum.zip(scores, labels)
      |> Enum.reduce({0.0, 0.0, 0.0, 0.0, 0.0}, fn {score, label}, {ga, gb, haa, hab, hbb} ->
        z = a * score + b
        p = sigmoid(-z)  # Probability of class 1

        # Gradient components
        error = p - label
        grad_a_i = error * score
        grad_b_i = error

        # Hessian components
        p_var = p * (1.0 - p)  # Variance of Bernoulli
        hess_aa_i = p_var * score * score
        hess_ab_i = p_var * score
        hess_bb_i = p_var

        {
          ga + grad_a_i,
          gb + grad_b_i,
          haa + hess_aa_i,
          hab + hess_ab_i,
          hbb + hess_bb_i
        }
      end)

    # Add L2 regularization
    {
      ga + reg * a,
      gb + reg * b,
      haa + reg,
      hab,
      hbb + reg
    }
  end

  defp compute_newton_step(grad_a, grad_b, hess_aa, hess_ab, hess_bb) do
    # Solve: H * step = gradient where H is the Hessian
    det = hess_aa * hess_bb - hess_ab * hess_ab

    {step_a, step_b} =
      if abs(det) < 1.0e-12 do
        # Fallback to gradient descent if Hessian is singular
        {grad_a, grad_b}
      else
        # Newton step: step = H^(-1) * gradient
        inv_det = 1.0 / det
        {inv_det * (hess_bb * grad_a - hess_ab * grad_b),
         inv_det * (hess_aa * grad_b - hess_ab * grad_a)}
      end

    # Limit step size to prevent divergence
    max_step = 10.0
    step_norm = :math.sqrt(step_a * step_a + step_b * step_b)

    if step_norm > max_step do
      scale = max_step / step_norm
      {step_a * scale, step_b * scale}
    else
      {step_a, step_b}
    end
  end

  defp apply_sigmoid_transform(scores, a, b) do
    # p = 1 / (1 + exp(a * score + b)) = sigmoid(-(a * score + b))
    # Ensure scalars are converted to tensors for Nx operations
    a_tensor = Nx.tensor(a, type: Nx.type(scores))
    b_tensor = Nx.tensor(b, type: Nx.type(scores))
    logits = Nx.add(Nx.multiply(scores, a_tensor), b_tensor)

    # Clamp logits to prevent overflow in exp
    clamped_logits = Nx.clip(logits, -500.0, 500.0)
    Nx.sigmoid(Nx.negate(clamped_logits))
  end

  defp sigmoid(x) do
    # Numerically stable sigmoid with clamping to prevent overflow
    clamped_x = clamp(x, -500.0, 500.0)

    if clamped_x >= 0 do
      exp_neg_x = :math.exp(-clamped_x)
      1.0 / (1.0 + exp_neg_x)
    else
      exp_x = :math.exp(clamped_x)
      exp_x / (1.0 + exp_x)
    end
  end

  defp clamp(value, min_val, max_val) do
    value |> max(min_val) |> min(max_val)
  end

  defp log_one_plus_exp(x) do
    # Numerically stable computation of log(1 + exp(x))
    if x > 30 do
      x  # For large x, log(1 + exp(x)) ≈ x
    else
      :math.log(1.0 + :math.exp(x))
    end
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
        {:error, "Labels must be binary (0 or 1), got: #{inspect(unique_values)}, range check failed"}
      end
    end
  end
end
