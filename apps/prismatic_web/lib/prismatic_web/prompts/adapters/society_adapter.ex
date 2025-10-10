defmodule PrismaticWeb.Prompts.Adapters.SocietyAdapter do
  @moduledoc """
  Society execution adapter for the Prompt Hub system.

  This adapter executes prompts through agent societies for multi-agent coordination,
  enabling complex problem-solving through collaborative agent interactions.

  ## Society Types

  - **Consensus Societies**: Agents work together to reach consensus
  - **Competitive Societies**: Agents compete to provide the best solution
  - **Hierarchical Societies**: Structured agent hierarchies with delegation
  - **Specialist Societies**: Domain experts collaborating on complex problems

  ## Coordination Strategies

  - **Sequential**: Agents execute in a defined order
  - **Parallel**: Agents execute simultaneously
  - **Consensus**: Agents negotiate to reach agreement
  - **Voting**: Agents vote on the best solution
  - **Hierarchical**: Manager agents coordinate worker agents

  ## Society-Specific Options

  - `:society_id` - Unique identifier for the target society
  - `:strategy` - Coordination strategy (`:sequential`, `:parallel`, `:consensus`, `:voting`)
  - `:coordination_mode` - How agents interact (`:collaborative`, `:competitive`)
  - `:max_agents` - Maximum number of agents to involve
  - `:consensus_threshold` - Agreement threshold for consensus strategies
  - `:timeout_per_agent` - Individual agent timeout
  - `:result_aggregation` - How to combine agent results

  ## Examples

      # Execute with consensus society
      {:ok, result} = SocietyAdapter.execute(prompt, %{
        mode: :sync,
        society_id: "legal-consensus-001",
        strategy: :consensus,
        coordination_mode: :collaborative,
        consensus_threshold: 0.8,
        max_agents: 5,
        timeout: 300_000,
        run_id: "run_123"
      })

      # Stream execution with competitive society
      {:ok, %{stream_ref: ref}} = SocietyAdapter.execute(prompt, %{
        mode: :stream,
        society_id: "research-competitive-002",
        strategy: :parallel,
        coordination_mode: :competitive,
        max_agents: 3,
        timeout: 600_000,
        run_id: "run_456"
      })

  """

  @behaviour PrismaticWeb.Prompts.Executor

  alias PrismaticWeb.Prompts.Executor

  require Logger

  @supported_strategies [:sequential, :parallel, :consensus, :voting, :hierarchical]
  @supported_coordination_modes [:collaborative, :competitive]

  @default_options %{
    strategy: :consensus,
    coordination_mode: :collaborative,
    max_agents: 3,
    consensus_threshold: 0.7,
    timeout_per_agent: 60_000,
    result_aggregation: :weighted_average
  }

  @impl true
  def execute(rendered_text, opts) when is_binary(rendered_text) and is_map(opts) do
    start_time = System.monotonic_time(:millisecond)

    with :ok <- Executor.validate_common_options(opts),
         :ok <- validate_society_options(opts),
         {:ok, society_info} <- get_society_info(opts.society_id),
         {:ok, agent_list} <- select_agents(society_info, opts) do
      run_id = opts.run_id

      Executor.publish_event(run_id, :start, %{
        society_id: opts.society_id,
        strategy: Map.get(opts, :strategy, :consensus),
        agent_count: length(agent_list)
      })

      case opts.mode do
        :sync -> execute_sync(rendered_text, opts, society_info, agent_list, start_time)
        :stream -> execute_stream(rendered_text, opts, society_info, agent_list, start_time)
      end
    else
      {:error, reason} ->
        Logger.error("Society adapter validation failed: #{inspect(reason)}")
        Executor.error_result(:invalid_input, reason)
    end
  end

  def execute(_, _), do: Executor.error_result(:invalid_input, "Invalid input parameters")

  @impl true
  def get_info do
    %{
      name: "Society Execution Adapter",
      type: :society,
      status: get_adapter_status(),
      capabilities: [:sync_execution, :stream_execution, :multi_agent_coordination, :consensus_building],
      config: %{
        supported_strategies: @supported_strategies,
        supported_coordination_modes: @supported_coordination_modes,
        default_options: @default_options
      },
      health: get_health_status()
    }
  end

  @impl true
  def validate_options(opts) when is_map(opts) do
    with :ok <- Executor.validate_common_options(opts) do
      validate_society_options(opts)
    end
  end

  def validate_options(_), do: {:error, "Options must be a map"}

  # Private functions

  defp execute_sync(rendered_text, opts, society_info, agent_list, start_time) do
    run_id = opts.run_id

    try do
      # INTEGRATION_SEAM: Prismatic.Societies.execute(society_id, prompt, vars)
      # This is where we would integrate with the actual society system
      case mock_society_execute(rendered_text, opts, society_info, agent_list) do
        {:ok, response} ->
          end_time = System.monotonic_time(:millisecond)
          latency_ms = end_time - start_time

          usage = %{
            tokens: Map.get(response, :total_tokens, 0),
            cost: calculate_society_cost(response, opts),
            latency_ms: latency_ms
          }

          Executor.publish_event(run_id, :complete, %{usage: usage})
          Executor.publish_event(run_id, :stats, usage)

          Executor.sync_result(response.output, run_id, usage)

        {:error, reason} ->
          Executor.publish_event(run_id, :error, %{reason: reason})
          handle_society_error(reason, opts)
      end
    rescue
      error ->
        Logger.error("Society execution failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
        Executor.error_result(:internal_error, "Society execution failed: #{Exception.message(error)}")
    end
  end

  defp execute_stream(rendered_text, opts, society_info, agent_list, start_time) do
    run_id = opts.run_id

    try do
      # Create a supervised task for streaming execution
      task_supervisor = PrismaticWeb.Prompts.ExecutionSupervisor
      stream_ref = make_ref()

      task =
        Task.Supervisor.async_nolink(task_supervisor, fn ->
          stream_society_execute(rendered_text, opts, society_info, agent_list, stream_ref, start_time)
        end)

      # Set up timeout monitoring
      timeout_ref = Process.send_after(self(), {:stream_timeout, stream_ref}, opts.timeout)

      # Store task and timeout references for cleanup
      Process.put({:stream_task, stream_ref}, {task, timeout_ref})

      Executor.stream_result(stream_ref, run_id)
    rescue
      error ->
        Logger.error("Society stream setup failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
        Executor.error_result(:internal_error, "Society stream setup failed: #{Exception.message(error)}")
    end
  end

  defp stream_society_execute(rendered_text, opts, society_info, agent_list, stream_ref, start_time) do
    run_id = opts.run_id

    try do
      # INTEGRATION_SEAM: Prismatic.Societies.stream_execute(society_id, prompt, vars, stream_callback)
      # This is where we would integrate with the actual streaming society system
      mock_stream_society_execute(rendered_text, opts, society_info, agent_list, stream_ref, start_time)
    rescue
      error ->
        Logger.error("Society stream execution failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
    end
  end

  defp validate_society_options(opts) do
    with :ok <- validate_society_id(opts),
         :ok <- validate_strategy(opts),
         :ok <- validate_coordination_mode(opts) do
      validate_max_agents(opts)
    end
  end

  defp validate_society_id(%{society_id: society_id}) when is_binary(society_id) and byte_size(society_id) > 0, do: :ok
  defp validate_society_id(%{society_id: society_id}), do: {:error, "Invalid society_id: #{inspect(society_id)}"}
  defp validate_society_id(_), do: {:error, "Missing required option: society_id"}

  defp validate_strategy(%{strategy: strategy}) when strategy in @supported_strategies, do: :ok
  defp validate_strategy(%{strategy: strategy}), do: {:error, "Unsupported strategy: #{inspect(strategy)}"}
  # Strategy is optional
  defp validate_strategy(_), do: :ok

  defp validate_coordination_mode(%{coordination_mode: mode}) when mode in @supported_coordination_modes, do: :ok

  defp validate_coordination_mode(%{coordination_mode: mode}),
    do: {:error, "Unsupported coordination mode: #{inspect(mode)}"}

  # Coordination mode is optional
  defp validate_coordination_mode(_), do: :ok

  defp validate_max_agents(%{max_agents: count}) when is_integer(count) and count > 0 and count <= 10, do: :ok

  defp validate_max_agents(%{max_agents: count}),
    do: {:error, "max_agents must be between 1 and 10, got: #{inspect(count)}"}

  # max_agents is optional
  defp validate_max_agents(_), do: :ok

  defp get_society_info(society_id) do
    # INTEGRATION_SEAM: This would fetch actual society information
    # from the Prismatic society registry
    case mock_get_society_info(society_id) do
      {:ok, society_info} -> {:ok, society_info}
      {:error, reason} -> {:error, "Society not found: #{reason}"}
    end
  end

  defp select_agents(society_info, opts) do
    max_agents = Map.get(opts, :max_agents, 3)
    available_agents = Map.get(society_info, :agents, [])

    selected = Enum.take(available_agents, max_agents)
    {:ok, selected}
  end

  defp mock_get_society_info(society_id) do
    # Mock society registry - replace with actual society system integration
    case society_id do
      "legal-consensus-001" ->
        {:ok,
         %{
           id: society_id,
           name: "Legal Consensus Society",
           type: :consensus,
           agents: ["legal-agent-001", "legal-agent-002", "legal-agent-003"],
           coordination_strategy: :consensus,
           status: :active
         }}

      "research-competitive-002" ->
        {:ok,
         %{
           id: society_id,
           name: "Research Competitive Society",
           type: :competitive,
           agents: ["research-agent-001", "research-agent-002", "research-agent-003"],
           coordination_strategy: :parallel,
           status: :active
         }}

      "technical-hierarchical-003" ->
        {:ok,
         %{
           id: society_id,
           name: "Technical Hierarchical Society",
           type: :hierarchical,
           agents: ["tech-manager-001", "tech-specialist-001", "tech-specialist-002"],
           coordination_strategy: :hierarchical,
           status: :active
         }}

      _ ->
        {:error, "Society not found"}
    end
  end

  defp mock_society_execute(rendered_text, opts, _society_info, agent_list) do
    # Mock implementation for testing - replace with actual society integration
    # Simulate multi-agent coordination time
    Process.sleep(500)

    strategy = Map.get(opts, :strategy, :consensus)
    coordination_mode = Map.get(opts, :coordination_mode, :collaborative)

    case {strategy, coordination_mode} do
      {:consensus, :collaborative} ->
        {:ok,
         %{
           output:
             "Consensus society result for: #{String.slice(rendered_text, 0, 50)}...\n\nAfter collaborative discussion among #{length(agent_list)} agents, we reached consensus that...",
           total_tokens: 400,
           agent_results: generate_mock_agent_results(agent_list, "consensus"),
           consensus_score: 0.85,
           society_id: opts.society_id
         }}

      {:parallel, :competitive} ->
        {:ok,
         %{
           output:
             "Competitive society result for: #{String.slice(rendered_text, 0, 50)}...\n\nAfter parallel competitive analysis by #{length(agent_list)} agents, the winning solution is...",
           total_tokens: 350,
           agent_results: generate_mock_agent_results(agent_list, "competitive"),
           winner_agent: Enum.random(agent_list),
           society_id: opts.society_id
         }}

      {:hierarchical, :collaborative} ->
        {:ok,
         %{
           output:
             "Hierarchical society result for: #{String.slice(rendered_text, 0, 50)}...\n\nManager agent coordinated #{length(agent_list)} specialist agents to produce...",
           total_tokens: 450,
           agent_results: generate_mock_agent_results(agent_list, "hierarchical"),
           coordination_efficiency: 0.9,
           society_id: opts.society_id
         }}

      _ ->
        {:ok,
         %{
           output: "Society result for: #{String.slice(rendered_text, 0, 50)}...",
           total_tokens: 300,
           agent_results: generate_mock_agent_results(agent_list, "default"),
           society_id: opts.society_id
         }}
    end
  end

  defp generate_mock_agent_results(agent_list, strategy) do
    agent_list
    |> Enum.with_index()
    |> Enum.map(fn {agent_id, index} ->
      %{
        agent_id: agent_id,
        contribution: "Agent #{index + 1} #{strategy} contribution",
        confidence: 0.7 + index * 0.1,
        tokens_used: 80 + index * 10
      }
    end)
  end

  defp mock_stream_society_execute(_rendered_text, opts, _society_info, agent_list, stream_ref, start_time) do
    run_id = opts.run_id
    strategy = Map.get(opts, :strategy, :consensus)

    # Mock streaming response - replace with actual society streaming
    chunks =
      case strategy do
        :consensus ->
          [
            "Initiating consensus society execution...\n",
            "Distributing prompt to #{length(agent_list)} agents...\n",
            "Agent 1: Initial analysis complete\n",
            "Agent 2: Providing alternative perspective\n",
            "Agent 3: Contributing domain expertise\n",
            "Facilitating consensus discussion...\n",
            "Consensus reached with 85% agreement\n",
            "Final consensus result: Based on collaborative analysis..."
          ]

        :parallel ->
          [
            "Starting parallel competitive execution...\n",
            "#{length(agent_list)} agents working simultaneously...\n",
            "Agent 1: Solution approach A\n",
            "Agent 2: Solution approach B\n",
            "Agent 3: Solution approach C\n",
            "Evaluating competitive results...\n",
            "Winner selected based on quality metrics\n",
            "Final competitive result: The winning solution is..."
          ]

        _ ->
          [
            "Society execution in progress...\n",
            "Coordinating #{length(agent_list)} agents...\n",
            "Processing with #{strategy} strategy...\n",
            "Agents collaborating on solution...\n",
            "Aggregating results...\n",
            "Final society result: Combined agent analysis..."
          ]
      end

    Enum.each(chunks, fn chunk ->
      # Simulate society coordination delay
      Process.sleep(400)
      Executor.publish_event(run_id, :chunk, %{content: chunk, stream_ref: stream_ref})
    end)

    end_time = System.monotonic_time(:millisecond)
    latency_ms = end_time - start_time

    usage = %{
      tokens: 400,
      cost: 0.008,
      latency_ms: latency_ms
    }

    Executor.publish_event(run_id, :complete, %{usage: usage, stream_ref: stream_ref})
    Executor.publish_event(run_id, :stats, usage)
  end

  defp calculate_society_cost(response, _opts) do
    # Mock cost calculation - replace with actual society pricing
    tokens = Map.get(response, :total_tokens, 0)
    agent_count = length(Map.get(response, :agent_results, []))

    # Society execution costs more due to multi-agent coordination
    base_cost_per_token = 0.00008
    coordination_multiplier = 1 + agent_count * 0.2

    tokens * base_cost_per_token * coordination_multiplier
  end

  defp handle_society_error(reason, opts) do
    case reason do
      :society_unavailable -> Executor.error_result(:service_unavailable, "Society #{opts.society_id} is unavailable")
      :insufficient_agents -> Executor.error_result(:invalid_input, "Not enough agents available in society")
      :consensus_failed -> Executor.error_result(:internal_error, "Society failed to reach consensus")
      :coordination_timeout -> Executor.error_result(:timeout, "Society coordination timed out")
      :agent_failure -> Executor.error_result(:internal_error, "One or more agents failed during execution")
      _ -> Executor.error_result(:internal_error, "Society error: #{inspect(reason)}")
    end
  end

  defp get_adapter_status do
    # Check if society system is available
    # This would ping actual society registry in production
    :available
  end

  defp get_health_status do
    %{
      last_check: DateTime.utc_now(),
      response_time_ms: 500,
      error_rate: 0.005
    }
  end

  # INTEGRATION_SEAM: External systems can extend this adapter to support additional
  # society types or coordination strategies by implementing custom society handlers.
end
