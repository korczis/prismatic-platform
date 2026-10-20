defmodule PrismaticCer.SanctionsV2 do
  @moduledoc """
  Enhanced Sanctions Screening for CER Compliance (Version 2.0)

  Provides comprehensive sanctions screening using the unified sanctions domain
  layer, with CER-specific integration for Czech critical infrastructure compliance.

  ## Improvements over V1

  - **Unified Domain Integration**: Leverages PrismaticOsintSources.Domains.Sanctions
  - **Enhanced Risk Scoring**: Multi-list correlation with intelligent weighting
  - **Better Caching**: 6-hour cache for screening results
  - **Consistent API**: Aligned with vetting and screening modules
  - **Cross-Source Correlation**: Automatic entity linking across sanctions regimes

  ## CER Law 266/2025 Sb. Compliance

  Enhanced due diligence for critical infrastructure suppliers requires
  screening against international sanctions lists (§18 para. 2):
  - EU Regulation 2019/796 (Financial sanctions)
  - OFAC compliance (US Treasury)
  - UN Security Council resolutions

  ## Usage

      # Screen entity with company data
      {:ok, result} = SanctionsV2.screen_entity("12345678", :company,
        name: "ACME Corp s.r.o.",
        country: "CZ"
      )

      # Screen person
      {:ok, result} = SanctionsV2.screen_entity("john_doe_123", :person,
        name: "John Doe",
        nationality: "RU",
        dob: ~D[1970-01-15]
      )

      # Get comprehensive sanctions profile
      {:ok, profile} = SanctionsV2.get_comprehensive_profile("12345678",
        name: "Test Company s.r.o."
      )

  ## Risk Levels

  | Level | CER Impact | Action Required |
  |-------|------------|-----------------|
  | `:critical` | Non-compliant | Immediate rejection |
  | `:high` | Non-compliant | Detailed investigation + rejection |
  | `:medium` | Conditional | Enhanced monitoring required |
  | `:low` | Acceptable | Standard monitoring |
  | `:minimal` | Acceptable | No additional action |
  | `:not_assessed` | NOT CHECKED | Repeat screening before relying on it |

  The level alone does not make a result compliant. `compliant` is true only
  for a complete screen (`complete: true`) with no hit and no
  `review_required` flag; a review-band candidate or a list that did not
  answer sets `requires_review: true` whatever the level. Incomplete results
  are not cached.

  ## Lists that did not answer (GitLab #2120)

  An unread list is not a clean one. When every list fails, nothing was
  screened: the result is `risk_level: :not_assessed` with `risk_score: nil`
  (never `:minimal` / `0.0`), `compliant: false` and `requires_review: true`.
  When only some lists fail, a level the answering lists measured above
  `:minimal` is kept (a finding is a finding), but a `:minimal` reading is
  reported as `:not_assessed`: the lists that did not answer could hold the
  hit. This extends the #2105 rule (unread means NOT CHECKED, never clean)
  to sanctions screening.

  A score is compared only when it is a number (`nil` sorts above every
  number in Erlang term order). Nothing in lib/ outside this module calls
  it (git grep `SanctionsV2`: only the app README names it): the DD bulk
  pipeline screens through `PrismaticOsintSources.Domains.Sanctions`, and
  CER vetting and the CER API through `PrismaticCer.Sanctions` and
  `PrismaticCer.Screening`, so the widened `risk_score` and `risk_level`
  reach no other consumer.

  ## Performance

  - **Response time**: 1-3 seconds (parallel screening)
  - **Cache hit rate**: ~85% (6-hour TTL)
  - **Accuracy**: 95%+ with fuzzy matching

  ## Pattern Origin

  Based on proven Czech Legal Domain aggregation patterns with
  sanctions-specific enhancements for compliance workflows.
  """

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticOsintSources.Domains.Sanctions

  require Logger

  @type entity_type :: :company | :person
  @type cer_risk_level :: :critical | :high | :medium | :low | :minimal | :not_assessed

  @type cer_screening_result :: %{
          entity_id: String.t(),
          entity_type: entity_type(),
          hit: boolean(),
          review_required: boolean(),
          complete: boolean(),
          failed_sources: [atom()],
          compliant: boolean(),
          risk_level: cer_risk_level(),
          risk_score: float() | nil,
          confidence: atom(),
          matches: [map()],
          sources_matched: [atom()],
          requires_review: boolean(),
          screening_date: DateTime.t(),
          cache_status: :hit | :miss,
          metadata: map()
        }

  # Cache TTL for screening results, in seconds (`Cache.put/4` takes seconds): 6 hours
  @cache_ttl 6 * 60 * 60

  # Cache key namespace. Bumped when the meaning of a cached field changes, so
  # stale entries are never served under the new contract: "graded" marks the
  # #1993 change where `hit` stopped meaning "some candidate at the 0.70 floor"
  # and started meaning "an adapter graded a :match". Entries written under the
  # old "sanctions_v2:" keys simply age out within @cache_ttl.
  @cache_namespace "sanctions_v2:graded"

  # CER compliance thresholds
  @compliance_risk_threshold 0.50

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Screens an entity against all sanctions lists with CER compliance assessment.

  ## Parameters

  - `entity_id` - Czech ICO for companies, or unique identifier for persons
  - `entity_type` - `:company` or `:person`
  - `opts` - Options:
    - `:name` - Entity name (REQUIRED for accurate matching)
    - `:country` or `:nationality` - Location/citizenship
    - `:address` - Physical address (for companies)
    - `:dob` - Date of birth (for persons)
    - `:force_refresh` - Bypass cache

  ## Returns

  - `{:ok, cer_screening_result}` - CER-enhanced screening result
  - `{:error, reason}` - Error details

  ## Examples

      # Screen company
      {:ok, result} = screen_entity("12345678", :company,
        name: "Test s.r.o.",
        country: "CZ"
      )

      result.compliant  # => true
      result.risk_level # => :minimal

      # Screen with cache bypass
      {:ok, result} = screen_entity("87654321", :company,
        name: "Suspect LLC",
        force_refresh: true
      )
  """
  @spec screen_entity(String.t(), entity_type(), keyword()) ::
          {:ok, cer_screening_result()} | {:error, term()}
  def screen_entity(entity_id, entity_type, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    name = Keyword.get(opts, :name)
    force_refresh = Keyword.get(opts, :force_refresh, false)

    Telemetry.emit_sanctions_start(%{
      entity_id: entity_id,
      entity_type: entity_type
    })

    # Validate name is provided
    if !name do
      Logger.warning("Sanctions screening without name: entity_id=#{entity_id}")
    end

    # Check cache first
    cached_result =
      if !force_refresh do
        case get_cached_result(entity_id, entity_type) do
          {:ok, cached} -> cached
          :miss -> nil
        end
      end

    result =
      cached_result ||
        perform_screening(entity_id, entity_type, name, opts, start_time)

    cache_status = if cached_result, do: :hit, else: :miss

    duration = System.monotonic_time(:millisecond) - start_time

    Telemetry.emit_sanctions_stop(duration, %{
      hit: result.hit,
      risk_level: result.risk_level,
      cache_status: cache_status
    })

    {:ok, Map.put(result, :cache_status, cache_status)}
  end

  @doc """
  Gets comprehensive sanctions profile with full correlation analysis.

  Provides detailed sanctions intelligence including:
  - All source matches
  - Cross-list correlation analysis
  - Timeline of sanctions listings
  - Risk assessment breakdown

  ## Parameters

  - `entity_id` - Entity identifier
  - `opts` - Options (same as screen_entity/3)

  ## Returns

  - `{:ok, profile}` - Comprehensive sanctions profile
  - `{:error, reason}` - Error details
  """
  @spec get_comprehensive_profile(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def get_comprehensive_profile(entity_id, opts \\ []) do
    name = Keyword.get(opts, :name)
    entity_type = Keyword.get(opts, :entity_type, :company)

    if name do
      # Determine screening type
      screen_opts =
        case entity_type do
          :person ->
            [
              entity_type: :individual,
              nationality: Keyword.get(opts, :nationality),
              dob: Keyword.get(opts, :dob)
            ]

          :company ->
            [
              entity_type: :entity,
              country: Keyword.get(opts, :country),
              address: Keyword.get(opts, :address)
            ]
        end

      with {:ok, profile} <- Sanctions.get_sanctions_profile(name, screen_opts) do
        # Enhance with CER-specific assessment
        cer_profile = %{
          entity_id: entity_id,
          entity_type: entity_type,
          sanctions_intelligence: profile,
          cer_assessment: cer_assessment(profile.sanctions_status),
          retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, cer_profile}
      end
    else
      {:error, :name_required}
    end
  end

  @doc """
  CER assessment of a domain `sanctions_status` map
  (`PrismaticOsintSources.Domains.Sanctions.get_sanctions_profile/2`).

  `requires_review` is true when the domain flagged `review_required` (a
  candidate surfaced that no adapter graded `:match`), on top of the existing
  confidence and borderline-score heuristics. The recommendation never says
  "No sanctions concerns identified" for a result that needs review or whose
  screen was incomplete. A status without `:complete` is treated as
  incomplete.

  ## Examples

      iex> status = %{hit: false, review_required: true, complete: true,
      ...>   risk_level: :minimal, risk_score: 0.30, confidence: :low}
      iex> assessment = PrismaticCer.SanctionsV2.cer_assessment(status)
      iex> {assessment.requires_review, String.starts_with?(assessment.recommendation, "REVIEW")}
      {true, true}
  """
  @spec cer_assessment(map()) :: %{
          compliant: boolean(),
          risk_level: cer_risk_level(),
          requires_review: boolean(),
          recommendation: String.t()
        }
  def cer_assessment(sanctions_status) when is_map(sanctions_status) do
    # A status without :complete is treated as incomplete everywhere below.
    sanctions_status = Map.put_new(sanctions_status, :complete, false)

    %{
      compliant: assess_compliance(sanctions_status),
      risk_level: cer_risk_level(sanctions_status),
      requires_review: requires_manual_review?(sanctions_status),
      recommendation: generate_recommendation(sanctions_status)
    }
  end

  @doc """
  Checks if entity has any sanctions hits (simple boolean check).

  A hit is an adapter-graded `:match`; review-band candidates are not hits.
  Use `screen_entity/3` and read `review_required` and `complete` when a
  `false` answer must not be mistaken for "screened clean".
  """
  @spec has_sanctions_hit?(String.t(), entity_type(), keyword()) :: boolean()
  def has_sanctions_hit?(entity_id, entity_type, opts \\ []) do
    case screen_entity(entity_id, entity_type, opts) do
      {:ok, %{hit: true}} -> true
      _ -> false
    end
  end

  @doc """
  Refreshes sanctions lists cache.

  Delegates to unified sanctions domain.
  """
  @spec refresh_sanctions_lists() :: :ok | {:error, term()}
  def refresh_sanctions_lists do
    Sanctions.refresh_all_lists()
  end

  @doc """
  Health check for sanctions screening system.
  """
  @spec health_check() :: map()
  def health_check do
    source_health = Sanctions.health_check()

    %{
      status: determine_overall_health(source_health),
      sources: source_health,
      cache_status: check_cache_health(),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # ============================================================================
  # Private - Screening Execution
  # ============================================================================

  defp perform_screening(entity_id, entity_type, name, opts, start_time) do
    # Call unified sanctions domain
    screen_result =
      case entity_type do
        :company ->
          Sanctions.screen_entity(name,
            country: Keyword.get(opts, :country),
            address: Keyword.get(opts, :address),
            threshold: Keyword.get(opts, :threshold, 0.70)
          )

        :person ->
          Sanctions.screen_individual(name,
            nationality: Keyword.get(opts, :nationality),
            dob: Keyword.get(opts, :dob),
            threshold: Keyword.get(opts, :threshold, 0.70)
          )
      end

    case screen_result do
      {:ok, result} ->
        # Transform to CER format
        cer_result = transform_to_cer_format(result, entity_id, entity_type, start_time)

        # Only a complete screen is cached. An incomplete one is served once,
        # so the next call queries the failed lists again instead of
        # returning the same gap for @cache_ttl.
        if cacheable?(cer_result), do: cache_result(entity_id, entity_type, cer_result)

        cer_result

      {:error, reason} ->
        Logger.error("Sanctions screening failed: #{inspect(reason)}")
        unscreened_result(reason, entity_id, entity_type, start_time)
    end
  end

  @doc """
  The CER result for a screen in which no sanctions list answered (the domain
  returned `{:error, reason}`, e.g. `:all_sources_failed`). Pure apart from the
  duration measured against `start_time` (a `System.monotonic_time(:millisecond)`
  value).

  Nothing was screened, so nothing is graded (GitLab #2120): `risk_level` is
  `:not_assessed` and `risk_score` is `nil`, never `:minimal` / `0.0`;
  `compliant` is false, `requires_review` is true, `complete` is false and every
  list the screen queries is in `failed_sources`. The result is never cached
  (`cacheable?/1`).

  ## Examples

      iex> result =
      ...>   PrismaticCer.SanctionsV2.unscreened_result(:all_sources_failed, "1", :company, 0)
      iex> {result.risk_level, result.risk_score, result.compliant, result.requires_review}
      {:not_assessed, nil, false, true}
  """
  @spec unscreened_result(term(), String.t(), entity_type(), integer()) :: cer_screening_result()
  def unscreened_result(reason, entity_id, entity_type, start_time) do
    %{
      entity_id: entity_id,
      entity_type: entity_type,
      hit: false,
      review_required: false,
      complete: false,
      # perform_screening/5 queries the domain's default sources, all failed
      failed_sources: Enum.map([:eu, :ofac, :un], &format_source_name/1),
      compliant: false,
      risk_level: :not_assessed,
      risk_score: nil,
      confidence: :none,
      matches: [],
      sources_matched: [],
      requires_review: true,
      screening_date: DateTime.utc_now() |> DateTime.truncate(:second),
      cache_status: :miss,
      metadata: %{
        error: reason,
        screening_duration_ms: System.monotonic_time(:millisecond) - start_time
      }
    }
  end

  @doc """
  Converts a domain screening result
  (`PrismaticOsintSources.Domains.Sanctions.screen_entity/2`) into the CER
  result shape. Pure apart from the duration measured against `start_time`
  (a `System.monotonic_time(:millisecond)` value).

  `hit`, `review_required`, `complete` and `failed_sources` are carried over
  unchanged, so a review-band candidate or a partly failed screen reaches the
  CER report instead of reading as clean. `compliant` is true only for a
  complete screen with no hit, no review flag and a risk score under the CER
  threshold; `requires_review` is true for any incomplete screen, and an
  incomplete screen that measured only `:minimal` reads `:not_assessed`
  (GitLab #2120). The result is a
  `t:cer_screening_result/0` without `:cache_status`, which `screen_entity/3`
  adds.
  """
  @spec to_cer_result(map(), String.t(), entity_type(), integer()) :: map()
  def to_cer_result(sanctions_result, entity_id, entity_type, start_time) do
    transform_to_cer_format(sanctions_result, entity_id, entity_type, start_time)
  end

  defp transform_to_cer_format(sanctions_result, entity_id, entity_type, start_time) do
    # Map risk level to CER scale; an incomplete :minimal reading is not assessed
    cer_risk_level = cer_risk_level(sanctions_result)

    # Determine CER compliance
    compliant = compliant?(sanctions_result)

    # Determine if manual review required
    requires_review = requires_manual_review?(sanctions_result)

    # Format matches for CER
    formatted_matches =
      Enum.map(sanctions_result.matches, fn match ->
        %{
          source: format_source_name(match.source),
          list_id: match.source_id,
          matched_name: match.name,
          similarity_score: match.similarity_score,
          sanctions_program: match.program,
          listing_date: match.listing_date
        }
      end)

    %{
      entity_id: entity_id,
      entity_type: entity_type,
      hit: sanctions_result.hit,
      review_required: Map.get(sanctions_result, :review_required, false),
      complete: Map.get(sanctions_result, :complete, false),
      failed_sources: sanctions_result |> Map.get(:failed_sources, []) |> Enum.map(&format_source_name/1),
      compliant: compliant,
      risk_level: cer_risk_level,
      risk_score: sanctions_result.risk_score,
      confidence: sanctions_result.confidence,
      matches: formatted_matches,
      sources_matched: Enum.map(sanctions_result.sources_matched, &format_source_name/1),
      requires_review: requires_review,
      screening_date: sanctions_result.screened_at,
      metadata: %{
        cross_list_correlation: sanctions_result.cross_list_correlation,
        search_params: sanctions_result.search_params,
        screening_duration_ms: System.monotonic_time(:millisecond) - start_time
      }
    }
  end

  # ============================================================================
  # Private - Risk Assessment
  # ============================================================================

  # A screen that did not hear from every list cannot vouch for a :minimal
  # reading: the missing list could hold the hit (GitLab #2120). A level the
  # answering lists measured above :minimal is a finding and is kept.
  # DECISION:LOCAL_OK relays the adapters' level; unread is not_assessed — #2120 — 2026-10-20
  defp cer_risk_level(result) do
    case {map_risk_level(result.risk_level), Map.get(result, :complete, false)} do
      {:minimal, complete} when complete != true -> :not_assessed
      {level, _complete} -> level
    end
  end

  defp map_risk_level(:critical), do: :critical
  defp map_risk_level(:high), do: :high
  defp map_risk_level(:medium), do: :medium
  defp map_risk_level(:low), do: :low
  defp map_risk_level(:minimal), do: :minimal
  # DECISION:LOCAL_OK an unread screen stays not assessed, never graded — #2120 — 2026-10-20
  defp map_risk_level(:not_assessed), do: :not_assessed

  defp assess_compliance(sanctions_status), do: compliant?(sanctions_status)

  # Compliance needs a complete screen (a missing :complete counts as
  # incomplete), no hit, no review flag, and a score under the threshold. A
  # review-band candidate is capped below 0.50 by the domain, so the score
  # alone would clear it.
  defp compliant?(result) when is_map(result) do
    Map.get(result, :complete, false) == true and
      Map.get(result, :hit) != true and
      Map.get(result, :review_required) != true and
      measured_score_below?(Map.get(result, :risk_score), @compliance_risk_threshold)
  end

  # A score that was not measured (nil, an unscreened result; GitLab #2120) is never under a
  # threshold: in Erlang term order `nil` sorts above every number, so `nil < 0.30` is false by
  # accident and `nil >= 0.40` true. Comparisons on the score go through these guards instead.
  defp measured_score_below?(score, threshold) when is_number(score), do: score < threshold
  defp measured_score_below?(_unmeasured, _threshold), do: false

  defp borderline_score?(score) when is_number(score), do: score >= 0.40 and score < 0.60
  defp borderline_score?(_unmeasured), do: false

  defp requires_manual_review?(result) when is_map(result) do
    # The domain's review flag (a candidate no adapter graded :match), an
    # incomplete screen, medium confidence, or a borderline score.
    Map.get(result, :review_required) == true or
      Map.get(result, :complete, false) != true or
      Map.get(result, :confidence) == :medium or
      borderline_score?(Map.get(result, :risk_score))
  end

  defp generate_recommendation(%{hit: false, review_required: true}) do
    "REVIEW - Sanctions list candidates require manual review before engagement"
  end

  defp generate_recommendation(%{hit: false, complete: false}) do
    "INCOMPLETE - Not every sanctions list answered; repeat screening before relying on it"
  end

  defp generate_recommendation(%{hit: false}), do: "No sanctions concerns identified"

  defp generate_recommendation(%{risk_level: :critical}) do
    "REJECT - Critical sanctions hit, entity is non-compliant under CER Law 266/2025"
  end

  defp generate_recommendation(%{risk_level: :high}) do
    "REJECT - High sanctions risk, detailed investigation required before engagement"
  end

  defp generate_recommendation(%{risk_level: :medium}) do
    "CONDITIONAL - Medium risk requires enhanced due diligence and monitoring"
  end

  defp generate_recommendation(%{risk_level: :low}) do
    "ACCEPT - Low risk, standard compliance monitoring sufficient"
  end

  defp generate_recommendation(_) do
    "ACCEPT - Minimal sanctions risk identified"
  end

  # ============================================================================
  # Caching
  # ============================================================================

  @doc """
  Whether a CER screening result may be cached for the full TTL.

  Only a complete screen is cached. A result with `complete: false` (or no
  `:complete` key) names lists that did not answer; caching it would serve
  that gap for six hours instead of querying those lists again.

  ## Examples

      iex> PrismaticCer.SanctionsV2.cacheable?(%{complete: true})
      true

      iex> PrismaticCer.SanctionsV2.cacheable?(%{complete: false, failed_sources: [:ofac_sdn]})
      false
  """
  @spec cacheable?(map()) :: boolean()
  def cacheable?(cer_result) when is_map(cer_result) do
    Map.get(cer_result, :complete, false) == true
  end

  defp get_cached_result(entity_id, entity_type) do
    cache_key = "#{@cache_namespace}:#{entity_type}:#{entity_id}"
    Cache.get(:cer_cache, cache_key)
  end

  defp cache_result(entity_id, entity_type, result) do
    cache_key = "#{@cache_namespace}:#{entity_type}:#{entity_id}"
    Cache.put(:cer_cache, cache_key, result, ttl: @cache_ttl)
  end

  defp check_cache_health do
    # Simple cache availability check
    test_key = "sanctions_v2:health_check"

    case Cache.put(:cer_cache, test_key, :ok, ttl: 1000) do
      :ok -> :healthy
      _ -> :unhealthy
    end
  end

  # ============================================================================
  # Private - Health & Status
  # ============================================================================

  defp determine_overall_health(source_health) do
    all_ok? =
      Enum.all?(source_health, fn
        {_, :ok} -> true
        _ -> false
      end)

    if all_ok?, do: :healthy, else: :degraded
  end

  defp format_source_name(:eu), do: :eu_consolidated
  defp format_source_name(:ofac), do: :ofac_sdn
  defp format_source_name(:un), do: :un_sanctions
end
