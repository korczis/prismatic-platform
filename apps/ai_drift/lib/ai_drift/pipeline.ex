defmodule AiDrift.Pipeline do
  @moduledoc """
  5-layer calibrated drift detection pipeline.

  Composes the layers:

  ```
  L1: Detection   → raw ensemble magnitudes (KS, PSI) — no detection decision
  L2: Calibration → Platt/isotonic → P(drift) ∈ [0,1]
  L3: Uncertainty → bootstrap CI + threshold stability
  L4: Policy      → cost(FP)/cost(FN) → derived threshold
  L5: Monitoring  → rolling PSI on own calibration distribution
  ```

  This is the main entry point for drift detection. The pipeline is
  stateless: `(reference, observed, policy, calibration_params) → Decision`.
  """

  alias AiDrift.{
    Artifact,
    CalibrationMonitor,
    Calibrator,
    Decision,
    Ensemble,
    InvariantGates,
    Policy,
    Uncertainty
  }

  alias AiDrift.Calibrator.Params

  @doc """
  Execute the full 5-layer pipeline.

  ## Parameters

  - `reference` — Baseline distribution (list of numbers)
  - `observed` — Current distribution (list of numbers)
  - `policy` — `%Policy{}` with cost model and test selection
  - `calibration_params` — `%Params{}` from prior calibration training
  - `opts` — Options:
    - `:reference_probs` — Reference P(drift) distribution for L5 monitoring
    - `:skip_monitoring` — Skip L5 monitoring (default: false)
    - `:commit_sha` — Override git commit SHA for artifact

  ## Returns

  `{:ok, %Decision{}}` with full attribution, or `{:error, reason}`.
  """
  @spec run([number()], [number()], Policy.t(), Params.t(), keyword()) ::
          {:ok, Decision.t()} | {:error, String.t()}
  def run(reference, observed, %Policy{} = policy, %Params{} = cal_params, opts \\ []) do
    with {:ok, ensemble_result} <- layer1_detection(reference, observed, policy, opts),
         {:ok, calibrated} <- layer2_calibration(ensemble_result, cal_params),
         {:ok, uncertainty} <- layer3_uncertainty(calibrated, policy, ensemble_result, opts),
         {:ok, monitoring} <- layer5_monitoring(calibrated, opts),
         {:ok, artifact} <- Artifact.stamp(policy, opts),
         {:ok, decision} <-
           build_decision(calibrated, policy, ensemble_result, uncertainty, monitoring, artifact),
         {:ok, :all_passed} <- InvariantGates.check(decision) do
      {:ok, %{decision | gates_passed: true}}
    else
      {:error, reasons} when is_list(reasons) ->
        {:error, "invariant gate failures: #{Enum.join(reasons, "; ")}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Execute a lightweight pipeline (L1 + L2 + L4 only, no uncertainty or monitoring).

  Useful for high-throughput scenarios where full uncertainty quantification
  is not needed.
  """
  @spec run_fast([number()], [number()], Policy.t(), Params.t(), keyword()) ::
          {:ok, Decision.t()} | {:error, String.t()}
  def run_fast(reference, observed, %Policy{} = policy, %Params{} = cal_params, opts \\ []) do
    with {:ok, ensemble_result} <- layer1_detection(reference, observed, policy, opts),
         {:ok, calibrated} <- layer2_calibration(ensemble_result, cal_params),
         {:ok, artifact} <- Artifact.stamp(policy, opts),
         {:ok, decision} <-
           build_decision(calibrated, policy, ensemble_result, nil, nil, artifact),
         {:ok, :all_passed} <- InvariantGates.check(decision) do
      {:ok, %{decision | gates_passed: true}}
    else
      {:error, reasons} when is_list(reasons) ->
        {:error, "invariant gate failures: #{Enum.join(reasons, "; ")}"}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec layer1_detection([number()], [number()], Policy.t(), keyword()) ::
          {:ok, AiDrift.Types.ensemble_result()} | {:error, String.t()}
  defp layer1_detection(reference, observed, policy, _opts) do
    Ensemble.run(reference, observed, policy.tests)
  end

  @spec layer2_calibration(AiDrift.Types.ensemble_result(), Params.t()) ::
          {:ok, AiDrift.Types.calibrated_result()} | {:error, String.t()}
  defp layer2_calibration(ensemble_result, cal_params) do
    Calibrator.calibrate(ensemble_result.aggregate_magnitude, cal_params)
  end

  @spec layer3_uncertainty(AiDrift.Types.calibrated_result(), Policy.t(), AiDrift.Types.ensemble_result(), keyword()) ::
          {:ok, AiDrift.Types.uncertainty_result()} | {:error, String.t()}
  defp layer3_uncertainty(calibrated, policy, ensemble_result, opts) do
    raw_magnitudes = Enum.map(ensemble_result.scores, & &1.magnitude)

    uncertainty_opts =
      opts
      |> Keyword.put_new(:confidence_level, policy.confidence_level)
      |> Keyword.put_new(:n_bootstrap, policy.bootstrap_samples)
      |> Keyword.put_new(:stability_scale, policy.stability_scale)

    Uncertainty.quantify(
      calibrated.probability,
      policy.derived_threshold,
      raw_magnitudes,
      uncertainty_opts
    )
  end

  @spec layer5_monitoring(AiDrift.Types.calibrated_result(), keyword()) ::
          {:ok, AiDrift.Types.monitor_result() | nil} | {:error, String.t()}
  defp layer5_monitoring(calibrated, opts) do
    skip = Keyword.get(opts, :skip_monitoring, false)
    reference_probs = Keyword.get(opts, :reference_probs)

    cond do
      skip ->
        {:ok, nil}

      is_nil(reference_probs) ->
        {:ok, nil}

      true ->
        CalibrationMonitor.check(reference_probs, [calibrated.probability])
    end
  end

  @spec build_decision(
          AiDrift.Types.calibrated_result(),
          Policy.t(),
          AiDrift.Types.ensemble_result(),
          AiDrift.Types.uncertainty_result() | nil,
          AiDrift.Types.monitor_result() | nil,
          Artifact.t()
        ) :: {:ok, Decision.t()} | {:error, String.t()}
  defp build_decision(calibrated, policy, ensemble, uncertainty, monitoring, artifact) do
    Decision.from_pipeline(%{
      probability: calibrated.probability,
      threshold: policy.derived_threshold,
      policy_version: policy.version,
      ensemble: ensemble,
      calibration: calibrated,
      uncertainty: uncertainty,
      monitoring: monitoring,
      artifact: artifact
    })
  end
end
