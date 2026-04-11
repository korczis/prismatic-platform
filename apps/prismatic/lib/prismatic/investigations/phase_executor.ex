defmodule Prismatic.Investigations.PhaseExecutor do
  @moduledoc """
  Phase execution module for epistemic investigation pipeline.

  Orchestrates the 4 core phases of epistemic investigation:
  1. OSINT Collection - Gather raw intelligence data
  2. IR Analysis - Process data with reasoning agents
  3. Quality Validation - Verify consistency and accuracy (optional for MVP)
  4. Report Synthesis - Aggregate results into final report

  Each phase:
  - Broadcasts phase start via MCP
  - Coordinates appropriate agents
  - Updates run progress in database
  - Broadcasts phase completion
  - Returns IRResults or report data

  ## Architecture

  The PhaseExecutor is called by RunCoordinator during phase transitions.
  It coordinates with:
  - MockAgents (for MVP) or real agents (future)
  - MCP Context Manager for blackboard coordination
  - Investigations context for database operations
  - Phoenix.PubSub for real-time updates

  ## Examples

      # Execute OSINT collection phase
      {:ok, ir_results} = PhaseExecutor.execute_osint_collection(run_id, %{
        identifier: "test@example.com",
        agents: [:email_intelligence_specialist, :osint_engines_specialist]
      })

      # Execute IR analysis phase
      {:ok, analysis_results} = PhaseExecutor.execute_ir_analysis(run_id, osint_results)

      # Execute quality validation phase
      {:ok, validation_results} = PhaseExecutor.execute_quality_validation(run_id, all_results)

      # Execute report synthesis phase
      {:ok, report} = PhaseExecutor.execute_report_synthesis(run_id, all_results)
  """

  require Logger

  alias Prismatic.Investigations
  alias Prismatic.Investigations.MCPContextManager

  # Note: AgentFailureHandler is available for error recovery but not used in current phase
  # alias Prismatic.Investigations.AgentFailureHandler
  alias Prismatic.Agents.Executor
  alias Prismatic.DecisionBridge
  alias Prismatic.Investigations.ProgressTracker

  @type run_id :: Ecto.UUID.t()
  @type phase_opts :: map()
  @type ir_results :: [Investigations.IRResult.t()]
  @type execution_result :: {:ok, ir_results()} | {:error, term()}

  @doc """
  Execute OSINT collection phase.

  Coordinates OSINT fetcher agents to gather raw intelligence data.

  ## Phase Flow
  1. Broadcast phase start to MCP
  2. Determine OSINT agents from options
  3. Generate mock agent responses (MVP) or invoke real agents
  4. Create IRResult records in database
  5. Update run progress
  6. Broadcast phase completion

  ## Parameters
    - `run_id` - EpistemicRun ID
    - `opts` - Options map with:
      - `:identifier` - Investigation target identifier
      - `:agents` - List of agent IDs to use
      - `:case_id` - Case ID for context

  ## Returns
    - `{:ok, ir_results}` - List of created IRResult records
    - `{:error, reason}` - Error if phase fails

  ## Examples

      iex> PhaseExecutor.execute_osint_collection(run_id, %{
      ...>   identifier: "test@example.com",
      ...>   agents: [:email_intelligence_specialist, :osint_engines_specialist]
      ...> })
      {:ok, [%IRResult{}, %IRResult{}]}
  """
  @spec execute_osint_collection(run_id(), phase_opts()) :: execution_result()
  def execute_osint_collection(run_id, opts) do
    Logger.info("Starting OSINT collection phase for run: #{run_id}")

    identifier = Map.get(opts, :identifier)
    agents = Map.get(opts, :agents, [:email_intelligence_specialist, :osint_engines_specialist])

    try do
      # Broadcast phase start via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_start(run_id, :osint_collection, %{
        agents: agents,
        identifier: identifier
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :gathering,
        percentage: 10,
        message: "Starting OSINT collection with #{length(agents)} agents...",
        metadata: %{agents: agents, identifier: identifier}
      })

      # Execute real OSINT agents for data collection
      agent_responses = execute_agents_batch(agents, identifier)

      # Create IRResult records in database
      ir_results =
        Enum.map(agent_responses, fn response ->
          case Investigations.create_ir_result(Map.put(response, :run_id, run_id)) do
            {:ok, ir_result} ->
              Logger.info(
                "Created IRResult from #{response.agent_id}: confidence=#{response.confidence}"
              )

              ir_result

            {:error, changeset} ->
              Logger.error("Failed to create IRResult: #{inspect(changeset.errors)}")
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      # Update run progress
      completion_pct = 35
      agents_active = Enum.map(agents, &to_string/1)

      run = Investigations.get_run!(run_id)

      {:ok, _updated_run} =
        run
        |> Prismatic.Investigations.EpistemicRun.update_progress(
          :osint_collection,
          completion_pct,
          %{
            agents_active: agents_active,
            artifacts_collected: length(ir_results)
          }
        )
        |> Prismatic.Repo.update()

      # Broadcast phase completion via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_complete(run_id, :osint_collection, %{
        artifacts_collected: length(ir_results),
        agents_completed: agents_active
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :gathering,
        percentage: 35,
        message: "OSINT collection complete: #{length(ir_results)} artifacts gathered",
        metadata: %{artifacts_collected: length(ir_results), agents_completed: agents_active}
      })

      Logger.info("OSINT collection phase complete: #{length(ir_results)} artifacts collected")

      {:ok, ir_results}
    rescue
      error ->
        Logger.error("OSINT collection phase failed: #{inspect(error)}")

        ProgressTracker.broadcast_progress(run_id, %{
          stage: :failed,
          percentage: 0,
          message: "OSINT collection failed: #{inspect(error)}"
        })

        {:error, {:phase_execution_failed, :osint_collection, error}}
    end
  end

  @doc """
  Execute IR analysis phase.

  Coordinates reasoning agents to process OSINT data and generate insights.

  ## Phase Flow
  1. Broadcast phase start to MCP
  2. Determine reasoning agents
  3. Generate analysis results based on OSINT data
  4. Create analysis IRResult records
  5. Update run progress
  6. Broadcast phase completion

  ## Parameters
    - `run_id` - EpistemicRun ID
    - `osint_results` - IRResults from OSINT collection phase
    - `opts` - Options map with:
      - `:identifier` - Investigation target
      - `:reasoning_agents` - List of reasoning agent IDs

  ## Returns
    - `{:ok, ir_results}` - List of analysis IRResult records
    - `{:error, reason}` - Error if phase fails

  ## Examples

      iex> PhaseExecutor.execute_ir_analysis(run_id, osint_results, %{
      ...>   identifier: "test@example.com",
      ...>   reasoning_agents: [:risk_intelligence_commander]
      ...> })
      {:ok, [%IRResult{artifact_type: :analysis}, ...]}
  """
  @spec execute_ir_analysis(run_id(), ir_results(), phase_opts()) :: execution_result()
  def execute_ir_analysis(run_id, osint_results, opts \\ %{}) do
    Logger.info("Starting IR analysis phase for run: #{run_id}")

    identifier = Map.get(opts, :identifier)
    identifier_type = Map.get(opts, :identifier_type, :unknown)

    reasoning_agents =
      Map.get(opts, :reasoning_agents, [
        :risk_intelligence_commander,
        :identity_intelligence_commander
      ])

    try do
      # Broadcast phase start via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_start(run_id, :ir_analysis, %{
        agents: reasoning_agents,
        osint_artifacts: length(osint_results)
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :analyzing,
        percentage: 40,
        message: "Starting IR analysis with #{length(reasoning_agents)} reasoning agents...",
        metadata: %{agents: reasoning_agents, osint_artifacts: length(osint_results)}
      })

      # NEW: Analyze OSINT findings with Detection Engine
      # Detection Engine always returns error (stub implementation)
      {:error, reason} =
        analyze_with_detection_engine(osint_results, identifier, identifier_type)

      Logger.warning(
        "Detection Engine analysis failed: #{inspect(reason)}, continuing without it"
      )

      detection_result = nil

      # Execute real reasoning agents for analysis
      analysis_responses = execute_agents_batch(reasoning_agents, identifier)

      # Enhance analysis responses with detection insights if available
      enhanced_responses =
        if detection_result do
          enhance_responses_with_detection(analysis_responses, detection_result)
        else
          analysis_responses
        end

      # Create analysis IRResult records with enhanced data
      analysis_results =
        Enum.map(enhanced_responses, fn response ->
          case Investigations.create_ir_result(Map.put(response, :run_id, run_id)) do
            {:ok, ir_result} ->
              Logger.info(
                "Created analysis IRResult from #{response.agent_id}: confidence=#{response.confidence}"
              )

              ir_result

            {:error, changeset} ->
              Logger.error("Failed to create analysis IRResult: #{inspect(changeset.errors)}")
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      # Update run progress
      completion_pct = 65
      agents_active = Enum.map(reasoning_agents, &to_string/1)

      run = Investigations.get_run!(run_id)
      total_artifacts = length(osint_results) + length(analysis_results)

      {:ok, _updated_run} =
        run
        |> Prismatic.Investigations.EpistemicRun.update_progress(
          :ir_analysis,
          completion_pct,
          %{
            agents_active: agents_active,
            artifacts_collected: total_artifacts
          }
        )
        |> Prismatic.Repo.update()

      # Broadcast phase completion via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_complete(run_id, :ir_analysis, %{
        analysis_results: length(analysis_results),
        total_artifacts: total_artifacts
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :analyzing,
        percentage: 65,
        message: "IR analysis complete: #{length(analysis_results)} analyses generated",
        metadata: %{analysis_results: length(analysis_results), total_artifacts: total_artifacts}
      })

      Logger.info("IR analysis phase complete: #{length(analysis_results)} analyses generated")

      {:ok, analysis_results}
    rescue
      error ->
        Logger.error("IR analysis phase failed: #{inspect(error)}")

        ProgressTracker.broadcast_progress(run_id, %{
          stage: :failed,
          percentage: 0,
          message: "IR analysis failed: #{inspect(error)}"
        })

        {:error, {:phase_execution_failed, :ir_analysis, error}}
    end
  end

  @doc """
  Execute quality validation phase.

  Validates consistency and accuracy of collected data and analysis using a comprehensive
  quality validation system with 8 different validation checks.

  ## Phase Flow
  1. Broadcast phase start to MCP
  2. Run data presence validation
  3. Validate confidence bounds and consistency
  4. Cross-validate findings between artifacts
  5. Check source diversity and temporal consistency
  6. Validate artifact-specific formats
  7. Generate quality score and recommendations
  8. Update run progress and broadcast completion

  ## Validation Checks
  1. **Data Presence** - Ensures all artifacts have non-empty data
  2. **Confidence Bounds** - Validates confidence scores are 0.0-1.0
  3. **Confidence Consistency** - Checks confidence matches data quality
  4. **Source Diversity** - Ensures multiple sources for high-confidence findings
  5. **Temporal Consistency** - Validates timestamp ordering and recency
  6. **Cross-Artifact Consistency** - Validates consistency between OSINT and analysis
  7. **Format Validation** - Artifact-specific format validation (email, domain, ICO, etc.)
  8. **Evidence Chain** - Ensures analysis artifacts reference OSINT sources

  ## Parameters
    - `run_id` - EpistemicRun ID
    - `all_results` - All IRResults from previous phases
    - `opts` - Options map with validation configuration

  ## Returns
    - `{:ok, validation_results}` - List of validation issue IRResults
    - `{:error, reason}` - Error if phase fails

  ## Examples

      iex> PhaseExecutor.execute_quality_validation(run_id, all_results)
      {:ok, []}  # No validation issues found

      iex> PhaseExecutor.execute_quality_validation(run_id, bad_results)
      {:ok, [%IRResult{artifact_type: :metadata, data: %{validation_issues: [...]}}]}
  """
  @spec execute_quality_validation(run_id(), ir_results(), phase_opts()) :: execution_result()
  def execute_quality_validation(run_id, all_results, opts \\ %{}) do
    Logger.info("Starting quality validation phase for run: #{run_id}")

    validation_config =
      Map.merge(
        %{
          min_confidence_for_high_claims: 0.7,
          min_sources_for_high_confidence: 2,
          max_age_hours: 24,
          strict_format_validation: false
        },
        Map.get(opts, :validation, %{})
      )

    try do
      # Broadcast phase start via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_start(run_id, :quality_validation, %{
        artifacts_to_validate: length(all_results),
        validation_checks: 8
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :analyzing,
        percentage: 70,
        message: "Running 8 quality validation checks on #{length(all_results)} artifacts...",
        metadata: %{artifacts_to_validate: length(all_results), validation_checks: 8}
      })

      # Run comprehensive quality validation
      validation_start = System.monotonic_time(:millisecond)
      validation_results = perform_quality_validation(all_results, validation_config)
      validation_duration = System.monotonic_time(:millisecond) - validation_start

      # Calculate overall validation status
      {validation_status, quality_score, validation_summary} =
        calculate_validation_status(validation_results)

      # Create validation metadata IRResult if issues found
      validation_artifacts =
        if validation_status != "passed" do
          create_validation_metadata_artifact(
            run_id,
            validation_results,
            quality_score,
            validation_duration
          )
        else
          []
        end

      # Update run progress
      completion_pct = 85

      run = Investigations.get_run!(run_id)

      {:ok, _updated_run} =
        run
        |> Prismatic.Investigations.EpistemicRun.update_progress(
          :quality_validation,
          completion_pct,
          %{
            validation_status: validation_status,
            quality_score: quality_score,
            artifacts_validated: length(all_results),
            validation_issues: length(validation_results),
            validation_duration_ms: validation_duration
          }
        )
        |> Prismatic.Repo.update()

      # Broadcast phase completion via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_complete(run_id, :quality_validation, %{
        status: validation_status,
        quality_score: quality_score,
        artifacts_validated: length(all_results),
        validation_issues: length(validation_results)
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :analyzing,
        percentage: 85,
        message: "Quality validation complete: #{validation_status} (#{validation_summary})",
        metadata: %{
          validation_status: validation_status,
          quality_score: quality_score,
          artifacts_validated: length(all_results),
          validation_issues: length(validation_results)
        }
      })

      Logger.info(
        "Quality validation phase complete: #{validation_status}, quality score: #{quality_score}, #{length(validation_results)} issues found"
      )

      {:ok, validation_artifacts}
    rescue
      error ->
        Logger.error("Quality validation phase failed: #{inspect(error)}")

        ProgressTracker.broadcast_progress(run_id, %{
          stage: :failed,
          percentage: 0,
          message: "Quality validation failed: #{inspect(error)}"
        })

        {:error, {:phase_execution_failed, :quality_validation, error}}
    end
  end

  @doc """
  Execute report synthesis phase.

  Aggregates all IRResults into final EpistemicReport.

  ## Phase Flow
  1. Broadcast phase start to MCP
  2. Fetch all IRResults for run
  3. Call ReportBuilder to synthesize report
  4. Create EpistemicReport record
  5. Update run progress
  6. Broadcast phase completion

  ## Parameters
    - `run_id` - EpistemicRun ID
    - `all_results` - All IRResults from previous phases
    - `opts` - Options map with:
      - `:case_id` - Case ID for report

  ## Returns
    - `{:ok, report}` - Created EpistemicReport
    - `{:error, reason}` - Error if phase fails

  ## Examples

      iex> PhaseExecutor.execute_report_synthesis(run_id, all_results, %{case_id: case_id})
      {:ok, %EpistemicReport{}}
  """
  @spec execute_report_synthesis(run_id(), ir_results(), phase_opts()) ::
          {:ok, Investigations.EpistemicReport.t()} | {:error, term()}
  @spec execute_report_synthesis(term(), term(), term()) :: term()
  def execute_report_synthesis(run_id, all_results, opts) do
    Logger.info("Starting report synthesis phase for run: #{run_id}")

    case_id = Map.get(opts, :case_id)

    try do
      # Broadcast phase start via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_start(run_id, :report_synthesis, %{
        total_artifacts: length(all_results)
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :reporting,
        percentage: 87,
        message: "Starting report synthesis from #{length(all_results)} artifacts...",
        metadata: %{total_artifacts: length(all_results)}
      })

      # Fetch fresh IRResults from database (in case all_results is stale)
      ir_results = Investigations.list_ir_results(run_id)

      Logger.info("Synthesizing report from #{length(ir_results)} IRResults")

      # Call ReportBuilder to synthesize report
      case Prismatic.Investigations.ReportBuilder.build_report(run_id, ir_results) do
        {:ok, report_data} ->
          # Create EpistemicReport record
          case Investigations.create_report(
                 Map.merge(report_data, %{case_id: case_id, run_id: run_id})
               ) do
            {:ok, report} ->
              Logger.info("EpistemicReport created: #{report.id}")

              # Update run progress
              completion_pct = 95

              run = Investigations.get_run!(run_id)

              {:ok, _updated_run} =
                run
                |> Prismatic.Investigations.EpistemicRun.update_progress(
                  :report_synthesis,
                  completion_pct,
                  %{
                    report_id: report.id,
                    report_generated: true
                  }
                )
                |> Prismatic.Repo.update()

              # Broadcast phase completion via MCP and ProgressTracker
              MCPContextManager.broadcast_phase_complete(run_id, :report_synthesis, %{
                report_id: report.id,
                summary_length: String.length(report.summary)
              })

              ProgressTracker.broadcast_progress(run_id, %{
                stage: :reporting,
                percentage: 95,
                message: "Report generated successfully",
                metadata: %{report_id: report.id, summary_length: String.length(report.summary)}
              })

              # Wire Decision Engine via DecisionBridge (graceful degradation)
              report = enrich_report_with_decision(run_id, ir_results, report)

              Logger.info("Report synthesis phase complete: report #{report.id}")

              {:ok, report}

            {:error, changeset} ->
              Logger.error("Failed to create EpistemicReport: #{inspect(changeset.errors)}")

              ProgressTracker.broadcast_progress(run_id, %{
                stage: :failed,
                percentage: 0,
                message: "Report creation failed"
              })

              {:error, {:report_creation_failed, changeset}}
          end

        {:error, reason} ->
          Logger.error("Report synthesis failed: #{inspect(reason)}")

          ProgressTracker.broadcast_progress(run_id, %{
            stage: :failed,
            percentage: 0,
            message: "Report synthesis failed: #{inspect(reason)}"
          })

          {:error, {:report_synthesis_failed, reason}}
      end
    rescue
      error ->
        Logger.error("Report synthesis phase failed: #{inspect(error)}")

        ProgressTracker.broadcast_progress(run_id, %{
          stage: :failed,
          percentage: 0,
          message: "Report synthesis phase failed: #{inspect(error)}"
        })

        {:error, {:phase_execution_failed, :report_synthesis, error}}
    end
  end

  @doc """
  Execute all phases in sequence for complete pipeline.

  This is a convenience function for testing and demos.

  ## Parameters
    - `run_id` - EpistemicRun ID
    - `opts` - Options map with all phase options

  ## Returns
    - `{:ok, report}` - Final EpistemicReport
    - `{:error, reason}` - Error if any phase fails

  ## Examples

      iex> PhaseExecutor.execute_full_pipeline(run_id, %{
      ...>   identifier: "test@example.com",
      ...>   case_id: case_id,
      ...>   agents: [:email_intelligence_specialist, :osint_engines_specialist],
      ...>   reasoning_agents: [:risk_intelligence_commander]
      ...> })
      {:ok, %EpistemicReport{}}
  """
  @spec execute_full_pipeline(run_id(), phase_opts()) ::
          {:ok, Investigations.EpistemicReport.t()} | {:error, term()}
  @spec execute_full_pipeline(term(), term()) :: term()
  def execute_full_pipeline(run_id, opts) do
    Logger.info("Executing full epistemic pipeline for run: #{run_id}")

    # Broadcast pipeline start
    ProgressTracker.broadcast_progress(run_id, %{
      stage: :initializing,
      percentage: 0,
      message: "Starting epistemic investigation pipeline..."
    })

    with {:ok, osint_results} <- execute_osint_collection(run_id, opts),
         {:ok, analysis_results} <-
           execute_ir_analysis(run_id, osint_results, opts),
         all_results = osint_results ++ analysis_results,
         {:ok, _validation} <- execute_quality_validation(run_id, all_results, opts),
         {:ok, report} <- execute_report_synthesis(run_id, all_results, opts) do
      Logger.info("Full pipeline complete for run #{run_id}: report #{report.id}")

      # Broadcast completion
      ProgressTracker.broadcast_completion(run_id, true, "Investigation completed successfully")

      {:ok, report}
    else
      {:error, reason} = error ->
        Logger.error("Pipeline failed at phase: #{inspect(reason)}")

        # Broadcast failure
        ProgressTracker.broadcast_completion(run_id, false, "Pipeline failed: #{inspect(reason)}")

        error
    end
  end

  # ---------------------------------------------------------------------------
  # Private: DecisionBridge integration (Monte Carlo decision from IR results)
  # ---------------------------------------------------------------------------

  @spec enrich_report_with_decision(run_id(), ir_results(), Investigations.EpistemicReport.t()) ::
          Investigations.EpistemicReport.t()
  defp enrich_report_with_decision(run_id, ir_results, report) do
    # Build report_data from actual EpistemicReport fields
    # DecisionBridge.from_investigation/3 expects :confidence_score and :risk_assessment
    avg_confidence = compute_avg_ir_confidence(ir_results)

    report_data = %{
      confidence_score: avg_confidence,
      risk_assessment: report.risk_assessment || %{},
      summary: report.summary
    }

    case DecisionBridge.from_investigation(run_id, ir_results, report_data) do
      {:ok, decision} ->
        Logger.info("[PhaseExecutor] Decision Engine produced verdict",
          run_id: run_id,
          selected: decision.selected.label,
          confidence: Float.round(decision.confidence, 3)
        )

        decision_metadata = %{
          decision_id: decision.id,
          decision_status: decision.status,
          decision_selected: decision.selected.label,
          decision_confidence: decision.confidence,
          decision_strategy: :monte_carlo,
          decision_generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
        }

        merged_metadata = Map.merge(report.metadata || %{}, %{decision: decision_metadata})

        case Investigations.update_report(report, %{metadata: merged_metadata}) do
          {:ok, updated_report} ->
            Logger.info("[PhaseExecutor] Decision stored in report metadata",
              report_id: updated_report.id,
              decision_id: decision.id
            )

            updated_report

          {:error, changeset} ->
            Logger.warning("[PhaseExecutor] Failed to persist decision in report metadata",
              report_id: report.id,
              error: inspect(changeset.errors)
            )

            report
        end

      {:error, reason} ->
        Logger.warning("[PhaseExecutor] DecisionBridge degraded gracefully",
          run_id: run_id,
          reason: inspect(reason)
        )

        report
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("[PhaseExecutor] DecisionBridge call failed, continuing without decision",
        run_id: run_id,
        error: Exception.message(e)
      )

      report
  end

  @spec compute_avg_ir_confidence(ir_results()) :: float()
  defp compute_avg_ir_confidence([]), do: 0.5

  defp compute_avg_ir_confidence(ir_results) do
    total =
      Enum.reduce(ir_results, 0.0, fn result, acc ->
        acc + (Map.get(result, :confidence) || Map.get(result, :confidence_score) || 0.5)
      end)

    total / length(ir_results)
  end

  # Private helper functions for Detection Engine integration

  @spec analyze_with_detection_engine(ir_results(), String.t(), atom()) ::
          {:error, :detection_engine_not_implemented}
  defp analyze_with_detection_engine(osint_results, _identifier, _identifier_type) do
    Logger.info("Analyzing #{length(osint_results)} OSINT results with Detection Engine")

    # Convert IRResults to findings format expected by Detection Engine
    _findings =
      Enum.map(osint_results, fn result ->
        %{
          source: result.agent_id,
          data: result.data,
          confidence: result.confidence,
          artifact_type: result.artifact_type
        }
      end)

    # Detection Engine is not implemented - return stub error for graceful fallback
    {:error, :detection_engine_not_implemented}
  end

  @spec enhance_responses_with_detection(list(map()), map()) :: list(map())
  defp enhance_responses_with_detection(responses, detection_result) do
    Logger.info("Enhancing #{length(responses)} responses with detection insights")

    Enum.map(responses, fn response ->
      # Merge detection metadata into response data
      enhanced_data =
        Map.merge(response.data || %{}, %{
          detection_analysis: %{
            patterns: detection_result.patterns,
            threat_level: detection_result.threats.level,
            threat_score: detection_result.threats.overall_risk,
            quality_score: detection_result.quality.overall_score,
            overall_confidence: detection_result.overall_confidence
          }
        })

      # Update confidence score based on detection analysis
      adjusted_confidence =
        (response.confidence * 0.6 + detection_result.overall_confidence * 0.4)
        |> Float.round(2)

      response
      |> Map.put(:data, enhanced_data)
      |> Map.put(:confidence, adjusted_confidence)
    end)
  end

  # Execute multiple agents in parallel and collect responses
  @spec execute_agents_batch(list(atom()), String.t()) :: list(map())
  defp execute_agents_batch(agents, identifier) do
    agents
    |> Task.async_stream(
      fn agent ->
        # Convert atom agent ID to string for Executor
        agent_id = agent |> to_string() |> String.replace("_", "-")

        case Executor.execute(agent_id, %{identifier: identifier}) do
          {:ok, response} ->
            response

          {:error, reason} ->
            Logger.warning("Agent #{agent_id} failed: #{inspect(reason)}")
            # Return minimal valid response on error
            %{
              agent_id: agent_id,
              artifact_type: :osint_data,
              confidence: 0.0,
              data: %{
                identifier: identifier,
                error: inspect(reason),
                status: "agent_execution_failed"
              },
              source: "phase_executor",
              metadata: %{
                real_data: false,
                error: true,
                generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
              }
            }
        end
      end,
      timeout: 30_000,
      on_timeout: :kill_task
    )
    |> Enum.map(fn
      {:ok, result} ->
        result

      {:exit, :timeout} ->
        %{
          agent_id: "timeout",
          artifact_type: :osint_data,
          confidence: 0.0,
          data: %{identifier: identifier, error: "timeout", status: "agent_timeout"},
          source: "phase_executor",
          metadata: %{
            real_data: false,
            error: true,
            generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        }
    end)
  end

  # Quality Validation System - Comprehensive 8-Check Validation Pipeline

  # Performs comprehensive quality validation on IR results using 8 validation checks.
  # Returns list of validation issues found during analysis.
  @spec perform_quality_validation(ir_results(), map()) :: list(map())
  defp perform_quality_validation(all_results, config) do
    validation_checks = [
      {:data_presence, &validate_data_presence/1},
      {:confidence_bounds, &validate_confidence_bounds/1},
      {:confidence_consistency, &validate_confidence_consistency/1},
      {:format_validation, &validate_artifact_formats/1},
      {:temporal_consistency, &validate_temporal_consistency/1},
      {:source_diversity, fn results -> validate_source_diversity(results, config) end},
      {:cross_artifact_consistency, &validate_cross_artifact_consistency/1},
      {:evidence_chain, &validate_evidence_chain/1}
    ]

    Enum.flat_map(validation_checks, fn {check_name, check_fn} ->
      case apply(check_fn, [all_results]) do
        {:ok, []} ->
          []

        {:ok, issues} when is_list(issues) ->
          Enum.map(issues, &Map.put(&1, :check_type, check_name))

        {:error, reason} ->
          [
            %{
              check_type: check_name,
              severity: :error,
              message: "Validation check failed: #{inspect(reason)}",
              affected_artifacts: []
            }
          ]

        issues when is_list(issues) ->
          # Handle direct list return
          Enum.map(issues, &Map.put(&1, :check_type, check_name))
      end
    end)
  end

  # Calculates overall validation status from validation results.
  @spec calculate_validation_status(list(map())) :: {String.t(), float(), String.t()}
  defp calculate_validation_status(validation_results) when is_list(validation_results) do
    if Enum.empty?(validation_results) do
      {"passed", 1.0, "all checks passed"}
    else
      # Count issues by severity
      severity_counts = Enum.group_by(validation_results, & &1[:severity], &length/1)

      critical_count = Map.get(severity_counts, :critical, 0)
      high_count = Map.get(severity_counts, :high, 0)
      medium_count = Map.get(severity_counts, :medium, 0)
      low_count = Map.get(severity_counts, :low, 0)

      # Calculate quality score (0.0-1.0)
      total_issues = critical_count + high_count + medium_count + low_count

      # Weight issues by severity
      penalty = critical_count * 0.5 + high_count * 0.3 + medium_count * 0.15 + low_count * 0.05
      quality_score = max(0.0, 1.0 - penalty)

      # Determine status
      status =
        cond do
          critical_count > 0 -> "failed"
          high_count > 0 -> "warning"
          medium_count + low_count > 0 -> "passed_with_issues"
          true -> "passed"
        end

      summary =
        "#{total_issues} issues: #{critical_count}C/#{high_count}H/#{medium_count}M/#{low_count}L"

      {status, Float.round(quality_score, 3), summary}
    end
  end

  # Creates validation metadata artifact for storing validation results.
  @spec create_validation_metadata_artifact(run_id(), list(map()), float(), integer()) ::
          list(map())
  defp create_validation_metadata_artifact(run_id, validation_results, quality_score, duration_ms) do
    validation_data = %{
      validation_completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
      quality_score: quality_score,
      validation_duration_ms: duration_ms,
      total_issues: length(validation_results),
      issues_by_severity:
        Enum.group_by(validation_results, & &1[:severity])
        |> Enum.map(fn {k, v} -> {k, length(v)} end)
        |> Enum.into(%{}),
      validation_issues: validation_results,
      recommendations: generate_validation_recommendations(validation_results)
    }

    case Investigations.create_ir_result(%{
           run_id: run_id,
           agent_id: "quality-validation-engine",
           artifact_type: :metadata,
           confidence: quality_score,
           data: validation_data,
           source: "phase_executor_quality_validation",
           metadata: %{
             validation_engine: true,
             total_checks: 8,
             generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
           }
         }) do
      {:ok, ir_result} ->
        Logger.info("Created quality validation metadata artifact: #{ir_result.id}")
        [ir_result]

      {:error, changeset} ->
        Logger.error("Failed to create validation metadata: #{inspect(changeset.errors)}")
        []
    end
  end

  # Individual Validation Check Functions

  @spec validate_data_presence(ir_results()) :: {:ok, list(map())}
  defp validate_data_presence(results) do
    issues =
      Enum.flat_map(results, fn result ->
        cond do
          is_nil(result.data) or result.data == %{} ->
            [
              %{
                severity: :critical,
                message: "Artifact has no data",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                artifact_type: result.artifact_type
              }
            ]

          result.artifact_type == :osint_data and map_size(result.data) < 2 ->
            [
              %{
                severity: :high,
                message: "OSINT artifact has insufficient data (< 2 fields)",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                artifact_type: result.artifact_type
              }
            ]

          result.artifact_type == :analysis and not Map.has_key?(result.data, :risk_level) and
              not Map.has_key?(result.data, :assessment) ->
            [
              %{
                severity: :medium,
                message: "Analysis artifact missing risk assessment",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                artifact_type: result.artifact_type
              }
            ]

          true ->
            []
        end
      end)

    {:ok, issues}
  end

  @spec validate_confidence_bounds(ir_results()) :: {:ok, list(map())}
  defp validate_confidence_bounds(results) do
    issues =
      Enum.flat_map(results, fn result ->
        cond do
          is_nil(result.confidence) ->
            [
              %{
                severity: :critical,
                message: "Missing confidence score",
                affected_artifacts: [result.id],
                agent_id: result.agent_id
              }
            ]

          result.confidence < 0.0 or result.confidence > 1.0 ->
            [
              %{
                severity: :critical,
                message: "Confidence score out of bounds: #{result.confidence} (must be 0.0-1.0)",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                invalid_confidence: result.confidence
              }
            ]

          true ->
            []
        end
      end)

    {:ok, issues}
  end

  @spec validate_confidence_consistency(ir_results()) :: {:ok, list(map())}
  defp validate_confidence_consistency(results) do
    issues =
      Enum.flat_map(results, fn result ->
        data_richness = calculate_data_richness(result.data)
        expected_confidence = min(data_richness, 1.0)
        confidence_diff = abs(result.confidence - expected_confidence)

        if confidence_diff > 0.3 do
          [
            %{
              severity: :medium,
              message:
                "Confidence score inconsistent with data quality (expected: #{Float.round(expected_confidence, 2)}, actual: #{result.confidence})",
              affected_artifacts: [result.id],
              agent_id: result.agent_id,
              expected_confidence: Float.round(expected_confidence, 2),
              actual_confidence: result.confidence,
              confidence_diff: Float.round(confidence_diff, 2)
            }
          ]
        else
          []
        end
      end)

    {:ok, issues}
  end

  @spec validate_artifact_formats(ir_results()) :: {:ok, list(map())}
  defp validate_artifact_formats(results) do
    issues =
      Enum.flat_map(results, fn result ->
        case result.artifact_type do
          :osint_data ->
            validate_osint_data_format(result)

          :analysis ->
            validate_analysis_format(result)

          _ ->
            []
        end
      end)

    {:ok, issues}
  end

  @spec validate_temporal_consistency(ir_results()) :: {:ok, list(map())}
  defp validate_temporal_consistency(results) do
    now = DateTime.utc_now()

    issues =
      Enum.flat_map(results, fn result ->
        age_hours = DateTime.diff(now, result.timestamp || result.inserted_at, :hour)

        cond do
          age_hours > 24 ->
            [
              %{
                severity: :low,
                message: "Artifact data is older than 24 hours (#{age_hours}h)",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                age_hours: age_hours
              }
            ]

          age_hours < 0 ->
            [
              %{
                severity: :high,
                message: "Artifact timestamp is in the future",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                timestamp: result.timestamp || result.inserted_at
              }
            ]

          true ->
            []
        end
      end)

    {:ok, issues}
  end

  @spec validate_source_diversity(ir_results(), map()) :: {:ok, list(map())}
  defp validate_source_diversity(results, config) do
    min_sources = Map.get(config, :min_sources_for_high_confidence, 2)

    high_confidence_results = Enum.filter(results, &(&1.confidence >= 0.7))

    issues =
      if high_confidence_results != [] do
        unique_agents = high_confidence_results |> Enum.map(& &1.agent_id) |> Enum.uniq()

        if length(unique_agents) < min_sources do
          [
            %{
              severity: :medium,
              message:
                "Insufficient source diversity for high-confidence findings (#{length(unique_agents)} sources, minimum #{min_sources})",
              affected_artifacts: Enum.map(high_confidence_results, & &1.id),
              unique_sources: length(unique_agents),
              required_sources: min_sources,
              high_confidence_count: length(high_confidence_results)
            }
          ]
        else
          []
        end
      else
        []
      end

    {:ok, issues}
  end

  @spec validate_cross_artifact_consistency(ir_results()) :: {:ok, list(map())}
  defp validate_cross_artifact_consistency(results) do
    osint_results = Enum.filter(results, &(&1.artifact_type == :osint_data))
    analysis_results = Enum.filter(results, &(&1.artifact_type == :analysis))

    issues =
      Enum.flat_map(analysis_results, fn analysis ->
        # Check if analysis references OSINT data
        references_osint =
          Enum.any?(osint_results, fn osint ->
            analysis_data = analysis.data || %{}
            osint_data = osint.data || %{}

            # Look for common identifiers or references
            has_common_identifier?(analysis_data, osint_data)
          end)

        if not references_osint and not Enum.empty?(osint_results) do
          [
            %{
              severity: :medium,
              message: "Analysis artifact does not reference any OSINT data",
              affected_artifacts: [analysis.id],
              agent_id: analysis.agent_id,
              available_osint_sources: length(osint_results)
            }
          ]
        else
          []
        end
      end)

    {:ok, issues}
  end

  @spec validate_evidence_chain(ir_results()) :: {:ok, list(map())}
  defp validate_evidence_chain(results) do
    evidence_results = Enum.filter(results, &(&1.artifact_type == :evidence))

    issues =
      Enum.flat_map(evidence_results, fn evidence ->
        evidence_data = evidence.data || %{}

        cond do
          not Map.has_key?(evidence_data, :source) ->
            [
              %{
                severity: :high,
                message: "Evidence artifact missing source reference",
                affected_artifacts: [evidence.id],
                agent_id: evidence.agent_id
              }
            ]

          not Map.has_key?(evidence_data, :fact) and not Map.has_key?(evidence_data, :assertion) ->
            [
              %{
                severity: :medium,
                message: "Evidence artifact missing factual assertion",
                affected_artifacts: [evidence.id],
                agent_id: evidence.agent_id
              }
            ]

          true ->
            []
        end
      end)

    {:ok, issues}
  end

  # Helper Functions for Quality Validation

  @spec calculate_data_richness(map() | nil) :: float()
  defp calculate_data_richness(nil), do: 0.0

  defp calculate_data_richness(data) when is_map(data) do
    field_count = map_size(data)
    non_empty_fields = Enum.count(data, fn {_k, v} -> v not in [nil, "", %{}, []] end)

    # Up to 0.7 for field count
    base_score = min(field_count / 10.0, 0.7)
    # Up to 0.3 for completeness
    completeness_score = if field_count > 0, do: non_empty_fields / field_count * 0.3, else: 0.0

    base_score + completeness_score
  end

  @spec validate_osint_data_format(map()) :: list(map())
  defp validate_osint_data_format(result) do
    data = result.data || %{}
    issues = []

    # Check for email artifacts
    issues =
      if Map.has_key?(data, :email) do
        case Prismatic.Investigations.IRResult.validate_email_artifact(data.email) do
          {:ok, _email_data} ->
            issues

          {:error, _reason} ->
            [
              %{
                severity: :high,
                message: "Invalid email format in OSINT data: #{data.email}",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                invalid_field: :email
              }
              | issues
            ]
        end
      else
        issues
      end

    # Check for domain artifacts
    issues =
      if Map.has_key?(data, :domain) do
        case Prismatic.Investigations.IRResult.validate_domain_artifact(data.domain) do
          {:ok, _domain_data} ->
            issues

          {:error, _reason} ->
            [
              %{
                severity: :high,
                message: "Invalid domain format in OSINT data: #{data.domain}",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                invalid_field: :domain
              }
              | issues
            ]
        end
      else
        issues
      end

    # Check for ICO artifacts (Czech business IDs)
    issues =
      if Map.has_key?(data, :ico) do
        case Prismatic.Investigations.IRResult.validate_ico_artifact(to_string(data.ico)) do
          {:ok, %{valid: true}} ->
            issues

          {:ok, %{valid: false}} ->
            [
              %{
                severity: :medium,
                message: "ICO checksum validation failed: #{data.ico}",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                invalid_field: :ico
              }
              | issues
            ]

          {:error, _reason} ->
            [
              %{
                severity: :high,
                message: "Invalid ICO format: #{data.ico}",
                affected_artifacts: [result.id],
                agent_id: result.agent_id,
                invalid_field: :ico
              }
              | issues
            ]
        end
      else
        issues
      end

    issues
  end

  @spec validate_analysis_format(map()) :: list(map())
  defp validate_analysis_format(result) do
    data = result.data || %{}
    issues = []

    # Check for risk assessment structure
    issues =
      if Map.has_key?(data, :risk_level) do
        valid_risk_levels = ["low", "medium", "high", "critical"]

        if data.risk_level in valid_risk_levels do
          issues
        else
          [
            %{
              severity: :medium,
              message:
                "Invalid risk level: #{data.risk_level} (expected: #{Enum.join(valid_risk_levels, ", ")})",
              affected_artifacts: [result.id],
              agent_id: result.agent_id,
              invalid_value: data.risk_level
            }
            | issues
          ]
        end
      else
        issues
      end

    # Check for risk score consistency
    issues =
      if Map.has_key?(data, :risk_score) do
        cond do
          not is_number(data.risk_score) ->
            [
              %{
                severity: :medium,
                message: "Risk score must be numeric: #{data.risk_score}",
                affected_artifacts: [result.id],
                agent_id: result.agent_id
              }
              | issues
            ]

          data.risk_score < 0.0 or data.risk_score > 1.0 ->
            [
              %{
                severity: :medium,
                message: "Risk score out of bounds: #{data.risk_score} (expected: 0.0-1.0)",
                affected_artifacts: [result.id],
                agent_id: result.agent_id
              }
              | issues
            ]

          true ->
            issues
        end
      else
        issues
      end

    issues
  end

  @spec has_common_identifier?(map(), map()) :: boolean()
  defp has_common_identifier?(analysis_data, osint_data) do
    # Check for common email
    email_match =
      Map.get(analysis_data, :email) == Map.get(osint_data, :email) and
        Map.get(analysis_data, :email) != nil

    # Check for common domain
    domain_match =
      Map.get(analysis_data, :domain) == Map.get(osint_data, :domain) and
        Map.get(analysis_data, :domain) != nil

    # Check for common ICO
    ico_match =
      Map.get(analysis_data, :ico) == Map.get(osint_data, :ico) and
        Map.get(analysis_data, :ico) != nil

    # Check for identifier references in analysis
    identifier_ref =
      Map.get(analysis_data, :identifier) == Map.get(osint_data, :identifier) and
        Map.get(analysis_data, :identifier) != nil

    email_match or domain_match or ico_match or identifier_ref
  end

  @spec generate_validation_recommendations(list(map())) :: list(String.t())
  defp generate_validation_recommendations(validation_results) do
    # Group issues by type for recommendations
    issues_by_check = Enum.group_by(validation_results, & &1[:check_type])

    recommendations = []

    recommendations =
      if Map.has_key?(issues_by_check, :data_presence) do
        [
          "Improve data collection completeness - some artifacts have insufficient data"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if Map.has_key?(issues_by_check, :confidence_bounds) do
        [
          "Review confidence scoring algorithms - some scores are out of valid range"
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if Map.has_key?(issues_by_check, :source_diversity) do
        ["Increase source diversity for high-confidence findings" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Map.has_key?(issues_by_check, :cross_artifact_consistency) do
        ["Improve cross-referencing between OSINT and analysis artifacts" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Map.has_key?(issues_by_check, :format_validation) do
        ["Fix data format validation errors for better data quality" | recommendations]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["All quality checks passed - no improvements needed"]
    else
      Enum.reverse(recommendations)
    end
  end
end
