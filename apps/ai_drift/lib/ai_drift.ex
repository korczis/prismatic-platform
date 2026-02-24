defmodule AiDrift do
  @moduledoc """
  AI Drift Calibrated Decision Layer.

  Public facade composing a 5-layer pipeline for statistically rigorous
  drift detection. Every threshold is derived from a cost model — no
  magic constants.

  ## Architecture

  ```
  L1: Detection   → raw ensemble magnitudes (KS, PSI) — no detection decision
  L2: Calibration → Platt/isotonic → P(drift) ∈ [0,1]
  L3: Uncertainty → bootstrap CI + threshold stability
  L4: Policy      → cost(FP)/cost(FN) → derived threshold
  L5: Monitoring  → rolling PSI on own calibration distribution
  ```

  ## Quick Start

      # 1. Define policy (cost model drives threshold)
      {:ok, policy} = AiDrift.Policy.new(%{
        version: "1.0.0",
        cost_fp: 10.0,
        cost_fn: 100.0,
        profile: :balanced,
        tests: [:ks, :psi],
        calibration_method: :platt
      })

      # 2. Train calibration from labeled data
      {:ok, cal_params} = AiDrift.train_calibration(
        training_scores, training_labels, :platt
      )

      # 3. Detect drift
      {:ok, decision} = AiDrift.detect(reference, observed, policy, cal_params)

      decision.detected     # => true/false
      decision.probability  # => 0.73 (calibrated P(drift))
      decision.threshold    # => 0.5 (derived from cost model)
  """

  alias AiDrift.{Calibrator, CostModel, GoldenDataset, InvariantGates, Pipeline, Policy}
  alias AiDrift.Calibrator.Params

  @doc """
  Detect drift using the full 5-layer pipeline.

  Delegates to `AiDrift.Pipeline.run/5`.
  """
  @spec detect([number()], [number()], Policy.t(), Params.t(), keyword()) ::
          {:ok, AiDrift.Decision.t()} | {:error, String.t()}
  def detect(reference, observed, policy, cal_params, opts \\ []) do
    Pipeline.run(reference, observed, policy, cal_params, opts)
  end

  @doc """
  Detect drift using the fast pipeline (no uncertainty or monitoring).

  Delegates to `AiDrift.Pipeline.run_fast/5`.
  """
  @spec detect_fast([number()], [number()], Policy.t(), Params.t(), keyword()) ::
          {:ok, AiDrift.Decision.t()} | {:error, String.t()}
  def detect_fast(reference, observed, policy, cal_params, opts \\ []) do
    Pipeline.run_fast(reference, observed, policy, cal_params, opts)
  end

  @doc """
  Train calibration parameters from labeled data.

  Delegates to `AiDrift.Calibrator.train/4`.
  """
  @spec train_calibration([number()], [number()], AiDrift.Types.calibration_method(), keyword()) ::
          {:ok, Params.t()} | {:error, String.t()}
  def train_calibration(scores, labels, method, opts \\ []) do
    Calibrator.train(scores, labels, method, opts)
  end

  @doc """
  Compute the Bayes-optimal threshold from cost parameters.

  Delegates to `AiDrift.CostModel.optimal_threshold/2`.
  """
  @spec optimal_threshold(number(), number()) :: {:ok, float()} | {:error, String.t()}
  def optimal_threshold(cost_fp, cost_fn) do
    CostModel.optimal_threshold(cost_fp, cost_fn)
  end

  @doc """
  Run invariant gates on a batch of decisions.

  Checks both individual decision gates and the always-true/always-false
  batch guards.
  """
  @spec validate_batch([AiDrift.Decision.t()], keyword()) ::
          {:ok, :all_passed} | {:error, [String.t()]}
  def validate_batch(decisions, opts \\ []) when is_list(decisions) do
    min_batch = Keyword.get(opts, :min_batch_size, 50)

    individual_failures =
      decisions
      |> Enum.with_index()
      |> Enum.flat_map(fn {decision, idx} ->
        case InvariantGates.check(decision) do
          {:ok, :all_passed} -> []
          {:error, reasons} -> Enum.map(reasons, &"decision[#{idx}]: #{&1}")
        end
      end)

    batch_failures =
      [
        InvariantGates.always_true_guard(decisions, min_batch),
        InvariantGates.always_false_guard(decisions, min_batch)
      ]
      |> Enum.filter(&match?({:fail, _}, &1))
      |> Enum.map(fn {:fail, reason} -> reason end)

    all_failures = individual_failures ++ batch_failures

    if all_failures == [] do
      {:ok, :all_passed}
    else
      {:error, all_failures}
    end
  end

  @doc """
  Load and validate the golden dataset.

  Delegates to `AiDrift.GoldenDataset.load/0`.
  """
  @spec golden_dataset() :: {:ok, [AiDrift.GoldenDataset.golden_case()]}
  def golden_dataset do
    GoldenDataset.load()
  end
end
