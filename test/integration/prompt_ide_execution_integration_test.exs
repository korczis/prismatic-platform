defmodule PrismaticWeb.PromptIdeExecutionIntegrationTest do
  @moduledoc """
  Integration testing for Prompt IDE Execution Engine.

  Tests end-to-end prompt execution workflows, SSE consumer integration,
  context attachment system, plan analysis, and timeline replay functionality.
  """

  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias PrismaticWeb.{PromptIdeLive, SSEConsumer, Prompts.Renderer}
  alias PrismaticWeb.Prompts.{Executor, ExecutionSupervisor}
  alias PrismaticWeb.LLM.Orchestrator

  @moduletag :integration
  @moduletag :prompt_ide
  @test_timeout 30_000

  setup do
    # Subscribe to prompt execution events
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "prompts:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:events")
    :ok
  end

  describe "End-to-End Prompt Execution" do
    @tag timeout: @test_timeout
    test "complete prompt workflow from IDE to execution", %{conn: conn} do
      # 1. Mount Prompt IDE
      {:ok, view, html} = live(conn, ~p"/prompt-ide")

      # 2. Verify IDE interface
      assert html =~ "Prompt IDE"
      assert has_element?(view, "[data-test='prompt-editor']")
      assert has_element?(view, "[data-test='execute-button']")

      # 3. Update prompt content
      test_prompt = "Analyze this code and suggest improvements: def add(a, b), do: a + b"

      view
      |> element("[data-test='prompt-editor']")
      |> render_hook("prompt_changed", %{"content" => test_prompt})

      # 4. Analyze plan (dry-run)
      view
      |> element("[data-test='analyze-plan-button']")
      |> render_click()

      # 5. Verify plan analysis
      assert has_element?(view, "[data-test='execution-plan']")
      assert has_element?(view, "[data-test='plan-steps']")

      # 6. Execute prompt
      view
      |> element("[data-test='execute-button']")
      |> render_click()

      # 7. Verify execution started
      assert has_element?(view, "[data-test='execution-status'][data-status='running']")

      # 8. Wait for execution completion
      assert_eventually(view, "[data-test='execution-result']", 15_000)

      # 9. Verify result panel
      assert has_element?(view, "[data-test='result-content']")
      assert has_element?(view, "[data-test='execution-stats']")
    end

    @tag timeout: @test_timeout
    test "context attachment system integration" do
      # 1. Create test context attachments
      code_attachment = %{
        id: "code_1",
        type: "code",
        name: "Sample Module",
        content: "defmodule Sample do\n  def hello, do: \"world\"\nend"
      }

      state_attachment = %{
        id: "state_1",
        type: "state",
        name: "System State",
        content: %{active_processes: 42, memory_usage: "85MB"}
      }

      # 2. Test context attachment via Renderer
      prompt_with_context = """
      Review this code:
      {{CODE_CONTEXT}}

      Current system state:
      {{STATE_CONTEXT}}
      """

      variables = %{
        "CODE_CONTEXT" => code_attachment.content,
        "STATE_CONTEXT" => inspect(state_attachment.content)
      }

      {:ok, rendered} = Renderer.render(prompt_with_context, variables)

      # 3. Verify context integration
      assert rendered =~ "defmodule Sample"
      assert rendered =~ "active_processes: 42"

      # 4. Execute with context
      execution_request = %{
        messages: [%{role: "user", content: rendered}],
        agent: get_test_agent(),
        conversation_id: "context_test",
        track_cost: true
      }

      {:ok, result} = Orchestrator.chat_request(execution_request)
      assert is_binary(result.content)
    end
      prompt_with_context = """
      Review this code:
      {{CODE_CONTEXT}}

      Current system state:
      {{STATE_CONTEXT}}
      """

      variables = %{
        "CODE_CONTEXT" => code_attachment.content,
        "STATE_CONTEXT" => inspect(state_attachment.content)
      }

      {:ok, rendered} = Renderer.render(prompt_with_context, variables)

      # 3. Verify context integration
      assert rendered =~ "defmodule Sample"
      assert rendered =~ "active_processes: 42"

      # 4. Execute with context
      execution_request = %{
        messages: [%{role: "user", content: rendered}],
        agent: get_test_agent(),
        conversation_id: "context_test",
        track_cost: true
      }

      {:ok, result} = Orchestrator.chat_request(execution_request)
      assert is_binary(result.content)
    end
  end

  describe "SSE Consumer Integration" do
    @tag timeout: @test_timeout
    test "real-time execution updates via SSE" do
      # 1. Start execution that will generate SSE events
      execution_id = "sse_test_#{System.unique_integer()}"

      # 2. Start SSE consumer
      {:ok, consumer_pid} = SSEConsumer.start_link(execution_id)

      # 3. Simulate execution events
      events = [
        %{type: "execution.progress", data: %{progress: 25}},
        %{type: "execution.step_complete", data: %{step: 1}},
        %{type: "execution.progress", data: %{progress: 75}},
        %{type: "execution.complete", data: %{result: "Success"}}
      ]

      # 4. Publish events and verify reception
      for event <- events do
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:events",
          {:sse_event, Map.put(event, :execution_id, execution_id)}
        )

        assert_receive {:sse_event, received_event}, 2_000
        assert received_event.type == event.type
      end

      # 5. Cleanup
      SSEConsumer.stop(consumer_pid)
    end

    @tag timeout: @test_timeout
    test "SSE consumer handles connection failures and reconnection" do
      execution_id = "reconnect_test_#{System.unique_integer()}"

      # 1. Start consumer
      {:ok, consumer_pid} = SSEConsumer.start_link(execution_id)

      # 2. Simulate connection error
      send(consumer_pid, {:http_error, :connection_failed})

      # 3. Verify error handling
      assert_receive {:sse_error, _reason}, 2_000

      # 4. Consumer should attempt reconnection
      Process.sleep(1_000)
      assert Process.alive?(consumer_pid)

      # 5. Cleanup
      SSEConsumer.stop(consumer_pid)
    end
  end

  describe "Timeline and Replay" do
    @tag timeout: @test_timeout
    test "execution timeline tracking and replay functionality", %{conn: conn} do
      # 1. Mount IDE
      {:ok, view, _html} = live(conn, ~p"/prompt-ide")

      # 2. Execute multiple prompts to build timeline
      prompts = [
        "What is Elixir?",
        "Explain GenServers",
        "How does OTP work?"
      ]

      execution_ids = for prompt <- prompts do
        # Update prompt
        view
        |> element("[data-test='prompt-editor']")
        |> render_hook("prompt_changed", %{"content" => prompt})

        # Execute
        view
        |> element("[data-test='execute-button']")
        |> render_click()

        # Wait for completion
        assert_eventually(view, "[data-test='execution-result']", 10_000)

        # Extract execution ID from view state
        "exec_#{System.unique_integer()}"
      end

      # 3. Verify timeline contains all executions
      view
      |> element("[data-test='timeline-toggle']")
      |> render_click()

      assert has_element?(view, "[data-test='timeline-panel']")

      for execution_id <- execution_ids do
        assert has_element?(view, "[data-test='timeline-item'][data-execution-id='#{execution_id}']")
      end

      # 4. Test replay functionality
      first_execution = hd(execution_ids)

      view
      |> element("[data-test='timeline-item'][data-execution-id='#{first_execution}']")
      |> render_click()

      # 5. Verify replay loaded
      assert has_element?(view, "[data-test='replay-indicator']")
    end
  end

  describe "Performance and Resource Management" do
    @tag timeout: @test_timeout
    test "execution supervisor manages resources properly" do
      # 1. Get initial stats
      initial_stats = ExecutionSupervisor.get_execution_stats()
      initial_count = initial_stats.active_executions

      # 2. Start multiple executions
      tasks = for i <- 1..5 do
        Task.async(fn ->
          ExecutionSupervisor.start_execution(fn ->
            Process.sleep(1_000)
            {:ok, "Execution #{i} complete"}
          end, run_id: "test_#{i}")
        end)
      end

      # 3. Verify executions are tracked
      Process.sleep(100)
      active_stats = ExecutionSupervisor.get_execution_stats()
      assert active_stats.active_executions > initial_count

      # 4. Wait for completion
      Enum.each(tasks, &Task.await(&1, @test_timeout))

      # 5. Verify cleanup
      Process.sleep(2_000)
      final_stats = ExecutionSupervisor.get_execution_stats()
      assert final_stats.active_executions == initial_count
    end
  end

  # Helper functions

  defp get_test_agent do
    %{
      id: "test_agent",
      provider: :openai,
      model: "gpt-3.5-turbo",
      settings: %{"temperature" => 0.7}
    }
  end

  defp assert_eventually(view, selector, timeout \\ 1000) do
    start_time = System.monotonic_time(:millisecond)

    wait_loop = fn wait_fn ->
      if has_element?(view, selector) do
        :ok
      else
        now = System.monotonic_time(:millisecond)
        if now - start_time > timeout do
          flunk("Element #{selector} not found after #{timeout}ms")
        else
          Process.sleep(50)
          render(view)
          wait_fn.(wait_fn)
        end
      end
    end

    wait_loop.(wait_loop)
  end
end
