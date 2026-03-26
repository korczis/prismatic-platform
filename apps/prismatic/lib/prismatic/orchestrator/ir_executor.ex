# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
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
    # Enhanced fallback implementation for when IR.Engine is not available
    Logger.warning("IR.Engine not available, using enhanced fallback implementation")

    start_time = System.monotonic_time(:millisecond)

    # Extract meaningful data from ir_payload for simulation
    findings = generate_simulated_findings(ir_payload, context)
    confidence = calculate_simulated_confidence(ir_payload, findings)

    # Simulate lightweight processing delay based on payload complexity
    complexity_factor = calculate_payload_complexity(ir_payload)
    simulated_delay = min(complexity_factor * 10, 50)

    receive do
      _ -> :ok
    after
      simulated_delay -> :ok
    end

    end_time = System.monotonic_time(:millisecond)
    processing_time = end_time - start_time

    # Return structured fallback result with comprehensive metadata
    %{
      analysis_results: findings,
      metadata: %{
        execution_mode: "fallback",
        engine: "fallback_ir",
        session_id: extract_session_id(context),
        target: Map.get(ir_payload, :target),
        sources_requested: Map.get(ir_payload, :sources) || [:default],
        analysis_depth: Map.get(ir_payload, :analysis_depth, :standard),
        processing_time_ms: processing_time,
        payload_size: map_size(ir_payload),
        context_keys: Map.keys(context),
        fallback_reason: "ir_engine_unavailable",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      },
      confidence_score: confidence,
      stub_execution: true
    }
  end

  @doc false
  @spec generate_simulated_findings(map(), map()) :: [map()]
  defp generate_simulated_findings(ir_payload, context) do
    target = Map.get(ir_payload, :target, "unknown")
    sources = Map.get(ir_payload, :sources, [:default])
    analysis_depth = Map.get(ir_payload, :analysis_depth, :standard)
    session_id = extract_session_id(context)

    # Generate base finding from target analysis
    base_finding = %{
      source: "fallback_analyzer",
      findings: [
        %{
          type: determine_analysis_type(target),
          result: "analysis_simulated",
          confidence: calculate_target_confidence(target),
          details: %{
            target: target,
            target_type: classify_target_type(target),
            analysis_depth: analysis_depth,
            session_id: session_id,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
            simulation_note: "Generated by fallback IR engine"
          }
        }
      ]
    }

    # Generate additional findings based on requested sources
    source_findings =
      sources
      |> List.wrap()
      |> Enum.map(fn source ->
        %{
          source: "fallback_#{source}",
          findings: [
            %{
              type: "source_analysis",
              result: "source_simulated",
              confidence: 0.7 + :rand.uniform() * 0.2,
              details: %{
                source_type: source,
                target: target,
                data_available: simulate_source_availability(source),
                timestamp:
                  DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
              }
            }
          ]
        }
      end)

    [base_finding | source_findings]
  end

  @doc false
  @spec calculate_simulated_confidence(map(), [map()]) :: float()
  defp calculate_simulated_confidence(ir_payload, findings) do
    # Calculate confidence based on payload completeness and findings quality
    payload_completeness = calculate_payload_completeness(ir_payload)
    findings_quality = calculate_findings_quality(findings)

    # Weighted combination
    base_confidence = payload_completeness * 0.4 + findings_quality * 0.4

    # Adjust for analysis depth
    depth_modifier =
      case Map.get(ir_payload, :analysis_depth, :standard) do
        :shallow -> -0.1
        :standard -> 0.0
        :deep -> 0.1
        _ -> 0.0
      end

    # Ensure confidence is within valid range [0.0, 1.0]
    min(max(base_confidence + depth_modifier + 0.2, 0.0), 1.0)
    |> Float.round(2)
  end

  @doc false
  @spec calculate_payload_complexity(map()) :: non_neg_integer()
  defp calculate_payload_complexity(ir_payload) do
    # Calculate complexity based on payload structure
    base_complexity = map_size(ir_payload)

    sources_complexity =
      ir_payload
      |> Map.get(:sources, [])
      |> List.wrap()
      |> length()

    # Additional complexity for nested structures
    nested_complexity =
      ir_payload
      |> Map.values()
      |> Enum.count(&is_map/1)

    base_complexity + sources_complexity * 2 + nested_complexity
  end

  @doc false
  @spec calculate_payload_completeness(map()) :: float()
  defp calculate_payload_completeness(ir_payload) do
    required_fields = [:target]
    optional_fields = [:sources, :analysis_depth, :metadata, :priority]

    required_present =
      required_fields
      |> Enum.count(&Map.has_key?(ir_payload, &1))

    optional_present =
      optional_fields
      |> Enum.count(&Map.has_key?(ir_payload, &1))

    required_score = required_present / max(length(required_fields), 1)
    optional_score = optional_present / max(length(optional_fields), 1)

    required_score * 0.6 + optional_score * 0.4
  end

  @doc false
  @spec calculate_findings_quality([map()]) :: float()
  defp calculate_findings_quality(findings) when is_list(findings) do
    if Enum.empty?(findings) do
      0.0
    else
      findings
      |> Enum.map(fn finding ->
        finding
        |> Map.get(:findings, [])
        |> Enum.map(&Map.get(&1, :confidence, 0.5))
        |> case do
          [] -> 0.5
          confidences -> Enum.sum(confidences) / Enum.count(confidences)
        end
      end)
      |> Enum.sum()
      |> Kernel./(Enum.count(findings))
    end
  end

  defp calculate_findings_quality(_), do: 0.5

  @doc false
  @spec determine_analysis_type(String.t() | nil) :: String.t()
  defp determine_analysis_type(nil), do: "unknown_analysis"

  defp determine_analysis_type(target) when is_binary(target) do
    cond do
      String.contains?(target, "@") -> "email_analysis"
      String.contains?(target, ".") and not String.contains?(target, " ") -> "domain_analysis"
      String.match?(target, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) -> "ip_analysis"
      String.match?(target, ~r/^\d+$/) -> "identifier_analysis"
      true -> "entity_analysis"
    end
  end

  defp determine_analysis_type(_), do: "unknown_analysis"

  @doc false
  @spec classify_target_type(String.t() | nil) :: String.t()
  defp classify_target_type(nil), do: "unknown"

  defp classify_target_type(target) when is_binary(target) do
    cond do
      String.contains?(target, "@") -> "email"
      String.match?(target, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) -> "ip_address"
      String.match?(target, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]*\.[a-zA-Z]{2,}$/) -> "domain"
      String.match?(target, ~r/^https?:\/\//) -> "url"
      String.match?(target, ~r/^\d{8}$/) -> "czech_ico"
      String.match?(target, ~r/^\+?\d{9,15}$/) -> "phone"
      true -> "entity"
    end
  end

  defp classify_target_type(_), do: "unknown"

  @doc false
  @spec calculate_target_confidence(String.t() | nil) :: float()
  defp calculate_target_confidence(nil), do: 0.5

  defp calculate_target_confidence(target) when is_binary(target) do
    # Higher confidence for well-formed targets
    cond do
      String.length(target) < 3 -> 0.3
      String.contains?(target, "@") and String.contains?(target, ".") -> 0.85
      String.match?(target, ~r/^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$/) -> 0.9
      String.match?(target, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]*\.[a-zA-Z]{2,}$/) -> 0.85
      true -> 0.7
    end
  end

  defp calculate_target_confidence(_), do: 0.5

  @doc false
  @spec simulate_source_availability(atom() | String.t()) :: boolean()
  # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_source_availability(source) do
    # Simulate source availability based on source type
    # In fallback mode, we simulate that most sources are available
    case source do
      :threat_intel -> true
      :reputation -> true
      :whois -> true
      :dns -> true
      :breach_data -> :rand.uniform() > 0.3
      :social_media -> :rand.uniform() > 0.2
      _ -> :rand.uniform() > 0.1
    end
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
      target != nil and target == "" ->
        {:error, {:invalid_field_value, :target, "cannot be empty"}}

      true ->
        :ok
    end
  end
end
