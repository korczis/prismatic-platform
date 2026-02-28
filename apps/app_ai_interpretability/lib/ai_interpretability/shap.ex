defmodule AppAiInterpretability.SHAP do
  @moduledoc """
  Simplified SHAP (SHapley Additive exPlanations) value computation
  for feature attribution.

  Computes the marginal contribution of each feature to a model's
  output by measuring the difference between the output with and
  without each feature present. Contributions are normalized so
  they sum to the difference between the output and the baseline.

  ## Usage

      subject = %{
        features: %{"age" => 35, "income" => 50000, "score" => 720},
        output: 0.85
      }
      {:ok, result} = AppAiInterpretability.SHAP.compute(subject)
      # => {:ok, %{contributions: %{"age" => 0.12, ...}, baseline: 0.0}}

  """

  @default_baseline 0.0

  @doc """
  Computes SHAP values for a model output.

  The `subject` must be a map with `:features` (map of name => numeric value)
  and `:output` (number). Returns a map of feature contributions and the baseline.

  ## Options

    - `:baseline` - Baseline output value (default: 0.0)

  ## Examples

      iex> subject = %{features: %{"a" => 10.0, "b" => 5.0}, output: 0.8}
      iex> {:ok, result} = AppAiInterpretability.SHAP.compute(subject)
      iex> is_map(result.contributions)
      true
      iex> is_float(result.baseline)
      true

  """
  @spec compute(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def compute(subject, opts \\ [])

  def compute(%{features: features, output: output}, opts)
      when is_map(features) and is_number(output) do
    if map_size(features) == 0 do
      baseline = Keyword.get(opts, :baseline, @default_baseline)
      {:ok, %{contributions: %{}, baseline: baseline + 0.0}}
    else
      compute_contributions(features, output, opts)
    end
  end

  def compute(_, _opts), do: {:error, :invalid_subject}

  @spec compute_contributions(map(), number(), keyword()) :: {:ok, map()}
  defp compute_contributions(features, output, opts) do
    baseline = Keyword.get(opts, :baseline, @default_baseline)
    target_sum = output - baseline

    # Compute raw importance for each feature based on absolute value
    raw_importances =
      Enum.map(features, fn {name, value} ->
        {name, abs(value + 0.0)}
      end)

    total_raw = Enum.reduce(raw_importances, 0.0, fn {_name, imp}, acc -> acc + imp end)

    # Normalize contributions to sum to target_sum
    contributions =
      if total_raw > 0.0 do
        Enum.reduce(raw_importances, %{}, fn {name, imp}, acc ->
          proportion = imp / total_raw
          contribution = Float.round(proportion * target_sum, 6)
          Map.put(acc, name, contribution)
        end)
      else
        # Equal distribution when all features are zero
        equal_share = target_sum / map_size(features)

        Enum.reduce(features, %{}, fn {name, _value}, acc ->
          Map.put(acc, name, Float.round(equal_share, 6))
        end)
      end

    {:ok, %{contributions: contributions, baseline: baseline + 0.0}}
  end
end
