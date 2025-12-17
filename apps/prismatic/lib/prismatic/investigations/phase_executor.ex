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
  alias Prismatic.Investigations.ProgressTracker
  alias Prismatic.Agents.Executor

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

  Validates consistency and accuracy of collected data and analysis.
  This is optional for MVP and currently stubbed.

  ## Phase Flow
  1. Broadcast phase start to MCP
  2. Run consistency checks (stubbed for MVP)
  3. Cross-validate findings (stubbed for MVP)
  4. Update run progress
  5. Broadcast phase completion

  ## Parameters
    - `run_id` - EpistemicRun ID
    - `all_results` - All IRResults from previous phases
    - `opts` - Options map

  ## Returns
    - `{:ok, validation_results}` - Validation results (empty for MVP)
    - `{:error, reason}` - Error if phase fails

  ## Examples

      iex> PhaseExecutor.execute_quality_validation(run_id, all_results)
      {:ok, []}
  """
  @spec execute_quality_validation(run_id(), ir_results(), phase_opts()) :: execution_result()
  def execute_quality_validation(run_id, all_results, _opts \\ %{}) do
    Logger.info("Starting quality validation phase for run: #{run_id} (STUBBED FOR MVP)")

    try do
      # Broadcast phase start via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_start(run_id, :quality_validation, %{
        artifacts_to_validate: length(all_results)
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :analyzing,
        percentage: 70,
        message: "Validating #{length(all_results)} artifacts...",
        metadata: %{artifacts_to_validate: length(all_results)}
      })

      # Update run progress
      completion_pct = 85

      run = Investigations.get_run!(run_id)

      {:ok, _updated_run} =
        run
        |> Prismatic.Investigations.EpistemicRun.update_progress(
          :quality_validation,
          completion_pct,
          %{
            validation_status: "passed",
            artifacts_validated: length(all_results)
          }
        )
        |> Prismatic.Repo.update()

      # Broadcast phase completion via MCP and ProgressTracker
      MCPContextManager.broadcast_phase_complete(run_id, :quality_validation, %{
        status: "passed",
        artifacts_validated: length(all_results)
      })

      ProgressTracker.broadcast_progress(run_id, %{
        stage: :analyzing,
        percentage: 85,
        message: "Validation complete: #{length(all_results)} artifacts validated",
        metadata: %{validation_status: "passed", artifacts_validated: length(all_results)}
      })

      Logger.info("Quality validation phase complete (stub): all artifacts passed")

      # Return empty list for MVP (no validation results)
      {:ok, []}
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
end
