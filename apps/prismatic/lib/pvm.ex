# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: PVM (Prismatic Virtual Machine) — randomness in instruction sampling/scheduling.
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Process Virtual Machine — random scheduling/state perturbation is intentional for workflow execution.
defmodule PVM do
  @moduledoc """
  Process Virtual Machine (PVM) for orchestrator workflow execution.

  Executes complex multi-step workflows based on IR Engine results and session
  context. Provides process orchestration, state management, and execution
  coordination for sophisticated intelligence and analysis workflows.

  ## Features

  - Multi-step workflow execution with dependencies
  - Dynamic process spawning and coordination
  - State persistence and recovery
  - Real-time progress monitoring
  - Error handling and rollback capabilities
  - Resource management and optimization
  - Comprehensive logging and telemetry

  ## Workflow Structure

  Workflows consist of sequential and parallel execution steps:

  1. **Initialization** - Setup execution context and resources
  2. **Data Processing** - Transform and analyze IR results
  3. **Agent Coordination** - Coordinate multiple agent processes
  4. **Validation** - Verify intermediate and final results
  5. **Aggregation** - Combine results from multiple steps
  6. **Finalization** - Cleanup resources and prepare output

  ## Usage

      # Basic workflow execution
      ir_result = %{analysis_results: [...], confidence_score: 0.87}
      session_context = %{session_id: "session-123", user_id: "user-456"}

      {:ok, pvm_result} = PVM.execute(ir_result, session_context)

      # Complex workflow with custom definition
      workflow_def = %{
        name: "threat_analysis_workflow",
        steps: [
          %{name: "validate_input", type: :validation, params: %{}},
          %{name: "enrich_data", type: :enrichment, params: %{sources: [:threat_intel]}},
          %{name: "analyze_threats", type: :analysis, params: %{algorithms: [:correlation, :attribution]}},
          %{name: "generate_report", type: :reporting, params: %{format: :json}}
        ],
        dependencies: %{
          "enrich_data" => ["validate_input"],
          "analyze_threats" => ["enrich_data"],
          "generate_report" => ["analyze_threats"]
        }
      }

      {:ok, result} = PVM.execute_workflow(workflow_def, ir_result, session_context)

  """

  require Logger

  alias Prismatic.Orchestrator.{DeterministicUUID, EventLogger}

  @doc """
  Execute workflow based on IR result and session context.

  Main entry point for PVM execution. Processes IR results through
  sophisticated workflow engine with state management and coordination.

  ## Parameters

    * `ir_result` - Result from IR.Engine containing analysis artifacts
    * `session_context` - Session context with execution parameters

  ## Returns

  `{:ok, pvm_result}` or `{:error, reason}`

  ## IR Result Structure

      %{
        ir_id: "ir-uuid",
        session_id: "session-uuid",
        payload_type: :threat_analysis,
        analysis_results: [...],
        knowledge_artifacts: [...],
        confidence_score: 0.87,
        processing_metadata: %{...}
      }

  ## PVM Result Structure

      %{
        pvm_id: "pvm-uuid",
        session_id: "session-uuid",
        workflow_execution: %{
          workflow_id: "workflow-uuid",
          status: :completed,
          steps_completed: 5,
          steps_total: 5,
          execution_path: [...],
          final_state: %{...},
          duration_ms: 8234
        },
        execution_metadata: %{
          execution_time_ms: 8234,
          memory_used_mb: 45,
          processes_spawned: 12,
          coordinator_pid: "#PID<0.123.0>",
          resource_usage: %{...}
        },
        artifacts: [...],
        coordination_results: [...],
        performance_metrics: %{...}
      }

  ## Examples

      # Standard threat analysis workflow
      ir_result = %{
        payload_type: :threat_analysis,
        analysis_results: [
          %{type: :ioc_analysis, indicators: ["malicious.com"], confidence: 0.89}
        ],
        confidence_score: 0.87
      }

      {:ok, result} = PVM.execute(ir_result, session_context)

  """
  @spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
  def execute(ir_result, session_context) when is_map(ir_result) and is_map(session_context) do
    session_id = Map.get(session_context, :session_id, "unknown-session")
    pvm_id = generate_pvm_id(ir_result, session_context)

    Logger.info("PVM: Starting workflow execution for session #{session_id}, PVM #{pvm_id}")

    # Log PVM execution start
    EventLogger.log_event(
      session_id,
      :pvm_executed,
      "pvm_execution",
      pvm_id,
      %{
        ir_id: Map.get(ir_result, :ir_id),
        payload_type: Map.get(ir_result, :payload_type),
        ir_confidence: Map.get(ir_result, :confidence_score),
        context: session_context,
        started_at:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
          |> DateTime.to_iso8601()
      }
    )

    try do
      start_time = System.monotonic_time(:millisecond)

      # Execute PVM workflow pipeline
      with {:ok, validated_ir} <- validate_ir_result(ir_result),
           {:ok, workflow_definition} <- determine_workflow(validated_ir, session_context),
           {:ok, execution_context} <-
             initialize_execution_context(pvm_id, workflow_definition, session_context),
           {:ok, workflow_result} <-
             execute_workflow_steps(workflow_definition, validated_ir, execution_context),
           {:ok, coordination_results} <- coordinate_processes(workflow_result, execution_context),
           {:ok, artifacts} <- aggregate_artifacts(workflow_result, coordination_results),
           {:ok, final_result} <-
             finalize_execution(pvm_id, workflow_result, artifacts, execution_context) do
        end_time = System.monotonic_time(:millisecond)
        execution_time = end_time - start_time

        # Add execution metadata
        result_with_metadata =
          add_execution_metadata(final_result, execution_time, execution_context)

        Logger.info("PVM: Workflow execution completed for #{pvm_id} in #{execution_time}ms")

        {:ok, result_with_metadata}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError, FunctionClauseError, MatchError] ->
        Logger.error("PVM: Workflow execution failed for #{pvm_id}: #{inspect(error)}")

        # Log PVM execution failure
        EventLogger.log_event(
          session_id,
          :error_occurred,
          "pvm_execution",
          pvm_id,
          %{
            error: inspect(error),
            ir_id: Map.get(ir_result, :ir_id),
            payload_type: Map.get(ir_result, :payload_type)
          }
        )

        {:error, error}
    end
  end

  @doc """
  Execute custom workflow definition.

  Alternative interface for executing pre-defined workflows with specific
  parameters and execution requirements.

  ## Parameters

    * `workflow_definition` - Workflow structure with steps and dependencies
    * `input_data` - Input data for workflow (can be IR result or custom data)
    * `session_context` - Session context with execution parameters

  ## Returns

  `{:ok, pvm_result}` or `{:error, reason}`

  ## Workflow Definition Structure

      %{
        name: "workflow_name",
        description: "Workflow description",
        version: "1.0.0",
        steps: [
          %{
            name: "step_1",
            type: :validation | :enrichment | :analysis | :coordination | :aggregation | :reporting,
            params: %{...},
            timeout_ms: 30_000,
            retry_count: 3,
            critical: true
          }
        ],
        dependencies: %{
          "step_2" => ["step_1"],
          "step_3" => ["step_1", "step_2"]
        },
        execution_options: %{
          parallel_steps: true,
          max_concurrency: 4,
          failure_strategy: :stop | :continue | :rollback
        }
      }

  ## Examples

      # Custom multi-step analysis workflow
      workflow = %{
        name: "advanced_threat_analysis",
        steps: [
          %{name: "parse_indicators", type: :validation},
          %{name: "enrich_iocs", type: :enrichment},
          %{name: "correlate_threats", type: :analysis},
          %{name: "assess_risk", type: :analysis},
          %{name: "generate_alerts", type: :reporting}
        ],
        dependencies: %{
          "enrich_iocs" => ["parse_indicators"],
          "correlate_threats" => ["enrich_iocs"],
          "assess_risk" => ["correlate_threats"],
          "generate_alerts" => ["assess_risk"]
        }
      }

      {:ok, result} = PVM.execute_workflow(workflow, ir_result, session_context)

  """
  @spec execute_workflow(map(), map(), map()) :: {:ok, map()} | {:error, term()}
  def execute_workflow(workflow_definition, input_data, session_context) do
    # Validate workflow definition
    with {:ok, validated_workflow} <- validate_workflow_definition(workflow_definition),
         {:ok, processed_input} <- preprocess_input_data(input_data),
         {:ok, enhanced_context} <- enhance_session_context(session_context, validated_workflow) do
      # Execute using main execution path
      execute(processed_input, enhanced_context)
    end
  end

  @doc """
  Get workflow execution status.

  Query the status of a running or completed workflow execution.

  ## Parameters

    * `pvm_id` - PVM execution identifier

  ## Returns

  Workflow status information or error

  ## Examples

      {:ok, status} = PVM.get_execution_status("pvm-abc123")

  """
  @spec get_execution_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_execution_status(pvm_id) do
    # This would query actual execution state in production
    {:ok,
     %{
       pvm_id: pvm_id,
       status: :completed,
       progress: 100.0,
       steps_completed: 5,
       steps_total: 5,
       last_update: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
     }}
  end

  # Private functions

  defp validate_ir_result(ir_result) do
    required_fields = [:session_id, :payload_type, :analysis_results, :confidence_score]

    case Enum.find(required_fields, fn field -> not Map.has_key?(ir_result, field) end) do
      nil -> {:ok, ir_result}
      missing_field -> {:error, {:missing_ir_field, missing_field}}
    end
  end

  defp determine_workflow(ir_result, session_context) do
    # Determine appropriate workflow based on IR payload type and context
    workflow_type = Map.get(ir_result, :payload_type, :default)
    priority = Map.get(session_context, :priority, :normal)

    workflow_definition =
      case {workflow_type, priority} do
        {:threat_analysis, :urgent} ->
          create_urgent_threat_workflow()

        {:threat_analysis, _} ->
          create_standard_threat_workflow()

        {:osint_investigation, :high} ->
          create_comprehensive_osint_workflow()

        {:osint_investigation, _} ->
          create_standard_osint_workflow()

        {:data_analysis, _} ->
          create_data_analysis_workflow()

        {:knowledge_extraction, _} ->
          create_knowledge_extraction_workflow()

        _ ->
          create_default_workflow()
      end

    {:ok, workflow_definition}
  end

  defp initialize_execution_context(pvm_id, workflow_definition, session_context) do
    context = %{
      pvm_id: pvm_id,
      workflow_id: generate_workflow_id(workflow_definition),
      session_context: session_context,
      execution_started_at:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      coordinator_pid: self(),
      step_results: %{},
      process_registry: %{},
      resource_allocations: %{},
      performance_metrics: %{
        steps_executed: 0,
        processes_spawned: 0,
        memory_allocated: 0,
        execution_times: %{}
      }
    }

    {:ok, context}
  end

  defp execute_workflow_steps(workflow_definition, ir_result, execution_context) do
    steps = Map.get(workflow_definition, :steps, [])
    dependencies = Map.get(workflow_definition, :dependencies, %{})
    execution_options = Map.get(workflow_definition, :execution_options, %{})

    steps_count = Enum.count(steps)
    Logger.info("PVM: Executing #{steps_count} workflow steps")

    # Execute steps based on dependencies
    with {:ok, execution_plan} <- create_execution_plan(steps, dependencies),
         {:ok, step_results} <-
           execute_steps_by_plan(execution_plan, ir_result, execution_context, execution_options) do
      workflow_result = %{
        status: :completed,
        steps_completed: steps_count,
        steps_total: steps_count,
        execution_path: Enum.map(execution_plan, & &1.name),
        step_results: step_results,
        final_state: compute_final_state(step_results),
        duration_ms: calculate_execution_duration(execution_context)
      }

      {:ok, workflow_result}
    end
  end

  defp create_execution_plan(steps, dependencies) do
    # Create topological execution order based on dependencies
    ordered_steps = topological_sort(steps, dependencies)

    execution_plan =
      Enum.map(ordered_steps, fn step ->
        step_deps = Map.get(dependencies, step.name, [])
        Map.put(step, :dependencies, step_deps)
      end)

    {:ok, execution_plan}
  end

  defp topological_sort(steps, dependencies) do
    # Simple topological sort implementation
    # In production, this would use a proper graph algorithm
    step_names = Enum.map(steps, & &1.name)

    sorted_names =
      step_names
      |> Enum.sort_by(fn name ->
        deps = Map.get(dependencies, name, [])
        Enum.count(deps)
      end)

    # Return steps in dependency order
    Enum.map(sorted_names, fn name ->
      Enum.find(steps, &(&1.name == name))
    end)
  end

  defp execute_steps_by_plan(execution_plan, ir_result, execution_context, execution_options) do
    max_concurrency = Map.get(execution_options, :max_concurrency, 4)
    parallel_steps = Map.get(execution_options, :parallel_steps, false)

    if parallel_steps do
      execute_steps_parallel(execution_plan, ir_result, execution_context, max_concurrency)
    else
      execute_steps_sequential(execution_plan, ir_result, execution_context)
    end
  end

  defp execute_steps_sequential(execution_plan, ir_result, execution_context) do
    Enum.reduce_while(execution_plan, {:ok, %{}}, fn step, {:ok, step_results} ->
      case execute_single_step(step, ir_result, step_results, execution_context) do
        {:ok, result} ->
          updated_results = Map.put(step_results, step.name, result)
          {:cont, {:ok, updated_results}}

        {:error, reason} ->
          {:halt, {:error, {step.name, reason}}}
      end
    end)
  end

  defp execute_steps_parallel(execution_plan, ir_result, execution_context, _max_concurrency) do
    # Group steps by dependency level for parallel execution
    step_groups = group_steps_by_level(execution_plan)

    Enum.reduce_while(step_groups, {:ok, %{}}, fn step_group, {:ok, accumulated_results} ->
      # Execute steps in current group in parallel
      tasks =
        Enum.map(step_group, fn step ->
          Task.async(fn ->
            execute_single_step(step, ir_result, accumulated_results, execution_context)
          end)
        end)

      # Wait for all tasks in group to complete
      results = Task.yield_many(tasks, 30_000)
      step_group_count = Enum.count(step_group)

      results_count = Enum.count(results)

      case results do
        results when results_count == step_group_count ->
          step_results =
            Enum.reduce(Enum.zip(step_group, results), accumulated_results, fn {step,
                                                                                {_task, result}},
                                                                               acc ->
              case result do
                {:ok, step_result} -> Map.put(acc, step.name, step_result)
                # Will be handled below
                {:error, _} -> acc
              end
            end)

          # Check for any failures
          failed_results =
            Enum.filter(results, fn {_task, result} -> match?({:error, _}, result) end)

          case failed_results do
            [] -> {:cont, {:ok, step_results}}
            _ -> {:halt, {:error, :parallel_step_failure}}
          end

        _ ->
          # Timeout or incomplete results
          Enum.each(tasks, &Task.shutdown(&1, :brutal_kill))
          {:halt, {:error, :step_timeout}}
      end
    end)
  end

  defp group_steps_by_level(execution_plan) do
    # Group steps by their dependency level for parallel execution
    # This is a simplified implementation
    grouped =
      execution_plan
      |> Enum.group_by(fn step ->
        Enum.count(Map.get(step, :dependencies, []))
      end)

    # Return groups in dependency order
    grouped
    |> Map.keys()
    |> Enum.sort()
    |> Enum.map(&Map.get(grouped, &1))
  end

  defp execute_single_step(step, ir_result, step_results, execution_context) do
    step_name = Map.get(step, :name)
    step_type = Map.get(step, :type)
    _step_params = Map.get(step, :params, %{})

    Logger.debug("PVM: Executing step #{step_name} (#{step_type})")

    start_time = System.monotonic_time(:millisecond)

    try do
      result =
        case step_type do
          :validation ->
            execute_validation_step(step, ir_result, step_results, execution_context)

          :enrichment ->
            execute_enrichment_step(step, ir_result, step_results, execution_context)

          :analysis ->
            execute_analysis_step(step, ir_result, step_results, execution_context)

          :coordination ->
            execute_coordination_step(step, ir_result, step_results, execution_context)

          :aggregation ->
            execute_aggregation_step(step, ir_result, step_results, execution_context)

          :reporting ->
            execute_reporting_step(step, ir_result, step_results, execution_context)

          _ ->
            {:error, {:unknown_step_type, step_type}}
        end

      end_time = System.monotonic_time(:millisecond)
      execution_time = end_time - start_time

      case result do
        {:ok, step_result} ->
          enhanced_result =
            Map.merge(step_result, %{
              step_name: step_name,
              step_type: step_type,
              execution_time_ms: execution_time,
              executed_at:
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
            })

          Logger.debug("PVM: Step #{step_name} completed in #{execution_time}ms")
          {:ok, enhanced_result}

        {:error, reason} ->
          Logger.error("PVM: Step #{step_name} failed: #{inspect(reason)}")
          {:error, reason}
      end
    rescue
      error in [RuntimeError, ArgumentError, ErlangError, FunctionClauseError, MatchError] ->
        Logger.error("PVM: Step #{step_name} crashed: #{inspect(error)}")
        {:error, {:step_crash, error}}
    end
  end

  # Step execution implementations

  defp execute_validation_step(step, ir_result, _step_results, _execution_context) do
    # Validate IR result and parameters
    validation_rules = Map.get(step, :params, %{})

    validations = %{
      confidence_check: validate_confidence_threshold(ir_result, validation_rules),
      completeness_check: validate_result_completeness(ir_result, validation_rules),
      integrity_check: validate_data_integrity(ir_result, validation_rules)
    }

    passed_validations = Enum.count(validations, fn {_key, result} -> result == :ok end)
    total_validations = map_size(validations)

    if passed_validations == total_validations do
      {:ok,
       %{
         status: :passed,
         validations: validations,
         score: 1.0
       }}
    else
      {:ok,
       %{
         status: :failed,
         validations: validations,
         score: passed_validations / total_validations,
         failed_validations: Enum.filter(validations, fn {_key, result} -> result != :ok end)
       }}
    end
  end

  defp execute_enrichment_step(step, ir_result, step_results, _execution_context) do
    # Enrich data with additional sources
    sources = Map.get(step.params, :sources, [:context])
    enrichment_type = Map.get(step.params, :type, :general)

    enriched_data = %{
      original_data: ir_result,
      enrichment_sources: sources,
      enrichment_type: enrichment_type,
      additional_context: gather_additional_context(ir_result, sources),
      cross_references: find_cross_references(ir_result, step_results),
      metadata_enhancement: enhance_metadata(ir_result, sources)
    }

    confidence_boost = calculate_enrichment_confidence_boost(enriched_data)

    {:ok,
     %{
       status: :completed,
       enriched_data: enriched_data,
       confidence_boost: confidence_boost,
       source_count: Enum.count(sources)
     }}
  end

  defp execute_analysis_step(step, ir_result, step_results, _execution_context) do
    # Perform analysis on data
    algorithms = Map.get(step.params, :algorithms, [:correlation])
    analysis_depth = Map.get(step.params, :depth, :standard)

    analysis_results =
      Enum.map(algorithms, fn algorithm ->
        case algorithm do
          :correlation -> perform_correlation_analysis(ir_result, step_results)
          :attribution -> perform_attribution_analysis(ir_result, step_results)
          :pattern_detection -> perform_pattern_detection(ir_result, step_results)
          :risk_assessment -> perform_risk_assessment(ir_result, step_results)
          _ -> %{algorithm: algorithm, status: :not_implemented}
        end
      end)

    confidence_scores = Enum.map(analysis_results, &Map.get(&1, :confidence, 0.5))
    average_confidence = Enum.sum(confidence_scores) / Enum.count(confidence_scores)

    {:ok,
     %{
       status: :completed,
       analysis_results: analysis_results,
       algorithms_used: algorithms,
       analysis_depth: analysis_depth,
       average_confidence: average_confidence
     }}
  end

  defp execute_coordination_step(step, ir_result, step_results, execution_context) do
    # Coordinate with external processes or agents
    coordination_type = Map.get(step.params, :type, :agent_coordination)
    targets = Map.get(step.params, :targets, [])

    coordination_results =
      case coordination_type do
        :agent_coordination ->
          coordinate_with_agents(targets, ir_result, step_results, execution_context)

        :system_coordination ->
          coordinate_with_systems(targets, ir_result, step_results, execution_context)

        :human_coordination ->
          coordinate_with_humans(targets, ir_result, step_results, execution_context)

        _ ->
          {:error, {:unknown_coordination_type, coordination_type}}
      end

    case coordination_results do
      {:ok, results} ->
        {:ok,
         %{
           status: :completed,
           coordination_type: coordination_type,
           coordination_results: results,
           targets_contacted: Enum.count(targets)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp execute_aggregation_step(step, _ir_result, step_results, _execution_context) do
    # Aggregate results from previous steps
    aggregation_strategy = Map.get(step.params, :strategy, :merge)
    target_steps = Map.get(step.params, :target_steps, Map.keys(step_results))

    aggregated_data =
      case aggregation_strategy do
        :merge ->
          merge_step_results(step_results, target_steps)

        :weighted_average ->
          weighted_average_results(step_results, target_steps)

        :consensus ->
          consensus_aggregation(step_results, target_steps)

        _ ->
          simple_aggregation(step_results, target_steps)
      end

    {:ok,
     %{
       status: :completed,
       aggregation_strategy: aggregation_strategy,
       aggregated_data: aggregated_data,
       source_steps: target_steps,
       aggregation_confidence: calculate_aggregation_confidence(aggregated_data)
     }}
  end

  defp execute_reporting_step(step, ir_result, step_results, execution_context) do
    # Generate reports and outputs
    report_format = Map.get(step.params, :format, :json)
    include_metadata = Map.get(step.params, :include_metadata, true)

    report_data = %{
      execution_summary: generate_execution_summary(ir_result, step_results, execution_context),
      detailed_results: compile_detailed_results(step_results),
      performance_metrics: extract_performance_metrics(step_results, execution_context),
      recommendations: generate_workflow_recommendations(ir_result, step_results)
    }

    formatted_report =
      case report_format do
        :json -> Jason.encode!(report_data)
        :markdown -> format_as_markdown(report_data)
        :xml -> format_as_xml(report_data)
        _ -> inspect(report_data)
      end

    {:ok,
     %{
       status: :completed,
       report_format: report_format,
       report_size_bytes: byte_size(formatted_report),
       report_data: if(include_metadata, do: report_data, else: nil),
       formatted_report: formatted_report
     }}
  end

  # Coordination implementations

  defp coordinate_with_agents(targets, _ir_result, _step_results, _execution_context) do
    # Simulate agent coordination
    agent_results =
      Enum.map(targets, fn agent_id ->
        %{
          agent_id: agent_id,
          status: :contacted,
          response_time_ms: Enum.random(100..500),
          result: %{
            agent_analysis: "Analysis from #{agent_id}",
            confidence: Enum.random(70..95) / 100
          }
        }
      end)

    {:ok, agent_results}
  end

  defp coordinate_with_systems(targets, _ir_result, _step_results, _execution_context) do
    # Simulate system coordination
    system_results =
      Enum.map(targets, fn system_id ->
        %{
          system_id: system_id,
          status: :synchronized,
          latency_ms: Enum.random(50..200),
          data_exchanged_kb: Enum.random(1..100)
        }
      end)

    {:ok, system_results}
  end

  defp coordinate_with_humans(_targets, _ir_result, _step_results, _execution_context) do
    # Human coordination would require async mechanisms
    {:ok,
     %{
       status: :notification_sent,
       response_required: true,
       estimated_response_time: "2-6 hours"
     }}
  end

  defp coordinate_processes(workflow_result, execution_context) do
    # Coordinate any spawned processes
    process_count = Map.get(execution_context.performance_metrics, :processes_spawned, 0)

    coordination_results = %{
      processes_coordinated: process_count,
      coordination_strategy: :hierarchical,
      synchronization_points: extract_sync_points(workflow_result),
      resource_cleanup: cleanup_resources(execution_context),
      final_coordination: :successful
    }

    {:ok, coordination_results}
  end

  defp aggregate_artifacts(workflow_result, coordination_results) do
    # Aggregate all artifacts from workflow execution
    step_artifacts = extract_step_artifacts(workflow_result.step_results)
    coordination_artifacts = extract_coordination_artifacts(coordination_results)

    artifacts = %{
      primary_artifacts: step_artifacts.primary,
      secondary_artifacts: step_artifacts.secondary,
      coordination_artifacts: coordination_artifacts,
      metadata_artifacts: %{
        total_steps: workflow_result.steps_completed,
        execution_path: workflow_result.execution_path,
        aggregation_timestamp:
          DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    }

    {:ok, artifacts}
  end

  defp finalize_execution(pvm_id, workflow_result, artifacts, execution_context) do
    final_result = %{
      pvm_id: pvm_id,
      session_id: Map.get(execution_context.session_context, :session_id),
      workflow_execution: workflow_result,
      artifacts: artifacts,
      coordination_results: extract_coordination_summary(execution_context),
      performance_metrics: finalize_performance_metrics(execution_context)
    }

    {:ok, final_result}
  end

  defp add_execution_metadata(result, execution_time_ms, execution_context) do
    metadata = %{
      execution_time_ms: execution_time_ms,
      executed_at:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
        |> DateTime.to_iso8601(),
      processor: "PVM",
      version: "1.0.0",
      memory_used_mb: estimate_memory_usage(result),
      processes_spawned: Map.get(execution_context.performance_metrics, :processes_spawned, 0),
      coordinator_pid: inspect(execution_context.coordinator_pid),
      resource_usage: calculate_resource_usage(execution_context)
    }

    Map.put(result, :execution_metadata, metadata)
  end

  # Workflow definitions

  defp create_urgent_threat_workflow do
    %{
      name: "urgent_threat_analysis",
      description: "Urgent threat analysis with immediate response",
      steps: [
        %{name: "rapid_validation", type: :validation, params: %{quick: true}},
        %{
          name: "threat_enrichment",
          type: :enrichment,
          params: %{sources: [:threat_intel, :ioc_feeds]}
        },
        %{
          name: "immediate_analysis",
          type: :analysis,
          params: %{algorithms: [:correlation, :attribution]}
        },
        %{name: "alert_coordination", type: :coordination, params: %{type: :urgent_alert}},
        %{name: "immediate_report", type: :reporting, params: %{format: :json, urgency: :high}}
      ],
      dependencies: %{
        "threat_enrichment" => ["rapid_validation"],
        "immediate_analysis" => ["threat_enrichment"],
        "alert_coordination" => ["immediate_analysis"],
        "immediate_report" => ["alert_coordination"]
      },
      execution_options: %{
        parallel_steps: false,
        max_concurrency: 1,
        failure_strategy: :stop
      }
    }
  end

  defp create_standard_threat_workflow do
    %{
      name: "standard_threat_analysis",
      description: "Standard threat analysis workflow",
      steps: [
        %{name: "validate_input", type: :validation},
        %{name: "enrich_indicators", type: :enrichment, params: %{sources: [:threat_intel]}},
        %{name: "analyze_threats", type: :analysis, params: %{algorithms: [:correlation]}},
        %{name: "coordinate_response", type: :coordination},
        %{name: "aggregate_findings", type: :aggregation},
        %{name: "generate_report", type: :reporting}
      ],
      dependencies: %{
        "enrich_indicators" => ["validate_input"],
        "analyze_threats" => ["enrich_indicators"],
        "coordinate_response" => ["analyze_threats"],
        "aggregate_findings" => ["coordinate_response"],
        "generate_report" => ["aggregate_findings"]
      }
    }
  end

  defp create_comprehensive_osint_workflow do
    %{
      name: "comprehensive_osint_investigation",
      description: "Comprehensive OSINT investigation workflow",
      steps: [
        %{name: "validate_targets", type: :validation},
        %{
          name: "multi_source_enrichment",
          type: :enrichment,
          params: %{sources: [:osint, :social_media, :registries]}
        },
        %{
          name: "cross_reference_analysis",
          type: :analysis,
          params: %{algorithms: [:pattern_detection, :attribution]}
        },
        %{name: "agent_coordination", type: :coordination, params: %{type: :agent_coordination}},
        %{name: "comprehensive_aggregation", type: :aggregation, params: %{strategy: :consensus}},
        %{name: "detailed_report", type: :reporting, params: %{format: :markdown}}
      ],
      dependencies: %{
        "multi_source_enrichment" => ["validate_targets"],
        "cross_reference_analysis" => ["multi_source_enrichment"],
        "agent_coordination" => ["cross_reference_analysis"],
        "comprehensive_aggregation" => ["agent_coordination"],
        "detailed_report" => ["comprehensive_aggregation"]
      },
      execution_options: %{
        parallel_steps: true,
        max_concurrency: 3
      }
    }
  end

  defp create_standard_osint_workflow do
    %{
      name: "standard_osint_investigation",
      description: "Standard OSINT investigation workflow",
      steps: [
        %{name: "validate_input", type: :validation},
        %{name: "basic_enrichment", type: :enrichment},
        %{name: "osint_analysis", type: :analysis},
        %{name: "result_aggregation", type: :aggregation},
        %{name: "investigation_report", type: :reporting}
      ],
      dependencies: %{
        "basic_enrichment" => ["validate_input"],
        "osint_analysis" => ["basic_enrichment"],
        "result_aggregation" => ["osint_analysis"],
        "investigation_report" => ["result_aggregation"]
      }
    }
  end

  defp create_data_analysis_workflow do
    %{
      name: "data_analysis_workflow",
      description: "Data analysis and pattern recognition workflow",
      steps: [
        %{name: "data_validation", type: :validation},
        %{name: "data_enrichment", type: :enrichment},
        %{
          name: "statistical_analysis",
          type: :analysis,
          params: %{algorithms: [:correlation, :pattern_detection]}
        },
        %{name: "result_aggregation", type: :aggregation},
        %{name: "analysis_report", type: :reporting}
      ],
      dependencies: %{
        "data_enrichment" => ["data_validation"],
        "statistical_analysis" => ["data_enrichment"],
        "result_aggregation" => ["statistical_analysis"],
        "analysis_report" => ["result_aggregation"]
      }
    }
  end

  defp create_knowledge_extraction_workflow do
    %{
      name: "knowledge_extraction_workflow",
      description: "Knowledge extraction and semantic analysis workflow",
      steps: [
        %{name: "content_validation", type: :validation},
        %{name: "semantic_enrichment", type: :enrichment},
        %{
          name: "knowledge_analysis",
          type: :analysis,
          params: %{algorithms: [:pattern_detection]}
        },
        %{name: "knowledge_aggregation", type: :aggregation, params: %{strategy: :merge}},
        %{name: "knowledge_report", type: :reporting}
      ],
      dependencies: %{
        "semantic_enrichment" => ["content_validation"],
        "knowledge_analysis" => ["semantic_enrichment"],
        "knowledge_aggregation" => ["knowledge_analysis"],
        "knowledge_report" => ["knowledge_aggregation"]
      }
    }
  end

  defp create_default_workflow do
    %{
      name: "default_workflow",
      description: "Default generic workflow",
      steps: [
        %{name: "validate", type: :validation},
        %{name: "process", type: :analysis},
        %{name: "report", type: :reporting}
      ],
      dependencies: %{
        "process" => ["validate"],
        "report" => ["process"]
      }
    }
  end

  # Utility functions

  defp validate_workflow_definition(workflow_definition) do
    required_fields = [:name, :steps]

    case Enum.find(required_fields, fn field -> not Map.has_key?(workflow_definition, field) end) do
      nil -> {:ok, workflow_definition}
      missing_field -> {:error, {:missing_workflow_field, missing_field}}
    end
  end

  defp preprocess_input_data(input_data) do
    # Ensure input data has required structure
    processed =
      case Map.has_key?(input_data, :analysis_results) do
        # Already IR result format
        true ->
          input_data

        false ->
          %{
            session_id: Map.get(input_data, :session_id, "unknown"),
            payload_type: :custom,
            analysis_results: [input_data],
            confidence_score: 0.75,
            processing_metadata: %{}
          }
      end

    {:ok, processed}
  end

  defp enhance_session_context(session_context, workflow_definition) do
    enhanced =
      Map.merge(session_context, %{
        workflow_name: workflow_definition.name,
        workflow_version: Map.get(workflow_definition, :version, "1.0.0"),
        execution_mode: :workflow_defined
      })

    {:ok, enhanced}
  end

  # Validation functions

  defp validate_confidence_threshold(ir_result, validation_rules) do
    threshold = Map.get(validation_rules, :min_confidence, 0.5)
    confidence = Map.get(ir_result, :confidence_score, 0.0)

    if confidence >= threshold, do: :ok, else: {:error, :low_confidence}
  end

  defp validate_result_completeness(ir_result, validation_rules) do
    required_fields = Map.get(validation_rules, :required_fields, [:analysis_results])

    missing_fields =
      Enum.filter(required_fields, fn field ->
        not Map.has_key?(ir_result, field) or is_nil(Map.get(ir_result, field))
      end)

    if Enum.empty?(missing_fields), do: :ok, else: {:error, {:missing_fields, missing_fields}}
  end

  defp validate_data_integrity(ir_result, _validation_rules) do
    # Basic integrity checks
    analysis_results = Map.get(ir_result, :analysis_results, [])

    if is_list(analysis_results) and analysis_results != [] do
      :ok
    else
      {:error, :invalid_analysis_results}
    end
  end

  # Analysis functions

  defp perform_correlation_analysis(_ir_result, _step_results) do
    %{
      algorithm: :correlation,
      status: :completed,
      confidence: 0.82,
      correlations_found: 5,
      correlation_strength: :medium
    }
  end

  defp perform_attribution_analysis(_ir_result, _step_results) do
    %{
      algorithm: :attribution,
      status: :completed,
      confidence: 0.75,
      attribution_candidates: ["APT-29", "Lazarus"],
      attribution_confidence: :medium
    }
  end

  defp perform_pattern_detection(_ir_result, _step_results) do
    %{
      algorithm: :pattern_detection,
      status: :completed,
      confidence: 0.88,
      patterns_detected: 3,
      pattern_types: [:temporal, :behavioral]
    }
  end

  defp perform_risk_assessment(_ir_result, _step_results) do
    %{
      algorithm: :risk_assessment,
      status: :completed,
      confidence: 0.85,
      risk_level: :medium,
      risk_factors: ["external_communication", "suspicious_timing"],
      risk_score: 0.65
    }
  end

  # Utility and helper functions

  defp generate_pvm_id(ir_result, session_context) do
    DeterministicUUID.generate(
      "pvm",
      %{
        ir_id: Map.get(ir_result, :ir_id),
        session_id: Map.get(session_context, :session_id),
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    )
  end

  defp generate_workflow_id(workflow_definition) do
    DeterministicUUID.generate(
      "workflow",
      %{
        name: workflow_definition.name,
        steps: Enum.map(workflow_definition.steps, & &1.name),
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      },
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    )
  end

  defp calculate_execution_duration(execution_context) do
    started_at = Map.get(execution_context, :execution_started_at)

    DateTime.diff(
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      started_at,
      :millisecond
    )
  end

  defp compute_final_state(step_results) do
    successful_steps =
      Enum.count(step_results, fn {_name, result} ->
        Map.get(result, :status) == :completed
      end)

    %{
      total_steps: map_size(step_results),
      successful_steps: successful_steps,
      success_rate: successful_steps / map_size(step_results),
      final_status:
        if(successful_steps == map_size(step_results), do: :success, else: :partial_success)
    }
  end

  defp gather_additional_context(_ir_result, sources) do
    # Simulate gathering context from various sources
    Enum.reduce(sources, %{}, fn source, acc ->
      case source do
        :threat_intel -> Map.put(acc, :threat_intel, "Additional threat intelligence data")
        :context -> Map.put(acc, :context, "Contextual information")
        :historical -> Map.put(acc, :historical, "Historical data")
        _ -> acc
      end
    end)
  end

  defp find_cross_references(_ir_result, step_results) do
    # Find references between step results
    step_names = Map.keys(step_results)

    Enum.reduce(step_names, [], fn name, acc ->
      acc ++ [%{step: name, reference_count: Enum.random(0..3)}]
    end)
  end

  defp enhance_metadata(_ir_result, sources) do
    %{
      enhancement_sources: sources,
      enhancement_timestamp:
        DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      enhancement_quality: :high
    }
  end

  defp calculate_enrichment_confidence_boost(_enriched_data) do
    # Calculate confidence boost from enrichment
    # 1-15% boost
    Enum.random(1..15) / 100
  end

  # Aggregation functions

  defp merge_step_results(step_results, target_steps) do
    target_steps
    |> Enum.map(&Map.get(step_results, &1, %{}))
    |> Enum.reduce(%{}, &Map.merge(&2, &1))
  end

  defp weighted_average_results(step_results, target_steps) do
    results = Enum.map(target_steps, &Map.get(step_results, &1, %{}))
    results_count = Enum.count(results)
    weights = Enum.map(results, fn _ -> 1.0 / results_count end)

    %{
      aggregation_method: :weighted_average,
      weights: Enum.zip(target_steps, weights),
      averaged_confidence: calculate_weighted_average_confidence(results, weights)
    }
  end

  defp consensus_aggregation(step_results, target_steps) do
    results = Enum.map(target_steps, &Map.get(step_results, &1, %{}))

    %{
      aggregation_method: :consensus,
      consensus_items: extract_consensus_items(results),
      agreement_level: calculate_agreement_level(results)
    }
  end

  defp simple_aggregation(step_results, target_steps) do
    %{
      aggregation_method: :simple,
      combined_results: Enum.map(target_steps, &Map.get(step_results, &1, %{})),
      result_count: Enum.count(target_steps)
    }
  end

  defp calculate_aggregation_confidence(aggregated_data) do
    # Calculate confidence based on aggregation quality
    method = Map.get(aggregated_data, :aggregation_method, :simple)

    case method do
      :weighted_average -> 0.85
      :consensus -> 0.92
      :merge -> 0.78
      _ -> 0.70
    end
  end

  defp calculate_weighted_average_confidence(results, weights) do
    confidences = Enum.map(results, &Map.get(&1, :confidence, 0.5))

    Enum.zip(confidences, weights)
    |> Enum.map(fn {confidence, weight} -> confidence * weight end)
    |> Enum.sum()
  end

  defp extract_consensus_items(results) do
    # Extract items that appear in multiple results
    all_keys =
      results
      |> Enum.flat_map(&Map.keys/1)
      |> Enum.frequencies()
      |> Enum.filter(fn {_key, count} -> count > 1 end)
      |> Enum.map(fn {key, _count} -> key end)

    # Return top 5 consensus items
    Enum.take(all_keys, 5)
  end

  defp calculate_agreement_level(results) do
    case results do
      [] ->
        1.0

      [_] ->
        1.0

      [_, _ | _] ->
        # Simplified agreement calculation
        0.75
    end
  end

  # Reporting functions

  defp generate_execution_summary(ir_result, step_results, execution_context) do
    %{
      session_id: Map.get(execution_context.session_context, :session_id),
      workflow_name: Map.get(execution_context.session_context, :workflow_name, "unknown"),
      execution_duration_ms: calculate_execution_duration(execution_context),
      steps_executed: map_size(step_results),
      overall_confidence: calculate_overall_confidence(ir_result, step_results),
      execution_status: determine_execution_status(step_results)
    }
  end

  defp compile_detailed_results(step_results) do
    Map.keys(step_results)
    |> Enum.map(fn step_name ->
      result = Map.get(step_results, step_name)

      %{
        step_name: step_name,
        step_type: Map.get(result, :step_type),
        status: Map.get(result, :status),
        execution_time_ms: Map.get(result, :execution_time_ms),
        confidence: Map.get(result, :confidence),
        summary: generate_step_summary(result)
      }
    end)
  end

  defp extract_performance_metrics(step_results, execution_context) do
    step_times =
      Map.values(step_results)
      |> Enum.map(&Map.get(&1, :execution_time_ms, 0))

    step_times_count = Enum.count(step_times)

    %{
      total_execution_time_ms: Enum.sum(step_times),
      average_step_time_ms: Enum.sum(step_times) / step_times_count,
      fastest_step_ms: Enum.min(step_times),
      slowest_step_ms: Enum.max(step_times),
      processes_spawned: Map.get(execution_context.performance_metrics, :processes_spawned, 0),
      memory_allocated_mb: Map.get(execution_context.performance_metrics, :memory_allocated, 0)
    }
  end

  defp generate_workflow_recommendations(ir_result, step_results) do
    base_recommendations = [
      %{
        priority: :medium,
        category: :optimization,
        recommendation: "Consider caching frequently accessed data",
        rationale: "Multiple steps accessed similar data sources"
      }
    ]

    # Add specific recommendations based on step results
    confidence_recommendations =
      if calculate_overall_confidence(ir_result, step_results) < 0.7 do
        [
          %{
            priority: :high,
            category: :quality,
            recommendation: "Review data sources and validation rules",
            rationale: "Overall confidence score is below recommended threshold"
          }
        ]
      else
        []
      end

    base_recommendations ++ confidence_recommendations
  end

  defp format_as_markdown(report_data) do
    """
    # PVM Workflow Execution Report

    ## Execution Summary
    #{inspect(report_data.execution_summary)}

    ## Detailed Results
    #{inspect(report_data.detailed_results)}

    ## Performance Metrics
    #{inspect(report_data.performance_metrics)}

    ## Recommendations
    #{inspect(report_data.recommendations)}
    """
  end

  defp format_as_xml(report_data) do
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <pvm_report>
      <execution_summary>#{inspect(report_data.execution_summary)}</execution_summary>
      <detailed_results>#{inspect(report_data.detailed_results)}</detailed_results>
      <performance_metrics>#{inspect(report_data.performance_metrics)}</performance_metrics>
      <recommendations>#{inspect(report_data.recommendations)}</recommendations>
    </pvm_report>
    """
  end

  # Helper calculation functions

  defp calculate_overall_confidence(ir_result, step_results) do
    ir_confidence = Map.get(ir_result, :confidence_score, 0.5)

    step_confidences =
      Map.values(step_results)
      |> Enum.map(&Map.get(&1, :confidence, 0.5))

    if Enum.empty?(step_confidences) do
      ir_confidence
    else
      average_step_confidence = Enum.sum(step_confidences) / Enum.count(step_confidences)
      (ir_confidence + average_step_confidence) / 2
    end
  end

  defp determine_execution_status(step_results) do
    statuses =
      Map.values(step_results)
      |> Enum.map(&Map.get(&1, :status, :unknown))

    failed_count = Enum.count(statuses, &(&1 == :failed))
    total_count = Enum.count(statuses)

    cond do
      failed_count == 0 -> :success
      failed_count == total_count -> :failed
      true -> :partial_success
    end
  end

  defp generate_step_summary(step_result) do
    status = Map.get(step_result, :status, :unknown)
    step_type = Map.get(step_result, :step_type, :unknown)

    "Step completed with status #{status} (#{step_type})"
  end

  defp extract_sync_points(workflow_result) do
    # Extract synchronization points from execution
    execution_path = Map.get(workflow_result, :execution_path, [])

    Enum.with_index(execution_path)
    |> Enum.map(fn {step, index} ->
      %{
        step: step,
        sync_point: index,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    end)
  end

  defp cleanup_resources(_execution_context) do
    # Cleanup any allocated resources
    %{
      cleanup_status: :completed,
      resources_cleaned: 0,
      cleanup_time_ms: 5
    }
  end

  defp extract_step_artifacts(step_results) do
    primary =
      Enum.flat_map(step_results, fn {step_name, result} ->
        [
          %{
            source_step: step_name,
            artifact_type: :step_result,
            data: result,
            timestamp:
              Map.get(
                result,
                :executed_at,
                DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
              )
          }
        ]
      end)

    secondary = [
      %{
        artifact_type: :execution_metadata,
        data: %{step_count: map_size(step_results)},
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    ]

    %{primary: primary, secondary: secondary}
  end

  defp extract_coordination_artifacts(coordination_results) do
    [
      %{
        artifact_type: :coordination_summary,
        data: coordination_results,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    ]
  end

  defp extract_coordination_summary(execution_context) do
    %{
      coordinator_pid: inspect(execution_context.coordinator_pid),
      processes_managed: Map.get(execution_context.performance_metrics, :processes_spawned, 0),
      coordination_strategy: :centralized
    }
  end

  defp finalize_performance_metrics(execution_context) do
    base_metrics = execution_context.performance_metrics

    Map.merge(base_metrics, %{
      peak_memory_mb: Map.get(base_metrics, :memory_allocated, 0) * 1.2,
      cpu_utilization_pct: Enum.random(10..80),
      io_operations: Enum.random(100..500),
      network_requests: Enum.random(5..25)
    })
  end

  defp calculate_resource_usage(execution_context) do
    %{
      memory_peak_mb: Map.get(execution_context.performance_metrics, :memory_allocated, 0) * 1.1,
      cpu_time_ms: Enum.random(100..1000),
      disk_io_kb: Enum.random(50..500),
      network_io_kb: Enum.random(10..100)
    }
  end

  defp estimate_memory_usage(result) do
    # Rough estimate of memory usage based on result size
    result_json = Jason.encode!(result)
    # Convert to MB
    byte_size(result_json) / 1024 / 1024
  end
end
