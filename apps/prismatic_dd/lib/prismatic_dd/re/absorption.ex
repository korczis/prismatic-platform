defmodule PrismaticDd.RE.Absorption do
  @moduledoc """
  Absorption engine — sales-velocity / months-of-inventory intelligence (Phase 7).

  Turns a single observed (or BP-stated) sales velocity into a six-scenario
  absorption profile: how fast inventory clears, how many months of stock are
  on hand, how long until sell-out, and how *liquid* the position is, under
  bull/base/bear/stress/crisis/recovery market conditions.

  ## Pure vs. orchestration

    * `absorb/2` — **pure** core. No I/O, no clock, no randomness. Identical
      inputs always yield an identical profile. Independently testable without a
      database. This is the engine.
    * `from_business_plan/2` — pure extraction of the base velocity from a BP's
      assumption set. **Fail-closed**: no velocity/absorption assumption ⇒
      `{:error, :no_velocity_assumption}`. It never invents a rate.
    * `run_for_project/2` — orchestration. Computes the six scenarios and
      persists `re_absorption_models` rows. All DB work is isolated here so the
      core stays deterministic and DB-free.

  ## What a velocity multiplier *is* (and is not)

  The base monthly sales rate is the only *measured* input — it is the observed
  market velocity or the BP's own stated absorption. The six scenario
  multipliers below are **explicit model assumptions**, not measured quantities.
  They scale the base rate to express how the same project would sell under
  different market regimes. They are documented module constants so a board can
  audit exactly what regime each scenario encodes. We never invent a velocity;
  we only re-scale the one velocity we were given.

  ## Scenario velocity multipliers

  | scenario   | multiplier | rationale                                                      |
  |------------|-----------:|----------------------------------------------------------------|
  | `bull`     | #{1.3}      | hot market — buyers compete, absorption ~30 % above the base    |
  | `base`     | #{1.0}      | the observed / BP-stated velocity itself, unscaled              |
  | `bear`     | #{0.7}      | soft demand — absorption ~30 % below base, inventory builds      |
  | `stress`   | #{0.5}      | demand shock — velocity halves                                  |
  | `crisis`   | #{0.3}      | frozen market — only ~30 % of base clears (forced/distressed)    |
  | `recovery` | #{0.9}      | rebound path off a trough — almost back to base, not yet over    |

  Multipliers are ordered so that absorption strictly decreases bull → base →
  bear → stress → crisis, with recovery sitting between bear and base (a
  partial rebound). This ordering is asserted in the test suite.

  ## Connection to the BP audit engine

  `from_business_plan/2` reads the BP's `:velocity`/`:absorption` assumption — the
  same auditable leaf input scored by `PrismaticDd.RE.Audit` (category
  `:absorption`/`:velocity`). The base scenario here *is* the BP's own claim;
  the other five scenarios are the stress envelope around it. A board can read
  the audit verdict on the velocity assumption and this absorption table side by
  side: the audit says how well-supported the base velocity is, this engine says
  what sell-out and liquidity look like if it is wrong.
  """

  alias PrismaticDd.RE.Schemas.AbsorptionModel
  alias PrismaticDd.RE.Schemas.BusinessPlanAssumption

  require Logger

  # --- Documented constants --------------------------------------------------

  # Scenario velocity multipliers applied to the base monthly sales rate. These
  # are model assumptions (a regime envelope), NOT measured data. See @moduledoc
  # for the rationale of each. Kept as named constants so they are auditable and
  # changed in exactly one place.
  @multiplier_bull 1.3
  @multiplier_base 1.0
  @multiplier_bear 0.7
  @multiplier_stress 0.5
  @multiplier_crisis 0.3
  @multiplier_recovery 0.9

  @multipliers %{
    bull: @multiplier_bull,
    base: @multiplier_base,
    bear: @multiplier_bear,
    stress: @multiplier_stress,
    crisis: @multiplier_crisis,
    recovery: @multiplier_recovery
  }

  # Canonical scenario order: strictly decreasing absorption, recovery between
  # bear and base. Mirrors the schema's enum set.
  @scenario_order [:bull, :base, :recovery, :bear, :stress, :crisis]

  # Sentinel months-of-inventory when the monthly absorption rate collapses to
  # ~0 (division by zero). We do NOT return ∞/NaN (would crash JSON/DB and is not
  # a fact) and we do NOT fabricate a finite number. We return a large flagged
  # value plus `rate_floored?: true` so downstream sees "effectively never clears"
  # explicitly. 1.0e6 months ≈ 83 000 years — unambiguously "non-absorbing".
  @inventory_sentinel_months 1.0e6

  # Below this monthly absorption rate (units/month) we treat the rate as
  # effectively zero and fail closed to the sentinel rather than dividing. Guards
  # against both exact 0.0 and denormalized near-zero rates producing absurd
  # finite months-of-inventory.
  @zero_rate_epsilon 1.0e-9

  # Liquidity reference: months-of-inventory at/below this reads as fully liquid
  # on the inventory axis; at/above @moi_illiquid reads as fully illiquid. 6 / 36
  # months bracket the CZ new-build norm (healthy ≈ 6, distressed ≥ 36).
  @moi_liquid 6.0
  @moi_illiquid 36.0

  # Liquidity blend weights: velocity axis vs. months-of-inventory axis. High
  # absolute velocity AND low months-of-inventory ⇒ high liquidity. We weight the
  # inventory axis slightly higher (0.6) because months-of-inventory already folds
  # in both rate and stock — it is the more complete liquidity signal.
  @liquidity_w_velocity 0.4
  @liquidity_w_inventory 0.6

  # Velocity-axis normalization: a base rate at/above this (units/month) saturates
  # the velocity half of the liquidity score. 10 units/month is a brisk clip for a
  # single Prague-catchment development phase.
  @velocity_saturation 10.0

  @months_per_quarter 3.0
  @months_per_year 12.0

  defmodule Scenario do
    @moduledoc """
    Deterministic absorption profile for one project under one scenario.

    All units are explicit: `monthly_absorption`/`quarterly_absorption`/
    `annual_absorption` are units cleared per that period; `months_of_inventory`
    and `sellout_months` are months; `liquidity_score ∈ [0,1]`.

    `rate_floored?` is `true` when the scenario's monthly absorption collapsed to
    ~0 and months-of-inventory / sell-out were fail-closed to a flagged sentinel
    instead of dividing by zero. When `true`, the months figures are sentinels,
    not measurements — consumers must treat them as "effectively never clears".
    """

    @type t :: %__MODULE__{
            scenario: atom(),
            multiplier: float(),
            monthly_absorption: float(),
            quarterly_absorption: float(),
            annual_absorption: float(),
            months_of_inventory: float(),
            sellout_months: float(),
            liquidity_score: float(),
            rate_floored?: boolean()
          }

    @enforce_keys [
      :scenario,
      :multiplier,
      :monthly_absorption,
      :quarterly_absorption,
      :annual_absorption,
      :months_of_inventory,
      :sellout_months,
      :liquidity_score,
      :rate_floored?
    ]
    defstruct [
      :scenario,
      :multiplier,
      :monthly_absorption,
      :quarterly_absorption,
      :annual_absorption,
      :months_of_inventory,
      :sellout_months,
      :liquidity_score,
      :rate_floored?
    ]
  end

  @typedoc """
  Inputs to `absorb/2`. `:total_units` is the sell-out denominator (use the unit
  count; an NSA figure works too as long as the base rate is in the same unit).
  `:active_inventory` is current unsold standing stock. `:base_monthly_sales_rate`
  is the observed / BP-stated velocity in units/month — the only measured input.
  """
  @type inputs :: %{
          optional(:total_units) => number(),
          optional(:nsa) => number(),
          optional(:active_inventory) => number(),
          required(:base_monthly_sales_rate) => number()
        }

  # ===========================================================================
  # Pure core
  # ===========================================================================

  @doc """
  Computes the six-scenario absorption profile from a single base velocity. Pure.

  Returns `{:ok, %{scenario => %Scenario{}}}` keyed by scenario atom, or
  `{:error, reason}` when the inputs are unusable. Same inputs ⇒ same output,
  always. No I/O.

  ## Inputs (map)

    * `:base_monthly_sales_rate` (**required**) — observed/BP velocity, units/mo.
      Must be a finite number `>= 0`. A missing or negative rate fails closed
      (`{:error, :missing_base_rate}` / `{:error, :negative_base_rate}`) — the
      engine never invents a velocity.
    * `:total_units` (or `:nsa`) — sell-out denominator. When absent, `sellout_months`
      mirrors `months_of_inventory` (we only know standing stock).
    * `:active_inventory` — current unsold stock. When absent, defaults to
      `:total_units` (the whole project is still standing).

  ## Per-scenario computation

  For each scenario `s` with multiplier `m_s`:

      monthly_absorption   = base_rate × m_s
      quarterly_absorption = monthly_absorption × 3
      annual_absorption    = monthly_absorption × 12
      months_of_inventory  = active_inventory / monthly_absorption   (fail-closed)
      sellout_months       = total_units      / monthly_absorption   (fail-closed)
      liquidity_score      = see `liquidity_score/2`

  ### Division-by-zero (fail-closed)

  When `monthly_absorption <= #{@zero_rate_epsilon}` (rate collapsed to ~0) we do
  **not** divide. `months_of_inventory` and `sellout_months` are set to the
  flagged sentinel `#{@inventory_sentinel_months}` months and `rate_floored?` is
  `true`. No `∞`, no `NaN`, no fabricated finite number — just an explicit
  "effectively never clears" flag.

  ## Options

    * `:scenarios` — subset/ordering of scenarios to compute (default: all six).

  ## Examples

      iex> {:ok, m} = PrismaticDd.RE.Absorption.absorb(%{active_inventory: 120, base_monthly_sales_rate: 10})
      iex> Float.round(m.base.months_of_inventory, 2)
      12.0
      iex> Float.round(m.bear.months_of_inventory, 1)
      17.1
  """
  @spec absorb(inputs(), keyword()) ::
          {:ok, %{atom() => Scenario.t()}} | {:error, atom()}
  def absorb(inputs, opts \\ [])

  def absorb(%{} = inputs, opts) when is_list(opts) do
    with {:ok, base_rate} <- base_rate(inputs) do
      total_units = numeric(Map.get(inputs, :total_units) || Map.get(inputs, :nsa))
      active_inventory = numeric(Map.get(inputs, :active_inventory)) || total_units

      scenarios = Keyword.get(opts, :scenarios, @scenario_order)

      profile =
        Map.new(scenarios, fn scenario ->
          {scenario, scenario_profile(scenario, base_rate, total_units, active_inventory)}
        end)

      {:ok, profile}
    end
  end

  def absorb(_inputs, _opts), do: {:error, :invalid_inputs}

  # Build one scenario profile. The only branch is the documented fail-closed
  # zero-rate guard — no bare rescue, no silent fallback.
  defp scenario_profile(scenario, base_rate, total_units, active_inventory) do
    multiplier = Map.get(@multipliers, scenario, @multiplier_base)
    monthly = base_rate * multiplier

    {months_of_inventory, sellout_months, floored?} =
      if monthly <= @zero_rate_epsilon do
        # Fail-closed: rate collapsed to ~0. Flag, don't divide, don't fabricate.
        {@inventory_sentinel_months, @inventory_sentinel_months, true}
      else
        moi =
          case active_inventory do
            nil -> @inventory_sentinel_months
            inv when is_number(inv) -> inv / monthly
          end

        sellout =
          case total_units do
            nil -> moi
            tu when is_number(tu) -> tu / monthly
          end

        {moi, sellout, false}
      end

    %Scenario{
      scenario: scenario,
      multiplier: multiplier,
      monthly_absorption: round4(monthly),
      quarterly_absorption: round4(monthly * @months_per_quarter),
      annual_absorption: round4(monthly * @months_per_year),
      months_of_inventory: round4(months_of_inventory),
      sellout_months: round4(sellout_months),
      liquidity_score: liquidity_score(monthly, months_of_inventory),
      rate_floored?: floored?
    }
  end

  @doc """
  Liquidity score ∈ `[0,1]` from monthly absorption and months-of-inventory. Pure.

  ## Formula

      velocity_axis  = min(1, monthly_absorption / #{@velocity_saturation})
      inventory_axis = clamp01( (#{@moi_illiquid} - months_of_inventory)
                                / (#{@moi_illiquid} - #{@moi_liquid}) )

      liquidity_score = #{@liquidity_w_velocity} × velocity_axis
                      + #{@liquidity_w_inventory} × inventory_axis

  Rationale: a position is liquid when it both **moves fast** (absolute velocity,
  the `velocity_axis`, saturating at #{@velocity_saturation} units/mo) and **does
  not sit on a mountain of stock** (the `inventory_axis`, full at ≤
  #{@moi_liquid} months, zero at ≥ #{@moi_illiquid} months). High velocity + low
  months-of-inventory ⇒ score → 1.0; a frozen / overstocked position ⇒ → 0.0.
  The inventory axis carries the larger weight (#{@liquidity_w_inventory}) because
  months-of-inventory already folds in both rate and stock.
  """
  @spec liquidity_score(number(), number()) :: float()
  def liquidity_score(monthly_absorption, months_of_inventory)
      when is_number(monthly_absorption) and is_number(months_of_inventory) do
    velocity_axis = clamp01(monthly_absorption / @velocity_saturation)

    inventory_axis =
      clamp01((@moi_illiquid - months_of_inventory) / (@moi_illiquid - @moi_liquid))

    score = @liquidity_w_velocity * velocity_axis + @liquidity_w_inventory * inventory_axis
    round4(clamp01(score))
  end

  @doc """
  Extracts the base monthly sales rate from a BP's assumptions. Pure, fail-closed.

  Scans `assumptions` for a `:velocity` or `:absorption` category assumption and
  returns `{:ok, rate}` with its numeric value. When **no** velocity/absorption
  assumption is present it returns `{:error, :no_velocity_assumption}` — the
  engine refuses to invent a rate (anti-hallucination). When such an assumption
  exists but carries no usable numeric value, returns
  `{:error, :velocity_assumption_without_value}`.

  ## Options

    * `:scenario` — when given, only assumptions for that scenario are considered.
    * `:prefer` — category preference order, default `[:velocity, :absorption]`.

  A `BusinessPlanAssumption` (or compatible map) is accepted. The `value` is a
  `Decimal`/integer/float; it is normalized to a float.
  """
  @spec from_business_plan([BusinessPlanAssumption.t() | map()], keyword()) ::
          {:ok, float()} | {:error, atom()}
  def from_business_plan(assumptions, opts \\ []) when is_list(assumptions) do
    prefer = Keyword.get(opts, :prefer, [:velocity, :absorption])
    scenario = Keyword.get(opts, :scenario)

    candidates =
      assumptions
      |> Enum.filter(fn a -> category_matches?(a, prefer) end)
      |> filter_scenario(scenario)

    case pick_by_preference(candidates, prefer) do
      nil ->
        {:error, :no_velocity_assumption}

      assumption ->
        case to_float(fetch(assumption, :value)) do
          rate when is_number(rate) and rate >= 0.0 -> {:ok, rate}
          _ -> {:error, :velocity_assumption_without_value}
        end
    end
  end

  defp filter_scenario(assumptions, nil), do: assumptions

  defp filter_scenario(assumptions, scenario),
    do: Enum.filter(assumptions, fn a -> category_equal?(fetch(a, :scenario), scenario) end)

  # Honour category preference order: a :velocity assumption wins over :absorption
  # when both exist. Deterministic — first match in preference, first in list.
  defp pick_by_preference(candidates, prefer) do
    Enum.find_value(prefer, fn category ->
      Enum.find(candidates, fn a -> category_equal?(fetch(a, :category), category) end)
    end)
  end

  # A BusinessPlanAssumption struct carries `category` as an Ecto.Enum atom, but a
  # JSON-deserialized / ingest-pipeline map may carry it as a string ("velocity").
  # Compare on a normalized string basis so string-keyed maps are not silently
  # dropped (which previously yielded a spurious {:error, :no_velocity_assumption}).
  defp category_matches?(assumption, prefer) do
    Enum.any?(prefer, fn category -> category_equal?(fetch(assumption, :category), category) end)
  end

  defp category_equal?(nil, _other), do: false
  defp category_equal?(value, other), do: to_string(value) == to_string(other)

  # ===========================================================================
  # Orchestration (DB) — isolated from the pure core
  # ===========================================================================

  @doc """
  Computes the six scenarios for a project and persists `re_absorption_models`.

  Impure orchestration layer. Calls the pure `absorb/2`, then upserts one row per
  scenario via the configured repo (`PrismaticDd.RE.repo/0`). The pure core is
  untouched by any DB failure here — that is the point of the split.

  ## Arguments

    * `project_id` — the RE project UUID.
    * `base_rate` — the observed/BP base monthly sales rate (units/month). Pass
      the value resolved by `from_business_plan/2`. **Fail-closed**: a `nil` /
      non-numeric / negative base rate returns `{:error, reason}` and writes
      nothing — the engine never persists an invented velocity.

  ## Options

    * `:total_units`, `:active_inventory` — forwarded into `absorb/2` inputs.
    * `:replace` (default `true`) — delete existing absorption rows for the
      project before inserting, so re-runs are idempotent.

  Returns `{:ok, [%AbsorptionModel{}]}` or `{:error, reason}`.
  """
  @spec run_for_project(Ecto.UUID.t(), number(), keyword()) ::
          {:ok, [AbsorptionModel.t()]} | {:error, term()}
  def run_for_project(project_id, base_rate, opts \\ []) when is_binary(project_id) do
    inputs = %{
      base_monthly_sales_rate: base_rate,
      total_units: Keyword.get(opts, :total_units),
      active_inventory: Keyword.get(opts, :active_inventory)
    }

    with {:ok, profile} <- absorb(inputs, opts) do
      persist_profile(project_id, profile, opts)
    end
  end

  defp persist_profile(project_id, profile, opts) do
    repo = PrismaticDd.RE.repo()
    replace? = Keyword.get(opts, :replace, true)

    scenarios =
      profile
      |> Map.values()
      |> Enum.sort_by(fn %Scenario{multiplier: m} -> -m end)

    expected = length(scenarios)

    # Atomic persistence. The delete + the six inserts run in a single
    # transaction so a partial write (e.g. 3 of 6 scenarios insert, the rest
    # fail) can NOT leave the project half-replaced: any shortfall rolls back the
    # delete and every insert. insert_scenario/3 returns nil on a changeset error
    # (it does not raise), so we count successes and roll back explicitly when the
    # count falls short — surfacing the failure instead of masking 0-of-6 writes
    # as {:ok, []}.
    repo.transaction(fn ->
      if replace?, do: delete_existing(repo, project_id)

      inserted =
        scenarios
        |> Enum.map(fn %Scenario{} = s -> insert_scenario(repo, project_id, s) end)
        |> Enum.reject(&is_nil/1)

      if length(inserted) == expected do
        inserted
      else
        repo.rollback({:persist_incomplete, %{expected: expected, inserted: length(inserted)}})
      end
    end)
  end

  defp delete_existing(repo, project_id) do
    import Ecto.Query

    repo.delete_all(from(m in AbsorptionModel, where: m.project_id == ^project_id))
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError] ->
      Logger.warning("[Absorption] could not clear existing rows: #{inspect(e)}")
      {0, nil}
  end

  defp insert_scenario(repo, project_id, %Scenario{} = s) do
    attrs = %{
      project_id: project_id,
      scenario: s.scenario,
      monthly_absorption: s.monthly_absorption,
      annual_absorption: s.annual_absorption,
      # Schema stores months_of_inventory; sentinel passes through as a flagged
      # large value (validate_number allows it) so "never clears" is persisted,
      # not silently lost.
      months_of_inventory: s.months_of_inventory
    }

    case %AbsorptionModel{} |> AbsorptionModel.changeset(attrs) |> repo.insert() do
      {:ok, row} ->
        row

      {:error, changeset} ->
        Logger.warning(
          "[Absorption] failed to insert #{s.scenario} for #{project_id}: " <>
            inspect(changeset.errors)
        )

        nil
    end
  end

  # ===========================================================================
  # Helpers
  # ===========================================================================

  @doc """
  Returns the documented scenario velocity multiplier map.
  """
  @spec multipliers() :: %{atom() => float()}
  def multipliers, do: @multipliers

  @doc """
  Returns the canonical scenario order (strictly decreasing absorption).
  """
  @spec scenario_order() :: [atom()]
  def scenario_order, do: @scenario_order

  # base_rate: the single measured input. Fail-closed validation — no invention.
  defp base_rate(inputs) do
    case numeric(Map.get(inputs, :base_monthly_sales_rate)) do
      nil -> {:error, :missing_base_rate}
      rate when rate < 0.0 -> {:error, :negative_base_rate}
      rate -> {:ok, rate}
    end
  end

  defp numeric(nil), do: nil
  defp numeric(%Decimal{} = d), do: Decimal.to_float(d)
  defp numeric(n) when is_integer(n), do: n * 1.0
  defp numeric(n) when is_float(n), do: n
  defp numeric(_), do: nil

  defp to_float(nil), do: nil
  defp to_float(%Decimal{} = d), do: Decimal.to_float(d)
  defp to_float(n) when is_integer(n), do: n * 1.0
  defp to_float(n) when is_float(n), do: n
  defp to_float(_), do: nil

  defp fetch(%{__struct__: _} = struct, key), do: Map.get(struct, key)

  defp fetch(map, key) when is_map(map),
    do: Map.get(map, key) || Map.get(map, to_string(key))

  defp fetch(_other, _key), do: nil

  defp clamp01(v) when is_number(v) and v < 0.0, do: 0.0
  defp clamp01(v) when is_number(v) and v > 1.0, do: 1.0
  defp clamp01(v) when is_number(v), do: v * 1.0
  defp clamp01(_), do: 0.0

  defp round4(n) when is_number(n), do: Float.round(n * 1.0, 4)
  defp round4(n), do: n
end
