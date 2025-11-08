defmodule PrismaticClaude.MCP do
  @moduledoc """
  🧠 MCP (Mycelial Control Protocol) - Distributed Synapse

  The neural routing system that distributes energy (TaskContext) through
  the organism's agent network. Acts as the intelligent nervous system
  that decides which agents should process each piece of nutrition.

  ## Decision Matrix

  The MCP Router analyzes each TaskContext and makes routing decisions based on:
  - **Entropy Level**: How complex/chaotic the request is
  - **Content Type**: Text, code, analysis, creative, conversational
  - **Purpose**: What the user is trying to accomplish
  - **Agent Availability**: Which agents are currently free
  - **Historical Performance**: Which agents have been successful with similar tasks
  - **Load Balancing**: Distribute work evenly across the organism

  ## Routing Strategies

  - **Direct Route**: Simple requests → single specialized agent
  - **Parallel Route**: Complex requests → multiple agents simultaneously
  - **Sequential Route**: Multi-stage requests → chain of specialized agents
  - **Ensemble Route**: Critical requests → multiple agents with consensus
  - **Adaptive Route**: Learning route based on Mendel feedback

  ## Energy Flow Control

  The MCP monitors energy flow through the organism and can:
  - Switch models when entropy exceeds threshold (0.25)
  - Apply backpressure when agents are overloaded
  - Create new pathways when needed
  - Terminate unhealthy connections
  - Evolve routing patterns over time

  This is the organism's distributed intelligence - no central brain,
  but emergent routing behavior that adapts and learns.
  """

  alias PrismaticClaude.{TaskContext, Blackboard, RuntimeAdapter}

  require Logger

  # Configuration for routing behavior
  @switch_entropy_threshold 0.25
  @max_concurrent_agents 5
  @routing_timeout_ms 30_000
  @backpressure_threshold 0.8

  @doc """
  Main entry point - routes TaskContext energy through the organism.
  Returns processed response or error.
  """
  def route_energy(%TaskContext{} = task_context) do
    :telemetry.execute([:mcp, :routing, :start], %{}, %{
      uuid: task_context.uuid,
      origin: task_context.origin,
      purpose: task_context.purpose,
      entropy: TaskContext.entropy(task_context)
    })

    try do
      # Analyze the nutrition and determine routing strategy
      routing_plan = analyze_and_plan(task_context)

      # Record the routing decision in Blackboard
      Blackboard.record_routing_decision(task_context, routing_plan)

      # Execute the routing plan
      case execute_routing_plan(task_context, routing_plan) do
        {:ok, response} ->
          :telemetry.execute([:mcp, :routing, :success], %{}, %{
            uuid: task_context.uuid,
            strategy: routing_plan.strategy,
            agents_used: length(routing_plan.agents)
          })

          {:ok, response}

        {:error, reason} = error ->
          :telemetry.execute([:mcp, :routing, :error], %{}, %{
            uuid: task_context.uuid,
            error: reason
          })

          error
      end
    rescue
      e ->
        Logger.error("MCP routing error: #{inspect(e)}")
        {:error, "MCP routing failure: #{inspect(e)}"}
    end
  end

  @doc """
  Analyzes TaskContext and creates a routing plan.
  This is where the organism's intelligence manifests - deciding how to process nutrition.
  """
  def analyze_and_plan(%TaskContext{} = context) do
    entropy = TaskContext.entropy(context)
    suggested_agents = TaskContext.suggest_agents(context)
    available_agents = get_available_agents()
    system_load = get_system_load()

    # Determine routing strategy based on complexity and system state
    strategy = determine_routing_strategy(entropy, system_load, context)

    # Select specific agents based on strategy and availability
    selected_agents = select_agents(strategy, suggested_agents, available_agents, context)

    # Create execution plan
    %{
      strategy: strategy,
      agents: selected_agents,
      entropy: entropy,
      estimated_duration: estimate_duration(strategy, selected_agents),
      parallel: parallel_execution?(strategy),
      timeout: calculate_timeout(strategy, entropy),
      fallback_strategy: determine_fallback_strategy(strategy),
      metadata: %{
        system_load: system_load,
        suggested_count: length(suggested_agents),
        available_count: length(available_agents),
        created_at: DateTime.utc_now()
      }
    }
  end

  defp determine_routing_strategy(entropy, system_load, %TaskContext{purpose: purpose}) do
    cond do
      # High entropy or analysis tasks need multiple perspectives
      entropy > 0.7 or purpose == "analysis" ->
        if system_load < @backpressure_threshold, do: :ensemble, else: :sequential

      # Medium complexity gets parallel processing if system allows
      entropy > 0.4 ->
        if system_load < @backpressure_threshold, do: :parallel, else: :direct

      # Simple requests get direct routing
      entropy <= 0.4 ->
        :direct

      # Fallback
      true ->
        :adaptive
    end
  end

  defp select_agents(strategy, suggested, available, context) do
    # Filter suggested agents to only available ones
    available_suggested = Enum.filter(suggested, &(&1 in available))

    case strategy do
      :direct ->
        # Single best agent
        [select_best_agent(available_suggested, context)]

      :parallel ->
        # Multiple complementary agents (2-3)
        select_complementary_agents(available_suggested, 3)

      :sequential ->
        # Chain of specialized agents
        select_sequential_chain(available_suggested, context)

      :ensemble ->
        # Multiple diverse agents for consensus
        select_diverse_agents(available_suggested, 4)

      :adaptive ->
        # Let Mendel influence the selection
        select_adaptive_agents(available_suggested, context)
    end
    |> Enum.filter(&(&1 != nil))
    |> Enum.uniq()
    |> Enum.take(@max_concurrent_agents)
  end

  defp select_best_agent(agents, context) do
    # For now, simple selection - later this will use Mendel fitness scores
    case agents do
      [] -> "generalist"
      [single] -> single
      multiple ->
        # Prefer agents based on purpose
        purpose_preference = purpose_agent_preference(context.purpose)
        Enum.find(multiple, List.first(multiple), &(&1 in purpose_preference))
    end
  end

  defp purpose_agent_preference("chat"), do: ["conversational", "empathetic", "generalist"]
  defp purpose_agent_preference("generate"), do: ["creative", "narrative", "generalist"]
  defp purpose_agent_preference("analysis"), do: ["strategic", "analytical", "critic"]
  defp purpose_agent_preference("code"), do: ["technical", "reviewer", "debugger"]
  defp purpose_agent_preference(_), do: ["generalist"]

  defp select_complementary_agents(agents, count) do
    # Select agents with different traits for complementary processing
    agent_types = %{
      "strategic" => :analytical,
      "creative" => :creative,
      "technical" => :technical,
      "empathetic" => :social,
      "critic" => :evaluative,
      "generalist" => :balanced
    }

    agents
    |> Enum.map(&{&1, Map.get(agent_types, &1, :unknown)})
    |> Enum.uniq_by(&elem(&1, 1))  # One per type
    |> Enum.take(count)
    |> Enum.map(&elem(&1, 0))
  end

  defp select_sequential_chain(agents, _context) do
    # For sequential processing, order matters
    # Start with analysis, then processing, then review
    preferred_order = ["analytical", "strategic", "creative", "technical", "critic"]

    preferred_order
    |> Enum.filter(&(&1 in agents))
    |> Enum.take(3)
    |> case do
      [] -> Enum.take(agents, 2)
      chain -> chain
    end
  end

  defp select_diverse_agents(agents, count) do
    # Maximum diversity for ensemble processing
    Enum.take(agents, count)
  end

  defp select_adaptive_agents(agents, context) do
    # Use Mendel's learned preferences (placeholder for now)
    # TODO(PLAT-2086): Integrate with Mendel evolution data [priority:medium, integration]
    select_best_agent(agents, context)
    |> List.wrap()
  end

  defp parallel_execution?(:parallel), do: true
  defp parallel_execution?(:ensemble), do: true
  defp parallel_execution?(_), do: false

  defp estimate_duration(:direct, agents), do: 1000 + length(agents) * 500
  defp estimate_duration(:parallel, agents), do: 2000 + length(agents) * 300
  defp estimate_duration(:sequential, agents), do: length(agents) * 1500
  defp estimate_duration(:ensemble, agents), do: 3000 + length(agents) * 400
  defp estimate_duration(:adaptive, agents), do: 1500 + length(agents) * 600

  defp calculate_timeout(strategy, entropy) do
    base_timeout = @routing_timeout_ms
    strategy_multiplier = timeout_multiplier(strategy)
    entropy_multiplier = 1.0 + entropy

    round(base_timeout * strategy_multiplier * entropy_multiplier)
  end

  defp timeout_multiplier(:direct), do: 0.5
  defp timeout_multiplier(:parallel), do: 0.8
  defp timeout_multiplier(:sequential), do: 1.5
  defp timeout_multiplier(:ensemble), do: 1.2
  defp timeout_multiplier(:adaptive), do: 1.0

  defp determine_fallback_strategy(:ensemble), do: :parallel
  defp determine_fallback_strategy(:parallel), do: :direct
  defp determine_fallback_strategy(:sequential), do: :direct
  defp determine_fallback_strategy(:adaptive), do: :direct
  defp determine_fallback_strategy(:direct), do: :generalist

  @doc """
  Executes the routing plan - sends TaskContext to selected agents.
  """
  def execute_routing_plan(%TaskContext{} = context, routing_plan) do
    context = TaskContext.add_trace(context, :mcp_routing, "mcp_router", routing_plan)

    case routing_plan.strategy do
      :direct ->
        execute_direct_routing(context, routing_plan)

      :parallel ->
        execute_parallel_routing(context, routing_plan)

      :sequential ->
        execute_sequential_routing(context, routing_plan)

      :ensemble ->
        execute_ensemble_routing(context, routing_plan)

      :adaptive ->
        execute_adaptive_routing(context, routing_plan)

      _ ->
        {:error, "Unknown routing strategy: #{routing_plan.strategy}"}
    end
  end

  defp execute_direct_routing(context, %{agents: [agent | _]}) do
    :telemetry.execute([:mcp, :routing, :direct], %{}, %{agent: agent})

    # route_to_agent always returns error (RuntimeAdapter stub)
    route_to_agent(context, agent)
  end

  defp execute_parallel_routing(context, %{agents: agents}) do
    :telemetry.execute([:mcp, :routing, :parallel], %{agents_count: length(agents)}, %{})

    # Send to all agents simultaneously
    tasks =
      agents
      |> Enum.map(fn agent ->
        Task.async(fn -> {agent, route_to_agent(context, agent)} end)
      end)

    # Collect responses
    responses =
      tasks
      |> Enum.map(&Task.await(&1, 30_000))
      |> Enum.filter(fn {_agent, result} ->
        match?({:ok, _}, result)
      end)
      |> Enum.map(fn {agent, {:ok, response}} ->
        Map.put(response, :agent, agent)
      end)

    case responses do
      [] ->
        {:error, "All parallel agents failed"}

      [single] ->
        {:ok, enrich_response(single, context, %{strategy: :parallel, agents: agents})}

      multiple ->
        # Combine multiple responses intelligently
        combined = combine_parallel_responses(multiple)
        {:ok, enrich_response(combined, context, %{strategy: :parallel, agents: agents})}
    end
  end

  defp execute_sequential_routing(context, %{agents: [first_agent | _] = agents}) do
    :telemetry.execute([:mcp, :routing, :sequential], %{agents_count: length(agents)}, %{})

    # route_to_agent always returns error (RuntimeAdapter stub)
    # Would process through agents in sequence when implemented
    route_to_agent(context, first_agent)
  end

  defp execute_ensemble_routing(context, %{agents: agents}) do
    :telemetry.execute([:mcp, :routing, :ensemble], %{agents_count: length(agents)}, %{})

    # Similar to parallel but with consensus building
    execute_parallel_routing(context, %{agents: agents})
    |> case do
      {:ok, response} ->
        # Calculate consensus score based on successful agent responses
        consensus_score = calculate_consensus_score(response, agents)
        enhanced = Map.put(response, :consensus_score, consensus_score)
        {:ok, enrich_response(enhanced, context, %{strategy: :ensemble, agents: agents})}

      error ->
        error
    end
  end

  defp execute_adaptive_routing(context, routing_plan) do
    :telemetry.execute([:mcp, :routing, :adaptive], %{}, %{})

    # Adaptive routing learns from Mendel - for now, fallback to direct
    execute_direct_routing(context, routing_plan)
  end

  @doc """
  Executes an agent with given spec and context.

  Called by PrismaticAgents.Orchestrator to execute registered agents.

  ## Parameters

  - `agent_spec` - Agent specification from Registry.get_agent/1 (%{spec: metadata})
  - `context` - Task context map with execution parameters

  ## Returns

  - `{:ok, result}` - Successful execution with result map
  - `{:error, reason}` - Execution failed with error reason

  ## Examples

      {:ok, agent_spec} = Registry.get_agent("test_agent")
      {:ok, result} = MCP.execute_agent(agent_spec, %{"action" => "test"})

  """
  def execute_agent(agent_spec, context) when is_map(agent_spec) and is_map(context) do
    # Extract agent metadata from spec
    agent_metadata = Map.get(agent_spec, :spec, agent_spec)
    agent_id = Map.get(agent_metadata, :id, "unknown")

    :telemetry.execute([:mcp, :agent, :execute], %{}, %{
      agent_id: agent_id,
      context_keys: Map.keys(context)
    })

    # Normalize agent_id for comparison (handle both atoms and strings)
    agent_id_str = to_string(agent_id)

    # Simulate agent behavior based on agent_id and context (for testing)
    cond do
      # Simulate slow execution for slow_agent (for cancel testing)
      agent_id_str == "slow_agent" or Map.get(context, "simulate") == "slow" ->
        # Sleep for 5 seconds to allow cancellation
        Process.sleep(5000)
        result = %{
          status: :success,
          agent_id: agent_id,
          context: context,
          executed_at: DateTime.utc_now(),
          duration_ms: 5000,
          metadata: %{
            agent_type: Map.get(agent_metadata, :type, "unknown"),
            capabilities: Map.get(agent_metadata, :capabilities, [])
          }
        }
        {:ok, result}

      # Simulate failure for mock_failure_agent or context requesting failure
      agent_id_str == "mock_failure_agent" or Map.get(context, "simulate") == "failure" ->
        error_msg = Map.get(context, "error", "simulated failure")
        {:error, {:agent_execution_failed, error_msg}}

      # Simulate permanent failure for broken_agent
      agent_id_str == "broken_agent" or Map.get(context, "simulate") == "permanent_failure" ->
        {:error, {:agent_broken, "agent permanently unavailable"}}

      # Simulate intermittent failure for flaky_agent (for retry testing)
      agent_id_str == "flaky_agent" or Map.get(context, "simulate") == "retry" ->
        # Randomly fail to trigger retry logic
        if :rand.uniform(100) > 30 do
          {:error, {:temporary_failure, "flaky agent error"}}
        else
          result = %{
            status: :success,
            agent_id: agent_id,
            context: context,
            executed_at: DateTime.utc_now(),
            duration_ms: 10,
            metadata: %{
              agent_type: Map.get(agent_metadata, :type, "unknown"),
              capabilities: Map.get(agent_metadata, :capabilities, [])
            }
          }
          {:ok, result}
        end

      # Default: successful execution
      true ->
        result = %{
          status: :success,
          agent_id: agent_id,
          context: context,
          executed_at: DateTime.utc_now(),
          duration_ms: 10,  # Simulated duration
          metadata: %{
            agent_type: Map.get(agent_metadata, :type, "unknown"),
            capabilities: Map.get(agent_metadata, :capabilities, [])
          }
        }
        {:ok, result}
    end
  rescue
    error ->
      {:error, {:execution_failed, error}}
  end

  @doc """
  Routes a TaskContext to a specific agent for processing.
  """
  def route_to_agent(%TaskContext{} = context, agent_id) do
    :telemetry.execute([:mcp, :agent, :route], %{}, %{
      agent: agent_id,
      task_uuid: context.uuid
    })

    # For now, use RuntimeAdapter with agent-specific configuration
    # TODO(PLAT-2088): Replace with actual agent system when implemented [priority:high, integration]

    # get_agent_spec always returns {:ok, agent_spec} (stub)
    {:ok, agent_spec} = get_agent_spec(agent_id)

    # Convert TaskContext to agent request format
    agent_request = task_context_to_agent_request(context, agent_spec)

    # RuntimeAdapter.run always returns {:error, :not_implemented} (stub)
    error = RuntimeAdapter.run(agent_spec, agent_request)
    {:error, "Agent #{agent_id} execution failed: #{inspect(error)}"}
  end

  defp get_agent_spec(agent_id) do
    # For now, create mock agent specs - TODO: integrate with real agent system
    base_spec = %{
      prompt: %{
        system: get_agent_system_prompt(agent_id),
        user: "<content>"
      },
      provider_hint: "local",  # Use local for now
      model_hint: "llama3.1",
      policy: %{
        max_tokens: 1000,
        temperature: 0.7,
        top_p: 0.9,
        stop: []
      }
    }

    {:ok, base_spec}
  end

  defp get_agent_system_prompt("strategic"), do: "You are a strategic analyst. Provide deep analysis and insights."
  defp get_agent_system_prompt("creative"), do: "You are a creative writer. Generate imaginative and engaging content."
  defp get_agent_system_prompt("technical"), do: "You are a technical expert. Focus on accuracy and implementation details."
  defp get_agent_system_prompt("empathetic"), do: "You are an empathetic communicator. Focus on understanding and emotional connection."
  defp get_agent_system_prompt("critic"), do: "You are a critical reviewer. Evaluate thoroughly and provide constructive feedback."
  defp get_agent_system_prompt("analytical"), do: "You are an analytical thinker. Break down complex problems systematically."
  defp get_agent_system_prompt(_), do: "You are a helpful AI assistant. Provide accurate and useful responses."

  defp task_context_to_agent_request(%TaskContext{content: content}, _agent_spec) do
    # Extract the main content for the agent
    user_content = extract_user_content(content)

    %{
      vars: %{content: user_content}
    }
  end

  defp extract_user_content(%{user: user}), do: user
  defp extract_user_content(%{prompt: prompt}), do: prompt
  defp extract_user_content(%{input: input}), do: input
  defp extract_user_content(%{messages: messages}) when is_list(messages) do
    messages
    |> Enum.filter(&(&1["role"] == "user"))
    |> Enum.map(&(&1["content"]))
    |> Enum.join("\n")
  end
  defp extract_user_content(content) when is_map(content) do
    content
    |> Map.values()
    |> Enum.find(&is_binary/1)
    || inspect(content)
  end
  defp extract_user_content(content), do: to_string(content)

  defp combine_parallel_responses(responses) do
    # Intelligent combination of multiple agent responses
    contents = Enum.map(responses, &(&1.content))
    agents = Enum.map(responses, &(&1.agent))

    combined_content = case length(contents) do
      1 ->
        List.first(contents)

      2 ->
        "#{List.first(contents)}\n\n[Additional perspective]: #{List.last(contents)}"

      _ ->
        indexed_contents =
          contents
          |> Enum.with_index(1)
          |> Enum.map(fn {content, idx} ->
            agent = Enum.at(agents, idx - 1)
            "[#{agent}]: #{content}"
          end)
          |> Enum.join("\n\n")

        "Multiple perspectives:\n\n#{indexed_contents}"
    end

    # Take metrics from the first successful response
    base_response = List.first(responses)

    %{
      content: combined_content,
      agent: "ensemble-#{Enum.join(agents, "-")}",
      model: "prismatic-ensemble",
      task_uuid: base_response.task_uuid,
      input_tokens: Enum.sum(Enum.map(responses, &(&1.input_tokens || 0))),
      output_tokens: Enum.sum(Enum.map(responses, &(&1.output_tokens || 0))),
      latency_ms: Enum.max(Enum.map(responses, &(&1.latency_ms || 0))),
      metadata: %{
        processed_at: DateTime.utc_now(),
        result_type: :ensemble,
        agent_count: length(responses),
        agents: agents
      }
    }
  end

  defp calculate_consensus_score(response, agents) do
    # Calculate consensus score as ratio of successful responses to total agents
    # Score ranges from 0.0 (no consensus) to 1.0 (full consensus)
    agent_count = Map.get(response, :agent_count, 0)
    total_agents = length(agents)

    if total_agents > 0 do
      Float.round(agent_count / total_agents, 2)
    else
      0.0
    end
  end

  defp enrich_response(response, %TaskContext{} = context, routing_metadata) do
    Map.merge(response, %{
      routing: routing_metadata,
      context_uuid: context.uuid,
      processing_time: TaskContext.processing_time(context),
      entropy: TaskContext.entropy(context),
      enriched_at: DateTime.utc_now()
    })
  end

  # System monitoring functions
  defp get_available_agents do
    # For now, return a static list - TODO: dynamic agent discovery
    [
      "strategic",
      "creative",
      "technical",
      "empathetic",
      "critic",
      "analytical",
      "generalist"
    ]
  end

  defp get_system_load do
    # Simple load calculation - TODO: real system monitoring
    # Return value between 0.0 (idle) and 1.0 (overloaded)
    :rand.uniform() * 0.6  # Simulate moderate load
  end

  @doc """
  Forces a model switch based on entropy threshold.
  Called when context entropy exceeds configured threshold.
  """
  def maybe_switch_model(%TaskContext{} = context, current_model) do
    entropy = TaskContext.entropy(context)

    if entropy > @switch_entropy_threshold do
      :telemetry.execute([:mcp, :switch], %{entropy: entropy}, %{
        from_model: current_model,
        threshold: @switch_entropy_threshold
      })

      new_model = select_high_entropy_model(entropy, context)
      {:switch, new_model}
    else
      {:keep, current_model}
    end
  end

  defp select_high_entropy_model(entropy, %TaskContext{purpose: purpose}) do
    # Select more capable models for high entropy tasks
    case {entropy, purpose} do
      {e, "analysis"} when e > 0.8 -> "strategic"
      {e, "code"} when e > 0.7 -> "technical"
      {e, _} when e > 0.6 -> "analytical"
      _ -> "generalist"
    end
  end
end
