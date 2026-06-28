defmodule PrismaticDd.RE.Audit do
  @moduledoc """
  Business-plan audit engine — the central capability of Prismatic DD (Phase 8).

  Confronts every business-plan assumption with external market reality and
  yields a **board-defensible status** plus a vector of six scores. The scoring
  path is **pure and deterministic**: identical inputs always produce an
  identical `%AuditResult{}`, with no database access, no clock, and no
  randomness. This is a hard requirement — the same BP audited twice must give a
  board the same answer, byte-for-byte.

  ## The asking ≠ achievable separation (why this engine exists)

  A naive reader compares the BP's price against listed *asking* prices and
  declares victory. That is wrong: asking prices are not what developers
  *realize*. New-build CZ residential transacts **below** the asking line after
  negotiation, incentives, and time-on-market discounting. The engine therefore
  derives an *achievable band* from the asking consensus using a documented
  realization factor (`@realization_low`/`@realization_high`) and positions the
  assumption against that band — never against raw asking prices.

  ## Fail-closed (anti-hallucination)

  Missing evidence never becomes silent support. A category with no usable
  observations resolves to `:unsupported` with `evidence_score = 0.0` and a high
  `uncertainty_score`. The engine **never fabricates** a price, a sample size, or
  a support signal. When in doubt it downgrades (`:weak`/`:unsupported`), it does
  not proceed.

  ## Pure vs. orchestration

  - `audit_assumption/3` — pure scoring. No I/O. Independently testable.
  - `run_for_version/1` — orchestration. Loads data via `PrismaticDd.RE`,
    calls `audit_assumption/3`, optionally persists evidence edges via
    `PrismaticDd.RE.Graph.add_edge/1`, and updates assumption rows. All DB work
    is isolated here so the scoring core stays deterministic and DB-free.

  ## The six scores (all ∈ `[0.0, 1.0]`)

  | score                   | meaning                                                        |
  |-------------------------|----------------------------------------------------------------|
  | `evidence_score`        | how much usable, reliable, well-covered evidence exists        |
  | `contradiction_score`   | how far the value exceeds the achievable ceiling (0 = at/below)|
  | `confidence_score`      | reliability × dispersion-tightness × freshness                 |
  | `risk_score`            | downside capital risk if the assumption proves false           |
  | `uncertainty_score`     | dispersion + thin-sample + bias + low-resolution               |
  | `approval_impact_score` | board-approval weight of this category (pricing/absorption hi) |

  Each formula is documented at its private helper below.
  """

  alias PrismaticDd.RE.Constants
  alias PrismaticDd.RE.EvidenceRef
  alias PrismaticDd.RE.Graph
  alias PrismaticDd.RE.Price
  alias PrismaticDd.RE.Schemas.BusinessPlanAssumption
  alias PrismaticDd.RE.Schemas.MarketObservation
  alias PrismaticDd.RE.Schemas.SourceProfile

  require Logger

  # --- Documented constants --------------------------------------------------
  #
  # Single source of truth: the realization band, sample floor, and contradiction
  # tolerance all live in `PrismaticDd.RE.Constants` (shared with Price + Report).
  # They are pulled into module attributes here purely so they can be used in
  # guards and doc interpolation — the *value* is owned by Constants, never
  # re-declared. See `PrismaticDd.RE.Constants` for the full rationale of each.

  # Asking → achievable realization band for CZ residential new-build
  # (achievable_low = consensus × 0.90, achievable_high = consensus × 0.97).
  @realization_low Constants.realization_low()
  @realization_high Constants.realization_high()

  # Minimum sample size for an evidence base to count as "adequate". Below this
  # the strongest a pricing assumption can earn is `:weak`.
  @min_sample Constants.min_sample()

  # Slack above `achievable_high` before we call an assumption `:contradicted`.
  @tolerance Constants.tolerance()

  # Saturation constant for the sample-size evidence curve `1 - exp(-n/k)`.
  # k = 10 ⇒ n=8 → ~0.55, n=20 → ~0.86, n=35 → ~0.97. Picks up usable evidence
  # quickly but never reaches 1.0 on sample alone.
  @evidence_saturation_k 10.0

  # Per-category board-approval impact. Pricing and absorption directly drive GDV
  # and therefore the investment decision (high ≈ 0.9). Timing/financing are
  # serious but second-order (medium). Construction/market/demand/capital default
  # to a moderate weight. Documented table — not heuristic.
  @approval_impact %{
    pricing: 0.9,
    absorption: 0.9,
    velocity: 0.75,
    timing: 0.6,
    financing: 0.6,
    construction: 0.55,
    market: 0.7,
    demand: 0.7,
    capital: 0.65
  }
  @approval_impact_default 0.6

  # Categories the engine scores against price observations. Everything else takes
  # the principled fail-closed default path until per-category evidence wiring
  # lands (documented follow-up).
  @pricing_categories [:pricing]

  # Default ceiling on :asking market observations loaded per audit run. Explicit
  # and overridable via the :market_observation_limit option; hitting it is logged
  # (see load_market_observations/1) so a truncated sample is never silent.
  @default_observation_limit 5_000

  defmodule AuditResult do
    @moduledoc """
    Deterministic verdict for a single audited assumption.

    Carries the resolved `status`, the six `[0.0, 1.0]` scores, the derived
    `achievable_band` (`{low, high}` in the assumption's unit, or `nil` when no
    band could be derived), a human-readable `rationale`, and a structured
    `evidence_summary` (sample size, consensus, weighted reliability, dispersion)
    so a board can see exactly what drove the verdict.
    """

    @type t :: %__MODULE__{
            status: PrismaticDd.RE.Audit.status(),
            evidence_score: float(),
            contradiction_score: float(),
            confidence_score: float(),
            risk_score: float(),
            uncertainty_score: float(),
            approval_impact_score: float(),
            achievable_band: {float(), float()} | nil,
            rationale: String.t(),
            evidence_summary: map()
          }

    @enforce_keys [
      :status,
      :evidence_score,
      :contradiction_score,
      :confidence_score,
      :risk_score,
      :uncertainty_score,
      :approval_impact_score,
      :achievable_band,
      :rationale,
      :evidence_summary
    ]
    defstruct [
      :status,
      :evidence_score,
      :contradiction_score,
      :confidence_score,
      :risk_score,
      :uncertainty_score,
      :approval_impact_score,
      :achievable_band,
      :rationale,
      :evidence_summary
    ]
  end

  @typedoc "Resolved audit status, mirroring the BP assumption status enum."
  @type status :: :verified | :supported | :weak | :unsupported | :contradicted

  # ===========================================================================
  # Pure scoring path
  # ===========================================================================

  @doc """
  Audits one assumption against market observations and source profiles. Pure.

  Returns an `%AuditResult{}`. Same inputs ⇒ same output, always. No I/O.

  ## Arguments

    * `assumption` — a `BusinessPlanAssumption` struct (or compatible map with
      `:category`, `:value`, `:unit`, `:segment`/label). `value` may be a
      `Decimal`, integer, or float; it is normalized to a float.
    * `observations` — a list of `MarketObservation` structs (or compatible
      maps). Only observations whose `segment` matches the assumption (when an
      assumption segment is given) and that carry a usable `price_per_m2` are
      considered. For pricing, only `:asking` observations form the asking
      consensus — that is the input to the realization band.
    * `source_profiles` — a list of `SourceProfile` structs (or maps), used to
      look up per-source `reliability`/`freshness`/`coverage`/`bias`/`resolution`
      by `source_id`. Profiles absent from this list are treated conservatively
      (reliability via the observation's own `confidence`, quality defaults).

  ## Pricing logic (`category: :pricing`)

  1. `asking_consensus` = **reliability-weighted median** of matching `:asking`
     observation `price_per_m2`, weight = source reliability (see
     `weighted_median/1`).
  2. `achievable_band` = `{consensus × #{@realization_low}, consensus × #{@realization_high}}`.
  3. status by position of `value` vs. band (see `classify_pricing/5`).

  ## Geo-refined band (`opts[:project_coords]`) — Phase 12 wiring

  When `opts` carries `:project_coords` (a `{lat, lon}` tuple), the achievable
  band is taken from `PrismaticDd.RE.Price.zone_achievable/2` — the **tightest
  adequately-covered competition zone** around the project — INSTEAD of the flat
  broad-radius consensus. This is the geo-resolution the price engine handed off:
  not a 10 km median, but the smallest ring whose coverage clears the documented
  floor. The band, asking consensus, and sample size printed and scored against
  then all come from that one zone computation — a single source of truth.

  **Fail-closed cap:** when the zone result is itself a wide-zone fallback
  (`fallback_used? == true` — every inner zone was too thin), the comparable is
  too coarse to fully rely on, so the status is **capped at `:weak`**: it never
  reaches `:supported`/`:verified` off a fallback zone. The evidence-quality
  scores (`evidence_score`, `confidence_score`, `uncertainty_score`) still come
  from the full matching point set — the geo refinement narrows *which band* the
  value is judged against, it does not discard the broader evidence signal.

  Without `:project_coords` the flat consensus path is used unchanged (the
  documented fallback), so every existing 3-arg caller is unaffected.

  ## Non-pricing categories

  Fail-closed default path (see `default_non_pricing/2`): no observations mapped
  to the category ⇒ `:unsupported`, `evidence_score = 0.0`, high
  `uncertainty_score`. Richer per-category evidence wiring is a documented
  follow-up; the engine never invents support in the meantime.
  """
  @spec audit_assumption(
          BusinessPlanAssumption.t() | map(),
          [MarketObservation.t() | map()],
          [SourceProfile.t() | map()],
          keyword()
        ) :: AuditResult.t()
  def audit_assumption(assumption, observations, source_profiles, opts \\ [])
      when is_list(observations) and is_list(source_profiles) and is_list(opts) do
    category = fetch(assumption, :category)
    profile_index = index_profiles(source_profiles)

    if category in @pricing_categories do
      audit_pricing(assumption, observations, profile_index, opts)
    else
      default_non_pricing(assumption, category)
    end
  end

  # --- Pricing path ----------------------------------------------------------

  defp audit_pricing(assumption, observations, profile_index, opts) do
    # The assumption value column is nullable (re_business_plan_assumptions.value)
    # and not in the changeset's required fields, so `value` can legitimately be
    # nil. A nil value cannot be compared against the achievable band (`nil > high`
    # would raise ArgumentError downstream), so we fail closed here rather than
    # crash the whole audit run.
    case to_float(fetch(assumption, :value)) do
      nil ->
        no_value_result(:pricing)

      value ->
        segment = fetch(assumption, :segment) || fetch(assumption, :label)

        usable =
          observations
          |> Enum.filter(&pricing_observation?(&1, segment))
          |> Enum.map(&weighted_point(&1, profile_index))
          |> Enum.reject(&is_nil/1)

        case usable do
          [] ->
            no_observations_result(value, :pricing)

          points ->
            band_source = resolve_band(observations, points, segment, opts)
            score_pricing(value, points, :pricing, band_source)
        end
    end
  end

  # Resolve the achievable band — geo-refined (zone_achievable) when project
  # coords are given and the zone yields a usable band, else the flat consensus.
  # A `%{low, high, consensus, sample_size, coverage_confidence, fallback_used?,
  # source}` map is returned and threaded through so the band, consensus, and
  # sample size are COMPUTED ONCE (single source of truth across price/audit/
  # report). Fail-closed: any geo path that cannot produce a positive band falls
  # back to the flat consensus rather than fabricating a number.
  defp resolve_band(observations, points, segment, opts) do
    case Keyword.get(opts, :project_coords) do
      {_lat, _lon} = coords ->
        zone_band(coords, observations, segment) || flat_band(points)

      _ ->
        flat_band(points)
    end
  end

  defp flat_band(points) do
    {consensus, floored?} = weighted_median_floored(points)

    %{
      low: consensus * @realization_low,
      high: consensus * @realization_high,
      consensus: consensus,
      sample_size: length(points),
      coverage_confidence: nil,
      fallback_used?: false,
      reliability_floored?: floored?,
      source: :flat_consensus
    }
  end

  # Geo-refined band off the tightest adequately-covered zone. Filters the
  # observations to the assumption's segment first (so the zone median is built
  # from the same comparable the flat path uses), then defers entirely to
  # Price.zone_achievable/2 — the single geo authority. Returns nil (⇒ flat
  # fallback) when no zone produced a positive band, so we never invent a price.
  defp zone_band(coords, observations, segment) do
    scoped = Enum.filter(observations, &pricing_observation?(&1, segment))

    case Price.zone_achievable(coords, scoped) do
      %{achievable_band: {low, high}} = zone when low > 0.0 and high > 0.0 ->
        %{
          low: low,
          high: high,
          consensus: zone.asking_median,
          sample_size: zone.sample_size,
          coverage_confidence: zone.coverage_confidence,
          fallback_used?: zone.fallback_used? == true,
          # The zone median is a deliberate plain (geo-scoped) median, not a
          # reliability-weighted one, so the reliability-floor concept does not
          # apply on this path; the fallback_used? flag already governs its cap.
          reliability_floored?: false,
          source: {:zone, zone.primary_zone_radius_m}
        }

      _ ->
        nil
    end
  end

  # A `point` is `%{price: float, reliability: float, freshness, coverage, bias,
  # resolution}` — the per-observation evidence atom the scorers consume.
  defp score_pricing(value, points, category, band_source) do
    prices = Enum.map(points, & &1.price)
    reliabilities = Enum.map(points, & &1.reliability)

    asking_consensus = band_source.consensus
    achievable_low = band_source.low
    achievable_high = band_source.high
    band = {achievable_low, achievable_high}

    # Two distinct sample sizes (F3):
    #   * band_n  — the sample that *defines the achievable band*. On the flat path
    #     this is the full matching set; when geo-refined it is the (often much
    #     smaller) zone sample. This is what the band actually rests on.
    #   * full_n  — the full matching point set used for the reliability/freshness/
    #     bias/resolution means.
    # Evidence/uncertainty MUST reflect band_n, not full_n: otherwise a 40-point
    # matching set could keep evidence_score high (auditor satisfied) while the
    # band rests on 4 zone listings. We score the evidence quality against the
    # sample that defines the band — fail-closed against band-by-omission.
    band_n = band_source.sample_size
    full_n = length(points)

    # weighted_reliability is the plain mean of the per-point source reliabilities
    # — the average trustworthiness of the evidence base. It must NOT be
    # self-weighted (Σr²/Σr), which mathematically inflates the value toward the
    # high reliabilities and would over-promote :weak→:supported / :unsupported→
    # :verified on a mixed-reliability set. Fail-closed: average, never inflate.
    weighted_reliability = mean(reliabilities)
    dispersion = relative_dispersion(prices)
    mean_reliability = weighted_reliability
    mean_freshness = mean(Enum.map(points, & &1.freshness))
    mean_coverage = mean(Enum.map(points, & &1.coverage))
    mean_bias = mean(Enum.map(points, & &1.bias))
    mean_resolution = mean(Enum.map(points, & &1.resolution))

    # F2: when the consensus median had no usable reliability weight (total weight
    # ≤ 0), the value is a plain-median fallback presented as a weighted consensus.
    # That cannot stand as adequate evidence — force adequate? false (status caps
    # at :weak) and surface the flag so Report/Board can show it.
    reliability_floored? = Map.get(band_source, :reliability_floored?, false)

    adequate? =
      band_n >= @min_sample and weighted_reliability >= 0.5 and dispersion <= 0.20 and
        not reliability_floored?

    status =
      classify_pricing(value, achievable_low, achievable_high, band_n, %{
        weighted_reliability: weighted_reliability,
        adequate?: adequate?,
        cap_weak?: band_source.fallback_used? or reliability_floored?
      })

    # Evidence-quality curves use band_n (the band-defining sample) — see F3 note.
    evidence_score = evidence_score(band_n, mean_reliability, mean_coverage)
    contradiction_score = contradiction_score(value, achievable_high)
    confidence_score = confidence_score(weighted_reliability, dispersion, mean_freshness)
    risk_score = risk_score(value, achievable_high, category)
    uncertainty_score = uncertainty_score(dispersion, band_n, mean_bias, mean_resolution)
    approval_impact_score = approval_impact_score(category)

    summary = %{
      sample_size: band_n,
      band_n: band_n,
      full_n: full_n,
      asking_consensus: round2(asking_consensus),
      achievable_low: round2(achievable_low),
      achievable_high: round2(achievable_high),
      weighted_reliability: round4(weighted_reliability),
      mean_reliability: round4(mean_reliability),
      price_dispersion: round4(dispersion),
      value: round2(value),
      band_source: band_source.source,
      band_coverage_confidence: band_source.coverage_confidence,
      band_fallback_used?: band_source.fallback_used?,
      reliability_floored?: reliability_floored?
    }

    %AuditResult{
      status: status,
      evidence_score: evidence_score,
      contradiction_score: contradiction_score,
      confidence_score: confidence_score,
      risk_score: risk_score,
      uncertainty_score: uncertainty_score,
      approval_impact_score: approval_impact_score,
      achievable_band: {round2(achievable_low), round2(achievable_high)},
      rationale: pricing_rationale(status, value, band, summary),
      evidence_summary: summary
    }
  end

  # Status decision, exactly per spec. `value` ≤ achievable_low and well-evidenced
  # ⇒ conservative & verified; inside band & adequate ⇒ supported; inside band but
  # thin ⇒ weak; above high × (1+tol) ⇒ contradicted. `cap_weak?` (a fallback
  # zone) caps the result at :weak — a too-coarse comparable can never read as
  # fully supported/verified.
  defp classify_pricing(value, achievable_low, achievable_high, n, meta) do
    %{weighted_reliability: wr, adequate?: adequate?} = meta
    cap_weak? = Map.get(meta, :cap_weak?, false)
    contradiction_ceiling = achievable_high * (1.0 + @tolerance)

    cond do
      value > contradiction_ceiling ->
        :contradicted

      # Fallback-zone comparable: too coarse to certify. Cap at :weak for any
      # value still within the (possibly wide) band.
      cap_weak? ->
        :weak

      value <= achievable_low and n >= @min_sample and wr >= 0.5 ->
        :verified

      value <= achievable_high and adequate? ->
        :supported

      value <= contradiction_ceiling ->
        # Within / just-above band but evidence is thin (sample, reliability, or
        # dispersion). Fail-closed downgrade — never claim support we can't back.
        :weak

      true ->
        :weak
    end
  end

  defp no_observations_result(_value, category) do
    %AuditResult{
      status: :unsupported,
      evidence_score: 0.0,
      contradiction_score: 0.0,
      confidence_score: 0.0,
      risk_score: 0.0,
      uncertainty_score: 1.0,
      approval_impact_score: approval_impact_score(category),
      achievable_band: nil,
      rationale:
        "No usable market observations matched this assumption's segment. " <>
          "Fail-closed: status :unsupported, evidence 0.0, uncertainty 1.0. " <>
          "The engine does not fabricate a price or support signal.",
      evidence_summary: %{sample_size: 0, reason: :no_usable_observations}
    }
  end

  # Fail-closed result for a pricing assumption that carries no numeric value.
  # Without a value there is nothing to position against the achievable band, so
  # the engine refuses to manufacture a support or contradiction signal.
  defp no_value_result(category) do
    %AuditResult{
      status: :unsupported,
      evidence_score: 0.0,
      contradiction_score: 0.0,
      confidence_score: 0.0,
      risk_score: 0.0,
      uncertainty_score: 1.0,
      approval_impact_score: approval_impact_score(category),
      achievable_band: nil,
      rationale:
        "Assumption carries no numeric value to audit. " <>
          "Fail-closed: status :unsupported, evidence 0.0, uncertainty 1.0. " <>
          "The engine does not position a missing value against the achievable band.",
      evidence_summary: %{sample_size: 0, reason: :no_assumption_value}
    }
  end

  # --- Non-pricing default path ----------------------------------------------

  # Principled fail-closed default for categories without wired evidence. Never
  # invents support: no mapped observations ⇒ :unsupported, evidence 0, high
  # uncertainty. Per-category evidence wiring (velocity/absorption/market/...) is
  # a documented follow-up.
  defp default_non_pricing(assumption, category) do
    %AuditResult{
      status: :unsupported,
      evidence_score: 0.0,
      contradiction_score: 0.0,
      confidence_score: 0.0,
      risk_score: 0.0,
      uncertainty_score: 0.9,
      approval_impact_score: approval_impact_score(category),
      achievable_band: nil,
      rationale:
        "Category #{inspect(category)} has no wired market-evidence path yet. " <>
          "Fail-closed: status :unsupported, evidence 0.0, uncertainty 0.9. " <>
          "Per-category evidence wiring is a documented follow-up; until then the " <>
          "engine refuses to manufacture support.",
      evidence_summary: %{
        sample_size: 0,
        category: category,
        label: fetch(assumption, :label),
        reason: :category_not_wired
      }
    }
  end

  # ===========================================================================
  # Score formulas (each ∈ [0,1], deterministic)
  # ===========================================================================

  # evidence_score = (1 - exp(-n/k)) × mean_reliability × coverage
  #
  # Saturating in sample size (more data helps with diminishing returns), scaled
  # by how reliable and how broad-coverage the sources are. Thin/low-reliability/
  # narrow evidence ⇒ low score even if the value looks fine.
  @doc false
  @spec evidence_score(non_neg_integer(), float(), float()) :: float()
  def evidence_score(n, mean_reliability, coverage) do
    saturation = 1.0 - :math.exp(-n / @evidence_saturation_k)
    clamp(saturation * mean_reliability * coverage)
  end

  # contradiction_score: 0 at/below achievable_high, → 1 as value exceeds it.
  # Uses the relative overshoot saturated at 1.0, aligned with
  # `Confidence.contradiction_weight` semantics (a magnitude of conflict). When
  # value ≤ high there is no contradiction signal.
  @doc false
  @spec contradiction_score(float(), float()) :: float()
  def contradiction_score(value, achievable_high) when achievable_high > 0.0 do
    if value <= achievable_high do
      0.0
    else
      overshoot = (value - achievable_high) / achievable_high
      # 25 % over the ceiling already reads as full contradiction.
      clamp(overshoot / 0.25)
    end
  end

  def contradiction_score(_value, _achievable_high), do: 0.0

  # confidence_score = weighted_reliability × (1 - dispersion_penalty) × freshness
  #
  # dispersion_penalty grows with σ/median (capped at 1.0). Tight, reliable, fresh
  # evidence ⇒ high confidence.
  @doc false
  @spec confidence_score(float(), float(), float()) :: float()
  def confidence_score(weighted_reliability, dispersion, freshness) do
    dispersion_penalty = clamp(dispersion)
    clamp(weighted_reliability * (1.0 - dispersion_penalty) * freshness)
  end

  # risk_score: downside capital risk if the assumption is false. The gap of the
  # value ABOVE achievable_high (relative) is the capital at risk — an over-priced
  # assumption that doesn't sell. Scaled by category approval impact (pricing is
  # high-impact). At/below the ceiling there is no downside-from-overshoot.
  @doc false
  @spec risk_score(float(), float(), atom()) :: float()
  def risk_score(value, achievable_high, category) when achievable_high > 0.0 do
    relative_gap =
      if value <= achievable_high do
        0.0
      else
        clamp((value - achievable_high) / achievable_high / 0.25)
      end

    clamp(relative_gap * approval_impact_score(category))
  end

  def risk_score(_value, _achievable_high, _category), do: 0.0

  # uncertainty_score: rises with price dispersion (σ/median), thin sample, source
  # bias, and low resolution. Weighted blend of the four, each in [0,1].
  #   dispersion (0.40) + thin-sample (0.30) + bias (0.15) + low-resolution (0.15)
  @doc false
  @spec uncertainty_score(float(), non_neg_integer(), float(), float()) :: float()
  def uncertainty_score(dispersion, n, bias, resolution) do
    thin_sample = clamp(1.0 - (1.0 - :math.exp(-n / @evidence_saturation_k)))
    low_resolution = clamp(1.0 - resolution)

    clamp(
      0.40 * clamp(dispersion) + 0.30 * thin_sample + 0.15 * clamp(bias) + 0.15 * low_resolution
    )
  end

  # approval_impact_score: documented per-category table. Pricing/absorption high.
  @doc false
  @spec approval_impact_score(atom()) :: float()
  def approval_impact_score(category) do
    Map.get(@approval_impact, category, @approval_impact_default)
  end

  # ===========================================================================
  # Orchestration (DB) — isolated from the pure path
  # ===========================================================================

  @doc """
  Audits every assumption in a BP version, persists evidence edges, updates rows.

  This is the impure orchestration layer. It:

    1. Loads assumptions via `PrismaticDd.RE.list_assumptions/1`, observations via
       `PrismaticDd.RE.list_market_observations/0`, and source profiles via the
       repo. **Fail-closed**: a missing/empty assumption set returns
       `{:error, :no_assumptions}` — it never invents work.
    2. For each assumption calls the pure `audit_assumption/3`.
    3. Optionally persists `observation → assumption` evidence edges
       (`:supports` when status ∈ verified/supported, `:contradicts` when
       `:contradicted`) via `PrismaticDd.RE.Graph.add_edge/1`, each carrying a
       valid `EvidenceRef`. Edges that fail the graph's fail-closed write rules
       are skipped and logged, never forced.
    4. Updates each assumption row with `status` + the six scores via
       `PrismaticDd.RE.update_assumption/2`.

  Returns `{:ok, [%{assumption_id, result, updated?}]}` or `{:error, reason}`.

  The pure scoring is unaffected by any DB failure here — that is the whole point
  of the split. Tests cover `audit_assumption/3` with zero DB.

  ## Options

    * `:persist_edges` (default `true`) — when `false`, skips edge creation.
    * `:retrieved_at` (default `DateTime.utc_now/0`) — stamp for evidence refs.
  """
  @spec run_for_version(Ecto.UUID.t(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  def run_for_version(business_plan_version_id, opts \\ [])
      when is_binary(business_plan_version_id) do
    persist_edges? = Keyword.get(opts, :persist_edges, true)
    retrieved_at = Keyword.get(opts, :retrieved_at, DateTime.utc_now())

    assumptions = PrismaticDd.RE.list_assumptions(business_plan_version_id)

    case assumptions do
      [] ->
        {:error, :no_assumptions}

      assumptions ->
        observations = load_market_observations(opts)
        profiles = load_source_profiles()

        results =
          Enum.map(assumptions, fn assumption ->
            result = audit_assumption(assumption, observations, profiles)

            if persist_edges? do
              persist_edges(assumption, observations, result, retrieved_at)
            end

            updated? = update_assumption_row(assumption, result)

            %{assumption_id: assumption.id, result: result, updated?: updated?}
          end)

        {:ok, results}
    end
  end

  # Both the pricing path (pricing_observation?/2) and edge persistence consume
  # ONLY :asking observations, and non-pricing categories ignore observations
  # entirely. Scoping the query to :asking spends the row budget exclusively on
  # usable evidence instead of loading (and discarding) sold/rent rows. The limit
  # is explicit and overridable; hitting it is surfaced rather than silently
  # swallowed, so a truncated achievable band never masquerades as full coverage.
  defp load_market_observations(opts) do
    limit = Keyword.get(opts, :market_observation_limit, @default_observation_limit)

    # list_market_observations/1 takes an options keyword (see re.ex:
    # `def list_market_observations(opts \\ [])`) and already supports :price_kind
    # and :limit filters; the previous arity-0 call relied on its defaults.
    observations = PrismaticDd.RE.list_market_observations(price_kind: :asking, limit: limit)

    if length(observations) >= limit do
      Logger.warning(
        "[Audit] market-observation query returned the #{limit}-row limit; the " <>
          "achievable band may rest on a truncated sample. Pass " <>
          ":market_observation_limit to widen the window."
      )
    end

    observations
  end

  defp load_source_profiles do
    PrismaticDd.RE.repo().all(SourceProfile)
  rescue
    e in [Ecto.QueryError, DBConnection.ConnectionError] ->
      Logger.warning("[Audit] could not load source profiles: #{inspect(e)}")
      []
  end

  defp update_assumption_row(assumption, %AuditResult{} = result) do
    attrs = %{
      status: result.status,
      evidence_score: result.evidence_score,
      contradiction_score: result.contradiction_score,
      confidence_score: result.confidence_score,
      risk_score: result.risk_score,
      uncertainty_score: result.uncertainty_score,
      approval_impact_score: result.approval_impact_score
    }

    case PrismaticDd.RE.update_assumption(assumption, attrs) do
      {:ok, _row} ->
        true

      {:error, changeset} ->
        Logger.warning(
          "[Audit] failed to update assumption #{assumption.id}: #{inspect(changeset.errors)}"
        )

        false
    end
  end

  # Persist observation→assumption edges with provenance. Edge type follows the
  # verdict. Each edge gets a valid EvidenceRef; the graph's own fail-closed rules
  # (valid ref, typed-edge invariant) are the final gate — anything they reject is
  # skipped, never forced.
  defp persist_edges(assumption, observations, %AuditResult{status: status}, retrieved_at)
       when status in [:verified, :supported, :contradicted] do
    edge_type = if status == :contradicted, do: :contradicts, else: :supports
    segment = fetch(assumption, :segment) || fetch(assumption, :label)

    observations
    |> Enum.filter(&pricing_observation?(&1, segment))
    |> Enum.each(fn obs ->
      add_observation_edge(obs, assumption, edge_type, retrieved_at)
    end)
  end

  defp persist_edges(_assumption, _observations, _result, _retrieved_at), do: :ok

  defp add_observation_edge(obs, assumption, edge_type, retrieved_at) do
    source_id = fetch(obs, :source_id) || "unknown"
    confidence = to_float(fetch(obs, :confidence)) |> clamp_confidence()

    with {:ok, ref} <-
           EvidenceRef.new(
             source_id: source_id,
             retrieved_at: retrieved_at,
             confidence: confidence,
             source_kind: "market_observation",
             ref: to_string(fetch(obs, :id))
           ),
         {:ok, _edge} <-
           Graph.add_edge(%{
             from_node_id: "observation:#{fetch(obs, :id)}",
             to_node_id: "assumption:#{fetch(assumption, :id)}",
             edge_type: edge_type,
             confidence: confidence,
             evidence_ref: ref
           }) do
      :ok
    else
      {:error, reason} ->
        Logger.debug("[Audit] skipped edge (fail-closed): #{inspect(reason)}")
        :skipped
    end
  end

  defp clamp_confidence(c) when is_number(c) and c >= 0.0 and c <= 1.0, do: c
  defp clamp_confidence(_), do: 0.5

  # ===========================================================================
  # Evidence helpers — observation filtering, weighting, statistics
  # ===========================================================================

  # An observation feeds the asking consensus iff it is an :asking price with a
  # usable positive price_per_m2 and (when the assumption has a segment) a matching
  # segment. Anything else is excluded — fail-closed against unrelated data.
  defp pricing_observation?(obs, segment) do
    # price_kind is an Ecto.Enum on MarketObservation (see schemas/
    # market_observation.ex), so an observation loaded through the schema carries
    # it as the atom :asking, not the raw "asking" string from the DB column. The
    # atom comparison below is therefore correct for schema-loaded rows.
    price_kind = fetch(obs, :price_kind)
    price = to_float(fetch(obs, :price_per_m2))
    obs_segment = fetch(obs, :segment)

    price_kind == :asking and
      is_number(price) and price > 0.0 and
      segment_match?(segment, obs_segment)
  end

  defp segment_match?(nil, _obs_segment), do: true
  defp segment_match?(_segment, nil), do: true

  defp segment_match?(segment, obs_segment),
    do: String.downcase(to_string(segment)) == String.downcase(to_string(obs_segment))

  # Build a weighted evidence point from an observation + its source profile.
  # Reliability is the source-profile reliability when available, else the
  # observation's own confidence, else a neutral 0.5 (never silently 1.0).
  defp weighted_point(obs, profile_index) do
    price = to_float(fetch(obs, :price_per_m2))

    if is_number(price) and price > 0.0 do
      source_id = fetch(obs, :source_id)
      profile = Map.get(profile_index, source_id)

      reliability =
        cond do
          profile && is_number(profile.reliability) -> profile.reliability
          is_number(fetch(obs, :confidence)) -> to_float(fetch(obs, :confidence))
          true -> 0.5
        end

      %{
        price: price,
        reliability: clamp(reliability),
        freshness: profile_quality(profile, :freshness, 0.5),
        coverage: profile_quality(profile, :coverage, 0.5),
        bias: profile_quality(profile, :bias, 0.0),
        resolution: profile_quality(profile, :resolution, 0.5)
      }
    end
  end

  defp profile_quality(nil, _field, default), do: default

  defp profile_quality(profile, field, default) do
    case Map.get(profile, field) do
      v when is_number(v) -> v
      _ -> default
    end
  end

  defp index_profiles(profiles) do
    Map.new(profiles, fn p -> {fetch(p, :source_id), p} end)
  end

  @doc """
  Reliability-weighted median of evidence points.

  Points are `%{price, reliability}`. Sorted by price, then we walk accumulating
  reliability weight until we cross half the total weight — the price at that
  crossing is the weighted median. This is the robust central tendency the asking
  consensus rests on: unlike a weighted mean it is not dragged by a single
  high/low listing, and unlike an unweighted median it lets reliable sources count
  for more. Deterministic (stable sort by price, then source order).

  An empty list yields `0.0`.
  """
  @spec weighted_median([map()]) :: float()
  def weighted_median([]), do: 0.0

  def weighted_median(points) do
    {median, _floored?} = weighted_median_floored(points)
    median
  end

  # Reliability-weighted median plus a fail-closed flag (F2). Returns
  # `{median, reliability_floored?}` where `reliability_floored?` is `true` iff the
  # total reliability weight was ≤ 0 and we fell back to the plain median. The
  # value is still returned (a plain median is a reasonable central tendency), but
  # the flag tells the caller this median has NO reliability backing, so it must
  # not be treated as an adequately-evidenced consensus — `score_pricing` forces
  # `adequate? = false` and caps the status at `:weak` when it is set.
  @spec weighted_median_floored([map()]) :: {float(), boolean()}
  defp weighted_median_floored([]), do: {0.0, false}

  defp weighted_median_floored(points) do
    sorted = Enum.sort_by(points, & &1.price)
    total_weight = sorted |> Enum.map(& &1.reliability) |> Enum.sum()

    if total_weight <= 0.0 do
      # All-zero reliability ⇒ plain-median fallback, flagged floored (fail-closed).
      {plain_median(Enum.map(sorted, & &1.price)), true}
    else
      half = total_weight / 2.0
      {walk_weighted_median(sorted, half, 0.0), false}
    end
  end

  defp walk_weighted_median([%{price: price}], _half, _acc), do: price

  defp walk_weighted_median([%{price: price, reliability: w} | rest], half, acc) do
    new_acc = acc + w

    if new_acc >= half do
      price
    else
      walk_weighted_median(rest, half, new_acc)
    end
  end

  defp plain_median([]), do: 0.0

  defp plain_median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 1 do
      Enum.at(sorted, mid)
    else
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
    end
  end

  # Relative dispersion = sample standard deviation / median (σ/median), the
  # coefficient-of-variation-style spread the uncertainty/confidence scores use.
  defp relative_dispersion(prices) do
    median = plain_median(prices)

    if median <= 0.0 do
      0.0
    else
      clamp(std_dev(prices) / median)
    end
  end

  defp std_dev([]), do: 0.0
  defp std_dev([_one]), do: 0.0

  # Sample standard deviation (Bessel-corrected, ÷ (n-1)). The confidence_interval
  # uses σ as a *sample* standard error (σ/√n); dividing by n (population) would
  # understate the spread and make the CI too narrow — over-confident on thin
  # data. Bessel's correction is the unbiased sample estimator. The n==1 guard
  # above keeps a single point at 0.0 (no spread estimable, no divide-by-zero).
  defp std_dev(values) do
    n = length(values)
    m = mean(values)

    variance =
      values
      |> Enum.map(fn v -> (v - m) * (v - m) end)
      |> Enum.sum()
      |> Kernel./(n - 1)

    :math.sqrt(variance)
  end

  defp mean([]), do: 0.0
  defp mean(values), do: Enum.sum(values) / length(values)

  # ===========================================================================
  # Rationale + small helpers
  # ===========================================================================

  defp pricing_rationale(status, value, {low, high}, summary) do
    n = summary.sample_size
    consensus = summary.asking_consensus
    wr = summary.weighted_reliability

    base =
      "Asking consensus #{fmt(consensus)} (n=#{n}, weighted reliability #{fmt(wr)}); " <>
        "achievable band [#{fmt(low)}, #{fmt(high)}] via #{trunc(@realization_low * 100)}–" <>
        "#{trunc(@realization_high * 100)}% realization. BP value #{fmt(value)} "

    verdict =
      case status do
        :verified ->
          "sits at or below the achievable floor with adequate evidence ⇒ :verified (conservative)."

        :supported ->
          "lies inside the achievable band with adequate evidence ⇒ :supported."

        :weak ->
          "is within reach but the evidence base is thin (sample/reliability/dispersion) ⇒ :weak (fail-closed downgrade)."

        :contradicted ->
          "exceeds the achievable ceiling by more than the #{trunc(@tolerance * 100)}% tolerance ⇒ :contradicted."

        :unsupported ->
          "has no usable market evidence ⇒ :unsupported."
      end

    base <> verdict
  end

  defp fmt(n) when is_float(n), do: :erlang.float_to_binary(n, decimals: 2)
  defp fmt(n), do: to_string(n)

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

  defp round2(n) when is_number(n), do: Float.round(n * 1.0, 2)
  defp round2(n), do: n

  defp round4(n) when is_number(n), do: Float.round(n * 1.0, 4)
  defp round4(n), do: n
end
