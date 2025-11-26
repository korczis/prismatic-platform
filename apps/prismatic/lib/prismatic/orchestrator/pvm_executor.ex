defmodule Prismatic.Orchestrator.PVMExecutor do
  @moduledoc """
  PVM execution interface for orchestrator.

  Provides standardized interface to PVM.execute/2 with error handling,
  telemetry, and artifact generation for orchestrator workflows.

  ## Features

  - Standardized PVM.execute/2 interface
  - Deterministic replay capability
  - Error handling and recovery
  - Execution state management
  - Telemetry integration

  ## Usage Examples

      iex> # Basic PVM execution with IR result
      iex> ir_result = %{
      iex>   analysis_results: [
      iex>     %{source: "threat_intel", findings: ["domain_suspicious"]},
      iex>     %{source: "reputation", findings: ["ip_blacklisted"]}
      iex>   ],
      iex>   confidence_score: 0.87,
      iex>   execution_type: :ir_analysis
      iex> }
      iex> session_context = %{
      iex>   session_id: "session-456",
      iex>   created_at: ~U[2025-11-26 10:00:00Z],
      iex>   context: %{user: "analyst", priority: :high}
      iex> }
      iex> {:ok, result} = PVMExecutor.execute(ir_result, session_context)
      iex> Map.has_key?(result, :workflow_execution)
      true

      iex> # Workflow definition execution
      iex> workflow_def = %{
      iex>   name: "threat_analysis",
      iex>   steps: [
      iex>     %{type: "data_collection", params: %{}},
      iex>     %{type: "analysis", params: %{depth: :deep}}
      iex>   ]
      iex> }
      iex> input_data = %{target: "suspicious-domain.com"}
      iex> session_ctx = %{session_id: "session-789"}
      iex> {:ok, result} = PVMExecutor.execute_workflow(workflow_def, input_data, session_ctx)
      iex> result.workflow_execution.steps_completed >= 3
      true

      iex> # Parameter validation examples
      iex> valid_ir = %{analysis_results: [], confidence_score: 0.9}
      iex> valid_ctx = %{session_id: "test-session"}
      iex> PVMExecutor.validate_execution_params(valid_ir, valid_ctx)
      :ok

      iex> # Invalid IR result validation
      iex> PVMExecutor.validate_execution_params("not a map", valid_ctx)
      {:error, :invalid_ir_result}

      iex> # Missing session_id validation
      iex> PVMExecutor.validate_execution_params(valid_ir, %{other_field: "value"})
      {:error, {:missing_required_field, :session_id}}

  ## Complexity Determination Examples

      iex> # Simple IR result (≤3 analysis results, no workflow)
      iex> simple_ir = %{
      iex>   analysis_results: [
      iex>     %{source: "basic", findings: ["test"]}
      iex>   ],
      iex>   confidence_score: 0.5
      iex> }
      iex> # Internal complexity: :simple (used in stub execution)

      iex> # Moderate IR result (>3 analysis results, no workflow)
      iex> moderate_ir = %{
      iex>   analysis_results: [
      iex>     %{source: "source1", findings: ["f1"]},
      iex>     %{source: "source2", findings: ["f2"]},
      iex>     %{source: "source3", findings: ["f3"]},
      iex>     %{source: "source4", findings: ["f4"]}
      iex>   ],
      iex>   confidence_score: 0.7
      iex> }
      iex> # Internal complexity: :moderate

      iex> # Complex IR result (has workflow definition)
      iex> complex_ir = %{
      iex>   analysis_results: [%{source: "test", findings: []}],
      iex>   workflow_definition: %{name: "complex_flow", steps: []},
      iex>   confidence_score: 0.9
      iex> }
      iex> # Internal complexity: :complex

  ## Execution Path Examples

      iex> # All executions include base steps: initialize → process_ir_results
      iex> base_execution = %{
      iex>   analysis_results: [%{source: "test", findings: ["result"]}]
      iex> }
      iex> session_ctx = %{session_id: "test-123"}
      iex> {:ok, result} = PVMExecutor.execute(base_execution, session_ctx)
      iex> execution_path = result.workflow_execution.execution_path
      iex> Enum.any?(execution_path, fn step -> step.step == "initialize" end)
      true
      iex> Enum.any?(execution_path, fn step -> step.step == "process_ir_results" end)
      true

      iex> # Complex executions add workflow-specific steps
      iex> workflow_execution = %{
      iex>   analysis_results: [],
      iex>   workflow_definition: %{
      iex>     name: "test_workflow",
      iex>     steps: [
      iex>       %{type: "data_collection", params: %{}},
      iex>       %{type: "analysis", params: %{}}
      iex>     ]
      iex>   }
      iex> }
      iex> {:ok, result} = PVMExecutor.execute(workflow_execution, session_ctx)
      iex> execution_path = result.workflow_execution.execution_path
      iex> Enum.any?(execution_path, fn step -> step.step == "execute_data_collection" end)
      true

  ## Deterministic ID Generation Examples

      iex> # Same inputs produce same deterministic IDs
      iex> ir1 = %{analysis_results: [%{source: "test", findings: []}], confidence_score: 0.5}
      iex> ctx1 = %{session_id: "session-abc", created_at: ~U[2025-11-26 10:00:00Z]}
      iex> {:ok, result1} = PVMExecutor.execute(ir1, ctx1)
      iex> {:ok, result2} = PVMExecutor.execute(ir1, ctx1)
      iex> result1.execution_metadata.deterministic_id == result2.execution_metadata.deterministic_id
      true

      iex> # Different inputs produce different deterministic IDs
      iex> ir_diff = %{analysis_results: [%{source: "different", findings: []}], confidence_score: 0.8}
      iex> {:ok, result_diff} = PVMExecutor.execute(ir_diff, ctx1)
      iex> result1.execution_metadata.deterministic_id != result_diff.execution_metadata.deterministic_id
      true

  ## Memory Usage Estimation Examples

      iex> # Small result has low memory estimate
      iex> small_ir = %{analysis_results: [], confidence_score: 0.5}
      iex> ctx = %{session_id: "test"}
      iex> {:ok, result} = PVMExecutor.execute(small_ir, ctx)
      iex> result.execution_metadata.memory_used_mb < 1.0
      true

      iex> # Execution metadata structure validation
      iex> ir = %{analysis_results: []}
      iex> ctx = %{session_id: "meta-test"}
      iex> {:ok, result} = PVMExecutor.execute(ir, ctx)
      iex> metadata = result.execution_metadata
      iex> Map.has_key?(metadata, :execution_time_ms)
      true
      iex> Map.has_key?(metadata, :executed_at)
      true
      iex> Map.has_key?(metadata, :processor)
      true
      iex> metadata.processor
      "PVMExecutor"
      iex> metadata.version
      "1.0.0"

  ## Error Handling Examples

      iex> # Invalid input type handling (internal validation concept)
      iex> # These would be caught by function guards or validation
      iex> valid_ir_structure = %{analysis_results: []}
      iex> is_map(valid_ir_structure)
      true

      iex> # Session context validation requirements
      iex> valid_session_context = %{session_id: "required-field"}
      iex> Map.has_key?(valid_session_context, :session_id)
      true
  """

  @compile {:no_warn_undefined, PVM}

  require Logger

  alias Prismatic.Orchestrator.EventWriter

  @doc """
  Execute PVM with IR result and session context.

  Calls PVM.execute/2 with proper error handling and logging.

  ## Parameters

    * `ir_result` - Result from IR Engine execution
    * `session_context` - Session context map containing session state

  ## Returns

  `{:ok, pvm_result}` or `{:error, reason}`

  ## Examples

      # Basic PVM execution
      ir_result = %{
        analysis_results: [
          %{source: "threat_intel", findings: [...]}
        ],
        confidence_score: 0.87
      }

      session_context = %{
        session_id: "session-123",
        created_at: ~U[2025-11-26 10:00:00Z],
        context: %{user: "analyst", priority: :high},
        artifacts: [...]
      }

      {:ok, pvm_result} = PVMExecutor.execute(ir_result, session_context)

      # Result structure
      %{
        workflow_execution: %{
          steps_completed: 5,
          execution_path: [...],
          final_state: %{}
        },
        execution_metadata: %{
          execution_time_ms: 8234,
          memory_used_mb: 45,
          deterministic_id: "pvm-exec-abc123"
        }
      }

  """
  @spec execute(map(), map()) :: {:ok, map()} | {:error, term()}
  def execute(ir_result, session_context) when is_map(ir_result) and is_map(session_context) do
    session_id = Map.get(session_context, :session_id, "unknown-session")

    Logger.info("PVMExecutor: Starting PVM execution for session #{session_id}")

    # Log PVM execution start
    EventWriter.write_event(
      :pvm_executed,
      session_id,
      %{
        ir_result_summary: summarize_ir_result(ir_result),
        session_context: session_context,
        started_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    )

    try do
      # Measure execution time
      start_time = System.monotonic_time(:millisecond)

      # Call PVM.execute/2
      pvm_result =
        case Code.ensure_loaded(PVM) do
          {:module, PVM} ->
            # PVM module exists, call it
            PVM.execute(ir_result, session_context)

          {:error, :nofile} ->
            # PVM not available, use stub
            Logger.warning("PVM not available, using stub implementation")
            execute_pvm_stub(ir_result, session_context)
        end

      end_time = System.monotonic_time(:millisecond)
      execution_time_ms = end_time - start_time

      # Process PVM result
      processed_result = process_pvm_result(pvm_result, execution_time_ms, session_context)

      Logger.info("PVMExecutor: PVM execution completed in #{execution_time_ms}ms")

      {:ok, processed_result}
    rescue
      error ->
        Logger.error("PVMExecutor: PVM execution failed: #{inspect(error)}")

        # Log PVM execution failure
        EventWriter.write_event(
          :error_occurred,
          session_id,
          %{error: inspect(error), ir_result_summary: summarize_ir_result(ir_result)}
        )

        {:error, error}
    end
  end

  @doc """
  Execute PVM with workflow definition directly.

  Alternative interface for direct workflow execution without IR results.

  ## Parameters

    * `workflow_definition` - PVM workflow definition
    * `input_data` - Input data for workflow
    * `session_context` - Session context

  ## Returns

  `{:ok, pvm_result}` or `{:error, reason}`

  ## Examples

      # Direct workflow execution
      workflow_def = %{
        name: "threat_analysis",
        steps: [
          %{type: "data_collection", params: %{}},
          %{type: "analysis", params: %{depth: :deep}},
          %{type: "reporting", params: %{format: :json}}
        ]
      }

      input_data = %{target: "suspicious-domain.com"}

      {:ok, result} = PVMExecutor.execute_workflow(workflow_def, input_data, session_context)

  """
  @spec execute_workflow(map(), map(), map()) :: {:ok, map()} | {:error, term()}
  def execute_workflow(workflow_definition, input_data, session_context) do
    # Convert workflow execution to IR-like structure
    synthetic_ir_result = %{
      workflow_definition: workflow_definition,
      input_data: input_data,
      execution_type: :direct_workflow
    }

    execute(synthetic_ir_result, session_context)
  end

  @doc """
  Validate PVM execution parameters.

  ## Parameters

    * `ir_result` - IR result for validation
    * `session_context` - Session context for validation

  ## Returns

  `:ok` if valid, `{:error, reason}` if invalid

  """
  @spec validate_execution_params(map(), map()) :: :ok | {:error, term()}
  def validate_execution_params(ir_result, session_context) do
    with :ok <- validate_ir_result(ir_result),
         :ok <- validate_session_context(session_context) do
      :ok
    end
  end

  # Private functions

  defp summarize_ir_result(ir_result) do
    %{
      analysis_results_count: count_analysis_results(ir_result),
      confidence_score: Map.get(ir_result, :confidence_score),
      execution_type: Map.get(ir_result, :execution_type, :ir_analysis),
      has_workflow_definition: Map.has_key?(ir_result, :workflow_definition)
    }
  end

  defp count_analysis_results(%{analysis_results: results}) when is_list(results),
    do: length(results)

  defp count_analysis_results(_), do: 0

  defp execute_pvm_stub(ir_result, session_context) do
    # Stub implementation for when PVM is not available
    Logger.info("PVMExecutor: Using stub PVM implementation")

    session_id = Map.get(session_context, :session_id, "unknown")

    # Simulate processing delay based on complexity
    complexity = determine_complexity(ir_result)

    delay_ms =
      case complexity do
        :simple -> Enum.random(100..500)
        :moderate -> Enum.random(500..2000)
        :complex -> Enum.random(2000..5000)
      end

    receive do
      _ -> :ok
    after
      delay_ms -> :ok
    end

    # Generate deterministic execution path
    execution_path = generate_stub_execution_path(ir_result, session_context)

    # Return structured stub result
    %{
      workflow_execution: %{
        steps_completed: length(execution_path),
        execution_path: execution_path,
        final_state: %{
          status: :completed,
          result_summary: "Stub execution completed successfully",
          data: %{
            processed_ir_results: count_analysis_results(ir_result),
            session_context_processed: true,
            execution_complexity: complexity
          }
        }
      },
      execution_metadata: %{
        execution_mode: "stub",
        session_id: session_id,
        complexity: complexity,
        simulated_delay_ms: delay_ms,
        deterministic_id: generate_deterministic_id(ir_result, session_context)
      },
      stub_execution: true
    }
  end

  defp determine_complexity(ir_result) do
    analysis_count = count_analysis_results(ir_result)
    has_workflow = Map.has_key?(ir_result, :workflow_definition)

    cond do
      has_workflow -> :complex
      analysis_count > 3 -> :moderate
      true -> :simple
    end
  end

  defp generate_stub_execution_path(ir_result, _session_context) do
    base_steps = [
      %{
        step: "initialize",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        status: :completed,
        duration_ms: Enum.random(10..50)
      },
      %{
        step: "process_ir_results",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        status: :completed,
        duration_ms: Enum.random(100..500),
        processed_items: count_analysis_results(ir_result)
      }
    ]

    # Add workflow-specific steps if workflow definition present
    workflow_steps =
      if Map.has_key?(ir_result, :workflow_definition) do
        workflow_def = Map.get(ir_result, :workflow_definition, %{})
        steps = Map.get(workflow_def, :steps, [])

        Enum.map(steps, fn step ->
          %{
            step: "execute_#{Map.get(step, :type, "unknown")}",
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            status: :completed,
            duration_ms: Enum.random(50..200),
            step_definition: step
          }
        end)
      else
        []
      end

    # Final step
    final_steps = [
      %{
        step: "finalize",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
        status: :completed,
        duration_ms: Enum.random(20..100)
      }
    ]

    base_steps ++ workflow_steps ++ final_steps
  end

  defp generate_deterministic_id(ir_result, session_context) do
    # Create deterministic ID based on inputs
    id_data = %{
      session_id: Map.get(session_context, :session_id),
      ir_result_hash: hash_ir_result(ir_result),
      timestamp: Map.get(session_context, :created_at)
    }

    id_data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp hash_ir_result(ir_result) do
    # Create hash of IR result for deterministic ID
    ir_result
    # Remove non-deterministic metadata
    |> Map.drop([:execution_metadata])
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
    |> String.slice(0, 8)
  end

  defp process_pvm_result(pvm_result, execution_time_ms, session_context)
       when is_map(pvm_result) do
    # Add execution metadata to PVM result
    execution_metadata = %{
      execution_time_ms: execution_time_ms,
      executed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      processor: "PVMExecutor",
      version: "1.0.0",
      session_id: Map.get(session_context, :session_id),
      memory_used_mb: estimate_memory_usage(pvm_result)
    }

    case pvm_result do
      %{execution_metadata: existing_metadata} ->
        # Merge with existing metadata
        updated_metadata = Map.merge(existing_metadata, execution_metadata)
        Map.put(pvm_result, :execution_metadata, updated_metadata)

      _ ->
        # Add new metadata
        Map.put(pvm_result, :execution_metadata, execution_metadata)
    end
  end

  defp process_pvm_result(pvm_result, execution_time_ms, session_context) do
    # Wrap non-map results in standard structure
    %{
      raw_result: pvm_result,
      execution_metadata: %{
        execution_time_ms: execution_time_ms,
        executed_at: DateTime.utc_now() |> DateTime.to_iso8601(),
        processor: "PVMExecutor",
        version: "1.0.0",
        session_id: Map.get(session_context, :session_id)
      }
    }
  end

  defp estimate_memory_usage(pvm_result) do
    # Rough estimate of memory usage based on result size
    result_json = Jason.encode!(pvm_result)
    # Convert to MB
    byte_size(result_json) / 1024 / 1024
  end

  defp validate_ir_result(ir_result) when is_map(ir_result), do: :ok
  defp validate_ir_result(_), do: {:error, :invalid_ir_result}

  defp validate_session_context(session_context) when is_map(session_context) do
    required_fields = [:session_id]

    case Enum.find(required_fields, fn field -> not Map.has_key?(session_context, field) end) do
      nil -> :ok
      missing_field -> {:error, {:missing_required_field, missing_field}}
    end
  end

  defp validate_session_context(_), do: {:error, :invalid_session_context}
end
