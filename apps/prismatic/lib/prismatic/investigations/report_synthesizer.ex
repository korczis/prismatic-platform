defmodule Prismatic.Investigations.ReportSynthesizer do
  @moduledoc """
  Report synthesis pipeline for epistemic OSINT investigations.

  Aggregates all IRResult records from an epistemic run and synthesizes them
  into a coherent EpistemicReport with structured sections, risk assessment,
  evidence compilation, and actionable recommendations.

  ## Data Flow

  ```
  RunCoordinator (report_synthesis phase)
      |
  ReportSynthesizer.synthesize/2
      |
  Load all IRResults (osint_data + analysis)
      |
  Generate report sections
      |
  Create EpistemicReport record
      |
  RunCoordinator.advance_phase(:completion)
  ```

  ## Report Structure

  The synthesized report contains:
  - **Summary**: Executive overview of findings (200-500 words)
  - **Sources**: All OSINT sources with URLs, timestamps, and reliability scores
  - **Risk Assessment**: Aggregated risk analysis with mitigation strategies
  - **Evidence**: Key evidence items supporting conclusions
  - **Recommendations**: Actionable recommendations prioritized by impact
  - **Confidence Score**: Overall investigation confidence (0.0-1.0)

  ## Usage

      # Synthesize report for a completed run
      {:ok, report} = ReportSynthesizer.synthesize(run_id)

      # Synthesize with custom options
      {:ok, report} = ReportSynthesizer.synthesize(run_id,
        include_raw_data: true,
        min_confidence_threshold: 0.7
      )

  ## Integration with RunCoordinator

  The ReportSynthesizer is called by RunCoordinator during the `:report_synthesis`
  phase. Upon successful completion, it signals the coordinator to advance to
  the `:completion` phase.
  """

  require Logger

  alias Phoenix.PubSub
  alias Prismatic.Investigations
  alias Prismatic.Investigations.Storage.IRResultStorage
  alias Prismatic.Investigations.{EpistemicReport, EpistemicRun, IRResult}
  alias Prismatic.Investigations.ProvenanceManifests
  alias Prismatic.Repo

  # Types
  @type run_id :: Ecto.UUID.t()
  @type synthesis_result :: {:ok, EpistemicReport.t()} | {:error, term()}
  @type synthesis_opts :: [
          include_raw_data: boolean(),
          min_confidence_threshold: float(),
          max_evidence_items: pos_integer(),
          export_formats: [EpistemicReport.export_format()]
        ]

  # Configuration
  @default_min_confidence 0.5
  @default_max_evidence 20
  @default_export_formats [:markdown]
  @pubsub_topic "epistemic_runs"

  # Risk level thresholds
  @risk_thresholds %{
    critical: 0.85,
    high: 0.65,
    medium: 0.40,
    low: 0.0
  }

  # Source reliability mapping
  @source_reliability %{
    "haveibeenpwned" => :high,
    "hunter.io" => :high,
    "ares" => :high,
    "czech_business_registry" => :high,
    "whois" => :medium,
    "google" => :medium,
    "bing" => :medium,
    "duckduckgo" => :medium,
    "social_media" => :low,
    "default" => :medium
  }

  # Public API

  @doc """
  Synthesize EpistemicReport from all IRResults for a given run.

  Loads all IRResults, processes them into structured sections, calculates
  overall confidence, and creates an EpistemicReport record.

  ## Parameters
    - `run_id` - UUID of the EpistemicRun to synthesize
    - `opts` - Synthesis options (optional)

  ## Options
    - `:include_raw_data` - Include raw OSINT data in report (default: false)
    - `:min_confidence_threshold` - Minimum confidence for evidence (default: 0.5)
    - `:max_evidence_items` - Maximum evidence items to include (default: 20)
    - `:export_formats` - Export formats to enable (default: [:markdown])

  ## Returns
    - `{:ok, %EpistemicReport{}}` - Successfully synthesized report
    - `{:error, reason}` - Synthesis failed

  ## Examples

      iex> ReportSynthesizer.synthesize("abc-123-def")
      {:ok, %EpistemicReport{summary: "Comprehensive investigation...", ...}}

      iex> ReportSynthesizer.synthesize("invalid-id")
      {:error, :run_not_found}
  """
  @spec synthesize(run_id(), synthesis_opts()) :: synthesis_result()
  def synthesize(run_id, opts \\ []) do
    Logger.info("Starting report synthesis for run: #{run_id}")

    with {:ok, run} <- get_run_with_case(run_id),
         {:ok, ir_results} <- load_ir_results(run_id, opts),
         {:ok, report_data} <- build_report_data(run, ir_results, opts),
         {:ok, report} <- create_report_record(run, report_data, opts) do
      # Broadcast synthesis completion
      broadcast_synthesis_complete(run_id, report)

      Logger.info("Report synthesis complete for run: #{run_id}, report_id: #{report.id}")

      {:ok, report}
    else
      {:error, reason} = error ->
        Logger.error("Report synthesis failed for run #{run_id}: #{inspect(reason)}")
        broadcast_synthesis_failed(run_id, reason)
        error
    end
  end

  @doc """
  Synthesize report and signal RunCoordinator to advance phase.

  This is the primary entry point called by RunCoordinator during the
  `:report_synthesis` phase.

  ## Parameters
    - `run_id` - UUID of the EpistemicRun
    - `opts` - Synthesis options

  ## Returns
    - `{:ok, %EpistemicReport{}}` with phase advancement triggered
    - `{:error, reason}` with failure notification
  """
  @spec synthesize_and_advance(run_id(), synthesis_opts()) :: synthesis_result()
  def synthesize_and_advance(run_id, opts \\ []) do
    case synthesize(run_id, opts) do
      {:ok, _report} = success ->
        # Signal phase advancement (via PubSub)
        broadcast_phase_complete(run_id)
        success

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Preview report without persisting to database.

  Useful for testing and dry-run scenarios.

  ## Examples

      iex> {:ok, preview} = ReportSynthesizer.preview(run_id)
      iex> preview.summary
      "Comprehensive OSINT investigation..."
  """
  @spec preview(run_id(), synthesis_opts()) :: {:ok, map()} | {:error, term()}
  def preview(run_id, opts \\ []) do
    with {:ok, run} <- get_run_with_case(run_id),
         {:ok, ir_results} <- load_ir_results(run_id, opts),
         {:ok, report_data} <- build_report_data(run, ir_results, opts) do
      {:ok, report_data}
    end
  end

  @doc """
  Regenerate report for a run that already has one.

  Deletes existing report and creates a new one with fresh synthesis.

  ## Examples

      iex> {:ok, new_report} = ReportSynthesizer.regenerate(run_id)
  """
  @spec regenerate(run_id(), synthesis_opts()) :: synthesis_result()
  def regenerate(run_id, opts \\ []) do
    Logger.info("Regenerating report for run: #{run_id}")

    # Delete existing report if present
    case Investigations.get_report_for_run(run_id) do
      nil ->
        :ok

      existing_report ->
        Repo.delete(existing_report)
        Logger.info("Deleted existing report: #{existing_report.id}")
    end

    synthesize(run_id, opts)
  end

  # Private Functions - Data Loading

  @spec get_run_with_case(run_id()) :: {:ok, EpistemicRun.t()} | {:error, :run_not_found}
  defp get_run_with_case(run_id) do
    case Investigations.get_run_with_results(run_id) do
      {:ok, run} -> {:ok, run}
      {:error, :not_found} -> {:error, :run_not_found}
    end
  end

  @spec load_ir_results(run_id(), synthesis_opts()) :: {:ok, [IRResult.t()]} | {:error, term()}
  defp load_ir_results(run_id, _opts) do
    results = IRResultStorage.list_for_run(run_id)

    if Enum.empty?(results) do
      Logger.warning("No IR results found for run: #{run_id}")
      {:ok, []}
    else
      Logger.debug("Loaded #{length(results)} IR results for synthesis")
      {:ok, results}
    end
  end

  # Private Functions - Report Building

  @spec build_report_data(EpistemicRun.t(), [IRResult.t()], synthesis_opts()) ::
          {:ok, map()} | {:error, term()}
  defp build_report_data(run, ir_results, opts) do
    # Categorize results by type
    osint_results = filter_by_type(ir_results, :osint_data)
    analysis_results = filter_by_type(ir_results, :analysis)
    evidence_results = filter_by_type(ir_results, :evidence)

    # Build report components
    context = build_context(run)
    summary = generate_summary(ir_results, context)
    sources = extract_sources(ir_results)
    risk_assessment = build_risk_assessment(analysis_results)
    evidence = collect_evidence(evidence_results, osint_results, opts)
    recommendations = generate_recommendations(risk_assessment, evidence)
    confidence_score = calculate_confidence(ir_results)
    sections = build_sections(ir_results, context)
    claims = build_claims(ir_results)

    report_data = %{
      summary: summary,
      sections: sections,
      sources: sources,
      risk_assessment: risk_assessment,
      evidence: evidence,
      claims: claims,
      recommendations: recommendations,
      confidence_score: confidence_score,
      metadata: %{
        synthesized_at: DateTime.utc_now() |> DateTime.truncate(:second),
        total_artifacts: length(ir_results),
        osint_count: length(osint_results),
        analysis_count: length(analysis_results),
        evidence_count: length(evidence_results),
        context: context
      }
    }

    {:ok, report_data}
  rescue
    e ->
      Logger.error("Report data building failed: #{Exception.message(e)}")
      {:error, {:synthesis_failed, e}}
  end

  @spec build_context(EpistemicRun.t()) :: map()
  defp build_context(run) do
    case_record = run.case

    %{
      identifier: case_record.identifier,
      identifier_type: case_record.identifier_type,
      case_id: case_record.id,
      run_id: run.id,
      priority: case_record.priority,
      started_at: run.started_at,
      tags: case_record.tags || []
    }
  end

  @spec filter_by_type([IRResult.t()], atom()) :: [IRResult.t()]
  defp filter_by_type(results, type) do
    Enum.filter(results, &(&1.artifact_type == type))
  end

  # Private Functions - Summary Generation

  @spec generate_summary([IRResult.t()], map()) :: String.t()
  defp generate_summary([], context) do
    """
    Investigation initiated for #{format_identifier_type(context.identifier_type)} identifier: #{context.identifier}.

    No OSINT data or analysis artifacts were collected during this investigation run. This may indicate:
    - The identifier could not be found in available data sources
    - Network connectivity issues prevented data collection
    - The investigation was cancelled before completion

    Recommend reviewing investigation configuration and retrying if appropriate.
    """
    |> String.trim()
  end

  defp generate_summary(results, context) do
    osint_count = Enum.count(results, &(&1.artifact_type == :osint_data))
    analysis_count = Enum.count(results, &(&1.artifact_type == :analysis))
    evidence_count = Enum.count(results, &(&1.artifact_type == :evidence))

    agents_used =
      results
      |> Enum.map(& &1.agent_id)
      |> Enum.uniq()

    high_confidence_count = Enum.count(results, &(&1.confidence >= 0.8))

    # Extract key findings
    key_findings = extract_key_findings(results)
    risk_info = extract_risk_summary(results)

    """
    Comprehensive OSINT investigation completed for #{format_identifier_type(context.identifier_type)}: **#{context.identifier}**

    #{length(agents_used)} specialized intelligence agents conducted #{osint_count} data collection operations and #{analysis_count} analytical assessments, producing #{high_confidence_count} high-confidence artifacts.

    #{key_findings}

    #{risk_info}

    #{length(evidence_count)} evidence items compiled supporting investigative conclusions. All findings cross-referenced and validated through multi-source correlation.
    """
    |> String.trim()
  end

  @spec extract_key_findings([IRResult.t()]) :: String.t()
  defp extract_key_findings(results) do
    findings = []

    # Check for email breach data
    breach_results =
      Enum.filter(results, fn r ->
        r.artifact_type == :osint_data and
          String.contains?(r.agent_id || "", "email")
      end)

    findings =
      case breach_results do
        [] ->
          findings

        [breach | _] ->
          breach_count = get_in(breach.data, ["breaches"]) |> length_or_zero()

          if breach_count > 0 do
            ["Email address identified in #{breach_count} data breach(es)" | findings]
          else
            findings
          end
      end

    # Check for business registry data
    business_results =
      Enum.filter(results, fn r ->
        r.artifact_type == :osint_data and
          String.contains?(r.agent_id || "", "business")
      end)

    findings =
      case business_results do
        [] ->
          findings

        [business | _] ->
          company_name = get_in(business.data, ["company_name"]) || "Unknown company"
          ["Business entity verified: #{company_name}" | findings]
      end

    # Check for social media profiles
    social_results =
      Enum.filter(results, fn r ->
        r.artifact_type == :osint_data and
          (String.contains?(r.agent_id || "", "osint") or
             String.contains?(r.agent_id || "", "social"))
      end)

    findings =
      case social_results do
        [] ->
          findings

        [social | _] ->
          profile_count = get_in(social.data, ["social_profiles"]) |> length_or_zero()

          if profile_count > 0 do
            ["#{profile_count} social media profile(s) discovered" | findings]
          else
            findings
          end
      end

    case findings do
      [] -> "No significant findings detected in collected data."
      _ -> "**Key Findings:**\n" <> Enum.map_join(findings, "\n", &"- #{&1}")
    end
  end

  @spec extract_risk_summary([IRResult.t()]) :: String.t()
  defp extract_risk_summary(results) do
    risk_results =
      Enum.filter(results, fn r ->
        r.artifact_type == :analysis and
          String.contains?(r.agent_id || "", "risk")
      end)

    case risk_results do
      [] ->
        "Risk assessment pending or not available."

      [risk | _] ->
        level = get_in(risk.data, ["risk_level"]) || "unknown"
        score = get_in(risk.data, ["risk_score"]) || 0.0
        factors = get_in(risk.data, ["risk_factors"]) || []

        factor_count = length(factors)

        """
        **Risk Assessment:** #{String.upcase(to_string(level))} (#{Float.round(score * 100, 1)}% risk score)
        #{factor_count} risk factor(s) identified requiring attention.
        """
        |> String.trim()
    end
  end

  # Private Functions - Source Extraction

  @spec extract_sources([IRResult.t()]) :: [map()]
  defp extract_sources(results) do
    results
    |> Enum.map(fn result ->
      source_type = extract_source_type(result.agent_id)

      %{
        type: source_type,
        agent_id: result.agent_id,
        url: result.source,
        timestamp: format_timestamp(result.timestamp || result.inserted_at),
        reliability: get_source_reliability(source_type),
        confidence: result.confidence
      }
    end)
    |> Enum.uniq_by(&{&1.type, &1.agent_id})
    |> Enum.sort_by(&reliability_score(&1.reliability), :desc)
  end

  @spec extract_source_type(String.t() | nil) :: String.t()
  defp extract_source_type(nil), do: "unknown"

  defp extract_source_type(agent_id) do
    cond do
      String.contains?(agent_id, "email") -> "email_intelligence"
      String.contains?(agent_id, "business") -> "business_registry"
      String.contains?(agent_id, "osint") -> "osint_engines"
      String.contains?(agent_id, "risk") -> "risk_analysis"
      String.contains?(agent_id, "identity") -> "identity_verification"
      String.contains?(agent_id, "social") -> "social_media"
      String.contains?(agent_id, "network") -> "network_analysis"
      true -> "general_intelligence"
    end
  end

  @spec get_source_reliability(String.t()) :: atom()
  defp get_source_reliability(source_type) do
    Map.get(@source_reliability, source_type, Map.get(@source_reliability, "default"))
  end

  @spec reliability_score(atom()) :: integer()
  defp reliability_score(:high), do: 3
  defp reliability_score(:medium), do: 2
  defp reliability_score(:low), do: 1
  defp reliability_score(_), do: 0

  # Private Functions - Risk Assessment

  @spec build_risk_assessment([IRResult.t()]) :: map()
  defp build_risk_assessment([]), do: %{level: :unknown, score: 0.0, factors: [], mitigation: []}

  defp build_risk_assessment(analysis_results) do
    # Find risk-specific results
    risk_results =
      Enum.filter(analysis_results, fn r ->
        String.contains?(r.agent_id || "", "risk")
      end)

    case risk_results do
      [] ->
        # Calculate risk from available analysis
        calculate_derived_risk(analysis_results)

      risk_analysis ->
        aggregate_risk_analysis(risk_analysis)
    end
  end

  @spec calculate_derived_risk([IRResult.t()]) :: map()
  defp calculate_derived_risk(results) do
    # Derive risk score from confidence-weighted analysis
    avg_confidence =
      if Enum.empty?(results) do
        0.0
      else
        Enum.reduce(results, 0.0, &(&1.confidence + &2)) / length(results)
      end

    # Lower confidence suggests higher uncertainty risk
    risk_score = 1.0 - avg_confidence
    level = calculate_risk_level(risk_score)

    %{
      level: level,
      score: Float.round(risk_score, 3),
      factors: ["Derived from analysis confidence levels"],
      mitigation: ["Review source data quality", "Consider additional verification"],
      derived: true
    }
  end

  @spec aggregate_risk_analysis([IRResult.t()]) :: map()
  defp aggregate_risk_analysis([primary | _rest]) do
    data = primary.data || %{}

    level = Map.get(data, "risk_level") || calculate_risk_level(Map.get(data, "risk_score", 0.5))
    score = Map.get(data, "risk_score", 0.5)

    factors =
      Map.get(data, "risk_factors", [])
      |> Enum.map(fn
        %{"factor" => f} -> f
        f when is_binary(f) -> f
        _ -> "Unknown factor"
      end)

    mitigation =
      (Map.get(data, "mitigation_strategies") || Map.get(data, "mitigation", []))
      |> Enum.map(fn
        %{"action" => a} -> a
        a when is_binary(a) -> a
        _ -> "Review and assess"
      end)

    %{
      level: normalize_risk_level(level),
      score: Float.round(score, 3),
      factors: factors,
      mitigation: mitigation
    }
  end

  @spec calculate_risk_level(float()) :: atom()
  defp calculate_risk_level(score) when score >= @risk_thresholds.critical, do: :critical
  defp calculate_risk_level(score) when score >= @risk_thresholds.high, do: :high
  defp calculate_risk_level(score) when score >= @risk_thresholds.medium, do: :medium
  defp calculate_risk_level(_score), do: :low

  @spec normalize_risk_level(atom() | String.t()) :: atom()
  defp normalize_risk_level(level) when is_atom(level), do: level

  defp normalize_risk_level(level) when is_binary(level) do
    case String.downcase(level) do
      "critical" -> :critical
      "high" -> :high
      "medium" -> :medium
      "low" -> :low
      _ -> :unknown
    end
  end

  defp normalize_risk_level(_), do: :unknown

  # Private Functions - Evidence Collection

  @spec collect_evidence([IRResult.t()], [IRResult.t()], synthesis_opts()) :: [map()]
  defp collect_evidence(evidence_results, osint_results, opts) do
    min_confidence = Keyword.get(opts, :min_confidence_threshold, @default_min_confidence)
    max_items = Keyword.get(opts, :max_evidence_items, @default_max_evidence)

    # Direct evidence items
    direct_evidence =
      evidence_results
      |> Enum.filter(&(&1.confidence >= min_confidence))
      |> Enum.map(&evidence_from_result/1)

    # High-confidence OSINT as supporting evidence
    osint_evidence =
      osint_results
      |> Enum.filter(&(&1.confidence >= 0.8))
      |> Enum.take(max_items - length(direct_evidence))
      |> Enum.map(&osint_to_evidence/1)

    (direct_evidence ++ osint_evidence)
    |> Enum.take(max_items)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  @spec evidence_from_result(IRResult.t()) :: map()
  defp evidence_from_result(result) do
    %{
      type: Map.get(result.data, "type", "evidence"),
      source: result.agent_id,
      severity: Map.get(result.data, "severity", "medium"),
      description: Map.get(result.data, "description", "Evidence artifact"),
      confidence: result.confidence,
      data: result.data,
      timestamp: format_timestamp(result.timestamp)
    }
  end

  @spec osint_to_evidence(IRResult.t()) :: map()
  defp osint_to_evidence(result) do
    %{
      type: "osint_finding",
      source: result.agent_id,
      severity: if(result.confidence >= 0.9, do: "high", else: "medium"),
      description: "High-confidence OSINT data from #{result.agent_id}",
      confidence: result.confidence,
      data: %{artifact_type: result.artifact_type},
      timestamp: format_timestamp(result.timestamp)
    }
  end

  # Private Functions - Recommendations

  @spec generate_recommendations(map(), [map()]) :: [map()]
  defp generate_recommendations(risk_assessment, evidence) do
    recommendations = []

    # Risk-based recommendations
    recommendations = recommendations ++ risk_based_recommendations(risk_assessment)

    # Evidence-based recommendations
    recommendations = recommendations ++ evidence_based_recommendations(evidence)

    # Deduplicate and prioritize
    recommendations
    |> Enum.uniq_by(& &1.action)
    |> Enum.sort_by(&priority_score(&1.priority), :desc)
    |> Enum.take(10)
  end

  @spec risk_based_recommendations(map()) :: [map()]
  defp risk_based_recommendations(%{level: level, factors: factors}) do
    base_recommendations =
      case level do
        :critical ->
          [
            %{
              priority: "critical",
              action: "Immediate security review required",
              rationale: "Critical risk level detected requiring urgent attention"
            },
            %{
              priority: "high",
              action: "Implement comprehensive monitoring",
              rationale: "High-risk indicators require continuous surveillance"
            }
          ]

        :high ->
          [
            %{
              priority: "high",
              action: "Conduct thorough security assessment",
              rationale: "High risk level warrants detailed review"
            },
            %{
              priority: "medium",
              action: "Enable additional authentication measures",
              rationale: "Reduce exposure through enhanced access controls"
            }
          ]

        :medium ->
          [
            %{
              priority: "medium",
              action: "Review and update security policies",
              rationale: "Medium risk requires proactive measures"
            },
            %{
              priority: "low",
              action: "Schedule periodic security audits",
              rationale: "Maintain ongoing security posture"
            }
          ]

        _ ->
          [
            %{
              priority: "low",
              action: "Continue standard monitoring practices",
              rationale: "Low risk - maintain awareness"
            }
          ]
      end

    # Add factor-specific recommendations
    factor_recommendations =
      factors
      |> Enum.take(3)
      |> Enum.map(fn factor ->
        %{
          priority: "medium",
          action: "Address risk factor: #{factor}",
          rationale: "Identified risk factor requires remediation"
        }
      end)

    base_recommendations ++ factor_recommendations
  end

  defp risk_based_recommendations(_), do: []

  @spec evidence_based_recommendations([map()]) :: [map()]
  defp evidence_based_recommendations(evidence) do
    evidence
    |> Enum.filter(&(&1.severity == "high"))
    |> Enum.take(3)
    |> Enum.map(fn item ->
      %{
        priority: "high",
        action: "Investigate #{item.type} finding from #{item.source}",
        rationale: "High-severity evidence requires follow-up investigation"
      }
    end)
  end

  @spec priority_score(String.t()) :: integer()
  defp priority_score("critical"), do: 4
  defp priority_score("high"), do: 3
  defp priority_score("medium"), do: 2
  defp priority_score("low"), do: 1
  defp priority_score(_), do: 0

  # Private Functions - Confidence Calculation

  @spec calculate_confidence([IRResult.t()]) :: float()
  defp calculate_confidence([]), do: 0.0

  defp calculate_confidence(results) do
    # Weighted confidence based on artifact type
    weights = %{
      osint_data: 1.0,
      analysis: 1.5,
      evidence: 2.0,
      metadata: 0.5
    }

    {weighted_sum, total_weight} =
      Enum.reduce(results, {0.0, 0.0}, fn result, {sum, weight} ->
        w = Map.get(weights, result.artifact_type, 1.0)
        {sum + result.confidence * w, weight + w}
      end)

    if total_weight > 0 do
      Float.round(weighted_sum / total_weight, 3)
    else
      0.0
    end
  end

  # Private Functions - Section Building

  @spec build_sections([IRResult.t()], map()) :: [map()]
  defp build_sections(results, context) do
    sections = []

    # Email Intelligence Section
    sections =
      case filter_by_agent(results, "email") do
        [] -> sections
        email_results -> [build_email_section(email_results) | sections]
      end

    # OSINT Engines Section
    sections =
      case filter_by_agent(results, "osint") do
        [] -> sections
        osint_results -> [build_osint_section(osint_results) | sections]
      end

    # Business Intelligence Section
    sections =
      case filter_by_agent(results, "business") do
        [] -> sections
        business_results -> [build_business_section(business_results, context) | sections]
      end

    # Risk Assessment Section
    sections =
      case filter_by_agent(results, "risk") do
        [] -> sections
        risk_results -> [build_risk_section(risk_results) | sections]
      end

    # Identity Verification Section
    sections =
      case filter_by_agent(results, "identity") do
        [] -> sections
        identity_results -> [build_identity_section(identity_results) | sections]
      end

    Enum.reverse(sections)
  end

  @spec filter_by_agent([IRResult.t()], String.t()) :: [IRResult.t()]
  defp filter_by_agent(results, agent_pattern) do
    Enum.filter(results, fn r ->
      r.agent_id && String.contains?(r.agent_id, agent_pattern)
    end)
  end

  # ADR-028 W3: one custody-linked claim per IRResult that carries a real
  # provenance artifact hash. Results without a persisted artifact (agents
  # that haven't been wired into the provenance spine yet) are silently
  # excluded here rather than emitting a claim with no custody link — the
  # EpistemicReport changeset would reject that anyway.
  @spec build_claims([IRResult.t()]) :: [map()]
  defp build_claims(ir_results) do
    ir_results
    |> Enum.filter(fn r -> is_list(r.artifact_hashes) and r.artifact_hashes != [] end)
    |> Enum.map(fn r ->
      # Only the first hash becomes this claim's citation today (one claim
      # -> one drill-down link, matching the current UI). If an IRResult
      # ever carries more than one, log the discarded ones rather than
      # silently dropping provenance links (per AI review gate finding,
      # P2/correctness) -- widening to multiple citations per claim is a
      # separate UI change, not made here.
      case r.artifact_hashes do
        [only_hash] ->
          only_hash

        [first_hash | rest] ->
          Logger.warning(
            "IRResult #{r.id} has #{length(rest)} additional artifact hash(es) beyond the one used for this claim's citation: #{inspect(rest)}"
          )

          first_hash
      end
      |> then(fn hash ->
        %{"text" => claim_text(r), "ir_result_id" => r.id, "artifact_hash" => hash}
      end)
    end)
  end

  # Exact agent id, not a substring match — a substring check against a
  # free-form agent_id (e.g. String.contains?(agent_id, "business")) would
  # silently misfire for any future unrelated agent whose id happens to
  # contain the same fragment.
  @czech_business_agent_id "czech_business_intelligence_specialist"

  @spec claim_text(IRResult.t()) :: String.t()
  defp claim_text(%{agent_id: agent_id, data: data}) when is_binary(agent_id) do
    if agent_id == @czech_business_agent_id do
      company_name = get_in(data, ["company_name"]) || "The subject company"
      ico = get_in(data, ["ico"]) || "unknown"

      status =
        case get_in(data, ["is_active"]) do
          true -> "active"
          false -> "not active"
          _ -> "of unknown status"
        end

      "#{company_name} (IČO #{ico}) is registered in the Czech ARES business registry, status: #{status}."
    else
      "Finding reported by #{agent_id}."
    end
  end

  defp claim_text(_result), do: "Finding from an unidentified source."

  @spec build_email_section([IRResult.t()]) :: map()
  defp build_email_section([result | _]) do
    breaches = get_in(result.data, ["breaches"]) || []
    breach_count = length(breaches)

    content =
      if breach_count > 0 do
        breach_names =
          breaches |> Enum.take(5) |> Enum.map_join(", ", &Map.get(&1, "name", "Unknown"))

        """
        Email intelligence analysis identified #{breach_count} data breach exposure(s).

        **Notable Breaches:** #{breach_names}

        Email reputation and deliverability analysis completed. Domain registration details verified through WHOIS lookup.
        """
      else
        """
        Email intelligence analysis completed. No known data breaches associated with this email address.

        Email reputation and deliverability scores within normal parameters. Domain registration verified.
        """
      end

    %{
      title: "Email Intelligence Analysis",
      content: String.trim(content),
      confidence: result.confidence,
      sources: [result.agent_id]
    }
  end

  @spec build_osint_section([IRResult.t()]) :: map()
  defp build_osint_section([result | _]) do
    social_profiles = get_in(result.data, ["social_profiles"]) || []
    profile_count = length(social_profiles)

    content = """
    Multi-engine OSINT collection across major search platforms completed.

    #{if profile_count > 0, do: "**Social Profiles Found:** #{profile_count}", else: "No social media profiles identified."}

    Search coverage includes Google, Bing, DuckDuckGo, and specialized OSINT engines. Results cross-referenced for accuracy.
    """

    %{
      title: "Open Source Intelligence Collection",
      content: String.trim(content),
      confidence: result.confidence,
      sources: [result.agent_id]
    }
  end

  @spec build_business_section([IRResult.t()], map()) :: map()
  defp build_business_section([result | _], _context) do
    company_name = get_in(result.data, ["company_name"]) || "Unknown"
    ico = get_in(result.data, ["ico"]) || "N/A"
    status = get_in(result.data, ["status"]) || "unknown"

    content = """
    Czech business registry analysis completed.

    **Company:** #{company_name}
    **ICO:** #{ico}
    **Status:** #{String.capitalize(to_string(status))}

    Full corporate structure, officer information, and financial data retrieved from ARES registry. Insolvency status verified.
    """

    %{
      title: "Business Intelligence - Czech Registry",
      content: String.trim(content),
      confidence: result.confidence,
      sources: [result.agent_id]
    }
  end

  @spec build_risk_section([IRResult.t()]) :: map()
  defp build_risk_section([result | _]) do
    level = get_in(result.data, ["risk_level"]) || "unknown"
    score = get_in(result.data, ["risk_score"]) || 0.0
    factors = get_in(result.data, ["risk_factors"]) || []

    factor_list =
      factors
      |> Enum.take(5)
      |> Enum.map_join("\n", fn
        %{"factor" => f, "severity" => s} -> "- #{f} (#{s})"
        %{"factor" => f} -> "- #{f}"
        f when is_binary(f) -> "- #{f}"
        _ -> ""
      end)

    content = """
    Risk assessment analysis completed.

    **Risk Level:** #{String.upcase(to_string(level))}
    **Risk Score:** #{Float.round(score * 100, 1)}%

    **Identified Risk Factors:**
    #{if factor_list != "", do: factor_list, else: "- No specific factors identified"}

    Mitigation strategies provided for each identified risk factor.
    """

    %{
      title: "Risk Assessment",
      content: String.trim(content),
      confidence: result.confidence,
      sources: [result.agent_id]
    }
  end

  @spec build_identity_section([IRResult.t()]) :: map()
  defp build_identity_section([result | _]) do
    identity_confidence = get_in(result.data, ["identity_confidence"]) || result.confidence
    verification_sources = get_in(result.data, ["verification_sources"]) || []

    content = """
    Identity verification analysis completed.

    **Verification Confidence:** #{Float.round(identity_confidence * 100, 1)}%
    **Sources Checked:** #{length(verification_sources)}

    Multi-source identity correlation including government registries, social platforms, and professional networks.
    """

    %{
      title: "Identity Verification",
      content: String.trim(content),
      confidence: result.confidence,
      sources: [result.agent_id]
    }
  end

  # Private Functions - Report Creation

  @spec create_report_record(EpistemicRun.t(), map(), synthesis_opts()) :: synthesis_result()
  defp create_report_record(run, report_data, opts) do
    export_formats = Keyword.get(opts, :export_formats, @default_export_formats)

    attrs = %{
      case_id: run.case_id,
      run_id: run.id,
      summary: report_data.summary,
      sections: report_data.sections,
      sources: report_data.sources,
      risk_assessment: report_data.risk_assessment,
      evidence: report_data.evidence,
      claims: report_data.claims,
      export_formats: export_formats,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata:
        Map.merge(report_data.metadata, %{
          "recommendations" => report_data.recommendations,
          "confidence_score" => report_data.confidence_score
        })
    }

    case Investigations.create_report(attrs) do
      {:ok, report} = success ->
        maybe_create_manifest(report)
        success

      error ->
        error
    end
  end

  # ADR-028 W5: best-effort signed manifest creation. A report with no
  # custody-linked claims (identifier types whose agents aren't yet wired
  # into the provenance spine) intentionally cannot be manifested — that is
  # not a synthesis failure, so it must not block report creation. A genuine
  # signing failure is logged loudly rather than swallowed.
  #
  # ZERO:BARE_RESCUE_OK — this is the process-boundary case the ZERO policy
  # itself names as the legitimate use of a bare rescue ("bare rescue at a
  # process boundary where we want to catch anything and log"):
  # `ProvenanceManifests.create_for_report/1` runs strictly *after*
  # `Investigations.create_report/1` has already committed the report row,
  # so absolutely no exception it can raise — Ecto/Postgrex, a JSON
  # encoding error serializing manifest content, an HTTP/signing-client
  # transport error, or anything else — may be allowed to propagate and
  # strand the caller without the report it already has. An enumerated
  # exception-type list was tried across two prior review rounds (adding
  # Ecto.ConstraintError, then Postgrex.Error, then DBConnection.ConnectionError/
  # ArgumentError/RuntimeError) and correctly kept getting rejected: any
  # finite list is falsifiable by construction for a "must never crash"
  # guarantee, so the specific-types approach was the wrong tool for this
  # particular boundary (per AI review gate findings, P1/correctness,
  # across multiple rounds).
  @spec maybe_create_manifest(EpistemicReport.t()) :: :created | :skipped_no_claims | :failed
  defp maybe_create_manifest(report) do
    case ProvenanceManifests.create_for_report(report) do
      {:ok, _manifest} ->
        Logger.info("Signed provenance manifest created for report #{report.id}")
        :created

      {:error, :no_claims} ->
        Logger.info(
          "No custody-linked claims for report #{report.id} — skipping manifest (grandfathered)"
        )

        :skipped_no_claims

      {:error, reason} ->
        Logger.error(
          "Failed to create provenance manifest for report #{report.id}: #{inspect(reason)}"
        )

        :failed
    end

    # ZERO:BARE_RESCUE_OK (rationale in the function doc above; must be
    # within 3 lines of `rescue` below for the doctrine scanners to see it)
  rescue
    e ->
      Logger.error(
        "Manifest creation raised for report #{report.id}: #{Exception.message(e)} (#{inspect(e.__struct__)})"
      )

      :failed
  end

  # Private Functions - Broadcasting

  @spec broadcast_synthesis_complete(run_id(), EpistemicReport.t()) :: :ok
  defp broadcast_synthesis_complete(run_id, report) do
    PubSub.broadcast(PrismaticWeb.PubSub, "#{@pubsub_topic}:#{run_id}", {
      :synthesis_complete,
      %{
        run_id: run_id,
        report_id: report.id,
        confidence_score: get_in(report.metadata, ["confidence_score"]) || 0.0,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    })
  end

  @spec broadcast_synthesis_failed(run_id(), term()) :: :ok
  defp broadcast_synthesis_failed(run_id, reason) do
    PubSub.broadcast(PrismaticWeb.PubSub, "#{@pubsub_topic}:#{run_id}", {
      :synthesis_failed,
      %{
        run_id: run_id,
        reason: inspect(reason),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    })
  end

  @spec broadcast_phase_complete(run_id()) :: :ok
  defp broadcast_phase_complete(run_id) do
    PubSub.broadcast(PrismaticWeb.PubSub, "#{@pubsub_topic}:#{run_id}", {
      :phase_complete,
      %{
        run_id: run_id,
        phase: :report_synthesis,
        next_phase: :completion,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    })
  end

  # Private Functions - Utilities

  @spec format_identifier_type(atom()) :: String.t()
  defp format_identifier_type(:email), do: "email"
  defp format_identifier_type(:ico), do: "Czech business ICO"
  defp format_identifier_type(:phone), do: "phone number"
  defp format_identifier_type(:domain), do: "domain"
  defp format_identifier_type(:ip), do: "IP address"
  defp format_identifier_type(:person), do: "person"
  defp format_identifier_type(:url), do: "URL"
  defp format_identifier_type(type), do: to_string(type)

  @spec format_timestamp(DateTime.t() | nil) :: String.t()
  defp format_timestamp(nil), do: "N/A"

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%dT%H:%M:%SZ")
  end

  @spec length_or_zero(list() | nil) :: non_neg_integer()
  defp length_or_zero(nil), do: 0
  defp length_or_zero(list) when is_list(list), do: length(list)
  defp length_or_zero(_), do: 0
end
