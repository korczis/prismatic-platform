defmodule PrismaticWeb.Prompts.Adapters.AgentAdapter do
  @moduledoc """
  Agent execution adapter for the Prompt Hub system.

  This adapter executes prompts through individual agents with capability validation,
  context management, and specialized execution strategies for different agent types.

  ## Agent Types

  - **Reasoning Agents**: Complex problem-solving and analysis
  - **Tool Agents**: Integration with external tools and APIs
  - **Memory Agents**: Context-aware agents with persistent memory
  - **Specialist Agents**: Domain-specific expertise (legal, medical, technical)

  ## Agent-Specific Options

  - `:agent_id` - Unique identifier for the target agent
  - `:capabilities` - Required capabilities for execution
  - `:context` - Execution context and memory state
  - `:tools` - Available tools for the agent
  - `:memory_scope` - Memory access scope (session, user, global)
  - `:reasoning_depth` - Depth of reasoning for complex tasks
  - `:tool_timeout` - Timeout for individual tool calls

  ## Capability Validation

  The adapter validates that the target agent has the required capabilities:

  - **Text Processing**: Basic text understanding and generation
  - **Reasoning**: Logical reasoning and problem-solving
  - **Tool Usage**: Ability to use external tools
  - **Memory Access**: Access to persistent memory
  - **Code Generation**: Programming and code analysis
  - **Data Analysis**: Statistical and data processing capabilities

  ## Examples

      # Execute with a reasoning agent
      {:ok, result} = AgentAdapter.execute(prompt, %{
        mode: :sync,
        agent_id: "reasoning-agent-001",
        capabilities: [:reasoning, :text_processing],
        context: %{domain: "legal", complexity: :high},
        timeout: 120_000,
        run_id: "run_123"
      })

      # Stream execution with tool agent
      {:ok, %{stream_ref: ref}} = AgentAdapter.execute(prompt, %{
        mode: :stream,
        agent_id: "tool-agent-002",
        capabilities: [:tool_usage, :web_search],
        tools: ["web_search", "calculator", "file_reader"],
        timeout: 180_000,
        run_id: "run_456"
      })

  """

  @behaviour PrismaticWeb.Prompts.Executor

  alias PrismaticWeb.Prompts.Executor

  require Logger

  @supported_capabilities [
    :text_processing,
    :reasoning,
    :tool_usage,
    :memory_access,
    :code_generation,
    :data_analysis,
    :web_search,
    :file_operations,
    :image_processing,
    :audio_processing
  ]

  @default_options %{
    reasoning_depth: :medium,
    memory_scope: :session,
    tool_timeout: 30_000,
    max_tool_calls: 10
  }

  @impl true
  def execute(rendered_text, opts) when is_binary(rendered_text) and is_map(opts) do
    start_time = System.monotonic_time(:millisecond)

    with :ok <- Executor.validate_common_options(opts),
         :ok <- validate_agent_options(opts),
         {:ok, agent_info} <- get_agent_info(opts.agent_id),
         :ok <- validate_agent_capabilities(agent_info, opts) do
      run_id = opts.run_id

      Executor.publish_event(run_id, :start, %{
        agent_id: opts.agent_id,
        capabilities: Map.get(opts, :capabilities, [])
      })

      case opts.mode do
        :sync -> execute_sync(rendered_text, opts, agent_info, start_time)
        :stream -> execute_stream(rendered_text, opts, agent_info, start_time)
      end
    else
      {:error, reason} ->
        Logger.error("Agent adapter validation failed: #{inspect(reason)}")
        Executor.error_result(:invalid_input, reason)
    end
  end

  def execute(_, _), do: Executor.error_result(:invalid_input, "Invalid input parameters")

  @impl true
  def get_info do
    %{
      name: "Agent Execution Adapter",
      type: :agent,
      status: get_adapter_status(),
      capabilities: [:sync_execution, :stream_execution, :capability_validation, :context_management],
      config: %{
        supported_capabilities: @supported_capabilities,
        default_options: @default_options
      },
      health: get_health_status()
    }
  end

  @impl true
  def validate_options(opts) when is_map(opts) do
    with :ok <- Executor.validate_common_options(opts) do
      validate_agent_options(opts)
    end
  end

  def validate_options(_), do: {:error, "Options must be a map"}

  # Private functions

  defp execute_sync(rendered_text, opts, agent_info, start_time) do
    run_id = opts.run_id

    try do
      # INTEGRATION_SEAM: Prismatic.Agents.execute(agent_id, prompt, vars)
      # This is where we would integrate with the actual agent system
      case mock_agent_execute(rendered_text, opts, agent_info) do
        {:ok, response} ->
          end_time = System.monotonic_time(:millisecond)
          latency_ms = end_time - start_time

          usage = %{
            tokens: Map.get(response, :tokens_used, 0),
            cost: calculate_agent_cost(response, opts),
            latency_ms: latency_ms
          }

          Executor.publish_event(run_id, :complete, %{usage: usage})
          Executor.publish_event(run_id, :stats, usage)

          Executor.sync_result(response.output, run_id, usage)

        {:error, reason} ->
          Executor.publish_event(run_id, :error, %{reason: reason})
          handle_agent_error(reason, opts)
      end
    rescue
      error ->
        Logger.error("Agent execution failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
        Executor.error_result(:internal_error, "Agent execution failed: #{Exception.message(error)}")
    end
  end

  defp execute_stream(rendered_text, opts, agent_info, start_time) do
    run_id = opts.run_id

    try do
      # Create a supervised task for streaming execution
      task_supervisor = PrismaticWeb.Prompts.ExecutionSupervisor
      stream_ref = make_ref()

      task =
        Task.Supervisor.async_nolink(task_supervisor, fn ->
          stream_agent_execute(rendered_text, opts, agent_info, stream_ref, start_time)
        end)

      # Set up timeout monitoring
      timeout_ref = Process.send_after(self(), {:stream_timeout, stream_ref}, opts.timeout)

      # Store task and timeout references for cleanup
      Process.put({:stream_task, stream_ref}, {task, timeout_ref})

      Executor.stream_result(stream_ref, run_id)
    rescue
      error ->
        Logger.error("Agent stream setup failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
        Executor.error_result(:internal_error, "Agent stream setup failed: #{Exception.message(error)}")
    end
  end

  defp stream_agent_execute(rendered_text, opts, agent_info, stream_ref, start_time) do
    run_id = opts.run_id

    try do
      # INTEGRATION_SEAM: Prismatic.Agents.stream_execute(agent_id, prompt, vars, stream_callback)
      # This is where we would integrate with the actual streaming agent system
      mock_stream_agent_execute(rendered_text, opts, agent_info, stream_ref, start_time)
    rescue
      error ->
        Logger.error("Agent stream execution failed: #{Exception.message(error)}")
        Executor.publish_event(run_id, :error, %{reason: :internal_error, details: Exception.message(error)})
    end
  end

  defp validate_agent_options(opts) do
    with :ok <- validate_agent_id(opts),
         :ok <- validate_capabilities(opts) do
      validate_context(opts)
    end
  end

  defp validate_agent_id(%{agent_id: agent_id}) when is_binary(agent_id) and byte_size(agent_id) > 0, do: :ok
  defp validate_agent_id(%{agent_id: agent_id}), do: {:error, "Invalid agent_id: #{inspect(agent_id)}"}
  defp validate_agent_id(_), do: {:error, "Missing required option: agent_id"}

  defp validate_capabilities(%{capabilities: caps}) when is_list(caps) do
    invalid_caps = caps -- @supported_capabilities

    if Enum.empty?(invalid_caps) do
      :ok
    else
      {:error, "Unsupported capabilities: #{inspect(invalid_caps)}"}
    end
  end

  defp validate_capabilities(%{capabilities: caps}), do: {:error, "Capabilities must be a list, got: #{inspect(caps)}"}
  # Capabilities are optional
  defp validate_capabilities(_), do: :ok

  defp validate_context(%{context: context}) when is_map(context), do: :ok
  defp validate_context(%{context: context}), do: {:error, "Context must be a map, got: #{inspect(context)}"}
  # Context is optional
  defp validate_context(_), do: :ok

  defp get_agent_info(agent_id) do
    # INTEGRATION_SEAM: This would fetch actual agent information
    # from the Prismatic agent registry
    case mock_get_agent_info(agent_id) do
      {:ok, agent_info} -> {:ok, agent_info}
      {:error, reason} -> {:error, "Agent not found: #{reason}"}
    end
  end

  defp validate_agent_capabilities(agent_info, opts) do
    required_caps = Map.get(opts, :capabilities, [])
    agent_caps = Map.get(agent_info, :capabilities, [])

    missing_caps = required_caps -- agent_caps

    if Enum.empty?(missing_caps) do
      :ok
    else
      {:error, "Agent #{opts.agent_id} missing required capabilities: #{inspect(missing_caps)}"}
    end
  end

  defp mock_get_agent_info(agent_id) do
    # Mock agent registry - replace with actual agent system integration
    case agent_id do
      "reasoning-agent-001" ->
        {:ok,
         %{
           id: agent_id,
           name: "Advanced Reasoning Agent",
           type: :reasoning,
           capabilities: [:text_processing, :reasoning, :code_generation],
           status: :active,
           load: 0.3
         }}

      "tool-agent-002" ->
        {:ok,
         %{
           id: agent_id,
           name: "Tool Integration Agent",
           type: :tool,
           capabilities: [:text_processing, :tool_usage, :web_search, :file_operations],
           status: :active,
           load: 0.5
         }}

      "memory-agent-003" ->
        {:ok,
         %{
           id: agent_id,
           name: "Memory-Enhanced Agent",
           type: :memory,
           capabilities: [:text_processing, :memory_access, :reasoning],
           status: :active,
           load: 0.2
         }}

      _ ->
        {:error, "Agent not found"}
    end
  end

  defp mock_agent_execute(rendered_text, opts, agent_info) do
    # Mock implementation for testing - replace with actual agent integration
    # Simulate agent processing time
    Process.sleep(200)

    case agent_info.type do
      :reasoning ->
        {:ok,
         %{
           output:
             "Reasoning agent analysis of: #{String.slice(rendered_text, 0, 50)}...\n\nAfter careful consideration, the key insights are...",
           tokens_used: 250,
           reasoning_steps: 5,
           confidence: 0.85,
           agent_id: opts.agent_id
         }}

      :tool ->
        {:ok,
         %{
           output:
             "Tool agent processed: #{String.slice(rendered_text, 0, 50)}...\n\nUsed tools: web_search, calculator\nResults: ...",
           tokens_used: 180,
           tools_used: ["web_search", "calculator"],
           tool_calls: 3,
           agent_id: opts.agent_id
         }}

      :memory ->
        {:ok,
         %{
           output:
             "Memory agent response to: #{String.slice(rendered_text, 0, 50)}...\n\nBased on previous context and memory...",
           tokens_used: 200,
           memory_accessed: true,
           context_used: Map.get(opts, :context, %{}),
           agent_id: opts.agent_id
         }}

      _ ->
        {:ok,
         %{
           output: "Agent response to: #{String.slice(rendered_text, 0, 50)}...",
           tokens_used: 150,
           agent_id: opts.agent_id
         }}
    end
  end

  defp mock_stream_agent_execute(rendered_text, opts, agent_info, stream_ref, start_time) do
    run_id = opts.run_id

    # Mock streaming response - replace with actual agent streaming
    chunks =
      case agent_info.type do
        :reasoning ->
          [
            "Analyzing the prompt: ",
            "#{String.slice(rendered_text, 0, 30)}...\n\n",
            "Step 1: Understanding the context...\n",
            "Step 2: Applying reasoning frameworks...\n",
            "Step 3: Synthesizing conclusions...\n",
            "Final analysis: Based on the reasoning process..."
          ]

        :tool ->
          [
            "Processing with tools: ",
            "#{String.slice(rendered_text, 0, 30)}...\n\n",
            "Calling web_search tool...\n",
            "Search results obtained.\n",
            "Calling calculator tool...\n",
            "Calculations complete.\n",
            "Final result: Combined tool outputs..."
          ]

        _ ->
          [
            "Agent processing: ",
            "#{String.slice(rendered_text, 0, 30)}...\n\n",
            "Analyzing request...\n",
            "Generating response...\n",
            "Response complete."
          ]
      end

    Enum.each(chunks, fn chunk ->
      # Simulate agent processing delay
      Process.sleep(300)
      Executor.publish_event(run_id, :chunk, %{content: chunk, stream_ref: stream_ref})
    end)

    end_time = System.monotonic_time(:millisecond)
    latency_ms = end_time - start_time

    usage = %{
      tokens: 200,
      cost: 0.001,
      latency_ms: latency_ms
    }

    Executor.publish_event(run_id, :complete, %{usage: usage, stream_ref: stream_ref})
    Executor.publish_event(run_id, :stats, usage)
  end

  defp calculate_agent_cost(response, opts) do
    # Mock cost calculation - replace with actual agent pricing
    tokens = Map.get(response, :tokens_used, 0)

    base_cost_per_token =
      case Map.get(opts, :agent_id, "") do
        # Higher cost for reasoning
        "reasoning-agent-" <> _ -> 0.00005
        # Medium cost for tool usage
        "tool-agent-" <> _ -> 0.00003
        # Base cost
        _ -> 0.00001
      end

    tokens * base_cost_per_token
  end

  defp handle_agent_error(reason, opts) do
    case reason do
      :agent_unavailable -> Executor.error_result(:service_unavailable, "Agent #{opts.agent_id} is unavailable")
      :capability_missing -> Executor.error_result(:invalid_input, "Agent lacks required capabilities")
      :context_invalid -> Executor.error_result(:invalid_input, "Invalid execution context")
      :tool_failure -> Executor.error_result(:internal_error, "Agent tool execution failed")
      :memory_error -> Executor.error_result(:internal_error, "Agent memory access failed")
      _ -> Executor.error_result(:internal_error, "Agent error: #{inspect(reason)}")
    end
  end

  defp get_adapter_status do
    # Check if agent system is available
    # This would ping actual agent registry in production
    :available
  end

  defp get_health_status do
    %{
      last_check: DateTime.utc_now(),
      response_time_ms: 200,
      error_rate: 0.01
    }
  end

  # INTEGRATION_SEAM: External systems can extend this adapter to support additional
  # agent types or specialized execution patterns by implementing custom agent handlers.
end
