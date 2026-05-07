defmodule Prismatic.Investigations.IRAnalyzer do
  @moduledoc """
  IR Analysis orchestrator for investigation workflows.

  Processes OSINT data through analysis agents to produce risk and identity intelligence.
  Coordinates with RunCoordinator to manage pipeline phase transitions.

  ## Pipeline Integration

  This module is called during the `ir_analysis` phase of the epistemic investigation pipeline:

  1. RunCoordinator advances to `:ir_analysis` phase
  2. IRAnalyzer.analyze/2 is invoked
  3. OSINT results are loaded from database
  4. Risk and Identity analysis agents process data in parallel
  5. Analysis IRResult records are created
  6. RunCoordinator advances to `:quality_validation` phase

  ## Analysis Agents

  - `risk-intelligence-commander` - Risk assessment and scoring
  - `identity-intelligence-commander` - Identity verification and correlation

  ## Usage

      # Analyze OSINT data for a run
      {:ok, results} = IRAnalyzer.analyze(run_id)

      # Analyze with custom options
      {:ok, results} = IRAnalyzer.analyze(run_id,
        timeout: 60_000,
        parallel: true
      )

  ## Risk Analysis Output

  Risk analysis produces structured assessments with:
  - Risk level: `:low`, `:medium`, `:high`, `:critical`
  - Risk score: 0.0-1.0 normalized score
  - Risk factors: List of identified risk indicators
  - Mitigation recommendations: Actionable security recommendations
  - Confidence: Analysis confidence score

  ## Identity Analysis Output

  Identity analysis produces correlation data with:
  - Verification status: Boolean identity verification
  - Identity markers: Discovered identity attributes
  - Correlations: Cross-reference relationships
  - Flags: Warning indicators (e.g., identity mismatch)
  """

  alias Prismatic.Investigations.{
    IRResult,
    Storage.IRResultStorage
  }

  alias Prismatic.{Investigations, Repo}
  alias PrismaticAgents.Coordination.Orchestrator, as: AgentOrchestrator

  require Logger

  # Analysis agents
  @analysis_agents [
    "risk-intelligence-commander",
    "identity-intelligence-commander"
  ]

  # Default configuration
  @default_timeout 120_000
  @default_parallel true
  @min_confidence_threshold 0.3

  # Risk level thresholds
  @risk_thresholds %{
    critical: 0.85,
    high: 0.65,
    medium: 0.35,
    low: 0.0
  }

  @type run_id :: String.t()
  @type analysis_opts :: [
          timeout: pos_integer(),
          parallel: boolean(),
          agents: [String.t()],
          min_confidence: float()
        ]
  @type analysis_result :: %{
          risk_analysis: map(),
          identity_analysis: map(),
          combined_confidence: float(),
          analysis_duration_ms: pos_integer()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Performs IR analysis on OSINT data for the specified run.

  Loads OSINT results from the database, executes risk and identity analysis
  agents in parallel (by default), and creates analysis IRResult records.

  ## Parameters

    * `run_id` - The epistemic run identifier
    * `opts` - Analysis options
      * `:timeout` - Maximum analysis time in milliseconds (default: 120_000)
      * `:parallel` - Execute agents in parallel (default: true)
      * `:agents` - Override default analysis agents
      * `:min_confidence` - Minimum confidence threshold (default: 0.3)

  ## Returns

    * `{:ok, analysis_result}` - Analysis completed successfully
    * `{:error, reason}` - Analysis failed

  ## Examples

      iex> IRAnalyzer.analyze("run-123")
      {:ok, %{
        risk_analysis: %{risk_level: :medium, risk_score: 0.45, ...},
        identity_analysis: %{verified: true, confidence: 0.85, ...},
        combined_confidence: 0.78,
        analysis_duration_ms: 3500
      }}

      iex> IRAnalyzer.analyze("run-123", timeout: 60_000, parallel: false)
      {:ok, %{...}}
  """
  @spec analyze(run_id(), analysis_opts()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(run_id, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    parallel = Keyword.get(opts, :parallel, @default_parallel)
    agents = Keyword.get(opts, :agents, @analysis_agents)
    min_confidence = Keyword.get(opts, :min_confidence, @min_confidence_threshold)

    Logger.info("Starting IR analysis for run: #{run_id}",
      agents: agents,
      parallel: parallel,
      timeout: timeout
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :investigations, :ir_analysis, :start],
      %{system_time: System.system_time()},
      %{run_id: run_id, agents: agents}
    )

    with {:ok, osint_results} <- load_osint_results(run_id),
         :ok <- validate_osint_data(osint_results, min_confidence),
         {:ok, context} <- build_analysis_context(run_id, osint_results),
         {:ok, analysis_results} <-
           execute_analysis(osint_results, context, agents, parallel, timeout),
         {:ok, ir_records} <- persist_analysis_results(run_id, analysis_results) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      result = %{
        risk_analysis: analysis_results.risk,
        identity_analysis: analysis_results.identity,
        combined_confidence: calculate_combined_confidence(analysis_results),
        analysis_duration_ms: duration_ms,
        ir_records_created: length(ir_records)
      }

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic, :investigations, :ir_analysis, :stop],
        %{duration_ms: duration_ms},
        %{run_id: run_id, success: true, records_created: length(ir_records)}
      )

      Logger.info("IR analysis completed for run: #{run_id}",
        duration_ms: duration_ms,
        records_created: length(ir_records)
      )

      {:ok, result}
    else
      {:error, reason} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        # Emit failure telemetry
        :telemetry.execute(
          [:prismatic, :investigations, :ir_analysis, :stop],
          %{duration_ms: duration_ms},
          %{run_id: run_id, success: false, error: inspect(reason)}
        )

        Logger.error("IR analysis failed for run: #{run_id}",
          reason: inspect(reason),
          duration_ms: duration_ms
        )

        error
    end
  end

  @doc """
  Loads OSINT results for a run from the database.

  Retrieves all IRResult records with artifact_type `:osint_data` for the given run.

  ## Parameters

    * `run_id` - The epistemic run identifier

  ## Returns

    * `{:ok, results}` - List of OSINT IRResult records
    * `{:error, :no_osint_data}` - No OSINT data found for run
  """
  @spec load_osint_results(run_id()) :: {:ok, [IRResult.t()]} | {:error, :no_osint_data}
  def load_osint_results(run_id) do
    results = IRResultStorage.list_for_run(run_id, artifact_type: :osint_data)

    case results do
      [] ->
        Logger.warning("No OSINT data found for run: #{run_id}")
        {:error, :no_osint_data}

      osint_results when is_list(osint_results) ->
        Logger.debug("Loaded #{length(osint_results)} OSINT results for run: #{run_id}")
        {:ok, osint_results}
    end
  end

  @doc """
  Gets the list of configured analysis agents.
  """
  @spec analysis_agents() :: [String.t()]
  def analysis_agents, do: @analysis_agents

  # ============================================================================
  # Analysis Execution
  # ============================================================================

  @spec execute_analysis([IRResult.t()], map(), [String.t()], boolean(), pos_integer()) ::
          {:ok, map()} | {:error, term()}
  defp execute_analysis(osint_results, context, agents, parallel, timeout) do
    analysis_tasks = build_analysis_tasks(osint_results, context, agents)

    if parallel do
      execute_parallel_analysis(analysis_tasks, timeout)
    else
      execute_sequential_analysis(analysis_tasks, timeout)
    end
  end

  @spec build_analysis_tasks([IRResult.t()], map(), [String.t()]) :: [map()]
  defp build_analysis_tasks(osint_results, context, agents) do
    Enum.map(agents, fn agent_id ->
      %{
        agent_id: agent_id,
        osint_results: osint_results,
        context: context,
        task_type: determine_task_type(agent_id)
      }
    end)
  end

  @spec determine_task_type(String.t()) :: atom()
  defp determine_task_type(agent_id) do
    cond do
      String.contains?(agent_id, "risk") -> :risk_analysis
      String.contains?(agent_id, "identity") -> :identity_analysis
      true -> :generic_analysis
    end
  end

  @spec execute_parallel_analysis([map()], pos_integer()) :: {:ok, map()} | {:error, term()}
  defp execute_parallel_analysis(tasks, timeout) do
    Logger.debug("Executing parallel analysis with #{length(tasks)} tasks")

    results =
      tasks
      |> Task.async_stream(
        fn task -> execute_single_analysis(task, timeout) end,
        max_concurrency: length(tasks),
        timeout: timeout,
        on_timeout: :kill_task
      )
      |> Enum.reduce(%{risk: nil, identity: nil, errors: []}, fn
        {:ok, {:ok, %{type: :risk_analysis} = result}}, acc ->
          %{acc | risk: result.analysis}

        {:ok, {:ok, %{type: :identity_analysis} = result}}, acc ->
          %{acc | identity: result.analysis}

        {:ok, {:error, reason}}, acc ->
          %{acc | errors: [reason | acc.errors]}

        {:exit, reason}, acc ->
          %{acc | errors: [{:task_exit, reason} | acc.errors]}
      end)

    finalize_analysis_results(results)
  end

  @spec execute_sequential_analysis([map()], pos_integer()) :: {:ok, map()} | {:error, term()}
  defp execute_sequential_analysis(tasks, timeout) do
    Logger.debug("Executing sequential analysis with #{length(tasks)} tasks")

    per_task_timeout = div(timeout, max(length(tasks), 1))

    results =
      Enum.reduce_while(tasks, %{risk: nil, identity: nil, errors: []}, fn task, acc ->
        case execute_single_analysis(task, per_task_timeout) do
          {:ok, %{type: :risk_analysis} = result} ->
            {:cont, %{acc | risk: result.analysis}}

          {:ok, %{type: :identity_analysis} = result} ->
            {:cont, %{acc | identity: result.analysis}}

          {:error, reason} ->
            {:cont, %{acc | errors: [reason | acc.errors]}}
        end
      end)

    finalize_analysis_results(results)
  end

  @spec execute_single_analysis(map(), pos_integer()) :: {:ok, map()} | {:error, term()}
  defp execute_single_analysis(task, timeout) do
    agent_id = task.agent_id
    task_type = task.task_type

    Logger.debug("Executing #{task_type} with agent: #{agent_id}")

    # Try to use the agent orchestrator if available
    result = execute_via_orchestrator_or_fallback(task, timeout)

    case result do
      {:ok, analysis_data} ->
        {:ok, %{type: task_type, agent_id: agent_id, analysis: analysis_data}}

      {:error, reason} ->
        Logger.warning("Agent #{agent_id} failed: #{inspect(reason)}")
        {:error, {agent_id, reason}}
    end
  end

  @spec execute_via_orchestrator_or_fallback(map(), pos_integer()) ::
          {:ok, map()} | {:error, term()}
  defp execute_via_orchestrator_or_fallback(task, timeout) do
    # Try to use the real agent orchestrator
    case try_agent_orchestrator(task, timeout) do
      {:ok, result} ->
        {:ok, result}

      {:error, :no_orchestrator} ->
        # Fall back to local analysis if orchestrator unavailable
        execute_local_analysis(task)

      {:error, :no_capable_agents} ->
        # Fall back to local analysis if no agents available
        Logger.info("No capable agents found, using local analysis for #{task.agent_id}")
        execute_local_analysis(task)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec try_agent_orchestrator(map(), pos_integer()) :: {:ok, map()} | {:error, term()}
  defp try_agent_orchestrator(task, timeout) do
    if Code.ensure_loaded?(AgentOrchestrator) and Process.whereis(AgentOrchestrator) do
      coordination_params = %{
        task: task.task_type,
        target: Map.get(task.context, :identifier),
        priority: Map.get(task.context, :priority, :normal),
        timeout: timeout,
        data: %{
          osint_results: Enum.map(task.osint_results, &extract_osint_data/1),
          context: task.context
        }
      }

      case AgentOrchestrator.coordinate([task.agent_id], coordination_params) do
        {:ok, [result | _]} when is_map(result) ->
          {:ok, extract_agent_result(result)}

        {:ok, []} ->
          {:error, :no_results}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :no_orchestrator}
    end
  end

  @spec execute_local_analysis(map()) :: {:ok, map()} | {:error, term()}
  defp execute_local_analysis(task) do
    case task.task_type do
      :risk_analysis ->
        execute_risk_analysis(task.osint_results, task.context)

      :identity_analysis ->
        execute_identity_analysis(task.osint_results, task.context)

      _ ->
        {:error, :unknown_task_type}
    end
  end

  # ============================================================================
  # Risk Analysis Implementation
  # ============================================================================

  @doc false
  @spec execute_risk_analysis([IRResult.t()], map()) :: {:ok, map()} | {:error, term()}
  def execute_risk_analysis(osint_results, context) do
    Logger.debug("Executing risk analysis on #{length(osint_results)} OSINT results")

    risk_factors = extract_risk_factors(osint_results)
    risk_score = calculate_risk_score(risk_factors)
    risk_level = determine_risk_level(risk_score)

    analysis = %{
      risk_level: risk_level,
      risk_score: risk_score,
      risk_factors: risk_factors,
      mitigation_recommendations: generate_mitigations(risk_factors, risk_level),
      confidence: calculate_analysis_confidence(osint_results),
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      context: %{
        identifier: Map.get(context, :identifier),
        identifier_type: Map.get(context, :identifier_type),
        osint_sources_count: length(osint_results)
      }
    }

    {:ok, analysis}
  rescue
    e in [RuntimeError, ArgumentError, KeyError, FunctionClauseError] ->
      Logger.warning("Risk analysis failed: #{inspect(e)}")
      {:error, {:risk_analysis_failed, e}}
  end

  @spec extract_risk_factors([IRResult.t()]) :: [map()]
  defp extract_risk_factors(osint_results) do
    osint_results
    |> Enum.flat_map(&extract_factors_from_result/1)
    |> Enum.uniq_by(& &1.factor)
    |> Enum.sort_by(& &1.severity_score, :desc)
  end

  @spec extract_factors_from_result(IRResult.t()) :: [map()]
  defp extract_factors_from_result(%IRResult{data: data} = result) when is_map(data) do
    factors = []

    # Check for email breaches
    factors =
      case Map.get(data, :breaches) || Map.get(data, "breaches") do
        nil ->
          factors

        breaches when is_integer(breaches) and breaches > 0 ->
          [
            %{
              factor: "email_breach",
              severity: severity_from_breach_count(breaches),
              severity_score: min(breaches * 0.15, 0.9),
              details: "Email found in #{breaches} data breach(es)",
              source: result.agent_id
            }
            | factors
          ]

        breaches when is_list(breaches) and breaches != [] ->
          [
            %{
              factor: "email_breach",
              severity: severity_from_breach_count(length(breaches)),
              severity_score: min(length(breaches) * 0.15, 0.9),
              details: "Email found in #{length(breaches)} data breach(es)",
              source: result.agent_id
            }
            | factors
          ]

        _ ->
          factors
      end

    # Check for domain warnings
    factors =
      case Map.get(data, :warnings) || Map.get(data, "warnings") do
        nil ->
          factors

        warnings when is_list(warnings) and warnings != [] ->
          Enum.reduce(warnings, factors, fn warning, acc ->
            [
              %{
                factor: "domain_warning",
                severity: :medium,
                severity_score: 0.4,
                details: warning,
                source: result.agent_id
              }
              | acc
            ]
          end)

        _ ->
          factors
      end

    # Check for suspicious patterns
    factors =
      if Map.get(data, :suspicious_patterns) || Map.get(data, "suspicious") do
        [
          %{
            factor: "suspicious_activity",
            severity: :high,
            severity_score: 0.7,
            details: "Suspicious activity patterns detected",
            source: result.agent_id
          }
          | factors
        ]
      else
        factors
      end

    # Check for low reputation
    factors =
      case Map.get(data, :reputation) || Map.get(data, "reputation") do
        reputation when is_atom(reputation) and reputation in [:low, :poor, :bad] ->
          [
            %{
              factor: "low_reputation",
              severity: :high,
              severity_score: 0.65,
              details: "Low reputation score detected",
              source: result.agent_id
            }
            | factors
          ]

        _ ->
          factors
      end

    factors
  end

  defp extract_factors_from_result(_), do: []

  @spec severity_from_breach_count(integer()) :: atom()
  defp severity_from_breach_count(count) when count >= 5, do: :critical
  defp severity_from_breach_count(count) when count >= 3, do: :high
  defp severity_from_breach_count(count) when count >= 1, do: :medium
  defp severity_from_breach_count(_), do: :low

  @spec calculate_risk_score([map()]) :: float()
  defp calculate_risk_score([]), do: 0.0

  defp calculate_risk_score(risk_factors) do
    # Weighted average of severity scores with diminishing returns
    {total_score, count} =
      risk_factors
      |> Enum.with_index()
      |> Enum.reduce({0.0, 0}, fn {factor, index}, {sum, cnt} ->
        # Apply diminishing weight for additional factors
        weight = 1.0 / (index + 1)
        {sum + factor.severity_score * weight, cnt + weight}
      end)

    if count > 0 do
      Float.round(total_score / count, 3)
    else
      0.0
    end
  end

  @spec determine_risk_level(float()) :: atom()
  defp determine_risk_level(score) do
    cond do
      score >= @risk_thresholds.critical -> :critical
      score >= @risk_thresholds.high -> :high
      score >= @risk_thresholds.medium -> :medium
      true -> :low
    end
  end

  @spec generate_mitigations([map()], atom()) :: [String.t()]
  defp generate_mitigations(risk_factors, risk_level) do
    base_mitigations =
      case risk_level do
        :critical ->
          [
            "Immediately enable multi-factor authentication",
            "Conduct comprehensive security audit",
            "Review all access permissions"
          ]

        :high ->
          [
            "Enable multi-factor authentication",
            "Monitor for suspicious activity",
            "Review security settings"
          ]

        :medium ->
          [
            "Consider enabling 2FA",
            "Regularly review account activity"
          ]

        :low ->
          [
            "Maintain good security hygiene"
          ]
      end

    # Add factor-specific mitigations
    factor_mitigations =
      risk_factors
      |> Enum.flat_map(&mitigation_for_factor/1)
      |> Enum.uniq()

    (base_mitigations ++ factor_mitigations) |> Enum.uniq() |> Enum.take(5)
  end

  @spec mitigation_for_factor(map()) :: [String.t()]
  defp mitigation_for_factor(%{factor: "email_breach"}) do
    ["Change passwords for affected accounts", "Monitor for phishing attempts"]
  end

  defp mitigation_for_factor(%{factor: "domain_warning"}) do
    ["Verify domain ownership", "Check DNS configuration"]
  end

  defp mitigation_for_factor(%{factor: "suspicious_activity"}) do
    ["Review recent account activity", "Enable login notifications"]
  end

  defp mitigation_for_factor(_), do: []

  # ============================================================================
  # Identity Analysis Implementation
  # ============================================================================

  @doc false
  @spec execute_identity_analysis([IRResult.t()], map()) :: {:ok, map()} | {:error, term()}
  def execute_identity_analysis(osint_results, context) do
    Logger.debug("Executing identity analysis on #{length(osint_results)} OSINT results")

    identity_markers = extract_identity_markers(osint_results)
    correlations = correlate_identities(identity_markers)
    flags = detect_identity_flags(identity_markers, correlations)

    analysis = %{
      verified: assess_verification_status(identity_markers, correlations),
      confidence: calculate_identity_confidence(identity_markers, correlations),
      identity_markers: identity_markers,
      correlations: correlations,
      flags: flags,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      context: %{
        identifier: Map.get(context, :identifier),
        identifier_type: Map.get(context, :identifier_type),
        osint_sources_count: length(osint_results)
      }
    }

    {:ok, analysis}
  rescue
    e in [RuntimeError, ArgumentError, KeyError, FunctionClauseError] ->
      Logger.warning("Identity analysis failed: #{inspect(e)}")
      {:error, {:identity_analysis_failed, e}}
  end

  @spec extract_identity_markers([IRResult.t()]) :: [map()]
  defp extract_identity_markers(osint_results) do
    osint_results
    |> Enum.flat_map(&extract_markers_from_result/1)
    |> consolidate_markers()
  end

  @spec extract_markers_from_result(IRResult.t()) :: [map()]
  defp extract_markers_from_result(%IRResult{data: data, agent_id: agent_id}) when is_map(data) do
    markers = []

    # Extract email marker
    markers =
      case Map.get(data, :email) || Map.get(data, "email") do
        nil ->
          markers

        email when is_binary(email) ->
          [%{type: "email", value: email, sources: [agent_id]} | markers]

        _ ->
          markers
      end

    # Extract name marker
    markers =
      case Map.get(data, :name) || Map.get(data, "name") do
        nil ->
          markers

        name when is_binary(name) ->
          [%{type: "name", value: name, sources: [agent_id]} | markers]

        _ ->
          markers
      end

    # Extract domain marker
    markers =
      case Map.get(data, :domain) || Map.get(data, "domain") do
        nil ->
          markers

        domain when is_binary(domain) ->
          [%{type: "domain", value: domain, sources: [agent_id]} | markers]

        _ ->
          markers
      end

    # Extract social profiles
    markers =
      case Map.get(data, :social_profiles) || Map.get(data, "social_profiles") do
        nil ->
          markers

        profiles when is_list(profiles) ->
          Enum.reduce(profiles, markers, fn profile, acc ->
            [%{type: "social_profile", value: profile, sources: [agent_id]} | acc]
          end)

        _ ->
          markers
      end

    # Extract ICO (Czech business ID)
    markers =
      case Map.get(data, :ico) || Map.get(data, "ico") do
        nil ->
          markers

        ico when is_binary(ico) ->
          [%{type: "ico", value: ico, sources: [agent_id]} | markers]

        _ ->
          markers
      end

    markers
  end

  defp extract_markers_from_result(_), do: []

  @spec consolidate_markers([map()]) :: [map()]
  defp consolidate_markers(markers) do
    markers
    |> Enum.group_by(fn m -> {m.type, m.value} end)
    |> Enum.map(fn {{type, value}, grouped} ->
      sources = grouped |> Enum.flat_map(& &1.sources) |> Enum.uniq()
      %{type: type, value: value, sources: sources}
    end)
  end

  @spec correlate_identities([map()]) :: [map()]
  defp correlate_identities(identity_markers) do
    # Find correlations between identity markers
    correlations = []

    # Email-domain correlation
    emails = Enum.filter(identity_markers, &(&1.type == "email"))
    domains = Enum.filter(identity_markers, &(&1.type == "domain"))

    correlations =
      for email <- emails, domain <- domains, reduce: correlations do
        acc ->
          if String.contains?(email.value, domain.value) do
            [
              %{
                entity1: email.value,
                entity2: domain.value,
                relationship: "email_uses_domain",
                confidence: 0.95
              }
              | acc
            ]
          else
            acc
          end
      end

    # Name-email correlation (simplified - checks if name appears in email)
    names = Enum.filter(identity_markers, &(&1.type == "name"))

    correlations =
      for name <- names, email <- emails, reduce: correlations do
        acc ->
          name_parts = name.value |> String.downcase() |> String.split(~r/\s+/)
          email_local = email.value |> String.split("@") |> List.first() |> String.downcase()

          if Enum.any?(name_parts, &String.contains?(email_local, &1)) do
            [
              %{
                entity1: name.value,
                entity2: email.value,
                relationship: "name_matches_email",
                confidence: 0.75
              }
              | acc
            ]
          else
            acc
          end
      end

    correlations
  end

  @spec detect_identity_flags([map()], [map()]) :: [String.t()]
  defp detect_identity_flags(identity_markers, correlations) do
    flags = []

    # Check for multiple emails (potential multiple personas)
    email_count = Enum.count(identity_markers, &(&1.type == "email"))
    flags = if email_count > 2, do: ["multiple_personas" | flags], else: flags

    # Check for conflicting names
    names = identity_markers |> Enum.filter(&(&1.type == "name")) |> Enum.map(& &1.value)
    flags = if length(Enum.uniq(names)) > 1, do: ["identity_mismatch" | flags], else: flags

    # Check for low correlation confidence
    avg_correlation_confidence =
      if correlations != [] do
        correlations |> Enum.map(& &1.confidence) |> Enum.sum() |> Kernel./(length(correlations))
      else
        0.0
      end

    flags =
      if avg_correlation_confidence < 0.5 and correlations != [] do
        ["weak_correlations" | flags]
      else
        flags
      end

    flags
  end

  @spec assess_verification_status([map()], [map()]) :: boolean()
  defp assess_verification_status(identity_markers, correlations) do
    # Identity is considered verified if:
    # 1. At least 2 identity markers exist
    # 2. At least 1 correlation exists with high confidence
    marker_count = length(identity_markers)
    high_confidence_correlations = Enum.count(correlations, &(&1.confidence >= 0.7))

    marker_count >= 2 and high_confidence_correlations >= 1
  end

  @spec calculate_identity_confidence([map()], [map()]) :: float()
  defp calculate_identity_confidence(identity_markers, correlations) do
    # Base confidence from marker count
    marker_confidence = min(length(identity_markers) * 0.15, 0.6)

    # Bonus for source diversity
    all_sources =
      identity_markers
      |> Enum.flat_map(& &1.sources)
      |> Enum.uniq()

    source_confidence = min(length(all_sources) * 0.1, 0.2)

    # Bonus for correlations
    correlation_confidence =
      if correlations != [] do
        avg =
          correlations
          |> Enum.map(& &1.confidence)
          |> Enum.sum()
          |> Kernel./(length(correlations))

        min(avg * 0.3, 0.2)
      else
        0.0
      end

    Float.round(marker_confidence + source_confidence + correlation_confidence, 3)
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec validate_osint_data([IRResult.t()], float()) :: :ok | {:error, term()}
  defp validate_osint_data([], _min_confidence) do
    {:error, :no_osint_data}
  end

  defp validate_osint_data(osint_results, min_confidence) do
    high_confidence_count =
      Enum.count(osint_results, fn result ->
        (result.confidence || 0.0) >= min_confidence
      end)

    if high_confidence_count > 0 do
      :ok
    else
      Logger.warning("All OSINT results below minimum confidence threshold: #{min_confidence}")
      # Continue anyway, but log warning
      :ok
    end
  end

  @spec build_analysis_context(run_id(), [IRResult.t()]) :: {:ok, map()} | {:error, term()}
  defp build_analysis_context(run_id, osint_results) do
    case Investigations.get_run_with_results(run_id) do
      {:ok, run} ->
        context = %{
          run_id: run_id,
          case_id: run.case_id,
          identifier: run.case && run.case.identifier,
          identifier_type: run.case && run.case.identifier_type,
          priority: run.case && run.case.priority,
          osint_count: length(osint_results),
          agents_used: osint_results |> Enum.map(& &1.agent_id) |> Enum.uniq()
        }

        {:ok, context}

      {:error, :not_found} ->
        # Build minimal context if run not found
        {:ok, %{run_id: run_id, osint_count: length(osint_results)}}
    end
  end

  @spec finalize_analysis_results(map()) :: {:ok, map()} | {:error, term()}
  defp finalize_analysis_results(%{risk: nil, identity: nil, errors: errors}) do
    {:error, {:all_analyses_failed, errors}}
  end

  defp finalize_analysis_results(%{risk: risk, identity: identity, errors: errors}) do
    # Provide fallback analysis if one succeeded
    final_risk = risk || generate_fallback_risk_analysis()
    final_identity = identity || generate_fallback_identity_analysis()

    if errors != [] do
      Logger.warning("Some analyses had errors: #{inspect(errors)}")
    end

    {:ok, %{risk: final_risk, identity: final_identity, partial_errors: errors}}
  end

  @spec generate_fallback_risk_analysis() :: map()
  defp generate_fallback_risk_analysis do
    %{
      risk_level: :low,
      risk_score: 0.0,
      risk_factors: [],
      mitigation_recommendations: ["Unable to complete full risk analysis"],
      confidence: 0.0,
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      fallback: true
    }
  end

  @spec generate_fallback_identity_analysis() :: map()
  defp generate_fallback_identity_analysis do
    %{
      verified: false,
      confidence: 0.0,
      identity_markers: [],
      correlations: [],
      flags: ["analysis_incomplete"],
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      fallback: true
    }
  end

  @spec calculate_combined_confidence(map()) :: float()
  defp calculate_combined_confidence(%{risk: risk, identity: identity}) do
    risk_conf = Map.get(risk || %{}, :confidence, 0.0)
    identity_conf = Map.get(identity || %{}, :confidence, 0.0)

    Float.round((risk_conf + identity_conf) / 2, 3)
  end

  @spec calculate_analysis_confidence([IRResult.t()]) :: float()
  defp calculate_analysis_confidence(osint_results) do
    if osint_results != [] do
      avg_confidence =
        osint_results
        |> Enum.map(&(&1.confidence || 0.0))
        |> Enum.sum()
        |> Kernel./(length(osint_results))

      Float.round(avg_confidence, 3)
    else
      0.0
    end
  end

  @spec extract_osint_data(IRResult.t()) :: map()
  defp extract_osint_data(%IRResult{data: data, agent_id: agent_id, confidence: confidence}) do
    %{
      data: data,
      agent_id: agent_id,
      confidence: confidence
    }
  end

  @spec extract_agent_result(map()) :: map()
  defp extract_agent_result(%{result: result}) when is_map(result), do: result
  defp extract_agent_result(result) when is_map(result), do: result
  defp extract_agent_result(_), do: %{}

  # ============================================================================
  # Persistence
  # ============================================================================

  @spec persist_analysis_results(run_id(), map()) :: {:ok, [IRResult.t()]} | {:error, term()}
  defp persist_analysis_results(run_id, %{risk: risk, identity: identity}) do
    records = []

    # Create risk analysis record
    records =
      if risk && not Map.get(risk, :fallback, false) do
        case create_analysis_record(run_id, "risk-intelligence-commander", :analysis, risk) do
          {:ok, record} -> [record | records]
          {:error, _} -> records
        end
      else
        records
      end

    # Create identity analysis record
    records =
      if identity && not Map.get(identity, :fallback, false) do
        case create_analysis_record(
               run_id,
               "identity-intelligence-commander",
               :analysis,
               identity
             ) do
          {:ok, record} -> [record | records]
          {:error, _} -> records
        end
      else
        records
      end

    {:ok, records}
  end

  @spec create_analysis_record(run_id(), String.t(), atom(), map()) ::
          {:ok, IRResult.t()} | {:error, term()}
  defp create_analysis_record(run_id, agent_id, artifact_type, analysis_data) do
    attrs = %{
      run_id: run_id,
      agent_id: agent_id,
      artifact_type: artifact_type,
      confidence: Map.get(analysis_data, :confidence, 0.5),
      data: analysis_data,
      source: "ir_analyzer",
      metadata: %{
        analyzer_version: "1.0.0",
        analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    }

    %IRResult{}
    |> IRResult.changeset(attrs)
    |> Repo.insert()
  end
end
