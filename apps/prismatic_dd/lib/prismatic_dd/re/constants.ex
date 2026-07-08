defmodule PrismaticDd.RE.Constants do
  @moduledoc """
  Single source of truth for the RE engine's shared modelling constants.

  These five constants encode **one modelling decision each** and were previously
  duplicated (privately) across `PrismaticDd.RE.Audit`, `PrismaticDd.RE.Price`,
  and `PrismaticDd.RE.Report`. Triplication is a drift hazard: if the audit band
  ever moved but the price-derivation or report-label did not, the achievable
  number the audit reasoned against would silently differ from the one a board
  read. Hoisting them here makes the asking ≠ achievable separation, the sample
  floor, the contradiction tolerance, and the coverage floor **a single decision,
  changed in exactly one place**.

  Anti-hallucination: every engine that prints, derives, or scores against these
  values references them here. There is no second copy to drift.

  ## The realization band — `realization_low/0` / `realization_high/0`

  Listed asking prices overstate realized prices. After negotiation, buyer
  incentives, and time-on-market discounting, CZ new-build developers in the
  Prague catchment realize roughly **90–97 %** of the asking consensus. The
  achievable price is modelled as a *band*, not a point:

      achievable_low  = asking_consensus × #{0.90}   (deeper-discount end)
      achievable_high = asking_consensus × #{0.97}   (light-discount end)

  This is the asking ≠ achievable separation made explicit. The audit engine
  positions a BP value against this band; the price engine *derives* its
  achievable series with it; the report engine *labels* it. All three read it
  from here.

  ## `min_sample/0` — adequacy floor for a pricing evidence base

  Below **8** matching observations the strongest a pricing assumption can earn
  is `:weak` — a handful of listings is not a market. Eight is the floor at which
  a reliability-weighted median is not dominated by a single outlier.

  ## `tolerance/0` — contradiction slack above the achievable ceiling

  **3 %** of slack above `achievable_high` absorbs band-edge noise, so a value a
  hair above the ceiling is flagged `:weak`/`:supported`, not branded
  `:contradicted` on rounding.

  ## `coverage_floor/0` — minimum zone coverage to be the headline comparable

  A competition zone whose `coverage_confidence` is below **0.4** is
  statistically too thin to be the headline (tightest) comparable. The price
  engine's `zone_achievable/2` refuses to promote such a zone and falls back to a
  wider one (flagged `fallback_used?: true`). Mirrors
  `PrismaticDd.RE.Competition.low_confidence_threshold/0`.
  """

  @realization_low 0.90
  @realization_high 0.97
  @min_sample 8
  @tolerance 0.03
  @coverage_floor 0.4

  @doc """
  Lower edge of the asking → achievable realization band (deeper-discount end).

      iex> PrismaticDd.RE.Constants.realization_low()
      0.90
  """
  @spec realization_low() :: float()
  def realization_low, do: @realization_low

  @doc """
  Upper edge of the asking → achievable realization band (light-discount end).

      iex> PrismaticDd.RE.Constants.realization_high()
      0.97
  """
  @spec realization_high() :: float()
  def realization_high, do: @realization_high

  @doc """
  Minimum matching-observation sample size for a pricing evidence base to count
  as "adequate". Below this the strongest a pricing assumption earns is `:weak`.

      iex> PrismaticDd.RE.Constants.min_sample()
      8
  """
  @spec min_sample() :: pos_integer()
  def min_sample, do: @min_sample

  @doc """
  Fractional slack above the achievable ceiling before an assumption is branded
  `:contradicted` (absorbs band-edge rounding noise).

      iex> PrismaticDd.RE.Constants.tolerance()
      0.03
  """
  @spec tolerance() :: float()
  def tolerance, do: @tolerance

  @doc """
  Coverage-confidence floor below which a competition zone is too thin to be the
  headline (tightest) comparable. Mirrors
  `PrismaticDd.RE.Competition.low_confidence_threshold/0`.

      iex> PrismaticDd.RE.Constants.coverage_floor()
      0.4
  """
  @spec coverage_floor() :: float()
  def coverage_floor, do: @coverage_floor
end
