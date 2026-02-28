defmodule AppAiInterpretability.LIME do
  @moduledoc """
  Simplified LIME (Local Interpretable Model-agnostic Explanations)
  explanation generation.

  Creates local explanations by computing per-feature coefficients
  that approximate how each feature contributes to the model output.
  When a `model_fn` is provided, perturbation-based analysis is used.
  Otherwise, coefficients are approximated from feature values.

  ## Usage

      subject = %{
        features: %{"age" => 35, "income" => 50000},
        output: 0.8
      }
      {:ok, result} = AppAiInterpretability.LIME.explain(subject)
      # => {:ok, %{coefficients: %{"age" => ..., "income" => ...}, intercept: ..., r_squared: ...}}

  """

  @default_num_perturbations 100

  @doc """
  Generates a local explanation for a model output.

  The `subject` must be a map with `:features` (map of name => numeric value)
  and `:output` (number). Optionally includes `:model_fn` (a function from
  feature map to number) for perturbation-based analysis.

  ## Options

    - `:num_perturbations` - Number of perturbations for model_fn analysis (default: 100)

  ## Examples

      iex> subject = %{features: %{"a" => 10.0, "b" => 5.0}, output: 0.8}
      iex> {:ok, result} = AppAiInterpretability.LIME.explain(subject)
      iex> is_map(result.coefficients)
      true
      iex> is_float(result.intercept)
      true

  """
  @spec explain(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def explain(subject, opts \\ [])

  def explain(%{features: features, output: output} = subject, opts)
      when is_map(features) and is_number(output) do
    model_fn = Map.get(subject, :model_fn)

    if is_function(model_fn, 1) do
      explain_with_model(features, output, model_fn, opts)
    else
      explain_without_model(features, output, opts)
    end
  end

  def explain(_, _opts), do: {:error, :invalid_subject}

  @spec explain_with_model(map(), number(), (map() -> number()), keyword()) :: {:ok, map()}
  defp explain_with_model(features, output, model_fn, opts) do
    num_perturbations = Keyword.get(opts, :num_perturbations, @default_num_perturbations)

    # Generate perturbations and measure output changes
    coefficients =
      Enum.reduce(features, %{}, fn {name, value}, acc ->
        perturbation_outputs =
          Enum.map(1..num_perturbations, fn i ->
            # Create perturbed input by scaling the feature
            scale = 1.0 + (i - num_perturbations / 2) / num_perturbations
            perturbed = Map.put(features, name, value * scale)

            try do
              model_fn.(perturbed)
            rescue
              _ -> output
            end
          end)

        avg_perturbed = Enum.sum(perturbation_outputs) / num_perturbations
        sensitivity = if value != 0, do: (avg_perturbed - output) / value, else: 0.0
        Map.put(acc, name, Float.round(sensitivity, 6))
      end)

    intercept = compute_intercept(features, coefficients, output)
    r_squared = compute_r_squared(features, coefficients, intercept, output)

    {:ok,
     %{
       coefficients: coefficients,
       intercept: Float.round(intercept, 6),
       r_squared: Float.round(r_squared, 4)
     }}
  end

  @spec explain_without_model(map(), number(), keyword()) :: {:ok, map()}
  defp explain_without_model(features, output, _opts) do
    if map_size(features) == 0 do
      {:ok, %{coefficients: %{}, intercept: output + 0.0, r_squared: 1.0}}
    else
      # Approximate coefficients using normalized feature contribution
      total_abs = Enum.reduce(features, 0.0, fn {_k, v}, acc -> acc + abs(v + 0.0) end)

      coefficients =
        if total_abs > 0.0 do
          Enum.reduce(features, %{}, fn {name, value}, acc ->
            proportion = abs(value + 0.0) / total_abs
            coefficient = proportion * output / max(abs(value + 0.0), 1.0e-10)
            Map.put(acc, name, Float.round(coefficient, 6))
          end)
        else
          # All features zero - equal coefficients
          equal_coeff = if map_size(features) > 0, do: output / map_size(features), else: 0.0

          Enum.reduce(features, %{}, fn {name, _v}, acc ->
            Map.put(acc, name, Float.round(equal_coeff, 6))
          end)
        end

      intercept = compute_intercept(features, coefficients, output)
      r_squared = compute_r_squared(features, coefficients, intercept, output)

      {:ok,
       %{
         coefficients: coefficients,
         intercept: Float.round(intercept, 6),
         r_squared: Float.round(r_squared, 4)
       }}
    end
  end

  @spec compute_intercept(map(), map(), number()) :: float()
  defp compute_intercept(features, coefficients, output) do
    predicted_from_features =
      Enum.reduce(features, 0.0, fn {name, value}, acc ->
        coeff = Map.get(coefficients, name, 0.0)
        acc + coeff * (value + 0.0)
      end)

    output - predicted_from_features + 0.0
  end

  @spec compute_r_squared(map(), map(), float(), number()) :: float()
  defp compute_r_squared(features, coefficients, intercept, output) do
    # For a single point, R-squared is computed as fit quality
    predicted =
      intercept +
        Enum.reduce(features, 0.0, fn {name, value}, acc ->
          coeff = Map.get(coefficients, name, 0.0)
          acc + coeff * (value + 0.0)
        end)

    residual = abs(predicted - output)

    if residual < 1.0e-6 do
      1.0
    else
      max(0.0, 1.0 - residual / max(abs(output + 0.0), 1.0e-10))
    end
  end
end
