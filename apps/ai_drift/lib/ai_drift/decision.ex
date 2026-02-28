defmodule AiDrift.Decision do
  @moduledoc """
  Result struct from the 5-layer calibrated drift detection pipeline.

  Every Decision is fully attributable: it carries the probability,
  threshold, ensemble scores, uncertainty metrics, and artifact stamp
  needed to forensically trace how and why the decision was made.
  """

  @enforce_keys [:detected, :probability, :threshold, :policy_version]
  defstruct [
    :detected,
    :probability,
    :threshold,
    :policy_version,
    :ensemble,
    :calibration,
    :uncertainty,
    :monitoring,
    :artifact,
    :gates_passed
  ]

  @type t :: %__MODULE__{
          detected: boolean(),
          probability: float(),
          threshold: float(),
          policy_version: String.t(),
          ensemble: AiDrift.Types.ensemble_result() | nil,
          calibration: AiDrift.Types.calibrated_result() | nil,
          uncertainty: AiDrift.Types.uncertainty_result() | nil,
          monitoring: AiDrift.Types.monitor_result() | nil,
          artifact: AiDrift.Artifact.t() | nil,
          gates_passed: boolean() | nil
        }

  @doc """
  Create a Decision from pipeline layer outputs.

  The `detected` field is derived deterministically:
  `detected == (probability >= threshold)`.
  """
  @spec from_pipeline(map()) :: {:ok, t()} | {:error, String.t()}
  def from_pipeline(attrs) when is_map(attrs) do
    with {:ok, probability} <- require_float(attrs, :probability),
         {:ok, threshold} <- require_float(attrs, :threshold),
         {:ok, policy_version} <- require_string(attrs, :policy_version) do
      detected = probability >= threshold

      {:ok,
       %__MODULE__{
         detected: detected,
         probability: probability,
         threshold: threshold,
         policy_version: policy_version,
         ensemble: Map.get(attrs, :ensemble),
         calibration: Map.get(attrs, :calibration),
         uncertainty: Map.get(attrs, :uncertainty),
         monitoring: Map.get(attrs, :monitoring),
         artifact: Map.get(attrs, :artifact),
         gates_passed: Map.get(attrs, :gates_passed)
       }}
    end
  end

  @doc """
  Return a summary map suitable for JSON serialization.
  """
  @spec to_summary(t()) :: map()
  def to_summary(%__MODULE__{} = d) do
    %{
      detected: d.detected,
      probability: d.probability,
      threshold: d.threshold,
      policy_version: d.policy_version,
      gates_passed: d.gates_passed,
      margin: if(d.uncertainty, do: d.uncertainty.margin, else: nil),
      stability: if(d.uncertainty, do: d.uncertainty.stability, else: nil)
    }
  end

  @spec require_float(map(), atom()) :: {:ok, float()} | {:error, String.t()}
  defp require_float(attrs, key) do
    case Map.fetch(attrs, key) do
      {:ok, val} when is_number(val) -> {:ok, val / 1.0}
      {:ok, _} -> {:error, "#{key} must be a number"}
      :error -> {:error, "missing required field: #{key}"}
    end
  end

  @spec require_string(map(), atom()) :: {:ok, String.t()} | {:error, String.t()}
  defp require_string(attrs, key) do
    case Map.fetch(attrs, key) do
      {:ok, val} when is_binary(val) -> {:ok, val}
      {:ok, _} -> {:error, "#{key} must be a string"}
      :error -> {:error, "missing required field: #{key}"}
    end
  end
end
