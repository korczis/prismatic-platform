defmodule PrismaticVisitorIntelligence.Heuristics.AbstentionEngine do
  @moduledoc """
  Abstention Decision Engine - Epistemic Honesty Under Uncertainty.

  This module determines when HAWKEYE should abstain from making inferences
  due to insufficient data quality, high uncertainty, or legal risk.

  ## Philosophy

  **Abstention is not failure - it is epistemic honesty under uncertainty.**

  When data quality is insufficient, we MUST abstain from making claims rather
  than generate false confidence. This module implements precise thresholds and
  decision logic for four abstention states.

  ## Abstention States

  - `:unknown` - Zero or near-zero signal density
  - `:insufficient_confidence` - Signal exists but quality too poor
  - `:role_cluster_only` - Cannot narrow to specific role
  - `:legal_risk_threshold` - Legal compliance requires abstention
  - `:proceed` - Quality sufficient for inference

  ## Decision Flow

  1. Legal risk check (PRIORITY 1)
  2. Signal density calculation
  3. Provider disagreement check
  4. Role hypothesis entropy check
  5. Data freshness check
  6. Composite quality score

  See `.claude/design/hawkeye-abstention-decision-flow.md` for complete specification.

  ## Usage

      visitor_data = %{
        ip_data: ip_info,
        behavioral_data: behavior,
        enrichment_data: enrichment,
        role_hypotheses: roles
      }

      case AbstentionEngine.should_abstain?(visitor_data) do
        %{state: :proceed} ->
          # Continue with inference
        %{state: abstention_state} = decision ->
          # Handle abstention
      end
  """

  require Logger

  @type abstention_state ::
          :unknown
          | :insufficient_confidence
          | :role_cluster_only
          | :legal_risk_threshold
          | :proceed

  @type abstention_decision :: %{
          state: abstention_state(),
          reason: String.t(),
          signal_density: float(),
          quality_score: float() | nil,
          conflicts: [String.t()],
          entropy: float() | nil,
          epistemic_status: String.t(),
          data_points: non_neg_integer() | nil,
          role_cluster: String.t() | nil,
          candidate_roles: [map()] | nil,
          jurisdiction: String.t() | nil,
          legal_basis: String.t() | nil
        }

  # Thresholds
  @signal_density_unknown_threshold 0.1
  @provider_conflict_high_threshold 0.5
  @role_entropy_max_threshold 0.8
  @role_entropy_high_threshold 0.5
  @role_score_difference_threshold 0.15
  @data_freshness_stale_threshold 180
  @quality_score_insufficient_threshold 0.4
  @quality_score_cluster_threshold 0.6

  # EU country codes for GDPR jurisdiction
  @eu_country_codes [
    "AT",
    "BE",
    "BG",
    "HR",
    "CY",
    "CZ",
    "DK",
    "EE",
    "FI",
    "FR",
    "DE",
    "GR",
    "HU",
    "IE",
    "IT",
    "LV",
    "LT",
    "LU",
    "MT",
    "NL",
    "PL",
    "PT",
    "RO",
    "SK",
    "SI",
    "ES",
    "SE",
    "GB"
  ]

  @doc """
  Determines whether to abstain from inference based on data quality.

  Returns an abstention decision map with state, reason, and metadata.

  ## Examples

      iex> AbstentionEngine.should_abstain?(%{ip_data: nil, behavioral_data: []})
      %{state: :unknown, reason: "Insufficient data for any inference", ...}

      iex> AbstentionEngine.should_abstain?(high_quality_data)
      %{state: :proceed, reason: "Quality sufficient for inference", ...}
  """
  @spec should_abstain?(map()) :: abstention_decision()
  def should_abstain?(visitor_data) do
    # Step 1: Legal Risk Check (PRIORITY 1)
    case check_legal_risk(visitor_data) do
      {:abstain, decision} ->
        log_abstention(decision, visitor_data)
        decision

      :proceed ->
        # Step 2: Signal Density Calculation
        signal_density = calculate_signal_density(visitor_data)
        data_points = count_data_points(visitor_data)

        if signal_density < @signal_density_unknown_threshold do
          decision = %{
            state: :unknown,
            reason: "Insufficient data for any inference",
            signal_density: signal_density,
            quality_score: nil,
            conflicts: [],
            entropy: nil,
            epistemic_status: "abstained",
            data_points: data_points,
            role_cluster: nil,
            candidate_roles: nil,
            jurisdiction: nil,
            legal_basis: nil
          }

          log_abstention(decision, visitor_data)
          decision
        else
          # Step 3: Provider Disagreement Check
          {conflict_rate, conflicts} = detect_provider_conflicts(visitor_data)

          if conflict_rate > @provider_conflict_high_threshold do
            decision = %{
              state: :insufficient_confidence,
              reason: "High provider disagreement (#{Float.round(conflict_rate * 100, 1)}%)",
              signal_density: signal_density,
              quality_score: nil,
              conflicts: conflicts,
              entropy: nil,
              epistemic_status: "abstained",
              data_points: data_points,
              role_cluster: nil,
              candidate_roles: nil,
              jurisdiction: nil,
              legal_basis: nil
            }

            log_abstention(decision, visitor_data)
            decision
          else
            # Step 4: Role Hypothesis Entropy Check
            case check_role_entropy(visitor_data) do
              {:abstain, decision} ->
                decision = Map.merge(decision, %{
                  signal_density: signal_density,
                  conflicts: conflicts,
                  data_points: data_points
                })

                log_abstention(decision, visitor_data)
                decision

              {:proceed, entropy} ->
                # Step 5: Data Freshness Check
                data_age = calculate_data_age(visitor_data)

                if data_age > @data_freshness_stale_threshold do
                  decision = %{
                    state: :insufficient_confidence,
                    reason: "Data too stale (#{data_age} days old)",
                    signal_density: signal_density,
                    quality_score: nil,
                    conflicts: ["data_age_#{data_age}_days" | conflicts],
                    entropy: entropy,
                    epistemic_status: "abstained",
                    data_points: data_points,
                    role_cluster: nil,
                    candidate_roles: nil,
                    jurisdiction: nil,
                    legal_basis: nil
                  }

                  log_abstention(decision, visitor_data)
                  decision
                else
                  # Step 6: Composite Quality Score
                  data_freshness_score = calculate_freshness_score(data_age)

                  quality_score =
                    (signal_density * 0.4 +
                       (1.0 - conflict_rate) * 0.3 +
                       (1.0 - (entropy || 0.0)) * 0.2 +
                       data_freshness_score * 0.1)
                    |> Float.round(3)

                  cond do
                    quality_score < @quality_score_insufficient_threshold ->
                      decision = %{
                        state: :insufficient_confidence,
                        reason: "Quality score below threshold (#{quality_score})",
                        signal_density: signal_density,
                        quality_score: quality_score,
                        conflicts: conflicts,
                        entropy: entropy,
                        epistemic_status: "abstained",
                        data_points: data_points,
                        role_cluster: nil,
                        candidate_roles: nil,
                        jurisdiction: nil,
                        legal_basis: nil
                      }

                      log_abstention(decision, visitor_data)
                      decision

                    quality_score < @quality_score_cluster_threshold and entropy != nil and
                        entropy > @role_entropy_high_threshold ->
                      # ROLE_CLUSTER_ONLY already returned by check_role_entropy
                      # This branch shouldn't be reached, but included for safety
                      decision = %{
                        state: :role_cluster_only,
                        reason: "Cannot disambiguate specific role within cluster",
                        signal_density: signal_density,
                        quality_score: quality_score,
                        conflicts: conflicts,
                        entropy: entropy,
                        epistemic_status: "partially_abstained",
                        data_points: data_points,
                        role_cluster: extract_role_cluster(visitor_data),
                        candidate_roles: extract_candidate_roles(visitor_data),
                        jurisdiction: nil,
                        legal_basis: nil
                      }

                      log_abstention(decision, visitor_data)
                      decision

                    true ->
                      decision = %{
                        state: :proceed,
                        reason: "Quality sufficient for inference",
                        signal_density: signal_density,
                        quality_score: quality_score,
                        conflicts: conflicts,
                        entropy: entropy,
                        epistemic_status: "proceeding",
                        data_points: data_points,
                        role_cluster: nil,
                        candidate_roles: nil,
                        jurisdiction: nil,
                        legal_basis: nil
                      }

                      Logger.debug("Abstention check passed",
                        signal_density: signal_density,
                        quality_score: quality_score,
                        entropy: entropy
                      )

                      decision
                  end
                end
            end
          end
        end
    end
  end

  @doc """
  Calculates signal density from available data sources.

  Signal density ranges from 0.0 (no data) to 1.0 (all sources available).

  ## Weights
  - IP data: 0.2
  - Behavioral data (≥3 points): 0.3
  - Enrichment data: 0.3
  - Email found: 0.2
  """
  @spec calculate_signal_density(map()) :: float()
  def calculate_signal_density(visitor_data) do
    ip_data = Map.get(visitor_data, :ip_data, %{})
    ip_available = ip_data != nil and ip_data != %{}
    behavioral_points = count_behavioral_points(visitor_data)
    enrichment_available = has_enrichment_data?(visitor_data)
    email_found = has_email?(visitor_data)

    signal =
      (if ip_available, do: 0.2, else: 0.0) +
        (if behavioral_points >= 3, do: 0.3, else: 0.0) +
        (if enrichment_available, do: 0.3, else: 0.0) +
        (if email_found, do: 0.2, else: 0.0)

    Float.round(signal, 3)
  end

  @doc """
  Calculates Shannon entropy for role hypothesis scores.

  Returns normalized entropy between 0.0 (certain) and 1.0 (maximum uncertainty).

  ## Formula
  entropy = -Σ(p * log2(p)) / log2(n)

  where p = probability (normalized score) for each role, n = number of roles.
  """
  @spec calculate_role_entropy([float()]) :: float()
  def calculate_role_entropy([]), do: 0.0
  def calculate_role_entropy([_single]), do: 0.0

  def calculate_role_entropy(role_scores) do
    # Normalize scores to probabilities
    total = Enum.sum(role_scores)

    if total == 0.0 do
      # All scores are zero - maximum entropy
      1.0
    else
      probabilities = Enum.map(role_scores, &(&1 / total))

      # Shannon entropy: -Σ(p * log2(p))
      entropy =
        probabilities
        |> Enum.reject(&(&1 == 0.0))
        |> Enum.map(fn p -> -p * :math.log2(p) end)
        |> Enum.sum()

      # Normalize to 0-1 range (max entropy = log2(n) for n roles)
      max_entropy = :math.log2(length(role_scores))

      if max_entropy == 0.0 do
        0.0
      else
        Float.round(entropy / max_entropy, 3)
      end
    end
  end

  @doc """
  Detects conflicts between data providers.

  Returns {conflict_rate, [conflict_descriptions]} where conflict_rate is between 0.0 and 1.0.
  """
  @spec detect_provider_conflicts(map()) :: {float(), [String.t()]}
  def detect_provider_conflicts(visitor_data) do
    conflicts = []
    comparisons = 0

    # Check IP vs Enrichment company match
    {conflicts, comparisons} =
      case {get_ip_company(visitor_data), get_enrichment_company(visitor_data)} do
        {nil, _} ->
          {conflicts, comparisons}

        {_, nil} ->
          {conflicts, comparisons}

        {ip_company, enrichment_company} ->
          if String.downcase(ip_company) != String.downcase(enrichment_company) do
            {["ip_vs_enrichment_company_mismatch" | conflicts], comparisons + 1}
          else
            {conflicts, comparisons + 1}
          end
      end

    # Check multiple enrichment providers if available
    enrichment_companies = get_all_enrichment_companies(visitor_data)

    {conflicts, comparisons} =
      if length(enrichment_companies) > 1 do
        unique_companies =
          enrichment_companies
          |> Enum.map(&String.downcase/1)
          |> Enum.uniq()

        if length(unique_companies) > 1 do
          {["enrichment_provider_disagreement" | conflicts],
           comparisons + length(enrichment_companies) - 1}
        else
          {conflicts, comparisons + length(enrichment_companies) - 1}
        end
      else
        {conflicts, comparisons}
      end

    conflict_rate =
      if comparisons > 0 do
        Float.round(length(conflicts) / comparisons, 3)
      else
        0.0
      end

    {conflict_rate, Enum.reverse(conflicts)}
  end

  # Private Functions

  @spec check_legal_risk(map()) :: {:abstain, abstention_decision()} | :proceed
  defp check_legal_risk(visitor_data) do
    country_code = get_country_code(visitor_data)
    consent_status = get_consent_status(visitor_data)
    dsar_context = get_dsar_context(visitor_data)

    cond do
      dsar_context ->
        {:abstain,
         %{
           state: :legal_risk_threshold,
           reason: "Data subject access request context - abstaining from inference",
           signal_density: 0.0,
           quality_score: nil,
           conflicts: [],
           entropy: nil,
           epistemic_status: "legally_abstained",
           data_points: nil,
           role_cluster: nil,
           candidate_roles: nil,
           jurisdiction: "DSAR",
           legal_basis: "data_subject_rights"
         }}

      country_code in @eu_country_codes and consent_status != "explicit" ->
        {:abstain,
         %{
           state: :legal_risk_threshold,
           reason: "GDPR compliance - abstaining from individual inference",
           signal_density: calculate_signal_density(visitor_data),
           quality_score: nil,
           conflicts: [],
           entropy: nil,
           epistemic_status: "legally_abstained",
           data_points: count_data_points(visitor_data),
           role_cluster: nil,
           candidate_roles: nil,
           jurisdiction: "EU",
           legal_basis: "none"
         }}

      true ->
        :proceed
    end
  end

  @spec check_role_entropy(map()) ::
          {:abstain, abstention_decision()} | {:proceed, float() | nil}
  defp check_role_entropy(visitor_data) do
    role_scores = extract_role_scores(visitor_data)

    if role_scores == [] or length(role_scores) < 2 do
      {:proceed, nil}
    else
      entropy = calculate_role_entropy(role_scores)

      cond do
        entropy > @role_entropy_max_threshold ->
          {:abstain,
           %{
             state: :insufficient_confidence,
             reason: "Role entropy too high (#{Float.round(entropy, 2)})",
             signal_density: 0.0,
             quality_score: nil,
             conflicts: [],
             entropy: entropy,
             epistemic_status: "abstained",
             data_points: nil,
             role_cluster: nil,
             candidate_roles: nil,
             jurisdiction: nil,
             legal_basis: nil
           }}

        entropy > @role_entropy_high_threshold and top_roles_within_threshold?(role_scores) ->
          {:abstain,
           %{
             state: :role_cluster_only,
             reason: "Cannot disambiguate specific role within cluster",
             signal_density: 0.0,
             quality_score: nil,
             conflicts: [],
             entropy: entropy,
             epistemic_status: "partially_abstained",
             data_points: nil,
             role_cluster: extract_role_cluster(visitor_data),
             candidate_roles: extract_candidate_roles(visitor_data),
             jurisdiction: nil,
             legal_basis: nil
           }}

        true ->
          {:proceed, entropy}
      end
    end
  end

  @spec top_roles_within_threshold?([float()]) :: boolean()
  defp top_roles_within_threshold?([]), do: false
  defp top_roles_within_threshold?([_single]), do: false

  defp top_roles_within_threshold?(role_scores) do
    sorted = Enum.sort(role_scores, :desc)
    [top, second | _] = sorted
    top - second < @role_score_difference_threshold
  end

  @spec count_data_points(map()) :: non_neg_integer()
  defp count_data_points(visitor_data) do
    points = 0
    points = if Map.get(visitor_data, :ip_data, %{}), do: points + 1, else: points
    points = points + count_behavioral_points(visitor_data)
    points = if has_enrichment_data?(visitor_data), do: points + 1, else: points
    points = if has_email?(visitor_data), do: points + 1, else: points
    points
  end

  @spec count_behavioral_points(map()) :: non_neg_integer()
  defp count_behavioral_points(visitor_data) do
    behavioral = Map.get(visitor_data, :behavioral_data, %{})
    page_views = Map.get(behavioral, :page_views, 0)
    visits = Map.get(behavioral, :visits, 0)
    time_on_site = Map.get(behavioral, :time_on_site, 0)

    count = 0
    count = if page_views > 0, do: count + 1, else: count
    count = if visits > 0, do: count + 1, else: count
    count = if time_on_site > 0, do: count + 1, else: count
    count
  end

  @spec has_enrichment_data?(map()) :: boolean()
  defp has_enrichment_data?(visitor_data) do
    enrichment = Map.get(visitor_data, :enrichment_data, %{})
    enrichment != nil and enrichment != %{} and map_size(enrichment) > 0
  end

  @spec has_email?(map()) :: boolean()
  defp has_email?(visitor_data) do
    email = Map.get(visitor_data, :email) || get_in(visitor_data, [:enrichment_data, :email])
    email != nil and is_binary(email) and email != ""
  end

  @spec calculate_data_age(map()) :: non_neg_integer()
  defp calculate_data_age(visitor_data) do
    # Check enrichment data timestamp
    enrichment_timestamp =
      get_in(visitor_data, [:enrichment_data, :timestamp]) ||
        get_in(visitor_data, [:enrichment_data, :cached_at])

    case enrichment_timestamp do
      nil ->
        0

      timestamp ->
        now = DateTime.utc_now()

        age_seconds =
          case timestamp do
            %DateTime{} -> DateTime.diff(now, timestamp, :second)
            unix when is_integer(unix) -> DateTime.diff(now, DateTime.from_unix!(unix), :second)
            _ -> 0
          end

        div(age_seconds, 86_400)
    end
  end

  @spec calculate_freshness_score(non_neg_integer()) :: float()
  defp calculate_freshness_score(age_days) do
    cond do
      age_days <= 30 -> 1.0
      age_days <= 90 -> 0.7
      age_days <= 180 -> 0.4
      true -> 0.0
    end
  end

  @spec get_country_code(map()) :: String.t() | nil
  defp get_country_code(visitor_data) do
    get_in(visitor_data, [:ip_data, :country_code]) ||
      get_in(visitor_data, [:ip_data, :country])
  end

  @spec get_consent_status(map()) :: String.t()
  defp get_consent_status(visitor_data) do
    get_in(visitor_data, [:consent, :status]) || "none"
  end

  @spec get_dsar_context(map()) :: boolean()
  defp get_dsar_context(visitor_data) do
    get_in(visitor_data, [:dsar_context]) == true
  end

  @spec extract_role_scores(map()) :: [float()]
  defp extract_role_scores(visitor_data) do
    role_hypotheses = Map.get(visitor_data, :role_hypotheses, [])

    role_hypotheses
    |> Enum.map(fn hypothesis ->
      Map.get(hypothesis, :confidence, 0.0)
    end)
    |> Enum.reject(&(&1 == 0.0))
  end

  @spec extract_role_cluster(map()) :: String.t() | nil
  defp extract_role_cluster(visitor_data) do
    role_hypotheses = Map.get(visitor_data, :role_hypotheses, [])

    case role_hypotheses do
      [_ | _] ->
        # Group by role category
        categories =
          role_hypotheses
          |> Enum.map(&categorize_role/1)
          |> Enum.frequencies()

        # Return most common category
        case Enum.max_by(categories, fn {_cat, count} -> count end, fn -> nil end) do
          {category, _count} -> category
          nil -> nil
        end

      _ ->
        nil
    end
  end

  @spec categorize_role(map()) :: String.t()
  defp categorize_role(hypothesis) do
    role = Map.get(hypothesis, :role, "") |> String.downcase()

    cond do
      role in ["developer", "engineer", "technical_lead", "engineering_manager"] ->
        "technical_decision_makers"

      role in ["executive", "ceo", "cto", "vp"] ->
        "executive_decision_makers"

      role in ["marketing", "marketing_manager", "cmo"] ->
        "marketing_professionals"

      role in ["sales", "sales_manager", "account_executive"] ->
        "sales_professionals"

      true ->
        "other"
    end
  end

  @spec extract_candidate_roles(map()) :: [map()] | nil
  defp extract_candidate_roles(visitor_data) do
    role_hypotheses = Map.get(visitor_data, :role_hypotheses, [])

    case role_hypotheses do
      [_ | _] ->
        role_hypotheses
        |> Enum.sort_by(& &1.confidence, :desc)
        |> Enum.take(3)
        |> Enum.map(fn hypothesis ->
          %{
            role: Map.get(hypothesis, :role),
            heuristic_score: Map.get(hypothesis, :confidence)
          }
        end)

      _ ->
        nil
    end
  end

  @spec get_ip_company(map()) :: String.t() | nil
  defp get_ip_company(visitor_data) do
    get_in(visitor_data, [:ip_data, :company]) ||
      get_in(visitor_data, [:ip_data, :org])
  end

  @spec get_enrichment_company(map()) :: String.t() | nil
  defp get_enrichment_company(visitor_data) do
    get_in(visitor_data, [:enrichment_data, :company]) ||
      get_in(visitor_data, [:enrichment_data, :organization])
  end

  @spec get_all_enrichment_companies(map()) :: [String.t()]
  defp get_all_enrichment_companies(visitor_data) do
    enrichment = Map.get(visitor_data, :enrichment_data, %{})

    [
      get_in(enrichment, [:hunter, :company]),
      get_in(enrichment, [:pdl, :company]),
      get_in(enrichment, [:lusha, :company])
    ]
    |> Enum.reject(&is_nil/1)
  end

  @spec log_abstention(abstention_decision(), map()) :: :ok
  defp log_abstention(decision, visitor_data) do
    session_id = Map.get(visitor_data, :session_id, "unknown")

    Logger.info("Visitor abstention decision",
      abstention_state: decision.state,
      reason: decision.reason,
      signal_density: decision.signal_density,
      quality_score: decision.quality_score,
      conflicts: decision.conflicts,
      entropy: decision.entropy,
      session_id: session_id,
      timestamp: DateTime.utc_now()
    )
  end
end
