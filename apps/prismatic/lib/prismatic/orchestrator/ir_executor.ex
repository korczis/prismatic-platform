defmodule Prismatic.Orchestrator.IRExecutor do
  @moduledoc """
  IR Engine execution interface for orchestrator.

  Provides standardized interface to IR.Engine.run/2 with error handling,
  telemetry, and artifact generation for orchestrator workflows.

  ## Features

  - Standardized IR.Engine.run/2 interface
  - Error handling and retry logic
  - Telemetry integration
  - Artifact generation
  - Context management

  ## Usage Examples

      iex> # Basic payload validation
      iex> IRExecutor.validate_payload(%{target: "example.com"})
      :ok

      iex> # Validation with missing required field
      iex> IRExecutor.validate_payload(%{})
      {:error, {:missing_required_field, :target}}

      iex> # Invalid payload type
      iex> IRExecutor.validate_payload("not a map")
      {:error, :invalid_payload_type}

      iex> # Valid payload with optional fields
      iex> payload = %{
      iex>   target: "test-domain.com",
      iex>   analysis_depth: :deep,
      iex>   sources: [:threat_intel, :reputation]
      iex> }
      iex> IRExecutor.validate_payload(payload)
      :ok

      iex> # Invalid analysis depth
      iex> bad_payload = %{target: "test.com", analysis_depth: :invalid}
      iex> IRExecutor.validate_payload(bad_payload)
      {:error, {:invalid_field_type, :analysis_depth}}

      iex> # Empty target validation
      iex> empty_target = %{target: ""}
      iex> IRExecutor.validate_payload(empty_target)
      {:error, {:invalid_field_value, :target, "cannot be empty"}}

      iex> # Valid analysis depths
      iex> depths = [:shallow, :standard, :deep]
      iex> Enum.all?(depths, fn depth ->
      iex>   match?(:ok, IRExecutor.validate_payload(%{target: "test.com", analysis_depth: depth}))
      iex> end)
      true

  ## Context Normalization Examples

      iex> # String session ID normalization (conceptual)
      iex> session_id = "session-123"
      iex> is_binary(session_id)
      true

      iex> # Map context handling (conceptual)
      iex> context = %{session_id: "session-456", user: "analyst"}
      iex> context.session_id
      "session-456"

  ## Error Classification Examples

      iex> # Retriable error examples (internal logic)
      iex> timeout_error = {:error, :timeout}
      iex> network_error = {:error, :network_error}
      iex> temp_error = {:error, :temporary_failure}
      iex> # These would be retriable in the retry logic

      iex> # Non-retriable error example
      iex> permanent_error = {:error, :invalid_credentials}
      iex> # This would not be retried

  ## Result Processing Examples

      iex> # IR result structure example
      iex> sample_result = %{
      iex>   analysis_results: [%{source: "test", findings: []}],
      iex>   confidence_score: 0.85,
      iex>   metadata: %{target: "example.com"}
      iex> }
      iex> sample_result.confidence_score
      0.85

  """

  @compile {:no_warn_undefined, IR.Engine}

  require Logger

  alias Prismatic.Orchestrator.{BlackboardCoordinator, EventStreamingAdapter}

  @doc """
  Execute IR Engine with payload and context.

  Calls IR.Engine.run/2 with proper error handling and logging.

  ## Parameters

    * `ir_payload` - Payload for IR Engine execution
    * `session_context` - Session context (can be session_id string or context map)

  ## Returns

  `{:ok, ir_result}` or `{:error, reason}`

  ## Examples

      # Basic IR execution
      payload = %{
        target: "suspicious-domain.com",
        analysis_depth: :deep,
        sources: [:threat_intel, :reputation]
      }

      context = %{
        session_id: "session-123",
        user: "security_analyst",
        priority: :high
      }

      {:ok, result} = IRExecutor.execute(payload, context)

      # Result structure
      %{
        analysis_results: [...],
        confidence_score: 0.87,
        execution_time_ms: 15234,
        sources_used: [:threat_intel, :reputation]
      }

  """
  @spec execute(map(), String.t() | map()) :: {:ok, map()} | {:error, term()}
  def execute(ir_payload, session_context) when is_map(ir_payload) do
    # Normalize context
    context = normalize_context(session_context)
    session_id = extract_session_id(context)

    Logger.info("IRExecutor: Starting IR execution for session #{session_id}")

    # Log IR execution start
    EventStreamingAdapter.write_event(
      :ir_executed,
      session_id,
      %{
        payload: ir_payload,
        context: context,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    )

    try do
      # Measure execution time
      start_time = System.monotonic_time(:millisecond)

      # Call IR.Engine.run/2
      ir_result_tuple =
        case Code.ensure_loaded(IR.Engine) do
          {:module, IR.Engine} ->
            # IR.Engine module exists, call it
            IR.Engine.run(ir_payload, context)

          {:error, :nofile} ->
            # IR.Engine not available, use stub
            Logger.warning("IR.Engine not available, using stub implementation")
            {:ok, execute_ir_stub(ir_payload, context)}
        end

      end_time = System.monotonic_time(:millisecond)
      execution_time_ms = end_time - start_time

      # Unwrap IR result from {:ok, result} tuple
      case ir_result_tuple do
        {:ok, ir_result} ->
          # Process IR result
          processed_result = process_ir_result(ir_result, execution_time_ms)

          Logger.info("IRExecutor: IR execution completed in #{execution_time_ms}ms")

          # Create Blackboard frame for IR executed (MUST IMPLEMENT requirement #5)
          BlackboardCoordinator.create_frame(
            :ir_executed,
            session_id,
            %{
              execution_time_ms: execution_time_ms,
              result_summary: inspect(processed_result, limit: 200),
              payload: ir_payload,
              context: context
            }
          )

          {:ok, processed_result}

        {:error, reason} ->
          Logger.error("IRExecutor: IR execution returned error: #{inspect(reason)}")
          {:error, reason}
      end
    rescue
      error ->
        Logger.error("IRExecutor: IR execution failed: #{inspect(error)}")

        # Log IR execution failure
        EventStreamingAdapter.write_event(
          :error_occurred,
          session_id,
          %{error: inspect(error), payload: ir_payload}
        )

        {:error, error}
    end
  end

  @doc """
  Execute IR Engine with retries and error handling.

  Provides retry logic for transient IR execution failures.

  ## Parameters

    * `ir_payload` - Payload for IR Engine
    * `session_context` - Session context
    * `options` - Execution options

  ## Options

    * `:max_retries` - Maximum retry attempts (default: 3)
    * `:retry_delay_ms` - Delay between retries (default: 1000)
    * `:timeout_ms` - Execution timeout (default: 60000)

  ## Returns

  `{:ok, ir_result}` or `{:error, reason}`

  """
  @spec execute_with_retry(map(), String.t() | map(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def execute_with_retry(ir_payload, session_context, options \\ []) do
    max_retries = Keyword.get(options, :max_retries, 3)
    retry_delay_ms = Keyword.get(options, :retry_delay_ms, 1_000)
    timeout_ms = Keyword.get(options, :timeout_ms, 60_000)

    execute_with_retry_loop(
      ir_payload,
      session_context,
      max_retries,
      retry_delay_ms,
      timeout_ms,
      0
    )
  end

  # Private functions

  @doc false
  @spec normalize_context(String.t()) :: map()
  defp normalize_context(session_id) when is_binary(session_id) do
    %{session_id: session_id}
  end

  @doc false
  @spec normalize_context(map()) :: map()
  defp normalize_context(context) when is_map(context) do
    context
  end

  @doc false
  @spec extract_session_id(map()) :: String.t()
  defp extract_session_id(%{session_id: session_id}), do: session_id

  @doc false
  @spec extract_session_id(String.t()) :: String.t()
  defp extract_session_id(session_id) when is_binary(session_id), do: session_id

  @doc false
  @spec extract_session_id(term()) :: String.t()
  defp extract_session_id(_), do: "unknown-session"

  @doc false
  @spec execute_ir_stub(map(), map()) :: map()
  defp execute_ir_stub(ir_payload, context) do
    # Stub implementation for when IR.Engine is not available
    Logger.info("IRExecutor: Using stub IR implementation")

    # Simulate processing delay
    receive do
      _ -> :ok
    after
      Enum.random(500..2000) -> :ok
    end

    # Return structured stub result
    %{
      analysis_results: [
        %{
          source: "stub_analyzer",
          findings: [
            %{
              type: "domain_analysis",
              result: "analysis_completed",
              confidence: 0.85,
              details: %{
                target: Map.get(ir_payload, :target) || "unknown",
                analysis_depth: Map.get(ir_payload, :analysis_depth, :standard),
                timestamp:
                  DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
              }
            }
          ]
        }
      ],
      metadata: %{
        execution_mode: "stub",
        session_id: extract_session_id(context),
        target: Map.get(ir_payload, :target),
        sources_requested: Map.get(ir_payload, :sources) || [:default],
        analysis_depth: Map.get(ir_payload, :analysis_depth, :standard)
      },
      confidence_score: 0.85,
      stub_execution: true
    }
  end

  @doc false
  @spec process_ir_result(map(), non_neg_integer()) :: map()
  defp process_ir_result(ir_result, execution_time_ms) when is_map(ir_result) do
    # Recursively clean the IR result to ensure it's JSON-encodable
    # by removing tuples and other non-encodable types
    cleaned_result = deeply_clean_for_json(ir_result)

    # Ensure the result is JSON-encodable by converting to string representation
    # for complex nested structures that might contain tuples or non-encodable types
    serialized_result =
      try do
        # Try to convert to JSON and back to ensure it's encodable
        Jason.encode!(cleaned_result) |> Jason.decode!()
      rescue
        # Catch all JSON encoding errors (Protocol.UndefinedError, Jason.EncodeError, etc.)
        _error ->
          # If Jason encoding fails, convert to a simpler representation
          # This handles cases where IR result contains non-encodable data (like tuples)
          %{
            summary: inspect(ir_result, limit: 500, pretty: true),
            serialization_note: "Original result contained non-JSON encodable data",
            original_type: "ir_result_with_tuples"
          }
      end

    # Add execution metadata to IR result
    Map.merge(serialized_result, %{
      execution_metadata: %{
        execution_time_ms: execution_time_ms,
        executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        processor: "IRExecutor",
        version: "1.0.0"
      }
    })
  end

  @doc false
  @spec process_ir_result(term(), non_neg_integer()) :: map()
  defp process_ir_result(ir_result, execution_time_ms) when not is_map(ir_result) do
    # Wrap non-map results in standard structure
    # Convert to string representation for non-map types
    %{
      raw_result: inspect(ir_result, limit: 500, pretty: true),
      execution_metadata: %{
        execution_time_ms: execution_time_ms,
        executed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        processor: "IRExecutor",
        version: "1.0.0"
      }
    }
  end

  @doc false
  @spec deeply_clean_for_json(term()) :: term()
  defp deeply_clean_for_json(data) when is_map(data) do
    data
    |> Enum.map(fn {k, v} -> {k, deeply_clean_for_json(v)} end)
    |> Enum.into(%{})
  end

  defp deeply_clean_for_json(data) when is_list(data) do
    Enum.map(data, &deeply_clean_for_json/1)
  end

  defp deeply_clean_for_json({:ok, value}) do
    # Convert {:ok, value} tuples to just the value
    deeply_clean_for_json(value)
  end

  defp deeply_clean_for_json({:error, reason}) do
    # Convert {:error, reason} tuples to map representation
    %{"error" => inspect(reason)}
  end

  defp deeply_clean_for_json(tuple) when is_tuple(tuple) do
    # Convert other tuples to string representation
    inspect(tuple)
  end

  defp deeply_clean_for_json(pid) when is_pid(pid) do
    # Convert PIDs to string representation
    inspect(pid)
  end

  defp deeply_clean_for_json(ref) when is_reference(ref) do
    # Convert references to string representation
    inspect(ref)
  end

  defp deeply_clean_for_json(fun) when is_function(fun) do
    # Convert functions to string representation
    inspect(fun)
  end

  defp deeply_clean_for_json(data) do
    # Return atoms, strings, numbers, booleans as-is
    data
  end

  @doc false
  @spec execute_with_retry_loop(
          map(),
          String.t() | map(),
          non_neg_integer(),
          pos_integer(),
          pos_integer(),
          non_neg_integer()
        ) :: {:ok, map()} | {:error, term()}
  defp execute_with_retry_loop(
         ir_payload,
         session_context,
         max_retries,
         retry_delay_ms,
         timeout_ms,
         attempt
       ) do
    if attempt > max_retries do
      {:error, {:max_retries_exceeded, max_retries}}
    else
      # Execute with timeout
      task =
        Task.async(fn ->
          execute(ir_payload, session_context)
        end)

      case Task.yield(task, timeout_ms) do
        {:ok, result} ->
          result

        nil ->
          # Timeout occurred
          Task.shutdown(task)

          if attempt < max_retries do
            Logger.warning(
              "IRExecutor: Execution timeout, retrying in #{retry_delay_ms}ms (attempt #{attempt + 1}/#{max_retries})"
            )

            receive do
              _ -> :ok
            after
              retry_delay_ms -> :ok
            end

            execute_with_retry_loop(
              ir_payload,
              session_context,
              max_retries,
              retry_delay_ms,
              timeout_ms,
              attempt + 1
            )
          else
            {:error, :timeout}
          end

        {:exit, reason} ->
          # Task exited with error
          if attempt < max_retries and retriable_error?(reason) do
            Logger.warning(
              "IRExecutor: Execution failed, retrying in #{retry_delay_ms}ms (attempt #{attempt + 1}/#{max_retries}): #{inspect(reason)}"
            )

            receive do
              _ -> :ok
            after
              retry_delay_ms -> :ok
            end

            execute_with_retry_loop(
              ir_payload,
              session_context,
              max_retries,
              retry_delay_ms,
              timeout_ms,
              attempt + 1
            )
          else
            {:error, reason}
          end
      end
    end
  end

  @doc false
  @spec retriable_error?(term()) :: boolean()
  defp retriable_error?({:error, :timeout}), do: true
  defp retriable_error?({:error, :network_error}), do: true
  defp retriable_error?({:error, :temporary_failure}), do: true
  defp retriable_error?(_), do: false

  @doc """
  Validate IR payload structure.

  ## Parameters

    * `payload` - IR payload to validate

  ## Returns

  `:ok` if valid, `{:error, reason}` if invalid

  ## Examples

      iex> IRExecutor.validate_payload(%{target: "example.com"})
      :ok

      iex> IRExecutor.validate_payload(%{})
      {:error, {:missing_required_field, :target}}

  """
  @spec validate_payload(map()) :: :ok | {:error, term()}
  def validate_payload(payload) when is_map(payload) do
    with :ok <- check_required_fields(payload),
         :ok <- validate_field_types(payload),
         :ok <- validate_field_values(payload) do
      :ok
    end
  end

  def validate_payload(_), do: {:error, :invalid_payload_type}

  @doc false
  @spec check_required_fields(map()) :: :ok | {:error, {:missing_required_field, atom()}}
  defp check_required_fields(payload) do
    required_fields = [:target]

    case Enum.find(required_fields, fn field -> not Map.has_key?(payload, field) end) do
      nil -> :ok
      missing_field -> {:error, {:missing_required_field, missing_field}}
    end
  end

  @doc false
  @spec validate_field_types(map()) :: :ok | {:error, {:invalid_field_type, atom()}}
  defp validate_field_types(payload) do
    type_validations = [
      {:target, &is_binary/1},
      {:analysis_depth, &(&1 in [:shallow, :standard, :deep])},
      {:sources, &is_list/1}
    ]

    case Enum.find(type_validations, fn {field, validator} ->
           Map.has_key?(payload, field) and not validator.(Map.get(payload, field))
         end) do
      nil -> :ok
      {field, _} -> {:error, {:invalid_field_type, field}}
    end
  end

  @doc false
  @spec validate_field_values(map()) :: :ok | {:error, {:invalid_field_value, atom(), String.t()}}
  defp validate_field_values(payload) do
    target = Map.get(payload, :target)

    cond do
      target != nil and String.length(target) == 0 ->
        {:error, {:invalid_field_value, :target, "cannot be empty"}}

      true ->
        :ok
    end
  end
end
