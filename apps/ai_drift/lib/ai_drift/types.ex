defmodule AiDrift.Types do
  @moduledoc """
  Shared type definitions for the AI Drift Calibrated Decision Layer.

  All types used across the 5-layer pipeline are defined here to maintain
  a single source of truth and enable cross-module type checking.
  """

  @typedoc "A list of numeric observations (floats or integers)."
  @type observations :: [number()]

  @typedoc "Calibration method selector."
  @type calibration_method :: :platt | :isotonic

  @typedoc "Risk profile selector determining cost model sensitivity."
  @type risk_profile :: :conservative | :balanced | :aggressive

  @typedoc "Statistical test identifier for the ensemble layer."
  @type test_id :: :ks | :psi | :adwin | :page_hinkley

  @typedoc "Raw score from a single statistical test."
  @type raw_score :: %{
          test: test_id(),
          detected: boolean(),
          magnitude: float(),
          confidence: float()
        }

  @typedoc "Ensemble result aggregating multiple test scores."
  @type ensemble_result :: %{
          scores: [raw_score()],
          aggregate_confidence: float(),
          any_detected: boolean()
        }

  @typedoc "Calibrated probability output from Layer 2."
  @type calibrated_result :: %{
          probability: float(),
          method: calibration_method(),
          raw_confidence: float()
        }

  @typedoc "Uncertainty quantification output from Layer 3."
  @type uncertainty_result :: %{
          variance: float(),
          ci_lower: float(),
          ci_upper: float(),
          stability: float(),
          margin: float()
        }

  @typedoc "Monitoring output from Layer 5."
  @type monitor_result :: %{
          calibration_psi: float(),
          recalibration_needed: boolean()
        }
end
