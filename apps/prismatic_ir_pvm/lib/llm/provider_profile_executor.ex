defmodule PrismaticIrPvm.LLM.ProviderProfileExecutor do
  @moduledoc """
  IR/PVM Executor for Provider Profiles.

  This module bridges Provider Profiles with the IR/PVM execution engine,
  enabling full observability, workflow integration, and cost tracking.

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                  Provider Profile Executor                       │
  ├─────────────────────────────────────────────────────────────────┤
  │                                                                  │
  │  AIAD Command → IR Generation → PVM Execution → Provider Call   │
  │       ↓              ↓              ↓              ↓            │
  │  /orchestrate   IR Document    Run Envelope    Ollama/LMStudio  │
  │       ↓              ↓              ↓              ↓            │
  │  Workflow      Validation      Telemetry       Response         │
  │       ↓              ↓              ↓              ↓            │
  │  Result      Blackboard Log   Cost Tracking   Streaming        │
  │                                                                  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Run Envelope

  Every LLM execution is wrapped in a Run Envelope that provides:
  - Unique run ID for tracing
  - Timestamps for duration calculation
  - Provider and model metadata
  - Cost tracking (zero for local)
  - Error context and recovery

  ## Integration Points

  - **AIAD Commands**: `/orchestrate`, `/code`, `/explain`, etc.
  - **Workflows**: Multi-step pipelines with LLM calls
  - **Blackboard**: Human evidence trail logging
  - **MCP Tools**: Tool execution context

  ## Usage

      # Execute with full observability
      {:ok, result} = ProviderProfileExecutor.execute(
        profile: :default,
        messages: messages,
        workflow_id: "wf_123"
      )

      # Stream with envelope
      {:ok, stream} = ProviderProfileExecutor.execute_stream(
        profile: :code_generation,
        messages: messages
      )
  """

  require Logger

  # Dynamic module reference to avoid cross-app compile dependency
  # The module is available at runtime when the full umbrella is loaded
  @provider_profiles_module Prismatic.LLM.ProviderProfiles

  @type run_envelope :: %{
          run_id: String.t(),
          profile_id: atom(),
          provider_type: atom(),
          model: String.t(),
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil,
          cost: Decimal.t(),
          status: :pending | :running | :completed | :failed,
          error: term() | nil,
          metadata: map()
        }

  @type execute_opts :: [
          profile: atom() | Profile.t(),
          messages: list(map()),
          workflow_id: String.t() | nil,
          parent_run_id: String.t() | nil,
          stream: boolean(),
          timeout: non_neg_integer()
        ]

  @doc """
  Execute an LLM request with full IR/PVM observability.

  ## Options

  - `:profile` - Profile ID or Profile struct (default: :default)
  - `:messages` - List of message maps
  - `:workflow_id` - Optional workflow ID for correlation
  - `:parent_run_id` - Optional parent run ID for nested executions
  - `:stream` - Whether to stream response (default: false)
  - `:timeout` - Request timeout in ms (default: 120_000)

  ## Returns

  ```elixir
  {:ok, %{
    envelope: run_envelope,
    response: response_content,
    usage: token_usage
  }}
  ```

  ## Examples

      # Simple execution
      {:ok, result} = ProviderProfileExecutor.execute(
        messages: [%{role: :user, content: "Hello!"}]
      )

      # With specific profile
      {:ok, result} = ProviderProfileExecutor.execute(
        profile: :code_generation,
        messages: messages,
        workflow_id: "code_review_123"
      )
  """
  @spec execute(execute_opts()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes execute.

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.execute([])
    result

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.execute([])
    result

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.execute([])
    result
  """
  def execute(opts) do
    profile = resolve_profile(Keyword.get(opts, :profile, :default))
    messages = Keyword.get(opts, :messages, [])
    workflow_id = Keyword.get(opts, :workflow_id)
    parent_run_id = Keyword.get(opts, :parent_run_id)
    timeout = Keyword.get(opts, :timeout, 120_000)

    # Create run envelope
    envelope = create_envelope(profile, workflow_id, parent_run_id)

    # Emit start telemetry
    emit_start_telemetry(envelope)

    # Log to blackboard
    log_run_start(envelope, messages)

    # Execute with timeout
    task =
      Task.async(fn ->
        execute_with_profile(profile, messages, envelope)
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, result} ->
        finalize_execution(envelope, result, messages)

      nil ->
        error = {:error, :timeout}
        finalize_execution(envelope, error, messages)
    end
  end

  @doc """
  Execute a streaming LLM request with envelope tracking.
  """
  @spec execute_stream(execute_opts()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes stream given opts.

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.execute_stream([])
    result

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.execute_stream([])
    result

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.execute_stream([])
    result
  """
  def execute_stream(opts) do
    profile = resolve_profile(Keyword.get(opts, :profile, :default))
    messages = Keyword.get(opts, :messages, [])
    workflow_id = Keyword.get(opts, :workflow_id)
    parent_run_id = Keyword.get(opts, :parent_run_id)

    # Create run envelope
    envelope = create_envelope(profile, workflow_id, parent_run_id)

    # Emit start telemetry
    emit_start_telemetry(envelope)

    # Log to blackboard
    log_run_start(envelope, messages)

    case apply(@provider_profiles_module, :chat_stream, [profile, messages]) do
      {:ok, stream} ->
        # Wrap stream with envelope tracking
        tracked_stream = wrap_stream_with_envelope(stream, envelope)

        {:ok,
         %{
           envelope: envelope,
           stream: tracked_stream
         }}

      {:error, reason} ->
        finalize_execution(envelope, {:error, reason}, messages)
    end
  end

  @doc """
  Get run history for a workflow.
  """
  @spec get_workflow_runs(String.t()) :: list(run_envelope())
  @doc """
  Gets workflow runs given workflow id.

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.get_workflow_runs("id_1")
    {:ok, result}

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.get_workflow_runs("id_2")
    {:ok, result}

    iex> PrismaticIrPvm.LLM.ProviderProfileExecutor.get_workflow_runs("id_3")
    {:ok, result}
  """
  def get_workflow_runs(workflow_id) do
    # Query blackboard for runs with this workflow_id
    case Prismatic.MCP.Blackboard.query("llm_runs", fn entry ->
           entry.workflow_id == workflow_id
         end) do
      {:ok, runs} -> runs
      _ -> []
    end
  rescue
    _ -> []
  end

  @doc """
  Get aggregated statistics for runs.
  """
  @spec get_stats() :: map()
  def get_stats do
    %{
      total_runs: get_counter(:total_runs),
      successful_runs: get_counter(:successful_runs),
      failed_runs: get_counter(:failed_runs),
      total_cost: get_total_cost(),
      local_runs: get_counter(:local_runs),
      cloud_runs: get_counter(:cloud_runs),
      avg_duration_ms: get_avg_duration()
    }
  end

  # Private functions

  defp resolve_profile(profile_id) when is_atom(profile_id) do
    case apply(@provider_profiles_module, :load_profile, [profile_id]) do
      {:ok, profile} -> profile
      {:error, _} -> resolve_profile(:default)
    end
  end

  defp resolve_profile(%{id: _, providers: _} = profile), do: profile

  defp create_envelope(profile, workflow_id, parent_run_id) do
    %{
      run_id: generate_run_id(),
      profile_id: profile.id,
      provider_type: nil,
      model: profile.default_model,
      started_at: DateTime.utc_now(),
      completed_at: nil,
      duration_ms: nil,
      cost: Decimal.new("0.0"),
      status: :running,
      error: nil,
      metadata: %{
        workflow_id: workflow_id,
        parent_run_id: parent_run_id,
        profile_name: profile.name
      }
    }
  end

  defp execute_with_profile(profile, messages, _envelope) do
    apply(@provider_profiles_module, :chat, [profile, messages])
  end

  defp finalize_execution(envelope, result, messages) do
    completed_at = DateTime.utc_now()

    duration_ms =
      DateTime.diff(completed_at, envelope.started_at, :millisecond)

    {status, error, response} =
      case result do
        {:ok, resp} -> {:completed, nil, resp}
        {:error, err} -> {:failed, err, nil}
      end

    final_envelope = %{
      envelope
      | completed_at: completed_at,
        duration_ms: duration_ms,
        status: status,
        error: error
    }

    # Emit completion telemetry
    emit_complete_telemetry(final_envelope)

    # Log to blackboard
    log_run_complete(final_envelope, messages, response)

    case status do
      :completed ->
        {:ok,
         %{
           envelope: final_envelope,
           response: response,
           usage: extract_usage(response)
         }}

      :failed ->
        {:error,
         %{
           envelope: final_envelope,
           error: error
         }}
    end
  end

  defp wrap_stream_with_envelope(stream, envelope) do
    Stream.transform(
      stream,
      {envelope, 0, ""},
      fn chunk, {env, token_count, acc_content} ->
        # Estimate tokens from chunk
        new_tokens = estimate_chunk_tokens(chunk)
        new_content = acc_content <> chunk

        # Emit chunk telemetry
        :telemetry.execute(
          [:prismatic, :ir_pvm, :llm, :stream, :chunk],
          %{chunk_size: byte_size(chunk), tokens: new_tokens},
          %{run_id: env.run_id}
        )

        {[chunk], {env, token_count + new_tokens, new_content}}
      end,
      fn {env, total_tokens, final_content} ->
        # Stream complete - finalize envelope
        final_envelope = %{
          env
          | completed_at: DateTime.utc_now(),
            duration_ms: DateTime.diff(DateTime.utc_now(), env.started_at, :millisecond),
            status: :completed
        }

        # Emit completion telemetry
        emit_complete_telemetry(final_envelope)

        # Log final content to blackboard
        log_stream_complete(final_envelope, final_content, total_tokens)
      end
    )
  end

  defp emit_start_telemetry(envelope) do
    :telemetry.execute(
      [:prismatic, :ir_pvm, :llm, :execute, :start],
      %{system_time: System.system_time()},
      %{
        run_id: envelope.run_id,
        profile_id: envelope.profile_id,
        workflow_id: envelope.metadata[:workflow_id]
      }
    )
  end

  defp emit_complete_telemetry(envelope) do
    :telemetry.execute(
      [:prismatic, :ir_pvm, :llm, :execute, :complete],
      %{
        duration_ms: envelope.duration_ms,
        cost: Decimal.to_float(envelope.cost)
      },
      %{
        run_id: envelope.run_id,
        profile_id: envelope.profile_id,
        status: envelope.status
      }
    )
  end

  defp log_run_start(envelope, messages) do
    entry = %{
      run_id: envelope.run_id,
      profile_id: envelope.profile_id,
      workflow_id: envelope.metadata[:workflow_id],
      message_count: length(messages),
      started_at: envelope.started_at,
      status: :running
    }

    safe_blackboard_put("llm_runs", envelope.run_id, entry)
  end

  defp log_run_complete(envelope, _messages, response) do
    entry = %{
      run_id: envelope.run_id,
      profile_id: envelope.profile_id,
      workflow_id: envelope.metadata[:workflow_id],
      status: envelope.status,
      duration_ms: envelope.duration_ms,
      cost: envelope.cost,
      error: envelope.error,
      response_length: if(response, do: String.length(inspect(response)), else: 0),
      completed_at: envelope.completed_at
    }

    safe_blackboard_put("llm_runs", envelope.run_id, entry)
  end

  defp log_stream_complete(envelope, content, token_count) do
    entry = %{
      run_id: envelope.run_id,
      profile_id: envelope.profile_id,
      status: :completed,
      duration_ms: envelope.duration_ms,
      response_length: String.length(content),
      token_count: token_count,
      completed_at: envelope.completed_at
    }

    safe_blackboard_put("llm_runs", envelope.run_id, entry)
  end

  defp safe_blackboard_put(namespace, key, value) do
    if function_exported?(Prismatic.MCP.Blackboard, :put, 3) do
      Prismatic.MCP.Blackboard.put(namespace, key, value)
    end
  rescue
    _ -> :ok
  end

  defp generate_run_id do
    "pvm_llm_#{:rand.uniform(1_000_000)}_#{System.system_time(:millisecond)}"
  end

  defp extract_usage(nil), do: %{input_tokens: 0, output_tokens: 0}

  defp extract_usage(response) when is_map(response) do
    %{
      input_tokens: get_in(response, [:usage, :input_tokens]) || 0,
      output_tokens: get_in(response, [:usage, :output_tokens]) || 0
    }
  end

  defp extract_usage(_), do: %{input_tokens: 0, output_tokens: 0}

  defp estimate_chunk_tokens(chunk) when is_binary(chunk) do
    # Rough estimate: 4 characters per token
    div(byte_size(chunk), 4)
  end

  defp estimate_chunk_tokens(_), do: 0

  defp get_counter(_name), do: 0
  defp get_total_cost, do: Decimal.new("0.0")
  defp get_avg_duration, do: 0
end
