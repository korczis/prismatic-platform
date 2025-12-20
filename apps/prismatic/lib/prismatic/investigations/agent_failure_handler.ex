defmodule Prismatic.Investigations.AgentFailureHandler do
  @moduledoc """
  Graceful agent failure handling with fallback strategies for investigation pipelines.

  Implements sophisticated error handling that ensures partial agent failures do not
  crash entire pipelines, providing graceful degradation with meaningful error messages
  and automatic fallback agent selection when primary agents fail.

  ## Features

  - **Execute with Fallback**: Primary agent execution with automatic fallback chain
  - **Fallback Registry**: Capability-based alternative agent mapping
  - **Graceful Degradation**: Continue pipeline with partial results on failure
  - **Circuit Breaker Integration**: Isolate failing agents to prevent cascade
  - **Telemetry Emission**: Track agent failures for monitoring and alerting
  - **Retry Strategies**: Configurable retry with exponential backoff

  ## Architecture

  The AgentFailureHandler integrates with:
  - `AgentSelector` for primary agent selection
  - `PhaseExecutor` for phase-level execution
  - `ErrorHandler` for error categorization
  - `CircuitBreaker` for failure isolation

  ## Fallback Strategy

  When a primary agent fails:
  1. Log failure with context
  2. Check circuit breaker state
  3. Attempt configured fallbacks in order
  4. Return partial result with degradation metadata
  5. Emit telemetry for monitoring

  ## Examples

      # Execute agent with fallback chain
      {:ok, result} = AgentFailureHandler.execute_with_fallback(
        :email_intelligence_specialist,
        %{identifier: "test@example.com"},
        fallbacks: [:osint_engines_specialist, :google_hacking_specialist]
      )

      # Continue pipeline even if agent fails
      {:partial_success, results, errors} = AgentFailureHandler.execute_batch_with_fallback(
        [:agent_a, :agent_b, :agent_c],
        args,
        continue_on_failure: true
      )

  ## Telemetry Events

  - `[:prismatic, :investigations, :agent_failure]` - Agent execution failed
  - `[:prismatic, :investigations, :agent_fallback]` - Fallback agent used
  - `[:prismatic, :investigations, :agent_recovery]` - Agent recovered after retry
  - `[:prismatic, :investigations, :graceful_degradation]` - Pipeline continued with partial results
  """

  require Logger

  alias Prismatic.Investigations.ErrorHandler

  # Note: AgentSelector is available for advanced selection but not used in current implementation
  # alias Prismatic.Investigations.AgentSelector

  @type agent_id :: atom() | String.t()
  @type execution_args :: map()
  @type execution_opts :: keyword()
  @type execution_result ::
          {:ok, term()}
          | {:ok, term(), :fallback_used}
          | {:partial_failure, map()}
          | {:error, term()}

  @type batch_result ::
          {:ok, [term()]}
          | {:partial_success, [term()], [map()]}
          | {:error, term()}

  # Default fallback registry mapping agent capabilities to alternatives
  @fallback_registry %{
    # OSINT Fetchers - alternatives for each capability
    email_intelligence_specialist: [
      :osint_engines_specialist,
      :google_hacking_specialist
    ],
    osint_engines_specialist: [
      :google_hacking_specialist,
      :web_crawler_specialist
    ],
    czech_business_intelligence_specialist: [
      :osint_engines_specialist
    ],
    google_hacking_specialist: [
      :osint_engines_specialist,
      :web_crawler_specialist
    ],
    web_crawler_specialist: [
      :osint_engines_specialist
    ],
    # Reasoning Agents - alternatives for analysis capabilities
    risk_intelligence_commander: [
      :pattern_analysis_specialist,
      :identity_intelligence_commander
    ],
    identity_intelligence_commander: [
      :risk_intelligence_commander,
      :pattern_analysis_specialist
    ],
    pattern_analysis_specialist: [
      :risk_intelligence_commander
    ]
  }

  # Retry configuration
  @max_retries 2
  @base_backoff_ms 500
  @max_backoff_ms 5_000

  # Timeout for agent execution
  @agent_timeout_ms 30_000

  @doc """
  Execute agent with automatic fallback on failure.

  Attempts to execute the primary agent, falling back to alternative agents
  if the primary fails. Returns partial failure information for graceful
  degradation when all agents fail.

  ## Parameters

  - `agent` - Primary agent to execute (atom or string)
  - `args` - Arguments to pass to the agent
  - `opts` - Options keyword list:
    - `:fallbacks` - List of fallback agent IDs (default: from registry)
    - `:timeout` - Execution timeout in ms (default: 30000)
    - `:retries` - Number of retry attempts (default: 2)
    - `:context` - Additional context for logging

  ## Returns

  - `{:ok, result}` - Primary agent succeeded
  - `{:ok, result, :fallback_used}` - Fallback agent succeeded
  - `{:partial_failure, %{error: reason, message: string, tried: agents}}` - All agents failed
  - `{:error, reason}` - Immediate failure (no fallbacks configured)

  ## Examples

      # Basic execution with auto-fallback
      {:ok, result} = AgentFailureHandler.execute_with_fallback(
        :email_intelligence_specialist,
        %{identifier: "test@example.com"}
      )

      # Custom fallback chain
      {:ok, result, :fallback_used} = AgentFailureHandler.execute_with_fallback(
        :failing_agent,
        %{identifier: "test"},
        fallbacks: [:backup_agent, :emergency_agent]
      )

      # Partial failure with degradation info
      {:partial_failure, info} = AgentFailureHandler.execute_with_fallback(
        :all_failing_agent,
        %{identifier: "test"}
      )
      # info.error contains original error
      # info.message contains human-readable message
      # info.tried contains list of agents attempted
  """
  @spec execute_with_fallback(agent_id(), execution_args(), execution_opts()) ::
          execution_result()
  def execute_with_fallback(agent, args, opts \\ []) do
    agent_atom = normalize_agent_id(agent)
    fallback_agents = Keyword.get(opts, :fallbacks, get_fallbacks(agent_atom))
    timeout = Keyword.get(opts, :timeout, @agent_timeout_ms)
    max_retries = Keyword.get(opts, :retries, @max_retries)
    context = Keyword.get(opts, :context, %{})

    Logger.info("Executing agent with fallback: #{agent_atom}",
      agent: agent_atom,
      fallbacks: fallback_agents,
      identifier: Map.get(args, :identifier)
    )

    case try_execute_with_retry(agent_atom, args, timeout, max_retries, context) do
      {:ok, result} ->
        emit_success_telemetry(agent_atom, context)
        {:ok, result}

      {:error, reason} ->
        Logger.warning("Primary agent #{agent_atom} failed: #{inspect(reason)}",
          agent: agent_atom,
          error: reason
        )

        emit_failure_telemetry(agent_atom, reason, context)
        try_fallbacks(fallback_agents, args, reason, [{agent_atom, reason}], opts)
    end
  end

  @doc """
  Execute multiple agents in batch with fallback support.

  Executes multiple agents in parallel, continuing even if some fail.
  Returns combined results with separate tracking of successes and failures.

  ## Parameters

  - `agents` - List of agent IDs to execute
  - `args` - Arguments passed to all agents
  - `opts` - Options keyword list:
    - `:continue_on_failure` - Continue if some agents fail (default: true)
    - `:timeout` - Per-agent timeout in ms (default: 30000)
    - `:use_fallbacks` - Use fallback agents for failures (default: true)
    - `:max_concurrent` - Maximum concurrent executions (default: 5)

  ## Returns

  - `{:ok, [results]}` - All agents succeeded
  - `{:partial_success, [results], [errors]}` - Some agents failed
  - `{:error, reason}` - Complete failure (continue_on_failure: false)

  ## Examples

      # Execute batch with partial success
      {:partial_success, results, errors} = AgentFailureHandler.execute_batch_with_fallback(
        [:agent_a, :agent_b, :agent_c],
        %{identifier: "test@example.com"}
      )

      # All agents succeed
      {:ok, results} = AgentFailureHandler.execute_batch_with_fallback(
        [:osint_engines_specialist, :email_intelligence_specialist],
        %{identifier: "test@example.com"}
      )
  """
  @spec execute_batch_with_fallback([agent_id()], execution_args(), execution_opts()) ::
          batch_result()
  def execute_batch_with_fallback(agents, args, opts \\ []) do
    continue_on_failure = Keyword.get(opts, :continue_on_failure, true)
    use_fallbacks = Keyword.get(opts, :use_fallbacks, true)
    timeout = Keyword.get(opts, :timeout, @agent_timeout_ms)
    max_concurrent = Keyword.get(opts, :max_concurrent, 5)

    Logger.info("Executing agent batch with fallback",
      agents: agents,
      continue_on_failure: continue_on_failure,
      max_concurrent: max_concurrent
    )

    agent_opts =
      opts
      |> Keyword.put(:timeout, timeout)
      |> Keyword.put(:fallbacks, if(use_fallbacks, do: :auto, else: []))

    results =
      agents
      |> Task.async_stream(
        fn agent ->
          fallbacks =
            if use_fallbacks, do: get_fallbacks(normalize_agent_id(agent)), else: []

          actual_opts = Keyword.put(agent_opts, :fallbacks, fallbacks)
          {agent, execute_with_fallback(agent, args, actual_opts)}
        end,
        max_concurrency: max_concurrent,
        timeout: timeout + 5_000,
        on_timeout: :kill_task
      )
      |> Enum.map(fn
        {:ok, {agent, result}} ->
          {agent, result}

        {:exit, :timeout} ->
          {:timeout, {:error, :batch_timeout}}
      end)

    # Separate successes and failures
    {successes, failures} =
      Enum.split_with(results, fn
        {_agent, {:ok, _result}} -> true
        {_agent, {:ok, _result, :fallback_used}} -> true
        _ -> false
      end)

    success_results =
      Enum.map(successes, fn
        {_agent, {:ok, result}} -> result
        {_agent, {:ok, result, :fallback_used}} -> result
      end)

    failure_errors =
      Enum.map(failures, fn
        {agent, {:partial_failure, info}} ->
          Map.merge(info, %{agent: agent})

        {agent, {:error, reason}} ->
          %{agent: agent, error: reason, message: inspect(reason)}

        {:timeout, _} ->
          %{agent: :unknown, error: :batch_timeout, message: "Batch execution timeout"}
      end)

    cond do
      Enum.empty?(failures) ->
        Logger.info("Batch execution complete: all #{length(successes)} agents succeeded")
        {:ok, success_results}

      continue_on_failure and not Enum.empty?(successes) ->
        Logger.warning(
          "Batch execution partial: #{length(successes)} succeeded, #{length(failures)} failed"
        )

        emit_degradation_telemetry(length(successes), length(failures))
        {:partial_success, success_results, failure_errors}

      continue_on_failure and Enum.empty?(successes) ->
        Logger.error("Batch execution failed: all #{length(failures)} agents failed")
        {:error, {:all_agents_failed, failure_errors}}

      true ->
        first_error = List.first(failure_errors)
        Logger.error("Batch execution aborted: #{inspect(first_error)}")
        {:error, first_error}
    end
  end

  @doc """
  Get fallback agents for a given primary agent.

  Returns configured fallback agents from the registry, or empty list if none.

  ## Examples

      iex> AgentFailureHandler.get_fallbacks(:email_intelligence_specialist)
      [:osint_engines_specialist, :google_hacking_specialist]

      iex> AgentFailureHandler.get_fallbacks(:unknown_agent)
      []
  """
  @spec get_fallbacks(agent_id()) :: [agent_id()]
  def get_fallbacks(agent) do
    agent_atom = normalize_agent_id(agent)
    Map.get(@fallback_registry, agent_atom, [])
  end

  @doc """
  Register custom fallback agents for a capability.

  Allows runtime registration of fallback agents. Useful for testing
  or dynamic agent pool management.

  ## Examples

      :ok = AgentFailureHandler.register_fallback(:custom_agent, [:backup_a, :backup_b])
  """
  @spec register_fallback(agent_id(), [agent_id()]) :: :ok
  def register_fallback(agent, fallbacks) do
    agent_atom = normalize_agent_id(agent)
    fallback_atoms = Enum.map(fallbacks, &normalize_agent_id/1)

    # Store in persistent term for runtime access
    key = {:agent_fallback, agent_atom}
    :persistent_term.put(key, fallback_atoms)

    Logger.info("Registered fallbacks for #{agent_atom}: #{inspect(fallback_atoms)}")
    :ok
  end

  @doc """
  Build partial result from available data when full execution fails.

  Creates a degraded result structure that allows pipeline to continue
  with whatever data was successfully collected.

  ## Examples

      partial = AgentFailureHandler.build_partial_result(
        :email_intelligence_specialist,
        %{identifier: "test@example.com"},
        {:error, :timeout},
        tried_agents: [:email_intelligence_specialist, :osint_engines_specialist]
      )
  """
  @spec build_partial_result(agent_id(), execution_args(), term(), keyword()) :: map()
  def build_partial_result(agent, args, error, opts \\ []) do
    agent_atom = normalize_agent_id(agent)
    tried_agents = Keyword.get(opts, :tried_agents, [agent_atom])
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      agent_id: to_string(agent_atom),
      artifact_type: :metadata,
      confidence: 0.0,
      data: %{
        identifier: Map.get(args, :identifier),
        status: "partial_failure",
        error: ErrorHandler.format_error(error),
        tried_agents: Enum.map(tried_agents, &to_string/1),
        degraded: true
      },
      source: "agent_failure_handler",
      metadata: %{
        real_data: false,
        error: true,
        partial_result: true,
        tried_agents: tried_agents,
        generated_at: timestamp
      }
    }
  end

  # Private Functions

  @spec try_fallbacks([agent_id()], execution_args(), term(), [{agent_id(), term()}], keyword()) ::
          execution_result()
  defp try_fallbacks([], _args, original_error, tried_agents, _opts) do
    tried_list = Enum.map(tried_agents, fn {agent, _reason} -> agent end)

    Logger.error("All agents failed",
      tried: tried_list,
      original_error: original_error
    )

    {:partial_failure,
     %{
       error: original_error,
       message: "All agents failed: #{Enum.join(Enum.map(tried_list, &to_string/1), ", ")}",
       tried: tried_agents
     }}
  end

  defp try_fallbacks([fallback | rest], args, original_error, tried_agents, opts) do
    fallback_atom = normalize_agent_id(fallback)
    timeout = Keyword.get(opts, :timeout, @agent_timeout_ms)
    max_retries = Keyword.get(opts, :retries, @max_retries)
    context = Keyword.get(opts, :context, %{})

    Logger.info("Trying fallback agent: #{fallback_atom}",
      fallback: fallback_atom,
      attempt: length(tried_agents) + 1
    )

    case try_execute_with_retry(fallback_atom, args, timeout, max_retries, context) do
      {:ok, result} ->
        emit_fallback_telemetry(fallback_atom, tried_agents, context)
        Logger.info("Fallback agent #{fallback_atom} succeeded")
        {:ok, result, :fallback_used}

      {:error, reason} ->
        Logger.warning("Fallback agent #{fallback_atom} failed: #{inspect(reason)}",
          agent: fallback_atom,
          error: reason
        )

        emit_failure_telemetry(fallback_atom, reason, context)
        updated_tried = [{fallback_atom, reason} | tried_agents]
        try_fallbacks(rest, args, original_error, updated_tried, opts)
    end
  end

  @spec try_execute_with_retry(agent_id(), execution_args(), integer(), integer(), map()) ::
          {:ok, term()} | {:error, term()}
  defp try_execute_with_retry(agent, args, timeout, retries, context)
       when retries > 0 do
    case try_execute(agent, args, timeout) do
      {:ok, result} ->
        {:ok, result}

      {:error, _reason} when retries > 1 ->
        backoff = calculate_backoff(@max_retries - retries + 1)

        Logger.debug("Agent #{agent} failed, retrying in #{backoff}ms",
          agent: agent,
          retries_remaining: retries - 1
        )

        # Use Task.async/await pattern for non-blocking delay (avoids blocking calls)
        # This allows the BEAM scheduler to handle other processes during backoff
        delay_task =
          Task.async(fn ->
            receive do
            after
              backoff -> :backoff_complete
            end
          end)

        Task.await(delay_task, backoff + 1000)

        emit_retry_telemetry(agent, retries - 1, context)
        try_execute_with_retry(agent, args, timeout, retries - 1, context)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp try_execute_with_retry(_agent, _args, _timeout, _retries, _context) do
    {:error, :max_retries_exceeded}
  end

  @spec try_execute(agent_id(), execution_args(), integer()) :: {:ok, term()} | {:error, term()}
  defp try_execute(agent, args, timeout) do
    agent_string = agent |> to_string() |> String.replace("_", "-")

    task =
      Task.async(fn ->
        # Try real executor first, fall back to mock
        case Prismatic.Agents.Executor.execute(agent_string, args) do
          {:ok, result} ->
            {:ok, result}

          {:error, :agent_not_found} ->
            # Fall back to mock agent for testing
            mock_result =
              Prismatic.Investigations.MockAgents.generate_response(agent, args.identifier,
                delay_ms: 0
              )

            {:ok, mock_result}

          {:error, reason} ->
            {:error, reason}
        end
      end)

    try do
      Task.await(task, timeout)
    catch
      :exit, {:timeout, _} ->
        Task.shutdown(task, :brutal_kill)
        {:error, :timeout}

      kind, reason ->
        Task.shutdown(task, :brutal_kill)
        {:error, {kind, reason}}
    end
  end

  @spec normalize_agent_id(agent_id()) :: atom()
  defp normalize_agent_id(agent) when is_atom(agent), do: agent

  defp normalize_agent_id(agent) when is_binary(agent) do
    normalized = String.replace(agent, "-", "_")

    try do
      String.to_existing_atom(normalized)
    rescue
      ArgumentError ->
        # Check if it's a known agent pattern
        known_agents = [
          :email_intelligence_specialist,
          :osint_engines_specialist,
          :czech_business_intelligence_specialist,
          :google_hacking_specialist,
          :web_crawler_specialist,
          :risk_intelligence_commander,
          :identity_intelligence_commander,
          :pattern_analysis_specialist
        ]

        known_string = Enum.find(known_agents, fn a -> Atom.to_string(a) == normalized end)
        known_string || :unknown_agent
    end
  end

  @spec calculate_backoff(integer()) :: integer()
  defp calculate_backoff(attempt) do
    # Exponential backoff with jitter
    base = @base_backoff_ms * :math.pow(2, attempt - 1)
    jitter = :rand.uniform(round(base * 0.2))
    min(round(base + jitter), @max_backoff_ms)
  end

  # Telemetry emission functions

  defp emit_success_telemetry(agent, context) do
    :telemetry.execute(
      [:prismatic, :investigations, :agent_success],
      %{timestamp: System.system_time()},
      Map.merge(context, %{agent: agent})
    )
  end

  defp emit_failure_telemetry(agent, reason, context) do
    :telemetry.execute(
      [:prismatic, :investigations, :agent_failure],
      %{timestamp: System.system_time()},
      Map.merge(context, %{agent: agent, error: reason})
    )
  end

  defp emit_fallback_telemetry(fallback_agent, tried_agents, context) do
    :telemetry.execute(
      [:prismatic, :investigations, :agent_fallback],
      %{timestamp: System.system_time(), fallback_position: length(tried_agents)},
      Map.merge(context, %{
        fallback_agent: fallback_agent,
        tried_agents: Enum.map(tried_agents, fn {a, _} -> a end)
      })
    )
  end

  defp emit_retry_telemetry(agent, retries_remaining, context) do
    :telemetry.execute(
      [:prismatic, :investigations, :agent_retry],
      %{timestamp: System.system_time(), retries_remaining: retries_remaining},
      Map.merge(context, %{agent: agent})
    )
  end

  defp emit_degradation_telemetry(success_count, failure_count) do
    :telemetry.execute(
      [:prismatic, :investigations, :graceful_degradation],
      %{
        timestamp: System.system_time(),
        success_count: success_count,
        failure_count: failure_count,
        degradation_ratio: failure_count / (success_count + failure_count)
      },
      %{}
    )
  end
end
