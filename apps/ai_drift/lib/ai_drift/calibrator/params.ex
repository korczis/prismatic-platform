defmodule AiDrift.Calibrator.Params do
  @moduledoc """
  Struct holding learned calibration parameters.

  Stores the parameters learned during calibration training, along with
  metadata about when and how the calibration was performed.
  """

  @enforce_keys [:method]
  defstruct [
    :method,
    :a,
    :b,
    :isotonic_points,
    :trained_at,
    :n_samples,
    :ece,
    :score_mean,
    :score_std,
    logit_clamp_min: -500.0,
    logit_clamp_max: 500.0
  ]

  @type t :: %__MODULE__{
          method: AiDrift.Types.calibration_method(),
          a: float() | nil,
          b: float() | nil,
          isotonic_points: [{float(), float()}] | nil,
          trained_at: DateTime.t() | nil,
          n_samples: non_neg_integer() | nil,
          ece: float() | nil,
          score_mean: float() | nil,
          score_std: float() | nil,
          logit_clamp_min: float(),
          logit_clamp_max: float()
        }

  @doc """
  Create Platt scaling parameters.
  """
  @spec platt(float(), float(), keyword()) :: t()
  def platt(a, b, opts \\ []) when is_number(a) and is_number(b) do
    %__MODULE__{
      method: :platt,
      a: a / 1.0,
      b: b / 1.0,
      trained_at: Keyword.get(opts, :trained_at, DateTime.utc_now()),
      n_samples: Keyword.get(opts, :n_samples),
      ece: Keyword.get(opts, :ece),
      score_mean: Keyword.get(opts, :score_mean),
      score_std: Keyword.get(opts, :score_std)
    }
  end

  @doc """
  Create isotonic regression parameters.
  """
  @spec isotonic([{float(), float()}], keyword()) :: t()
  def isotonic(points, opts \\ []) when is_list(points) do
    %__MODULE__{
      method: :isotonic,
      isotonic_points: points,
      trained_at: Keyword.get(opts, :trained_at, DateTime.utc_now()),
      n_samples: Keyword.get(opts, :n_samples),
      ece: Keyword.get(opts, :ece)
    }
  end
end
