defmodule PrismaticPlatform.LLMAgentsTestHelpers do
  @moduledoc """
  Test helpers for LLM/Agent Domain E2E tests.

  Provides utilities for:
  - Agent lifecycle management
  - Workflow creation and execution
  - MCP server interaction
  - IR/PVM program loading
  - Mock service configuration
  """

  import Wallaby.Browser
  import Wallaby.Query

  alias PrismaticAgents
  alias PrismaticPlatform.MockServices.{LLMMocks, MCPMocks}

  @doc """
  Starts a test agent with the given configuration.

  ## Examples

      {:ok, pid} = start_test_agent(
        id: "test_agent",
        type: "osint",
        capabilities: ["osint", "data_gathering"]
      )
  """
  def start_test_agent(opts) do
    spec = %{
      id: Keyword.fetch!(opts, :id),
      type: Keyword.get(opts, :type, "test"),
      capabilities: Keyword.get(opts, :capabilities, []),
      config: Keyword.get(opts, :config, %{}),
      metadata: Keyword.get(opts, :metadata, %{})
    }

    PrismaticAgents.start_agent(spec)
  end

  @doc """
  Stops a test agent by ID.
  """
  def stop_test_agent(agent_id) do
    PrismaticAgents.stop_agent(agent_id)
  end

  @doc """
  Configures all LLM mocks for successful responses.

  ## Options

  - `:latency_ms` - Response latency in milliseconds (default: 200)
  - `:response_content` - Custom response content (default: auto-generated)
  - `:streaming` - Enable streaming mode (default: false)
  """
  def configure_llm_mocks_success(opts \\ []) do
    latency_ms = Keyword.get(opts, :latency_ms, 200)
    response_content = Keyword.get(opts, :response_content, "This is a helpful AI response.")
    streaming = Keyword.get(opts, :streaming, false)

    LLMMocks.configure_all_llm(
      scenario: :success,
      latency_ms: latency_ms,
      response_content: response_content,
      stream: streaming
    )
  end

  @doc """
  Configures all MCP mocks for successful responses.

  ## Options

  - `:latency_ms` - Response latency in milliseconds (default: 50)
  """
  def configure_mcp_mocks_success(opts \\ []) do
    latency_ms = Keyword.get(opts, :latency_ms, 50)

    MCPMocks.configure_all_mcp(
      scenario: :success,
      latency_ms: latency_ms
    )
  end

  @doc """
  Creates a test workflow with the given steps.

  ## Examples

      workflow = create_test_workflow(
        name: "Test Workflow",
        steps: [
          %{name: "Step 1", agent_pattern: "osint-*"},
          %{name: "Step 2", agent_pattern: "analysis-*"}
        ]
      )
  """
  def create_test_workflow(opts) do
    name = Keyword.fetch!(opts, :name)
    steps = Keyword.get(opts, :steps, [])
    dependencies = Keyword.get(opts, :dependencies, %{})

    %{
      name: name,
      description: Keyword.get(opts, :description),
      steps: steps,
      dependencies: dependencies,
      tags: Keyword.get(opts, :tags, [])
    }
  end

  @doc """
  Executes a workflow and waits for completion.

  ## Examples

      session
      |> execute_workflow_and_wait("workflow_id")
      |> assert_has(css(".workflow-status.completed"))
  """
  def execute_workflow_and_wait(session, workflow_id, timeout \\ 30_000) do
    session
    |> visit("/orchestrator/workflows/#{workflow_id}/execute")
    |> click(button("Execute"))
    |> wait_for(css(".workflow-status.completed"), timeout: timeout)
  end

  @doc """
  Verifies agent status on the dashboard.
  """
  def verify_agent_status(session, agent_id, expected_status) do
    session
    |> visit("/agents/dashboard")
    |> assert_has(css(".agent-card[data-agent-id='#{agent_id}']"))
    |> assert_has(css(".agent-status.#{expected_status}"))
  end

  @doc """
  Creates a blackboard entry via MCP.
  """
  def create_blackboard_entry(frame, key, value) do
    MCPMocks.prismatic_mcp_call("blackboard.put", %{
      frame: frame,
      key: key,
      value: value
    })
  end

  @doc """
  Loads an IR program from a fixture file.
  """
  def load_ir_fixture(filename) do
    fixture_path = Path.join(["test", "fixtures", "ir", filename])
    File.read!(fixture_path) |> Jason.decode!()
  end

  @doc """
  Loads PVM bytecode from a fixture file.
  """
  def load_pvm_fixture(filename) do
    fixture_path = Path.join(["test", "fixtures", "pvm", filename])
    File.read!(fixture_path)
  end

  @doc """
  Waits for LLM streaming to complete.
  """
  def wait_for_streaming_complete(session, timeout \\ 30_000) do
    session
    |> wait_for(css(".streaming-indicator.active"), timeout: 3000)
    |> wait_for(css(".response-complete"), timeout: timeout)
  end

  @doc """
  Fills in chat message and sends it.
  """
  def send_chat_message(session, message) do
    session
    |> fill_in(css("#message-input"), with: message)
    |> click(button("Send"))
  end

  @doc """
  Asserts that a workflow step is in the expected state.
  """
  def assert_step_status(session, step_name, status) do
    session
    |> assert_has(css(".step[data-step-name='#{step_name}'].#{status}"))
  end

  @doc """
  Gets the count of LLM requests made during the test.
  """
  def llm_request_count do
    openai_count = length(LLMMocks.openai_requests())
    anthropic_count = length(LLMMocks.anthropic_requests())
    ollama_count = length(LLMMocks.ollama_requests())

    %{
      openai: openai_count,
      anthropic: anthropic_count,
      ollama: ollama_count,
      total: openai_count + anthropic_count + ollama_count
    }
  end

  @doc """
  Gets the count of MCP requests made during the test.
  """
  def mcp_request_count do
    prismatic_count = length(MCPMocks.prismatic_mcp_requests())
    github_count = length(MCPMocks.github_mcp_requests())
    postgres_count = length(MCPMocks.postgres_mcp_requests())
    memory_count = length(MCPMocks.memory_mcp_requests())

    %{
      prismatic: prismatic_count,
      github: github_count,
      postgres: postgres_count,
      memory: memory_count,
      total: prismatic_count + github_count + postgres_count + memory_count
    }
  end

  @doc """
  Clears all mock service request logs.
  """
  def clear_all_mock_requests do
    LLMMocks.clear_all_llm_requests()
    MCPMocks.clear_all_mcp_requests()
  end

  @doc """
  Asserts that an agent has processed the expected number of tasks.
  """
  def assert_agent_task_count(agent_id, expected_count) do
    {:ok, metrics} = PrismaticAgents.get_metrics(agent_id)
    assert metrics.task_count == expected_count
  end

  @doc """
  Asserts that a workflow execution time is within acceptable bounds.
  """
  def assert_execution_time(session, min_ms, max_ms) do
    execution_time = session
      |> find(css(".execution-time"))
      |> Element.text()
      |> String.replace(~r/[^\d]/, "")
      |> String.to_integer()

    assert execution_time >= min_ms, "Execution time #{execution_time}ms < minimum #{min_ms}ms"
    assert execution_time <= max_ms, "Execution time #{execution_time}ms > maximum #{max_ms}ms"

    session
  end

  @doc """
  Simulates parallel agent execution by starting multiple tasks.
  """
  def simulate_parallel_execution(agent_ids, task_count) do
    tasks = for _i <- 1..task_count, agent_id <- agent_ids do
      Task.async(fn ->
        PrismaticAgents.execute_task(agent_id, %{
          type: "test_task",
          data: %{timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
        })
      end)
    end

    Task.await_many(tasks, :timer.seconds(30))
  end

  @doc """
  Creates a test chat session with messages.
  """
  def create_chat_session_with_messages(user, messages) do
    {:ok, session} = PrismaticWeb.LLM.ChatSession.create(user)

    Enum.each(messages, fn message ->
      PrismaticWeb.LLM.ChatSession.send_message(session.id, message)
    end)

    session
  end

  @doc """
  Verifies MCP blackboard state matches expected value.
  """
  def verify_blackboard_state(frame, key, expected_value) do
    {:ok, response} = MCPMocks.prismatic_mcp_call("blackboard.get", %{
      frame: frame,
      key: key
    })

    assert response.result.value == expected_value
  end
end
