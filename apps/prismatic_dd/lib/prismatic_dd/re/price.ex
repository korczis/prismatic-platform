defmodule PrismaticDd.RE.Price do
  @moduledoc """
  Phase 6 — Price Intelligence Engine: refines the broad-radius asking median
  into zone-based, price-kind-separated price intelligence with a board-facing
  **pricing defensibility score**.

  Phase 5 (`PrismaticDd.RE.Competition`) tells a board *how much* competition
  surrounds a project. Phase 8 (`PrismaticDd.RE.Audit`) judges whether one BP
  price is defensible. This module sits between them: it turns a flat list of
  `MarketObservation`s into a **per-dimension, per-price-kind** price picture —
  corridors, intervals, percentiles, premium/discount — and a single composite
  defensibility score the audit engine (and a board) can consume.

  ## The genesis law — price kinds are NEVER merged

  CZ residential carries five fundamentally different price kinds (see
  `PrismaticDd.RE.Schemas.MarketObservation`):

      :asking · :achievable · :transaction_estimate · :forecast · :institutional_estimate

  These mean different things. *Asking* is what a seller lists; *achievable* is
  what a developer realizes after negotiation/incentives. Collapsing them into a
  single "median price" is the exact error that produces an inflated, indefensible
  number. **This engine keeps the five series strictly separate** — every output
  is computed per price kind, and an empty kind stays empty (anti-hallucination):
  we never fabricate an achievable series out of thin air.

  The connector (`PrismaticReSources.Sreality`) only emits `:asking`. The
  *achievable* series may be **derived** from `:asking` via a documented
  realization factor (see `derive_achievable/1`, same constants as
  `PrismaticDd.RE.Audit`); the remaining three kinds stay empty until real
  transaction / forecast / institutional sources exist. Derivation is explicit
  and labelled `derived: true` so a board never mistakes it for observed data.

  ## Dimensions

  A `PriceProfile` is computed per dimension. Each dimension is a documented
  function of an observation's geo / segment:

  | dimension       | how observations are assigned                                   |
  |-----------------|-----------------------------------------------------------------|
  | `:prague_wide`  | every observation in the input set (the broadest comparable)    |
  | `:district`     | observations within 5000 m of the project                       |
  | `:micro_market` | observations within 1000 m of the project                       |
  | `:project_zone` | observations in the **tightest** competition zone (250 m … 10 km)|
  |                 | whose `coverage_confidence` ≥ the low-confidence floor          |
  | `:segment`      | observations matching a given `:segment` opt (geo-agnostic)     |

  The `:district` / `:micro_market` radii are fixed modelling constants (a CZ
  village "micro-market" is sub-kilometre; a "district" is a few km), chosen to
  line up with `Competition`'s zone radii so the dimensions nest cleanly. The
  `:project_zone` dimension reuses `Competition.analyze_zones/2` directly — it is
  the geo-resolution that the audit engine flagged it wanted: not a flat 10 km
  median but the tightest adequately-covered ring.

  ## Outputs (per dimension, per price kind that has data)

  | output                  | meaning                                                          |
  |-------------------------|------------------------------------------------------------------|
  | `price_corridor`        | `{p25, median, p75}` of `price_per_m2`, reliability-weighted     |
  | `confidence_interval`   | `median ± k·(σ/√n)` (k = 1.96), the std-error band               |
  | `market_percentile/2`   | percentile rank of a given price within a set                    |
  | `relative_premium`      | `(value − median)/median` when value > median, else 0            |
  | `relative_discount`     | `(median − value)/median` when value < median, else 0            |
  | `pricing_defensibility` | composite ∈ `[0,1]` — headline board metric (see below)          |

  ## Fail-closed (anti-hallucination)

  - Empty price kinds stay empty (`%{}`), never fabricated.
  - A corridor built off a thin sample carries a low `confidence` and a low
    `coverage_confidence` (driven by sample size, same curve as `Competition`).
  - `zone_achievable/2` refuses to upgrade to a tighter zone whose coverage is
    below the documented floor; it falls back to a wider zone and says so
    (`fallback_used?: true`).

  ## Pure vs. orchestration

  `price_intelligence/2` and all helpers here are **pure** — no DB, no network,
  no clock, no randomness. Identical observations always produce an identical
  `%PriceProfile{}`. The connector / persistence shell lives elsewhere; this
  module stays independently testable.
  """

  alias PrismaticDd.RE.Competition
  alias PrismaticDd.RE.Competition.ZoneMetrics
  alias PrismaticDd.RE.Constants

  # --- Documented constants --------------------------------------------------

  # Asking → achievable realization band. Single source of truth in
  # `PrismaticDd.RE.Constants` (shared with Audit + Report) so the *derived*
  # achievable series uses the identical band the audit engine reasons against.
  # Pulled into attributes only for guards / doc interpolation; the value lives
  # in Constants.
  @realization_low Constants.realization_low()
  @realization_high Constants.realization_high()

  # Confidence-interval width multiplier on the standard error (σ/√n).
  # k = 1.96 is the ~95 % normal-approx coverage. Documented constant: with a
  # small n this is an approximation, which is exactly why the corridor also
  # carries `coverage_confidence` — the CI alone is not a guarantee.
  @ci_k 1.96

  # Fixed dimension radii (metres). Aligned with Competition's zone radii so the
  # dimensions nest. Micro-market = sub-km local comparable; district = few-km.
  @micro_market_radius_m 1_000
  @district_radius_m 5_000

  # Coverage-confidence floor for selecting the project_zone primary comparable.
  # Single source of truth in `PrismaticDd.RE.Constants` (mirrors
  # Competition.low_confidence_threshold/0, the documented 0.4 floor): a zone
  # below this is statistically too thin to be the headline comparable.
  @coverage_floor Constants.coverage_floor()

  # --- Coverage curve vs adequacy floor (F4 — two DISTINCT thresholds) -------
  #
  # `@coverage_curve_min` (5) is the lower knee of the **coverage-confidence
  # curve** only: below it a corridor's `coverage_confidence` is hard-zero, then
  # it ramps linearly to full at `@full_sample`. It is deliberately kept at 5 to
  # match `Competition.coverage_confidence/1` (`@min_sample_for_confidence = 5`)
  # so price corridors and competition zones speak the SAME confidence language —
  # changing it would shift zone selection (which zone clears the floor) and is
  # NOT a free knob.
  #
  # This is a DIFFERENT decision from the **adequacy floor**
  # `PrismaticDd.RE.Constants.min_sample/0` (8), which is the minimum matching
  # sample below which the audit engine refuses to promote a pricing assumption
  # above `:weak`. The coverage curve answers "how confident is this corridor's
  # coverage?"; the adequacy floor answers "is there enough data to certify a
  # board-facing verdict?". They are intentionally not the same number: a corridor
  # can have non-zero coverage_confidence (n ≥ 5) yet still be below the audit
  # adequacy floor (n < 8). The audit engine owns the floor; this module owns only
  # the curve. Do not collapse them.
  @coverage_curve_min 5
  @full_sample 30

  # --- Defensibility score weights (must sum to 1.0) -------------------------
  #
  # pricing_defensibility_score blends four documented sub-signals. Corridor
  # support dominates (does the price actually sit inside what the market shows?),
  # then sample adequacy (is the corridor built off enough data to trust?), then
  # source reliability (are the underlying sources credible?), then dispersion
  # tightness (is the market consensus tight or all-over-the-place?).
  @w_corridor 0.45
  @w_sample 0.25
  @w_reliability 0.20
  @w_dispersion 0.10

  @typedoc "The five price kinds, kept strictly separate (genesis law)."
  @type price_kind ::
          :asking | :achievable | :transaction_estimate | :forecast | :institutional_estimate

  @typedoc "A price-intelligence dimension."
  @type dimension :: :prague_wide | :district | :micro_market | :project_zone | :segment

  @typedoc """
  Per-price-kind intelligence: corridor, CI, sample/quality stats. `derived` is
  true only for an achievable series synthesized from asking (never for observed
  data).
  """
  @type kind_intel :: %{
          price_kind: price_kind(),
          sample_size: non_neg_integer(),
          price_corridor: {float(), float(), float()},
          confidence_interval: {float(), float()},
          median: float(),
          mean_reliability: float(),
          dispersion: float(),
          coverage_confidence: float(),
          derived: boolean()
        }

  defmodule PriceProfile do
    @moduledoc """
    Per-dimension price intelligence (Phase 6).

    `by_kind` maps each present `t:PrismaticDd.RE.Price.price_kind/0` to its
    `t:PrismaticDd.RE.Price.kind_intel/0`. Price kinds with no data are **absent**
    from the map (fail-closed — never a fabricated zero series). A plain struct,
    the pure-core output of `PrismaticDd.RE.Price.price_intelligence/2`.
    """

    @enforce_keys [:dimension, :total_sample_size, :by_kind]
    defstruct dimension: nil, total_sample_size: 0, by_kind: %{}, meta: %{}

    @type t :: %PriceProfile{
            dimension: PrismaticDd.RE.Price.dimension(),
            total_sample_size: non_neg_integer(),
            by_kind: %{optional(PrismaticDd.RE.Price.price_kind()) => map()},
            meta: map()
          }
  end

  # ===========================================================================
  # Pure core
  # ===========================================================================

  @doc """
  Compute a `%PriceProfile{}` for each requested dimension.

  Pure and deterministic: no DB, no network, no clock. Identical `observations`
  always produce identical profiles.

  `observations` is a list of `MarketObservation` structs (or compatible maps
  carrying `:price_kind`, `:price_per_m2`, `:segment`, `:lat`, `:lon`,
  `:source_id`, `:confidence`).

  Returns `%{dimension => PriceProfile.t()}` for every dimension in
  `:dimensions` (default: all five).

  ## Options

    * `:project_coords` — `{lat, lon}` (default `Competition.anchor/0`). Drives the
      geo dimensions (`:district`, `:micro_market`, `:project_zone`).
    * `:segment` — segment label for the `:segment` dimension and (when given) a
      filter applied to every dimension. `nil` ⇒ no segment filter.
    * `:dimensions` — which dimensions to compute (default all).
    * `:source_profiles` — list of `SourceProfile` structs/maps for reliability
      lookup by `source_id`. Absent ⇒ each observation's own `confidence` (or a
      neutral 0.5) is used as reliability — never silently 1.0.
    * `:derive_achievable` (default `true`) — when an `:asking` series exists but
      no observed `:achievable` series does, synthesize a derived achievable
      series from asking via the realization band. Marked `derived: true`.
  """
  @spec price_intelligence([map()], keyword()) :: %{dimension() => PriceProfile.t()}
  def price_intelligence(observations, opts \\ []) when is_list(observations) do
    project_coords = Keyword.get(opts, :project_coords, Competition.anchor())
    segment = Keyword.get(opts, :segment)
    dimensions = Keyword.get(opts, :dimensions, all_dimensions())
    profile_index = index_profiles(Keyword.get(opts, :source_profiles, []))
    derive? = Keyword.get(opts, :derive_achievable, true)

    base = Enum.filter(observations, &usable?(&1, segment))

    Map.new(dimensions, fn dimension ->
      {dimension, build_profile(dimension, base, project_coords, segment, profile_index, derive?)}
    end)
  end

  @doc "The five price-intelligence dimensions."
  @spec all_dimensions() :: [dimension()]
  def all_dimensions, do: [:prague_wide, :district, :micro_market, :project_zone, :segment]

  defp build_profile(dimension, base, project_coords, segment, profile_index, derive?) do
    {scoped, meta} = scope_observations(dimension, base, project_coords, segment)
    by_kind = build_by_kind(scoped, profile_index, derive?)

    %PriceProfile{
      dimension: dimension,
      total_sample_size: length(scoped),
      by_kind: by_kind,
      meta: meta
    }
  end

  # --- Dimension scoping (documented geo derivation) -------------------------

  defp scope_observations(:prague_wide, base, _coords, _segment), do: {base, %{}}

  defp scope_observations(:district, base, coords, _segment) do
    {within(base, coords, @district_radius_m), %{radius_m: @district_radius_m}}
  end

  defp scope_observations(:micro_market, base, coords, _segment) do
    {within(base, coords, @micro_market_radius_m), %{radius_m: @micro_market_radius_m}}
  end

  defp scope_observations(:segment, base, _coords, segment) do
    scoped = if is_nil(segment), do: base, else: Enum.filter(base, &segment_match?(segment, &1))
    {scoped, %{segment: segment}}
  end

  defp scope_observations(:project_zone, base, coords, _segment) do
    case primary_zone(coords, base) do
      {:ok, radius_m, zone_conf, fallback?} ->
        {within(base, coords, radius_m),
         %{
           primary_zone_radius_m: radius_m,
           zone_coverage_confidence: zone_conf,
           fallback_used?: fallback?
         }}

      :no_zone ->
        # No zone clears the coverage floor at all — fail-closed to empty scope.
        {[], %{primary_zone_radius_m: nil, zone_coverage_confidence: 0.0, fallback_used?: true}}
    end
  end

  # --- Per-price-kind intelligence (genesis law: never merged) ---------------

  defp build_by_kind(scoped, profile_index, derive?) do
    observed =
      scoped
      |> Enum.group_by(&fetch(&1, :price_kind))
      |> Enum.reject(fn {kind, _obs} -> is_nil(kind) end)
      |> Map.new(fn {kind, obs} -> {kind, kind_intel(kind, obs, profile_index, false)} end)

    maybe_derive_achievable(observed, derive?)
  end

  # Derive an :achievable series from :asking when none was observed. Fail-closed:
  # only when asking exists AND achievable is genuinely absent. Marked derived.
  defp maybe_derive_achievable(by_kind, false), do: by_kind

  defp maybe_derive_achievable(%{achievable: _} = by_kind, _derive?), do: by_kind

  defp maybe_derive_achievable(%{asking: asking} = by_kind, true) do
    Map.put(by_kind, :achievable, derive_achievable(asking))
  end

  defp maybe_derive_achievable(by_kind, _derive?), do: by_kind

  @doc """
  Derive an `:achievable` `t:kind_intel/0` from an observed `:asking` one by
  applying the realization band (`#{@realization_low}`–`#{@realization_high}`)
  to every corridor / interval point.

  This is the asking→achievable separation made explicit: the achievable series
  is the asking series scaled by realization, **labelled `derived: true`** so it
  is never mistaken for observed transaction data. Sample size, reliability and
  coverage are inherited from the asking base (the evidence is the same data,
  reinterpreted). Same constants as `PrismaticDd.RE.Audit`.
  """
  @spec derive_achievable(map()) :: map()
  def derive_achievable(asking) do
    # Midpoint of the realization band — a single scaling factor for point
    # estimates; the band's spread is preserved on the corridor edges below.
    mid = (@realization_low + @realization_high) / 2.0
    {p25, median, p75} = asking.price_corridor
    {ci_low, ci_high} = asking.confidence_interval

    %{
      price_kind: :achievable,
      sample_size: asking.sample_size,
      # Corridor edges use the band ends to reflect realization spread:
      # the low edge realizes deeper (×low), the high edge lighter (×high).
      price_corridor:
        {round2(p25 * @realization_low), round2(median * mid), round2(p75 * @realization_high)},
      confidence_interval:
        {round2(ci_low * @realization_low), round2(ci_high * @realization_high)},
      median: round2(median * mid),
      mean_reliability: asking.mean_reliability,
      dispersion: asking.dispersion,
      coverage_confidence: asking.coverage_confidence,
      reliability_floored?: Map.get(asking, :reliability_floored?, false),
      derived: true
    }
  end

  @doc """
  Build the `t:kind_intel/0` for a single price kind from its observations.

  Reliability-weighted corridor, std-error CI, dispersion and coverage. Pure.
  An empty observation list yields a zeroed intel with `coverage_confidence: 0.0`
  (callers never pass empty here — kinds with no data are simply absent).
  """
  @spec kind_intel(price_kind(), [map()], map(), boolean()) :: map()
  def kind_intel(kind, observations, profile_index, derived?)
      when is_list(observations) and is_map(profile_index) do
    points =
      observations
      |> Enum.map(&weighted_point(&1, profile_index))
      |> Enum.reject(&is_nil/1)

    prices = Enum.map(points, & &1.price)
    reliabilities = Enum.map(points, & &1.reliability)
    n = length(points)

    {p25, median, p75} = price_corridor(points)
    ci = confidence_interval(prices, median)

    # F2 (fail-closed): when the corridor's points carry no usable reliability
    # weight (total ≤ 0), the reliability-weighted quantiles silently degraded to
    # plain quantiles. The corridor is still returned, but flag it so consumers
    # (defensibility / audit / report) never read a no-reliability corridor as a
    # confident, reliability-backed consensus.
    reliability_floored? = Enum.sum(reliabilities) <= 0.0

    %{
      price_kind: kind,
      sample_size: n,
      price_corridor: {round2(p25), round2(median), round2(p75)},
      confidence_interval: {round2(elem(ci, 0)), round2(elem(ci, 1))},
      median: round2(median),
      mean_reliability: round4(mean(reliabilities)),
      dispersion: round4(relative_dispersion(prices)),
      coverage_confidence: round4(coverage_confidence(n)),
      reliability_floored?: reliability_floored?,
      derived: derived?
    }
  end

  # ===========================================================================
  # Corridor + interval
  # ===========================================================================

  @doc """
  `price_corridor` = `{p25, median, p75}` of `price_per_m2` over evidence points.

  All three are **reliability-weighted** percentiles: points are sorted by price
  and we walk accumulating source-reliability weight, taking the price at which
  the cumulative weight first crosses 25 % / 50 % / 75 % of the total weight.
  This is the same robustness logic as `Audit.weighted_median/1`, generalized to
  arbitrary quantiles: a reliable source counts for more, but no single listing
  drags the corridor. When total weight is non-positive we fall back to plain
  (unweighted) quantile positions. An empty set yields `{0.0, 0.0, 0.0}`.
  """
  @spec price_corridor([map()]) :: {float(), float(), float()}
  def price_corridor([]), do: {0.0, 0.0, 0.0}

  def price_corridor(points) do
    sorted = Enum.sort_by(points, & &1.price)

    {
      weighted_quantile(sorted, 0.25),
      weighted_quantile(sorted, 0.50),
      weighted_quantile(sorted, 0.75)
    }
  end

  @doc """
  `confidence_interval` = `{median − k·se, median + k·se}` where
  `se = σ/√n` and `k = #{@ci_k}` (≈95 % normal approx).

  The half-width is the standard error of the mean scaled by `k`. With a thin
  sample this band is wide (σ/√n large) and approximate — which is why a corridor
  also carries `coverage_confidence`. A single point (or empty) yields a
  degenerate `{median, median}` (no spread can be estimated). Lower bound is
  floored at 0.0 (a price/m² cannot be negative).
  """
  @spec confidence_interval([number()], number()) :: {float(), float()}
  def confidence_interval(prices, median) when is_list(prices) do
    n = length(prices)

    if n < 2 do
      {median * 1.0, median * 1.0}
    else
      se = std_dev(prices) / :math.sqrt(n)
      half = @ci_k * se
      {max(0.0, median - half) * 1.0, (median + half) * 1.0}
    end
  end

  @doc """
  `market_percentile/2` — percentile rank (0..100) of `value` within the
  `price_per_m2` of `observations`.

  Rank = `100 × (count of prices ≤ value) / total`. A value at or above every
  observed price ⇒ 100; below all ⇒ ~0. Used to position a BP price in the
  observed distribution. An empty observation set yields `nil` (fail-closed: no
  distribution, no rank — we do not invent a percentile).
  """
  @spec market_percentile(number(), [map()]) :: float() | nil
  def market_percentile(value, observations) when is_number(value) and is_list(observations) do
    prices =
      observations
      |> Enum.map(&to_float(fetch(&1, :price_per_m2)))
      |> Enum.filter(&(is_number(&1) and &1 > 0.0))

    case prices do
      [] -> nil
      _ -> round2(100.0 * Enum.count(prices, &(&1 <= value)) / length(prices))
    end
  end

  @doc """
  `relative_premium` — `(value − median)/median` when `value > median`, else 0.0.

  The fractional amount by which a price sits **above** the corridor median. A
  BP price above market reads as a premium that must be justified.
  """
  @spec relative_premium(number(), number()) :: float()
  def relative_premium(value, median)
      when is_number(value) and is_number(median) and median > 0.0 do
    if value > median, do: round4((value - median) / median), else: 0.0
  end

  def relative_premium(_value, _median), do: 0.0

  @doc """
  `relative_discount` — `(median − value)/median` when `value < median`, else 0.0.

  The fractional amount by which a price sits **below** the corridor median. A BP
  price below market is conservative.
  """
  @spec relative_discount(number(), number()) :: float()
  def relative_discount(value, median)
      when is_number(value) and is_number(median) and median > 0.0 do
    if value < median, do: round4((median - value) / median), else: 0.0
  end

  def relative_discount(_value, _median), do: 0.0

  # ===========================================================================
  # Pricing defensibility score (headline board metric)
  # ===========================================================================

  @doc """
  `pricing_defensibility_score` ∈ `[0,1]` — how well a BP `value` is supported by
  a price corridor. The headline metric a board sees.

  ## Formula

      score =
          #{@w_corridor} × corridor_support
        + #{@w_sample}   × sample_adequacy
        + #{@w_reliability} × source_reliability
        + #{@w_dispersion}  × dispersion_tightness

  Weights sum to 1.0, so the score stays in `[0,1]`. The four sub-signals:

  1. **corridor_support** — 1.0 when `value` is at or below the corridor median
     (a price the market fully supports — conservative), ramping down to 0.0 as
     `value` rises to / past `p75 + (p75 − median)` (one inter-quantile step above
     the upper quartile = "the market does not support this"). Between median and
     that ceiling it falls linearly. A value below median is *fully* supported
     (1.0): being cheaper than the market is never a defensibility problem.

  2. **sample_adequacy** = `coverage_confidence(n)` — the same sample-size curve
     `Competition` uses (hard-zero below #{@coverage_curve_min}, linear to full at
     #{@full_sample}). This is the coverage CURVE, not the audit adequacy floor
     (`PrismaticDd.RE.Constants.min_sample/0` = 8) — see the constant docs above.
     A corridor off 2 listings cannot defend anything.

  3. **source_reliability** = mean source reliability of the corridor's points.

  4. **dispersion_tightness** = `1 − min(1, dispersion)` where dispersion is
     σ/median. A tight market consensus (low dispersion) defends a price; an
     all-over-the-place market does not.

  Reads off a `t:kind_intel/0` (the corridor + its stats). Pure and
  deterministic. Fail-closed: a thin / unreliable / dispersed corridor yields a
  low score even when the value happens to sit under the median.
  """
  @spec pricing_defensibility_score(number(), map()) :: float()
  def pricing_defensibility_score(value, %{} = intel) when is_number(value) do
    {_p25, median, p75} = intel.price_corridor

    corridor_support = corridor_support(value, median, p75)
    sample_adequacy = clamp(intel.coverage_confidence)
    source_reliability = clamp(intel.mean_reliability)
    dispersion_tightness = clamp(1.0 - min(1.0, intel.dispersion))

    score =
      round4(
        clamp(
          @w_corridor * corridor_support +
            @w_sample * sample_adequacy +
            @w_reliability * source_reliability +
            @w_dispersion * dispersion_tightness
        )
      )

    # F2 (fail-closed): a corridor with no reliability backing cannot defend a
    # price. Zero the headline metric so a no-reliability corridor never reads as
    # defensible regardless of where the value happens to sit.
    if Map.get(intel, :reliability_floored?, false), do: 0.0, else: score
  end

  # corridor_support: 1.0 at/below median; 0.0 at/above (p75 + one IQ-step);
  # linear in between. Degenerate corridor (median ≤ 0) ⇒ 0.0 (no support basis).
  defp corridor_support(value, median, p75) when median > 0.0 do
    cond do
      value <= median ->
        1.0

      true ->
        step = max(p75 - median, median * 0.05)
        ceiling = p75 + step
        clamp((ceiling - value) / (ceiling - median))
    end
  end

  defp corridor_support(_value, _median, _p75), do: 0.0

  # ===========================================================================
  # Zone refinement (the geo-resolution fix the audit engine flagged)
  # ===========================================================================

  @doc """
  `zone_achievable/2` — compute the asking median **per competition zone** and
  return the achievable band off the tightest adequately-covered zone.

  This is the geo-resolution refinement Phase 8's audit flagged it needed: rather
  than a single broad-radius (10 km) asking median, we use `Competition`'s zone
  membership (250 m … 10 km concentric discs) to find the **tightest** zone whose
  `coverage_confidence` ≥ the documented low-confidence floor (`#{@coverage_floor}`)
  and use *that* zone's asking median as the primary comparable. Wider zones are
  the fallback when every inner zone is below the floor.

  The selected zone's asking median is mapped to an achievable band via the same
  `#{@realization_low}`–`#{@realization_high}` realization constants as
  `PrismaticDd.RE.Audit` — exactly the band the audit engine reasons against.

  ## Returns

      %{
        primary_zone_radius_m: pos_integer() | nil,
        asking_median: float(),
        achievable_band: {float(), float()},
        coverage_confidence: float(),
        fallback_used?: boolean(),
        sample_size: non_neg_integer()
      }

  Fail-closed: if **no** zone clears the floor (even the widest), `fallback_used?`
  is `true`, the widest non-empty zone is used as a last resort, and if there is
  genuinely no data the band is `{0.0, 0.0}` with `coverage_confidence: 0.0` — we
  never fabricate a price.
  """
  @spec zone_achievable(Competition.coords(), [map()]) :: map()
  def zone_achievable({_lat, _lon} = project_coords, observations) when is_list(observations) do
    listings = Enum.map(observations, &observation_to_listing/1)
    zones = Competition.analyze_zones(project_coords, listings)

    {selected, fallback?} = select_zone(zones)

    case selected do
      nil ->
        %{
          primary_zone_radius_m: nil,
          asking_median: 0.0,
          achievable_band: {0.0, 0.0},
          coverage_confidence: 0.0,
          fallback_used?: true,
          sample_size: 0
        }

      %ZoneMetrics{radius_m: radius_m, coverage_confidence: conf} ->
        in_zone =
          observations
          |> Enum.filter(&asking?/1)
          |> Enum.filter(&within_one?(&1, project_coords, radius_m))

        asking_median = plain_median(in_zone_prices(in_zone))

        %{
          primary_zone_radius_m: radius_m,
          asking_median: round2(asking_median),
          achievable_band:
            {round2(asking_median * @realization_low), round2(asking_median * @realization_high)},
          coverage_confidence: round4(conf),
          fallback_used?: fallback?,
          sample_size: length(in_zone)
        }
    end
  end

  # Pick the tightest (smallest-radius) zone whose coverage_confidence ≥ floor.
  # zones come smallest → largest from analyze_zones/2, so the first that clears
  # the floor IS the tightest. fallback? is false in that case. If none clears
  # the floor, fall back to the widest zone that has any sample (fallback? true);
  # if even that is empty, return {nil, true}.
  defp select_zone(zones) do
    case Enum.find(zones, fn z -> z.coverage_confidence >= @coverage_floor end) do
      %ZoneMetrics{} = z ->
        {z, false}

      nil ->
        widest_with_sample =
          zones
          |> Enum.filter(&(&1.sample_size > 0))
          |> List.last()

        {widest_with_sample, true}
    end
  end

  # ===========================================================================
  # Evidence helpers — filtering, weighting, statistics (pure)
  # ===========================================================================

  # An observation is usable iff it carries a positive price_per_m2 and (when a
  # segment filter is given) a matching segment. Price kind is NOT filtered here
  # — kinds are separated downstream, never dropped.
  defp usable?(obs, segment) do
    price = to_float(fetch(obs, :price_per_m2))
    is_number(price) and price > 0.0 and segment_match?(segment, obs)
  end

  defp segment_match?(nil, _obs), do: true

  defp segment_match?(segment, obs) do
    case fetch(obs, :segment) do
      nil -> true
      obs_seg -> String.downcase(to_string(segment)) == String.downcase(to_string(obs_seg))
    end
  end

  defp asking?(obs), do: fetch(obs, :price_kind) == :asking

  # Build a reliability-weighted evidence point from an observation + its source
  # profile. Reliability: source-profile reliability when available, else the
  # observation's own confidence, else neutral 0.5 (never silently 1.0).
  defp weighted_point(obs, profile_index) do
    price = to_float(fetch(obs, :price_per_m2))

    if is_number(price) and price > 0.0 do
      source_id = fetch(obs, :source_id)
      profile = Map.get(profile_index, source_id)

      reliability =
        cond do
          profile && is_number(fetch(profile, :reliability)) -> fetch(profile, :reliability)
          is_number(fetch(obs, :confidence)) -> to_float(fetch(obs, :confidence))
          true -> 0.5
        end

      %{price: price, reliability: clamp(reliability)}
    end
  end

  defp index_profiles(profiles) do
    Map.new(profiles, fn p -> {fetch(p, :source_id), p} end)
  end

  # Reliability-weighted quantile: walk price-sorted points accumulating weight,
  # return the price where cumulative weight first crosses q × total_weight. Falls
  # back to a plain quantile position when total weight is non-positive.
  defp weighted_quantile([], _q), do: 0.0

  defp weighted_quantile(sorted, q) do
    total_weight = sorted |> Enum.map(& &1.reliability) |> Enum.sum()

    if total_weight <= 0.0 do
      plain_quantile(Enum.map(sorted, & &1.price), q)
    else
      threshold = total_weight * q
      walk_weighted_quantile(sorted, threshold, 0.0)
    end
  end

  defp walk_weighted_quantile([%{price: price}], _threshold, _acc), do: price

  defp walk_weighted_quantile([%{price: price, reliability: w} | rest], threshold, acc) do
    new_acc = acc + w
    if new_acc >= threshold, do: price, else: walk_weighted_quantile(rest, threshold, new_acc)
  end

  defp plain_quantile([], _q), do: 0.0

  defp plain_quantile(values, q) do
    sorted = Enum.sort(values)
    n = length(sorted)
    idx = min(n - 1, max(0, round(q * (n - 1))))
    Enum.at(sorted, idx) * 1.0
  end

  defp plain_median([]), do: 0.0

  defp plain_median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 1 do
      Enum.at(sorted, mid) * 1.0
    else
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
    end
  end

  defp in_zone_prices(observations) do
    observations
    |> Enum.map(&to_float(fetch(&1, :price_per_m2)))
    |> Enum.filter(&(is_number(&1) and &1 > 0.0))
  end

  # Relative dispersion = sample std-dev / median (σ/median), the
  # coefficient-of-variation-style spread the confidence/defensibility use.
  defp relative_dispersion(prices) do
    median = plain_median(prices)
    if median <= 0.0, do: 0.0, else: clamp_nonneg(std_dev(prices) / median)
  end

  defp std_dev([]), do: 0.0
  defp std_dev([_one]), do: 0.0

  # Sample standard deviation (Bessel-corrected, ÷ (n-1)). confidence_interval/2
  # uses σ as a sample standard error (σ/√n); dividing by n (population) would
  # understate the spread and yield a CI that is too narrow — over-confident on
  # thin data. The n<2 guard above returns a degenerate {median, median} CI.
  defp std_dev(values) do
    n = length(values)
    m = mean(values)

    values
    |> Enum.map(fn v -> (v - m) * (v - m) end)
    |> Enum.sum()
    |> Kernel./(n - 1)
    |> :math.sqrt()
  end

  defp mean([]), do: 0.0
  defp mean(values), do: Enum.sum(values) / length(values)

  # Sample-size coverage confidence — identical shape to Competition's curve.
  # Uses @coverage_curve_min (5, the curve knee), NOT the audit adequacy floor (8).
  defp coverage_confidence(n) when is_integer(n) and n < @coverage_curve_min, do: 0.0
  defp coverage_confidence(n) when is_integer(n) and n >= @full_sample, do: 1.0

  defp coverage_confidence(n) when is_integer(n) do
    span = @full_sample - @coverage_curve_min
    clamp((n - @coverage_curve_min) / span)
  end

  # Map an observation into a Competition pure-core listing (only lat/lon/segment
  # are needed; developer/status are nil — same as Competition's own connector
  # mapping). This lets zone_achievable reuse analyze_zones/2 for membership.
  defp observation_to_listing(obs) do
    %{
      lat: to_float(fetch(obs, :lat)),
      lon: to_float(fetch(obs, :lon)),
      price_per_m2: to_float(fetch(obs, :price_per_m2)),
      segment: fetch(obs, :segment),
      developer: nil,
      status: nil
    }
  end

  defp within(observations, {clat, clon}, radius_m) do
    Enum.filter(observations, fn obs ->
      lat = to_float(fetch(obs, :lat))
      lon = to_float(fetch(obs, :lon))

      is_number(lat) and is_number(lon) and
        Competition.haversine_m(clat, clon, lat, lon) <= radius_m
    end)
  end

  defp within_one?(obs, {clat, clon}, radius_m) do
    lat = to_float(fetch(obs, :lat))
    lon = to_float(fetch(obs, :lon))

    is_number(lat) and is_number(lon) and
      Competition.haversine_m(clat, clon, lat, lon) <= radius_m
  end

  # Resolve the project_zone primary comparable radius via zone selection.
  defp primary_zone(coords, base) do
    asking = Enum.filter(base, &asking?/1)
    listings = Enum.map(asking, &observation_to_listing/1)
    zones = Competition.analyze_zones(coords, listings)

    case select_zone(zones) do
      {nil, _} ->
        :no_zone

      {%ZoneMetrics{radius_m: r, coverage_confidence: c}, fallback?} ->
        {:ok, r, round4(c), fallback?}
    end
  end

  # --- generic accessors / numeric coercion ----------------------------------

  defp fetch(%{__struct__: _} = struct, key), do: Map.get(struct, key)

  defp fetch(map, key) when is_map(map),
    do: Map.get(map, key) || Map.get(map, to_string(key))

  defp fetch(_other, _key), do: nil

  defp to_float(nil), do: nil
  defp to_float(%Decimal{} = d), do: Decimal.to_float(d)
  defp to_float(n) when is_integer(n), do: n * 1.0
  defp to_float(n) when is_float(n), do: n
  defp to_float(_), do: nil

  defp clamp(v) when is_number(v) and v < 0.0, do: 0.0
  defp clamp(v) when is_number(v) and v > 1.0, do: 1.0
  defp clamp(v) when is_number(v), do: v * 1.0
  defp clamp(_), do: 0.0

  defp clamp_nonneg(v) when is_number(v) and v < 0.0, do: 0.0
  defp clamp_nonneg(v) when is_number(v), do: v * 1.0
  defp clamp_nonneg(_), do: 0.0

  defp round2(n) when is_number(n), do: Float.round(n * 1.0, 2)
  defp round2(n), do: n

  defp round4(n) when is_number(n), do: Float.round(n * 1.0, 4)
  defp round4(n), do: n
end
