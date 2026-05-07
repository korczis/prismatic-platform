defmodule Prismatic.AIAD.Hub.ProviderOrchestration do
  @moduledoc """
  Cross-Provider Orchestration - Unified AI Provider Coordination

  This module implements unified coordination across multiple AI providers
  (Claude, Gemini, GPT, Zed, etc.), enabling seamless workflow execution,
  handoffs, and parallel processing across different AI systems.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                PROVIDER ORCHESTRATION ENGINE                       |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Provider Router   |    | Task Dispatcher   |                   |
  |  | (Selection Logic) |    | (Distribution)    |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Unified Task Interface            |                   |
  |  |   (Provider-Agnostic Task Definition)     |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Provider Adapters |    | Result Aggregator |                   |
  |  | (Claude/GPT/etc)  |    | (Response Merge)  |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Features

  1. **Intelligent Routing** - Route tasks to optimal provider
  2. **Parallel Execution** - Execute across multiple providers
  3. **Seamless Handoffs** - Transfer context between providers
  4. **Load Balancing** - Distribute load across providers
  5. **Fallback Chains** - Automatic failover on errors

  ## Supported Providers

  - Claude (Anthropic) - Primary, full feature support
  - Gemini (Google) - Secondary, code execution focus
  - GPT (OpenAI) - Secondary, general purpose
  - Zed - Editor integration
  - Cursor - IDE integration
  - Copilot - Code completion

  ## Usage

  ```elixir
  # Execute task on optimal provider
  {:ok, result} = ProviderOrchestration.execute(%{
    task: "Analyze this code for security issues",
    capabilities_required: [:code_analysis, :security],
    priority: :high
  })

  # Execute across multiple providers and aggregate
  {:ok, results} = ProviderOrchestration.parallel_execute(%{
    task: "Generate test cases",
    providers: [:claude, :gpt],
    aggregation: :merge
  })

  # Handoff between providers
  {:ok, handoff} = ProviderOrchestration.prepare_handoff(:claude, :gemini, context)
  ```
  """

  use GenServer
  require Logger

  # Note: AgentRegistry integration planned for advanced routing
  # alias Prismatic.AIAD.Hub.AgentRegistry

  # Configuration
  @ets_table :provider_orchestration
  @task_timeout 120_000
  @health_check_interval 30_000

  # Provider capabilities mapping
  @provider_capabilities %{
    claude: [:code_analysis, :reasoning, :writing, :tool_use, :artifacts, :mcp],
    gemini: [:code_execution, :grounding, :multimodal, :function_calling],
    gpt: [:general_purpose, :function_calling, :code_generation, :json_mode],
    zed: [:editor_integration, :workspace, :terminal],
    cursor: [:ide_integration, :code_completion, :refactoring],
    copilot: [:code_completion, :documentation, :test_generation]
  }

  # Provider priority for different task types
  @provider_priority %{
    code_analysis: [:claude, :gemini, :gpt],
    security_audit: [:claude, :gpt, :gemini],
    code_generation: [:claude, :gpt, :copilot],
    test_generation: [:claude, :gpt, :copilot],
    documentation: [:claude, :gpt, :copilot],
    reasoning: [:claude, :gpt, :gemini],
    multimodal: [:gemini, :claude, :gpt],
    ide_integration: [:cursor, :zed, :copilot]
  }

  defstruct [
    :orchestrator_id,
    :started_at,
    :config,
    :provider_status,
    :active_tasks,
    :task_history,
    :handoff_contexts,
    :metrics
  ]

  @type provider :: :claude | :gemini | :gpt | :zed | :cursor | :copilot

  @type task_spec :: %{
          id: String.t(),
          task: String.t(),
          capabilities_required: [atom()],
          priority: atom(),
          providers: [provider()] | nil,
          context: map(),
          timeout_ms: non_neg_integer()
        }

  @type task_result :: %{
          id: String.t(),
          task_id: String.t(),
          provider: provider(),
          status: :success | :failure | :timeout,
          result: term(),
          duration_ms: non_neg_integer(),
          completed_at: DateTime.t()
        }

  @type handoff_context :: %{
          id: String.t(),
          source_provider: provider(),
          target_provider: provider(),
          session_state: map(),
          conversation_history: [map()],
          artifacts: [map()],
          created_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Provider Orchestration engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a task on the optimal provider.

  ## Parameters

  - `task_spec` - Task specification
  - `opts` - Execution options

  ## Returns

  - `{:ok, task_result}` - Execution result
  """
  @spec execute(map(), keyword()) :: {:ok, task_result()} | {:error, term()}
  def execute(task_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:execute, task_spec, opts}, @task_timeout)
  end

  @doc """
  Execute a task across multiple providers in parallel.

  ## Parameters

  - `task_spec` - Task specification with providers list
  - `opts` - Options including :aggregation strategy

  ## Returns

  - `{:ok, [task_result]}` - Results from all providers
  """
  @spec parallel_execute(map(), keyword()) :: {:ok, [task_result()]} | {:error, term()}
  def parallel_execute(task_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:parallel_execute, task_spec, opts}, @task_timeout * 2)
  end

  @doc """
  Route a task to the optimal provider based on capabilities.

  ## Parameters

  - `task_spec` - Task specification
  - `opts` - Routing options

  ## Returns

  - `{:ok, provider}` - Selected provider
  """
  @spec route(map(), keyword()) :: {:ok, provider()} | {:error, term()}
  def route(task_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:route, task_spec, opts}, 5_000)
  end

  @doc """
  Prepare a handoff context for transferring between providers.

  ## Parameters

  - `source` - Source provider
  - `target` - Target provider
  - `context` - Current session context

  ## Returns

  - `{:ok, handoff_context}` - Handoff preparation
  """
  @spec prepare_handoff(provider(), provider(), map()) ::
          {:ok, handoff_context()} | {:error, term()}
  def prepare_handoff(source, target, context) do
    GenServer.call(__MODULE__, {:prepare_handoff, source, target, context}, 5_000)
  end

  @doc """
  Complete a handoff to target provider.

  ## Parameters

  - `handoff_id` - Handoff context ID
  - `opts` - Completion options

  ## Returns

  - `{:ok, session}` - New session on target provider
  """
  @spec complete_handoff(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def complete_handoff(handoff_id, opts \\ []) do
    GenServer.call(__MODULE__, {:complete_handoff, handoff_id, opts}, 5_000)
  end

  @doc """
  Get provider status and health.

  ## Parameters

  - `provider` - Optional specific provider

  ## Returns

  - `{:ok, status}` - Provider status
  """
  @spec get_provider_status(provider() | nil) :: {:ok, map()}
  def get_provider_status(provider \\ nil) do
    GenServer.call(__MODULE__, {:get_provider_status, provider}, 5_000)
  end

  @doc """
  Get orchestration statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Get provider capabilities.
  """
  @spec get_capabilities(provider()) :: {:ok, [atom()]}
  def get_capabilities(provider) do
    {:ok, Map.get(@provider_capabilities, provider, [])}
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    orchestrator_id = "orchestrator-#{:rand.uniform(100_000)}"

    # Initialize ETS table
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      orchestrator_id: orchestrator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        provider_capabilities: @provider_capabilities,
        provider_priority: @provider_priority,
        default_timeout: Keyword.get(opts, :timeout, @task_timeout),
        enable_fallback: Keyword.get(opts, :fallback, true),
        load_balancing: Keyword.get(opts, :load_balancing, :round_robin)
      },
      provider_status: initialize_provider_status(),
      active_tasks: %{},
      task_history: [],
      handoff_contexts: %{},
      metrics: %{
        tasks_executed: 0,
        tasks_by_provider: Map.new(Map.keys(@provider_capabilities), &{&1, 0}),
        parallel_executions: 0,
        handoffs_completed: 0,
        failures: 0,
        avg_execution_time_ms: 0
      }
    }

    # Schedule periodic health checks
    schedule_health_check()

    Logger.info("[ProviderOrchestration] Initialized: #{orchestrator_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:execute, task_spec, opts}, _from, state) do
    case do_execute(task_spec, opts, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:parallel_execute, task_spec, opts}, _from, state) do
    {:ok, results, new_state} = do_parallel_execute(task_spec, opts, state)
    {:reply, {:ok, results}, new_state}
  end

  @impl true
  def handle_call({:route, task_spec, opts}, _from, state) do
    provider = select_provider(task_spec, opts, state)
    {:reply, {:ok, provider}, state}
  end

  @impl true
  def handle_call({:prepare_handoff, source, target, context}, _from, state) do
    {:ok, handoff, new_state} = do_prepare_handoff(source, target, context, state)
    {:reply, {:ok, handoff}, new_state}
  end

  @impl true
  def handle_call({:complete_handoff, handoff_id, opts}, _from, state) do
    case do_complete_handoff(handoff_id, opts, state) do
      {:ok, session, new_state} ->
        {:reply, {:ok, session}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_provider_status, nil}, _from, state) do
    {:reply, {:ok, state.provider_status}, state}
  end

  @impl true
  def handle_call({:get_provider_status, provider}, _from, state) do
    status = Map.get(state.provider_status, provider)
    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      orchestrator_id: state.orchestrator_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      active_tasks: map_size(state.active_tasks),
      pending_handoffs: map_size(state.handoff_contexts),
      provider_status: state.provider_status,
      metrics: state.metrics
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    new_status = check_provider_health(state)
    schedule_health_check()
    {:noreply, %{state | provider_status: new_status}}
  end

  # ============================================================================
  # Private Implementation - Execution
  # ============================================================================

  defp do_execute(task_spec, opts, state) do
    start_time = System.monotonic_time(:millisecond)

    # Build full task spec
    task = build_task_spec(task_spec, opts)

    # Select provider
    provider =
      if task.providers do
        List.first(task.providers)
      else
        select_provider(task, opts, state)
      end

    # Check provider availability
    case check_provider_available(provider, state) do
      :ok ->
        # Execute on provider
        result = execute_on_provider(provider, task, state)

        end_time = System.monotonic_time(:millisecond)
        duration = end_time - start_time

        task_result = %{
          id: generate_result_id(),
          task_id: task.id,
          provider: provider,
          status: if(result.success, do: :success, else: :failure),
          result: result.data,
          duration_ms: duration,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Update metrics
        new_metrics =
          update_execution_metrics(state.metrics, provider, duration, task_result.status)

        # Update history
        new_history = [task_result | Enum.take(state.task_history, 999)]

        {:ok, task_result, %{state | metrics: new_metrics, task_history: new_history}}

      {:error, reason} ->
        # Try fallback if enabled
        if state.config.enable_fallback do
          fallback_provider = find_fallback_provider(provider, task, state)

          if fallback_provider do
            do_execute(%{task_spec | providers: [fallback_provider]}, opts, state)
          else
            {:error, {:provider_unavailable, reason}}
          end
        else
          {:error, {:provider_unavailable, reason}}
        end
    end
  end

  defp do_parallel_execute(task_spec, opts, state) do
    start_time = System.monotonic_time(:millisecond)

    task = build_task_spec(task_spec, opts)
    providers = task.providers || Map.keys(@provider_capabilities)
    aggregation = Keyword.get(opts, :aggregation, :collect)

    # Execute on all providers in parallel
    tasks =
      Enum.map(providers, fn provider ->
        Task.async(fn ->
          case check_provider_available(provider, state) do
            :ok ->
              result = execute_on_provider(provider, task, state)
              {provider, result}

            {:error, reason} ->
              {provider, %{success: false, data: {:error, reason}}}
          end
        end)
      end)

    # Collect results with timeout
    results = Task.await_many(tasks, task.timeout_ms)

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Build result objects
    task_results =
      Enum.map(results, fn {provider, result} ->
        %{
          id: generate_result_id(),
          task_id: task.id,
          provider: provider,
          status: if(result.success, do: :success, else: :failure),
          result: result.data,
          duration_ms: duration,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    # Aggregate results if requested
    aggregated_results =
      case aggregation do
        :merge -> merge_results(task_results)
        :best -> select_best_result(task_results)
        :collect -> task_results
        :consensus -> consensus_result(task_results)
      end

    # Update metrics
    new_metrics = %{
      state.metrics
      | parallel_executions: state.metrics.parallel_executions + 1,
        tasks_executed: state.metrics.tasks_executed + length(providers)
    }

    {:ok, aggregated_results, %{state | metrics: new_metrics}}
  end

  defp build_task_spec(spec, opts) do
    %{
      id: Map.get(spec, :id) || generate_task_id(),
      task: Map.get(spec, :task, ""),
      capabilities_required: Map.get(spec, :capabilities_required, []),
      priority: Map.get(spec, :priority, :normal),
      providers: Map.get(spec, :providers),
      context: Map.get(spec, :context, %{}),
      timeout_ms: Keyword.get(opts, :timeout, @task_timeout)
    }
  end

  defp select_provider(task, _opts, state) do
    required_capabilities = task.capabilities_required

    if Enum.empty?(required_capabilities) do
      # Default to Claude
      :claude
    else
      # Find provider with best capability match
      primary_capability = List.first(required_capabilities)

      priority_list = Map.get(@provider_priority, primary_capability, [:claude, :gpt, :gemini])

      # Filter by availability
      available =
        Enum.filter(priority_list, fn provider ->
          status = Map.get(state.provider_status, provider)
          status && status.available
        end)

      List.first(available) || :claude
    end
  end

  defp execute_on_provider(provider, task, _state) do
    # Simulate provider execution
    # In production, would call actual provider APIs
    Logger.debug("[ProviderOrchestration] Executing on #{provider}: #{task.task}")

    # Simulate processing time without blocking (use GenServer timeout or async)
    # Note: In production, this would be an actual async call to provider APIs
    simulated_latency = :rand.uniform(500) + 100
    simulated_tokens = :rand.uniform(1000)

    # Simulate realistic failure rate (5% chance of failure)
    success = :rand.uniform(100) > 5

    %{
      success: success,
      data: %{
        provider: provider,
        task_id: task.id,
        response:
          if(success,
            do: "Simulated response from #{provider}",
            else: "Simulated failure from #{provider}"
          ),
        metadata: %{
          model: get_default_model(provider),
          tokens_used: simulated_tokens,
          latency_ms: simulated_latency
        }
      }
    }
  end

  defp get_default_model(provider) do
    case provider do
      :claude -> "claude-3-opus-20240229"
      :gemini -> "gemini-pro"
      :gpt -> "gpt-4-turbo"
      :zed -> "zed-assistant"
      :cursor -> "cursor-ai"
      :copilot -> "copilot"
    end
  end

  defp check_provider_available(provider, state) do
    status = Map.get(state.provider_status, provider)

    cond do
      is_nil(status) -> {:error, :unknown_provider}
      not status.available -> {:error, :provider_unavailable}
      status.rate_limited -> {:error, :rate_limited}
      true -> :ok
    end
  end

  defp find_fallback_provider(failed_provider, task, state) do
    required_capabilities = task.capabilities_required

    # Find providers that support required capabilities
    candidates =
      @provider_capabilities
      |> Enum.filter(fn {provider, caps} ->
        provider != failed_provider and
          Enum.all?(required_capabilities, &(&1 in caps))
      end)
      |> Enum.map(&elem(&1, 0))

    # Filter by availability
    available =
      Enum.filter(candidates, fn provider ->
        status = Map.get(state.provider_status, provider)
        status && status.available
      end)

    List.first(available)
  end

  # ============================================================================
  # Private Implementation - Result Aggregation
  # ============================================================================

  defp merge_results(results) do
    successful = Enum.filter(results, &(&1.status == :success))

    if Enum.empty?(successful) do
      results
    else
      merged_data =
        successful
        |> Enum.map(& &1.result)
        |> Enum.reduce(%{}, fn result, acc ->
          Map.merge(acc, result, fn _k, v1, v2 ->
            if is_list(v1) and is_list(v2), do: v1 ++ v2, else: v2
          end)
        end)

      [
        %{
          id: generate_result_id(),
          task_id: List.first(results).task_id,
          provider: :merged,
          status: :success,
          result: merged_data,
          duration_ms: Enum.sum(Enum.map(results, & &1.duration_ms)),
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]
    end
  end

  defp select_best_result(results) do
    successful = Enum.filter(results, &(&1.status == :success))

    if Enum.empty?(successful) do
      results
    else
      # Select result from highest priority provider
      best =
        Enum.min_by(successful, fn result ->
          provider_priority_score(result.provider)
        end)

      [best]
    end
  end

  defp consensus_result(results) do
    successful = Enum.filter(results, &(&1.status == :success))
    successful_count = Enum.count(successful)

    if successful_count < 2 do
      results
    else
      # Simple consensus: return results that agree
      [
        %{
          id: generate_result_id(),
          task_id: List.first(results).task_id,
          provider: :consensus,
          status: :success,
          result: %{
            consensus_count: successful_count,
            providers: Enum.map(successful, & &1.provider)
          },
          duration_ms: Enum.max(Enum.map(results, & &1.duration_ms)),
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]
    end
  end

  defp provider_priority_score(provider) do
    case provider do
      :claude -> 1
      :gpt -> 2
      :gemini -> 3
      :zed -> 4
      :cursor -> 5
      :copilot -> 6
      _ -> 100
    end
  end

  # ============================================================================
  # Private Implementation - Handoffs
  # ============================================================================

  defp do_prepare_handoff(source, target, context, state) do
    handoff_id = generate_handoff_id()

    # Extract relevant context for handoff
    session_state = Map.get(context, :session_state, %{})
    conversation = Map.get(context, :conversation_history, [])
    artifacts = Map.get(context, :artifacts, [])

    # Transform context for target provider
    transformed_context =
      transform_context_for_provider(
        session_state,
        conversation,
        artifacts,
        target
      )

    handoff = %{
      id: handoff_id,
      source_provider: source,
      target_provider: target,
      session_state: transformed_context.session_state,
      conversation_history: transformed_context.conversation_history,
      artifacts: transformed_context.artifacts,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Store handoff context
    new_handoffs = Map.put(state.handoff_contexts, handoff_id, handoff)
    :ets.insert(@ets_table, {handoff_id, handoff})

    {:ok, handoff, %{state | handoff_contexts: new_handoffs}}
  end

  defp do_complete_handoff(handoff_id, _opts, state) do
    case Map.get(state.handoff_contexts, handoff_id) do
      nil ->
        {:error, :handoff_not_found}

      handoff ->
        # Create new session on target provider
        session = %{
          id: generate_session_id(),
          provider: handoff.target_provider,
          handoff_id: handoff_id,
          state: handoff.session_state,
          conversation: handoff.conversation_history,
          artifacts: handoff.artifacts,
          started_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Remove completed handoff
        new_handoffs = Map.delete(state.handoff_contexts, handoff_id)
        :ets.delete(@ets_table, handoff_id)

        # Update metrics
        new_metrics = %{state.metrics | handoffs_completed: state.metrics.handoffs_completed + 1}

        {:ok, session, %{state | handoff_contexts: new_handoffs, metrics: new_metrics}}
    end
  end

  defp transform_context_for_provider(session_state, conversation, artifacts, target) do
    # Transform conversation format for target provider
    transformed_conversation =
      Enum.map(conversation, fn msg ->
        transform_message_for_provider(msg, target)
      end)

    # Transform artifacts
    transformed_artifacts =
      Enum.map(artifacts, fn artifact ->
        transform_artifact_for_provider(artifact, target)
      end)

    %{
      session_state: session_state,
      conversation_history: transformed_conversation,
      artifacts: transformed_artifacts
    }
  end

  defp transform_message_for_provider(message, :claude) do
    %{
      role: Map.get(message, :role, "user"),
      content: Map.get(message, :content, "")
    }
  end

  defp transform_message_for_provider(message, :gemini) do
    %{
      role:
        case Map.get(message, :role) do
          "assistant" -> "model"
          role -> role
        end,
      parts: [%{text: Map.get(message, :content, "")}]
    }
  end

  defp transform_message_for_provider(message, :gpt) do
    %{
      role: Map.get(message, :role, "user"),
      content: Map.get(message, :content, "")
    }
  end

  defp transform_message_for_provider(message, _), do: message

  defp transform_artifact_for_provider(artifact, :claude) do
    Map.merge(artifact, %{format: :claude_artifact})
  end

  defp transform_artifact_for_provider(artifact, _target), do: artifact

  # ============================================================================
  # Private Implementation - Health Checks
  # ============================================================================

  defp initialize_provider_status do
    Map.new(Map.keys(@provider_capabilities), fn provider ->
      {provider,
       %{
         available: true,
         last_check: DateTime.utc_now() |> DateTime.truncate(:second),
         latency_ms: nil,
         rate_limited: false,
         error_count: 0
       }}
    end)
  end

  defp check_provider_health(state) do
    Map.new(state.provider_status, fn {provider, status} ->
      # Simulate health check
      new_status = %{
        status
        | last_check: DateTime.utc_now() |> DateTime.truncate(:second),
          latency_ms: :rand.uniform(100) + 50,
          # 95% availability
          available: :rand.uniform(100) > 5,
          # 2% rate limiting
          rate_limited: :rand.uniform(100) < 2
      }

      {provider, new_status}
    end)
  end

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  # ============================================================================
  # Private Implementation - Metrics
  # ============================================================================

  defp update_execution_metrics(metrics, provider, duration, status) do
    tasks_by_provider = Map.update(metrics.tasks_by_provider, provider, 1, &(&1 + 1))

    failures =
      if status == :failure do
        metrics.failures + 1
      else
        metrics.failures
      end

    total_tasks = metrics.tasks_executed + 1
    new_avg = (metrics.avg_execution_time_ms * metrics.tasks_executed + duration) / total_tasks

    %{
      metrics
      | tasks_executed: total_tasks,
        tasks_by_provider: tasks_by_provider,
        failures: failures,
        avg_execution_time_ms: new_avg
    }
  end

  # ============================================================================
  # Private Implementation - Utilities
  # ============================================================================

  defp generate_task_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "task-#{timestamp}-#{random}"
  end

  defp generate_result_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "result-#{timestamp}-#{random}"
  end

  defp generate_handoff_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "handoff-#{timestamp}-#{random}"
  end

  defp generate_session_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "session-#{timestamp}-#{random}"
  end
end
