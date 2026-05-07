defmodule Prismatic.GoldenPath.IntelligenceBridge do
  @moduledoc """
  Intelligence Bridge for Golden Path Investigations.

  Connects the Golden Path UI and AIAD/IR pipeline to real intelligence sources,
  orchestrating multi-source intelligence collection for comprehensive reports.

  ## Architecture

  ```
  Golden Path LiveView
        |
        v
  IntelligenceBridge.execute_investigation/2
        |
        +-- InputNormalizer (identify subject type)
        +-- AgentSelector (select appropriate agents)
        +-- RealIntelligenceSources (gather real data)
        +-- IRAnalyzer (risk assessment)
        +-- ReportSynthesizer (generate report)
        |
        v
  Comprehensive Intelligence Report
  ```

  ## Integration Points

  - **Golden Path UI**: `PrismaticWeb.GoldenPathLive`
  - **AIAD Pipeline**: `Prismatic.Investigations.PhaseExecutor`
  - **Real Sources**: `Prismatic.OSINT.RealIntelligenceSources`
  - **Report Generation**: `Prismatic.Investigations.ReportSynthesizer`

  ## Usage

      # Execute full investigation with real sources
      {:ok, report} = IntelligenceBridge.execute_investigation(
        "jan.novak@company.cz",
        %{depth: :comprehensive}
      )

      # Quick investigation (faster, fewer sources)
      {:ok, report} = IntelligenceBridge.execute_investigation(
        "12345678",
        %{depth: :quick}
      )
  """

  require Logger

  alias Prismatic.GoldenPath.AgentSelector
  alias Prismatic.GoldenPath.InputNormalizer
  alias Prismatic.Investigations
  alias Prismatic.OSINT.RealIntelligenceSources

  @type subject :: String.t()
  @type investigation_opts :: [depth: :quick | :standard | :comprehensive]
  @type investigation_result :: {:ok, map()} | {:error, term()}

  # Timeout configurations by depth
  @timeouts %{
    quick: 15_000,
    standard: 30_000,
    comprehensive: 60_000
  }

  # ============================================================================
  # PUBLIC API
  # ============================================================================

  @doc """
  Execute a complete Golden Path investigation with real intelligence sources.

  ## Parameters

    - `subject` - The investigation target (email, ICO, domain, etc.)
    - `opts` - Investigation options:
      - `:depth` - Investigation depth (:quick, :standard, :comprehensive)
      - `:case_id` - Optional case ID for tracking
      - `:run_id` - Optional run ID for epistemic pipeline

  ## Returns

    - `{:ok, report}` - Complete investigation report
    - `{:error, reason}` - Error with reason

  ## Examples

      # Email investigation
      {:ok, report} = IntelligenceBridge.execute_investigation("user@company.cz")

      # Czech company investigation with comprehensive depth
      {:ok, report} = IntelligenceBridge.execute_investigation(
        "12345678",
        depth: :comprehensive
      )
  """
  @spec execute_investigation(subject(), investigation_opts()) :: investigation_result()
  def execute_investigation(subject, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    depth = Keyword.get(opts, :depth, :standard)
    timeout = Map.get(@timeouts, depth, @timeouts.standard)

    Logger.info("[IntelligenceBridge] Starting investigation",
      subject: mask_subject(subject),
      depth: depth
    )

    with {:ok, normalized} <- normalize_subject(subject),
         {:ok, agents} <- select_agents(normalized),
         {:ok, intelligence} <- gather_intelligence(normalized, timeout),
         {:ok, analysis} <- perform_analysis(intelligence, agents),
         {:ok, report} <- synthesize_report(normalized, intelligence, analysis) do
      duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("[IntelligenceBridge] Investigation complete",
        subject: mask_subject(subject),
        duration_ms: duration,
        risk_level: get_in(report, [:risk_assessment, :level])
      )

      final_report =
        report
        |> Map.put(:duration_ms, duration)
        |> Map.put(:investigation_depth, depth)
        |> Map.put(:completed_at, DateTime.utc_now() |> DateTime.truncate(:second))

      {:ok, final_report}
    else
      {:error, reason} = error ->
        Logger.error("[IntelligenceBridge] Investigation failed",
          subject: mask_subject(subject),
          reason: inspect(reason)
        )

        error
    end
  end

  @doc """
  Execute investigation and create epistemic run (full pipeline integration).

  This connects to the full AIAD/IR pipeline, creating database records
  and enabling tracking through the epistemic investigation system.

  ## Parameters

    - `subject` - Investigation target
    - `case_id` - Investigation case ID
    - `opts` - Additional options

  ## Returns

    - `{:ok, %{run: run, report: report}}` - Run and report data
    - `{:error, reason}` - Error
  """
  @spec execute_with_epistemic_run(subject(), String.t(), investigation_opts()) ::
          investigation_result()
  def execute_with_epistemic_run(subject, case_id, opts \\ []) do
    with {:ok, case_record} <- get_or_create_case(subject, case_id),
         {:ok, run} <- Investigations.start_epistemic_run(case_record),
         {:ok, report} <- execute_investigation(subject, opts),
         {:ok, _updated_run} <- update_run_with_results(run, report) do
      {:ok, %{run: run, report: report, case: case_record}}
    end
  end

  @doc """
  Get quick intelligence summary without full investigation.

  Useful for previews and real-time suggestions.
  """
  @spec quick_summary(subject()) :: {:ok, map()} | {:error, term()}
  def quick_summary(subject) do
    with {:ok, normalized} <- normalize_subject(subject) do
      # InputNormalizer always returns a valid recognized type
      # (never returns :unknown - defaults to :person for unrecognized input)
      {:ok,
       %{
         subject: subject,
         type: normalized.type,
         valid: true,
         normalized_value: normalized.value,
         domain: Map.get(normalized, :domain),
         available_sources: RealIntelligenceSources.check_source_availability(),
         estimated_time_ms: estimate_investigation_time(normalized.type),
         metadata: Map.get(normalized, :metadata, %{})
       }}
    end
  end

  @doc """
  Check available intelligence sources and their status.
  """
  @spec check_sources() :: map()
  def check_sources do
    sources = RealIntelligenceSources.check_source_availability()

    %{
      sources: sources,
      fully_operational: Enum.all?(Map.values(sources), & &1),
      critical_sources_available: Map.get(sources, :ares) and Map.get(sources, :dns),
      enhanced_sources_available: Map.get(sources, :hibp),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # ============================================================================
  # PRIVATE FUNCTIONS - Investigation Pipeline
  # ============================================================================

  defp normalize_subject(subject) do
    case InputNormalizer.normalize(subject) do
      {:ok, normalized} -> {:ok, normalized}
      {:error, reason} -> {:error, {:normalization_failed, reason}}
    end
  end

  defp select_agents(normalized) do
    AgentSelector.select_agents(normalized)
  end

  defp gather_intelligence(normalized, timeout) do
    RealIntelligenceSources.gather_intelligence(
      normalized.value,
      normalized.type,
      timeout: timeout
    )
  end

  defp perform_analysis(intelligence, agents) do
    # Extract risk assessment from gathered intelligence
    risk =
      get_in(intelligence, [:intelligence, :risk]) || %{score: 0.0, level: :unknown, factors: []}

    # Add agent-based analysis layers
    analysis = %{
      risk_assessment: risk,
      agents_used: Enum.map(agents, & &1.agent_id),
      analysis_type: determine_analysis_type(intelligence),
      key_findings: extract_key_findings(intelligence),
      recommendations: generate_recommendations(risk, intelligence)
    }

    {:ok, analysis}
  end

  defp synthesize_report(normalized, intelligence, analysis) do
    report = %{
      id: Ecto.UUID.generate(),
      subject: normalized.value,
      subject_type: normalized.type,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),

      # Summary section
      summary: generate_summary(normalized, intelligence, analysis),

      # Intelligence details
      intelligence: intelligence.intelligence,

      # Risk assessment
      risk_assessment: analysis.risk_assessment,

      # Sources and confidence
      sources_queried: intelligence.sources_queried,
      confidence: intelligence.confidence,

      # Analysis details
      key_findings: analysis.key_findings,
      recommendations: analysis.recommendations,

      # Metadata
      metadata: %{
        real_data: true,
        sources_count: length(intelligence.sources_queried),
        agents_used: analysis.agents_used,
        analysis_type: analysis.analysis_type
      }
    }

    {:ok, report}
  end

  # ============================================================================
  # PRIVATE FUNCTIONS - Analysis Helpers
  # ============================================================================

  defp determine_analysis_type(intelligence) do
    case intelligence.identifier_type do
      :email -> :email_osint
      :ico -> :czech_business_dd
      :domain -> :domain_intelligence
      :ip -> :infrastructure_analysis
      _ -> :general_osint
    end
  end

  defp extract_key_findings(intelligence) do
    findings = []

    # Email-specific findings
    findings =
      case get_in(intelligence, [:intelligence, :email]) do
        %{breach_count: count} when count > 0 ->
          ["Email found in #{count} data breach(es)" | findings]

        _ ->
          findings
      end

    # Business-specific findings
    findings =
      case get_in(intelligence, [:intelligence, :legal, :has_insolvency_record]) do
        true -> ["Insolvency record found" | findings]
        _ -> findings
      end

    findings =
      case get_in(intelligence, [:intelligence, :business, :status]) do
        :inactive -> ["Company is inactive" | findings]
        :active -> ["Company is active" | findings]
        _ -> findings
      end

    # Domain-specific findings
    findings =
      case get_in(intelligence, [:intelligence, :domain, :dns]) do
        %{has_spf: false, has_dkim: false} ->
          ["Domain lacks email security (no SPF/DKIM)" | findings]

        _ ->
          findings
      end

    findings
  end

  defp generate_recommendations(risk, intelligence) do
    recommendations = []

    # Risk-based recommendations
    recommendations =
      case risk.level do
        :critical ->
          [
            "Immediate detailed review required",
            "Consider additional verification before proceeding" | recommendations
          ]

        :high ->
          [
            "Enhanced due diligence recommended",
            "Request additional documentation" | recommendations
          ]

        :medium ->
          ["Standard monitoring recommended", "Periodic review suggested" | recommendations]

        _ ->
          recommendations
      end

    # Type-specific recommendations
    recommendations =
      case intelligence.identifier_type do
        :email ->
          if get_in(intelligence, [:intelligence, :email, :breach_count]) || 0 > 0 do
            ["Verify email ownership directly", "Check for credential reuse" | recommendations]
          else
            recommendations
          end

        :ico ->
          if get_in(intelligence, [:intelligence, :legal, :has_insolvency_record]) do
            [
              "Review insolvency proceedings in detail",
              "Verify current financial status" | recommendations
            ]
          else
            recommendations
          end

        _ ->
          recommendations
      end

    Enum.uniq(recommendations)
  end

  defp generate_summary(normalized, intelligence, analysis) do
    type_description =
      case normalized.type do
        :email -> "email address"
        :ico -> "Czech company (ICO)"
        :domain -> "domain"
        :ip -> "IP address"
        :phone -> "phone number"
        :person -> "person"
        _ -> "subject"
      end

    risk_description =
      case analysis.risk_assessment.level do
        :minimal -> "No significant risk indicators found."
        :low -> "Minor risk indicators detected."
        :medium -> "Moderate risk indicators require attention."
        :high -> "Significant risk indicators identified."
        :critical -> "Critical risk indicators demand immediate review."
        _ -> "Risk assessment inconclusive."
      end

    sources_description =
      "Intelligence gathered from #{length(intelligence.sources_queried)} source(s): #{Enum.join(intelligence.sources_queried, ", ")}."

    """
    Investigation of #{type_description} "#{normalized.value}" completed.

    #{risk_description}

    #{sources_description}

    Confidence level: #{Float.round(intelligence.confidence * 100, 1)}%
    """
    |> String.trim()
  end

  defp estimate_investigation_time(type) do
    case type do
      :email -> 15_000
      :ico -> 20_000
      :domain -> 10_000
      :ip -> 5_000
      _ -> 15_000
    end
  end

  # ============================================================================
  # PRIVATE FUNCTIONS - Database Integration
  # ============================================================================

  defp get_or_create_case(subject, case_id) when is_binary(case_id) and case_id != "" do
    case Investigations.get_case!(case_id) do
      nil -> create_case_from_subject(subject)
      case_record -> {:ok, case_record}
    end
  rescue
    Ecto.NoResultsError -> create_case_from_subject(subject)
  end

  defp get_or_create_case(subject, _) do
    create_case_from_subject(subject)
  end

  defp create_case_from_subject(subject) do
    with {:ok, normalized} <- normalize_subject(subject) do
      Investigations.create_case(%{
        identifier: normalized.value,
        identifier_type: normalized.type,
        status: :active,
        priority: :normal,
        tags: ["golden_path", "real_intelligence"]
      })
    end
  end

  defp update_run_with_results(run, report) do
    # Update run progress to completed
    run
    |> Investigations.EpistemicRun.update_progress(:completed, 100, %{
      report_generated: true,
      risk_level: get_in(report, [:risk_assessment, :level]),
      sources_count: length(report.sources_queried)
    })
    |> Prismatic.Repo.update()
  end

  defp mask_subject(subject) when is_binary(subject) do
    if String.length(subject) > 8 do
      String.slice(subject, 0, 4) <> "***"
    else
      "***"
    end
  end

  defp mask_subject(_), do: "***"
end
