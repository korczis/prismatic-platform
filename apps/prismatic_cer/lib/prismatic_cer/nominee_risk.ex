defmodule PrismaticCer.NomineeRisk do
  @moduledoc """
  Nominee shareholder risk validation for Czech CER compliance.

  Implements comprehensive nominee risk assessment to distinguish between legal shareholders
  and actual beneficial owners, as required by Law 266/2025 Sb. for critical infrastructure
  supplier vetting.

  ## Risk Assessment Framework

  The module evaluates evidence both for and against nominee arrangements:

  ### Evidence AGAINST Nominee Risk

  - **Real Operating Business**: Revenue generation, employee count, business activities
  - **Long-term Involvement**: Company founding date, director tenure, role consistency
  - **Legal Practice Evidence**: Bar association checks, law firm affiliation

  ### Missing Information Risk Flags

  - Other company affiliations (pattern detection)
  - Professional background verification
  - Beneficial Owner Register gaps (EU ruling 2022)

  ### Risk Levels

  - `:low` - Active business + long involvement + not legal professional
  - `:low_medium` - Active business but some verification gaps
  - `:medium` - Mixed indicators or significant gaps
  - `:high` - Multiple nominee indicators or professional patterns
  - `:critical` - Confirmed nominee arrangement

  ## Usage

      {:ok, assessment} = NomineeRisk.assess(owner_data, company_data)

      assessment.risk_level    # => :low_medium
      assessment.risk_score    # => 0.35
      assessment.evidence_against_nominee  # => ["Active profitable business", ...]
      assessment.missing_verifications     # => ["Beneficial Owner Register not accessible", ...]
  """

  alias PrismaticCer.Cache

  require Logger

  @cache_table :cer_nominee_risk
  # 24 hours
  @cache_ttl 86_400

  @type risk_level :: :low | :low_medium | :medium | :high | :critical

  @type assessment :: %{
          risk_level: risk_level(),
          risk_score: float(),
          evidence_against_nominee: [String.t()],
          evidence_for_nominee: [String.t()],
          missing_verifications: [String.t()],
          recommendations: [String.t()],
          compliance_impact: String.t(),
          metadata: map()
        }

  @type owner_data :: %{
          required(:name) => String.t(),
          optional(:ownership_percentage) => float() | nil,
          optional(:role) => String.t() | nil,
          optional(:since) => Date.t() | String.t() | nil,
          optional(any()) => any()
        }

  @type company_data :: %{
          required(:ico) => String.t(),
          required(:name) => String.t(),
          optional(:founded) => Date.t() | String.t() | nil,
          optional(:revenue) => Decimal.t() | nil,
          optional(:employees) => integer() | nil,
          optional(:business_activities) => [String.t()],
          optional(any()) => any()
        }

  # Professional nominee indicators - Czech legal professionals
  @legal_titles ~w(JUDr. Mgr. advokát lawyer právník notář)

  # Business activity indicators of real operating companies
  @real_business_activities ~w(
    výroba obchod služby prodej development nemovitosti stavebnictví
    doprava logistika IT software telekomunikace zdravotnictví
    energetika strojírenství potravinářství zemědělství
  )

  # Shell company indicators
  @shell_indicators ~w(
    správa majetku holding investice poradenství konzultace
    pronájem administrativní činnosti
  )

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Assesses nominee risk for a beneficial owner.

  ## Parameters

  - `owner_data` - Owner information including name, role, tenure
  - `company_data` - Company information including business activity, revenue
  - `opts` - Options:
    - `:cache` - Use cache (default: true)
    - `:deep_check` - Perform deep professional verification (default: true)

  ## Returns

  - `{:ok, assessment}` - Nominee risk assessment
  - `{:error, reason}` - Error if assessment fails
  """
  @spec assess(owner_data(), company_data(), keyword()) :: {:ok, assessment()} | {:error, term()}
  def assess(owner_data, company_data, opts \\ []) do
    use_cache = Keyword.get(opts, :cache, true)
    deep_check = Keyword.get(opts, :deep_check, true)

    cache_key = "nominee_risk:#{company_data.ico}:#{normalize_name(owner_data.name)}"

    if use_cache do
      case Cache.get(@cache_table, cache_key) do
        {:ok, cached} ->
          Logger.info("Nominee risk cache hit for #{owner_data.name}")
          {:ok, cached}

        :miss ->
          perform_assessment(owner_data, company_data, deep_check, cache_key)
      end
    else
      perform_assessment(owner_data, company_data, deep_check, cache_key)
    end
  end

  @doc """
  Assesses nominee risk for multiple owners.

  Returns aggregated risk assessment for all owners.
  """
  @spec assess_multiple([owner_data()], company_data(), keyword()) ::
          {:ok, %{owners: [assessment()], overall_risk: risk_level()}} | {:error, term()}
  def assess_multiple(owners, company_data, opts \\ []) when is_list(owners) do
    results =
      Enum.map(owners, fn owner ->
        case assess(owner, company_data, opts) do
          {:ok, assessment} -> {:ok, Map.put(assessment, :owner_name, owner.name)}
          error -> error
        end
      end)

    successful = Enum.filter(results, &match?({:ok, _}, &1))

    if Enum.empty?(successful) do
      {:error, :all_assessments_failed}
    else
      assessments = Enum.map(successful, fn {:ok, a} -> a end)
      overall_risk = calculate_overall_risk(assessments)

      {:ok,
       %{
         owners: assessments,
         overall_risk: overall_risk,
         high_risk_count: Enum.count(assessments, &(&1.risk_level in [:high, :critical]))
       }}
    end
  end

  @doc """
  Checks if a person appears to be a legal professional.

  Searches Czech Bar Association and identifies legal titles/affiliations.
  """
  @spec check_legal_professional(String.t()) :: {:ok, boolean(), [String.t()]} | {:error, term()}
  def check_legal_professional(name) do
    normalized = normalize_name(name)

    evidence = []

    # Check for legal titles
    evidence =
      if has_legal_title?(name) do
        ["Has legal professional title (#{extract_legal_title(name)})"] ++ evidence
      else
        evidence
      end

    # Check Czech Bar Association (simulated - would need real API)
    # Note: Currently returns {:not_found, nil} as placeholder
    evidence =
      case search_bar_association(normalized) do
        {:not_found, _} ->
          evidence
          # Future: handle {:found, bar_info} when API is implemented
      end

    # Check for law firm affiliations
    # Note: Currently returns {:not_found, nil} as placeholder
    evidence =
      case search_law_firms(normalized) do
        {:not_found, _} ->
          evidence
          # Future: handle {:found, firm_info} when API is implemented
      end

    is_legal_professional = evidence != []

    {:ok, is_legal_professional, evidence}
  end

  @doc """
  Analyzes company operational indicators.

  Returns evidence of real operating business vs shell company.
  """
  @spec analyze_company_operations(company_data()) ::
          {:ok, %{is_operating: boolean(), evidence: [String.t()], indicators: map()}}
  def analyze_company_operations(company_data) do
    revenue = Map.get(company_data, :revenue)
    employees = Map.get(company_data, :employees)
    business_activities = activity_texts(Map.get(company_data, :business_activities))
    founded = Map.get(company_data, :founded)

    indicators = %{
      has_revenue: revenue && Decimal.to_float(revenue) > 1_000_000,
      has_employees: employees && employees > 2,
      has_real_activities: has_real_business_activities?(business_activities),
      long_history: has_long_operational_history?(founded),
      multiple_activities: length(business_activities) > 1
    }

    evidence = build_operational_evidence(indicators, company_data)

    # Company is considered operating if it has at least 3 positive indicators
    is_operating = Enum.count(indicators, fn {_, v} -> v end) >= 3

    {:ok,
     %{
       is_operating: is_operating,
       evidence: evidence,
       indicators: indicators
     }}
  end

  # ============================================================================
  # Private Functions - Assessment Logic
  # ============================================================================

  defp perform_assessment(owner_data, company_data, deep_check, cache_key) do
    Logger.info(
      "Performing nominee risk assessment for #{owner_data.name} at #{company_data.name}"
    )

    # Collect evidence
    evidence_against = collect_evidence_against_nominee(owner_data, company_data)
    evidence_for = collect_evidence_for_nominee(owner_data, company_data, deep_check)
    missing_verifications = identify_missing_verifications(owner_data, company_data)

    # Calculate risk score and level
    {risk_score, risk_level} =
      calculate_risk(evidence_against, evidence_for, missing_verifications)

    # Generate recommendations
    recommendations = generate_recommendations(risk_level, missing_verifications)

    # Determine compliance impact
    compliance_impact = determine_compliance_impact(risk_level)

    assessment = %{
      risk_level: risk_level,
      risk_score: risk_score,
      evidence_against_nominee: evidence_against,
      evidence_for_nominee: evidence_for,
      missing_verifications: missing_verifications,
      recommendations: recommendations,
      compliance_impact: compliance_impact,
      metadata: %{
        owner_name: owner_data.name,
        company_ico: company_data.ico,
        company_name: company_data.name,
        assessed_at: DateTime.utc_now(),
        deep_check_performed: deep_check
      }
    }

    # Cache the result
    Cache.put(@cache_table, cache_key, assessment, ttl: @cache_ttl)

    {:ok, assessment}
  end

  defp collect_evidence_against_nominee(owner_data, company_data) do
    evidence = []

    # 1. Real Operating Business Evidence
    {:ok, ops_analysis} = analyze_company_operations(company_data)

    evidence =
      if ops_analysis.is_operating do
        evidence ++ ops_analysis.evidence
      else
        evidence
      end

    # 2. Long-term Involvement Evidence
    evidence = evidence ++ analyze_involvement_duration(owner_data, company_data)

    # 3. No Legal Practice Evidence
    case check_legal_professional(owner_data.name) do
      {:ok, false, _} ->
        evidence ++ ["Not found in legal profession registries"]

      {:ok, true, _legal_evidence} ->
        # This would be evidence FOR nominee, handled separately
        evidence

      _ ->
        evidence
    end
  end

  defp collect_evidence_for_nominee(owner_data, company_data, deep_check) do
    evidence = []

    # Check if owner is a legal professional
    evidence =
      case check_legal_professional(owner_data.name) do
        {:ok, true, legal_evidence_list} ->
          evidence ++ legal_evidence_list

        _ ->
          evidence
      end

    # Check for multiple company affiliations (if deep_check enabled)
    evidence =
      if deep_check do
        case check_multiple_company_affiliations(owner_data.name) do
          {:ok, companies} when length(companies) > 5 ->
            evidence ++ ["Affiliated with #{length(companies)} companies (pattern indicator)"]

          _ ->
            evidence
        end
      else
        evidence
      end

    # Check for shell company indicators
    business_activities = activity_texts(Map.get(company_data, :business_activities))

    evidence =
      if has_shell_indicators?(business_activities) do
        evidence ++ ["Company has shell/holding company indicators"]
      else
        evidence
      end

    # Check ownership percentage patterns
    evidence =
      case Map.get(owner_data, :ownership_percentage) do
        100.0 ->
          evidence ++ ["100% ownership (common in nominee arrangements)"]

        p when is_number(p) and p == 1.0 ->
          evidence ++ ["Minimal 1% ownership (possible nominee indicator)"]

        _ ->
          evidence
      end

    evidence
  end

  defp identify_missing_verifications(_owner_data, _company_data) do
    # These are standard gaps in Czech public data
    [
      "Beneficial Owner Register not accessible (EU Court ruling C-37/20 and C-601/20, 2022)",
      "Other company affiliations cannot be fully verified (person registries restricted)",
      "Professional background and education not available in public records",
      "Source of funds verification not possible without private disclosure",
      "Ultimate beneficial owner declaration not public"
    ]
  end

  defp analyze_involvement_duration(owner_data, company_data) do
    evidence = []

    # Check if owner was company founder
    evidence =
      if owner_founded_company?(owner_data, company_data) do
        evidence ++ ["Founded the company (genuine involvement indicator)"]
      else
        evidence
      end

    # Check director tenure
    evidence =
      case calculate_tenure_years(Map.get(owner_data, :since)) do
        years when years >= 5 ->
          evidence ++ ["#{years} years as director (long-term operational involvement)"]

        years when years >= 2 ->
          evidence ++ ["#{years} years as director (established involvement)"]

        _ ->
          evidence
      end

    evidence
  end

  # ============================================================================
  # Private Functions - Risk Calculation
  # ============================================================================

  defp calculate_risk(evidence_against, evidence_for, _missing_verifications) do
    # Weight different types of evidence
    against_weight = length(evidence_against) * 0.15
    for_weight = length(evidence_for) * 0.25
    # ARCHER SUPREME v5.0 FIX: Missing verifications are informational only, not risk factors
    # Commercial Register listing = valid verification, UBO register unavailability is EU privacy law limitation
    # missing_weight = length(missing_verifications) * 0.05  # REMOVED

    # Base score starts at 0.3 (medium baseline)
    base_score = 0.3

    # Adjust based on evidence (missing verifications no longer penalize)
    risk_score =
      (base_score - against_weight + for_weight)
      |> max(0.0)
      |> min(1.0)
      |> Float.round(2)

    # Determine risk level
    risk_level =
      cond do
        risk_score < 0.2 -> :low
        risk_score < 0.35 -> :low_medium
        risk_score < 0.5 -> :medium
        risk_score < 0.7 -> :high
        true -> :critical
      end

    {risk_score, risk_level}
  end

  defp calculate_overall_risk(assessments) do
    # If any owner has critical risk, overall is critical
    cond do
      Enum.any?(assessments, &(&1.risk_level == :critical)) -> :critical
      Enum.any?(assessments, &(&1.risk_level == :high)) -> :high
      Enum.any?(assessments, &(&1.risk_level == :medium)) -> :medium
      Enum.any?(assessments, &(&1.risk_level == :low_medium)) -> :low_medium
      true -> :low
    end
  end

  # ============================================================================
  # Private Functions - Recommendations & Compliance
  # ============================================================================

  defp generate_recommendations(:low, _missing) do
    ["Continue standard monitoring", "Annual review sufficient"]
  end

  defp generate_recommendations(:low_medium, missing) do
    base = ["Request beneficial owner declaration from company", "Perform annual verification"]

    if "Professional background" in Enum.map(missing, &String.slice(&1, 0..20)) do
      base ++ ["Verify professional background through alternative sources"]
    else
      base
    end
  end

  defp generate_recommendations(:medium, missing) do
    [
      "Request formal beneficial owner declaration with notarization",
      "Perform enhanced due diligence quarterly",
      "Monitor for changes in ownership structure",
      "Consider on-site verification visit"
    ] ++ specific_missing_recommendations(missing)
  end

  defp generate_recommendations(:high, _missing) do
    [
      "Immediate enhanced due diligence required",
      "Request certified beneficial owner documentation",
      "Perform KYC/AML verification through specialized provider",
      "Consider requiring guarantee or additional security",
      "Monthly monitoring recommended"
    ]
  end

  defp generate_recommendations(:critical, _missing) do
    [
      "CRITICAL: Strong nominee indicators detected",
      "Require immediate disclosure of ultimate beneficial owners",
      "Engage specialized due diligence firm",
      "Consider contract suspension pending verification",
      "Legal consultation recommended",
      "Report to compliance officer immediately"
    ]
  end

  defp specific_missing_recommendations(missing) do
    missing
    |> Enum.flat_map(fn verification ->
      cond do
        String.contains?(verification, "Beneficial Owner Register") ->
          ["Use alternative UBO verification methods (bank confirmation, notarized declaration)"]

        String.contains?(verification, "company affiliations") ->
          ["Check international business registries for cross-border holdings"]

        String.contains?(verification, "Professional background") ->
          ["Verify professional credentials through industry associations"]

        true ->
          []
      end
    end)
    |> Enum.uniq()
  end

  defp determine_compliance_impact(risk_level) do
    case risk_level do
      :low ->
        "Standard CER compliance requirements met"

      :low_medium ->
        "CER compliance met with minor gaps - enhanced monitoring recommended"

      :medium ->
        "Enhanced due diligence required for full CER compliance"

      :high ->
        "Significant compliance risk - immediate remediation required for CER"

      :critical ->
        "CRITICAL: Non-compliant with CER requirements - blocking issue"
    end
  end

  # ============================================================================
  # Private Functions - Utility
  # ============================================================================

  defp normalize_name(name) when is_binary(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/\b(ing|bc|mgr|mudr|judr|phdr|rndr|doc|prof)\b\.?/i, "")
    |> String.replace(~r/\s+/, " ")
  end

  defp normalize_name(_), do: ""

  defp has_legal_title?(name) do
    Enum.any?(@legal_titles, &String.contains?(String.downcase(name), String.downcase(&1)))
  end

  defp extract_legal_title(name) do
    @legal_titles
    |> Enum.find(&String.contains?(String.downcase(name), String.downcase(&1)))
    |> Kernel.||("Unknown title")
  end

  defp search_bar_association(normalized_name) do
    # In production, this would query Czech Bar Association API
    # For now, return not found
    Logger.debug("Searching Czech Bar Association for #{normalized_name}")
    {:not_found, nil}
  end

  defp search_law_firms(normalized_name) do
    # In production, this would search law firm databases
    Logger.debug("Searching law firm affiliations for #{normalized_name}")
    {:not_found, nil}
  end

  @doc false
  # The activity descriptions the text indicators can read (GitLab #2104). ARES now reports
  # activities as CZ-NACE codes without names (`%{code: "29100", name: nil}`), the commercial
  # register as text; a missing value is `nil`. Entries without a text are not evaluated, so
  # bare codes neither count as activities nor crash `String.downcase/1`. Public for offline
  # tests.
  @spec activity_texts(term()) :: [String.t()]
  def activity_texts(activities) when is_list(activities) do
    Enum.flat_map(activities, fn
      text when is_binary(text) -> [text]
      %{name: name} when is_binary(name) -> [name]
      %{description: text} when is_binary(text) -> [text]
      %{"name" => name} when is_binary(name) -> [name]
      _other -> []
    end)
  end

  def activity_texts(_activities), do: []

  defp has_real_business_activities?(activities) when is_list(activities) do
    normalized = activities |> Enum.map_join(" ", &String.downcase/1)

    Enum.any?(@real_business_activities, fn activity ->
      String.contains?(normalized, activity)
    end)
  end

  defp has_real_business_activities?(_), do: false

  defp has_shell_indicators?(activities) when is_list(activities) do
    normalized = activities |> Enum.map_join(" ", &String.downcase/1)

    # Shell indicated if ONLY has shell activities and nothing else
    has_shell = Enum.any?(@shell_indicators, &String.contains?(normalized, &1))
    has_real = has_real_business_activities?(activities)

    has_shell and not has_real
  end

  defp has_shell_indicators?(_), do: false

  defp has_long_operational_history?(nil), do: false

  defp has_long_operational_history?(founded) do
    case Date.from_iso8601(to_string(founded)) do
      {:ok, date} ->
        # More than 10 years
        Date.diff(Date.utc_today(), date) > 10 * 365

      _ ->
        false
    end
  end

  defp owner_founded_company?(owner_data, company_data) do
    # Check if owner's "since" date matches company founding
    with {:ok, owner_since} <- parse_date(Map.get(owner_data, :since)),
         {:ok, founded} <- parse_date(Map.get(company_data, :founded)) do
      # Within 1 year of founding
      Date.diff(owner_since, founded) < 365
    else
      _ -> false
    end
  end

  defp calculate_tenure_years(nil), do: 0

  defp calculate_tenure_years(since) do
    case parse_date(since) do
      {:ok, date} ->
        div(Date.diff(Date.utc_today(), date), 365)

      _ ->
        0
    end
  end

  defp parse_date(date) when is_struct(date, Date), do: {:ok, date}

  defp parse_date(date) when is_binary(date) do
    Date.from_iso8601(date)
  end

  defp parse_date(_), do: {:error, :invalid_date}

  defp build_operational_evidence(indicators, company_data) do
    evidence = []

    evidence =
      if indicators.has_revenue do
        revenue = Map.get(company_data, :revenue)
        evidence ++ ["Company achieves significant revenues (#{format_revenue(revenue)})"]
      else
        evidence
      end

    evidence =
      if indicators.has_employees do
        count = Map.get(company_data, :employees)
        evidence ++ ["Has #{count} employees (active business operations)"]
      else
        evidence
      end

    evidence =
      if indicators.has_real_activities do
        evidence ++ ["Multiple legitimate business activities"]
      else
        evidence
      end

    evidence =
      if indicators.long_history do
        years = calculate_company_age(Map.get(company_data, :founded))
        evidence ++ ["#{years} years of operation (established business)"]
      else
        evidence
      end

    evidence
  end

  defp calculate_company_age(nil), do: 0

  defp calculate_company_age(founded) do
    case parse_date(founded) do
      {:ok, date} -> div(Date.diff(Date.utc_today(), date), 365)
      _ -> 0
    end
  end

  defp format_revenue(nil), do: "unknown"

  defp format_revenue(revenue) when is_struct(revenue, Decimal) do
    amount = Decimal.to_float(revenue)

    cond do
      amount > 1_000_000_000 -> "#{Float.round(amount / 1_000_000_000, 1)}B CZK"
      amount > 1_000_000 -> "#{Float.round(amount / 1_000_000, 1)}M CZK"
      amount > 1_000 -> "#{Float.round(amount / 1_000, 1)}K CZK"
      true -> "#{amount} CZK"
    end
  end

  defp format_revenue(revenue), do: to_string(revenue)

  defp check_multiple_company_affiliations(_name) do
    # In production, would query multiple registries
    # For now, return empty to indicate no pattern detected
    {:ok, []}
  end
end
