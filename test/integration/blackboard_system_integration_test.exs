defmodule PrismaticWeb.BlackboardSystemIntegrationTest do
  @moduledoc """
  Integration testing for Blackboard System.

  Tests frame management, Knowledge Source system, activation engine,
  real-time visualization, performance metrics, and memory integration.
  """

  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest

  alias Prismatic.Blackboard
  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.{BlackboardFramesLive, BlackboardLive}

  @moduletag :integration
  @moduletag :blackboard
  @test_timeout 30_000

  setup_all do
    # Ensure Blackboard is running
    {:ok, _} = start_supervised(Prismatic.Blackboard)
    :ok
  end

  setup do
    # Subscribe to Blackboard events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")

    # Clear Blackboard state
    try do
      Blackboard.clear_all_frames()
    rescue
      _ -> :ok
    end

    :ok
  end

  describe "Frame Management Integration" do
    @tag timeout: @test_timeout
    test "complete frame lifecycle with real-time updates", %{conn: conn} do
      # 1. Mount Blackboard dashboard
      {:ok, view, html} = live(conn, ~p"/blackboard")

      # 2. Verify dashboard interface
      assert html =~ "Blackboard Dashboard"
      assert has_element?(view, "[data-test='frame-count']")

      # 3. Create frame via API
      frame = %{
        id: "integration_test_frame",
        type: :hypothesis,
        content: %{
          hypothesis: "Integration testing validates system reliability",
          confidence: 0.8,
          evidence: ["automated testing", "real-time monitoring"]
        },
        metadata: %{
          source: "integration_test",
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      }

      :ok = Blackboard.post_frame(frame)

      # 4. Verify frame appears in dashboard
      assert_eventually(view, "[data-test='frame-item'][data-frame-id='integration_test_frame']", 2_000)

      # 5. Update frame
      updated_content = %{
        hypothesis: "Integration testing validates system reliability",
        confidence: 0.95,
        evidence: ["automated testing", "real-time monitoring", "live validation"]
      }

      :ok = Blackboard.update_frame("integration_test_frame", %{content: updated_content})

      # 6. Verify real-time update in UI
      assert_eventually(view, "[data-confidence='0.95']", 2_000)

      # 7. Test frame filtering
      view
      |> element("[data-test='filter-input']")
      |> render_hook("input", %{"value" => "integration"})

      assert has_element?(view, "[data-frame-id='integration_test_frame']")

      # 8. Clear filter
      view
      |> element("[data-test='filter-input']")
      |> render_hook("input", %{"value" => ""})
    end

    @tag timeout: @test_timeout
    test "Knowledge Source activation and monitoring" do
      # 1. Register test Knowledge Source
      :ok = Blackboard.register_ks(TestKnowledgeSource)

      # 2. Verify KS registration
      ks_list = Blackboard.list_knowledge_sources()
      assert Enum.any?(ks_list, &(&1.module == TestKnowledgeSource))

      # 3. Post frame that should trigger KS
      trigger_frame = %{
        id: "ks_trigger_frame",
        type: :data,
        content: %{
          data_type: "test_data",
          value: 42,
          requires_processing: true
        }
      }

      :ok = Blackboard.post_frame(trigger_frame)

      # 4. Verify KS activation
      assert_receive {:ks_activated, TestKnowledgeSource, _frame}, 5_000

      # 5. Verify response frame was created
      frames = Blackboard.list_frames()
      response_frame = Enum.find(frames, fn frame ->
        frame.type == :analysis && frame.metadata[:knowledge_source] == TestKnowledgeSource
      end)

      assert response_frame != nil
      assert response_frame.content.analysis =~ "Test KS processed data: 42"

      # 6. Verify telemetry events
      assert_receive {:telemetry_event, [:prismatic, :blackboard, :ks, :activated], _measurements, _metadata}, 2_000
    end
  end

  describe "Performance Metrics Integration" do
    @tag timeout: @test_timeout
    test "Chart.js integration with real-time metrics", %{conn: conn} do
      # 1. Mount Blackboard performance dashboard
      {:ok, view, html} = live(conn, ~p"/blackboard/performance")

      # 2. Verify Chart.js integration
      assert html =~ "chart"
      assert has_element?(view, "[data-test='performance-chart']")
      assert has_element?(view, "[phx-hook='Chart']")

      # 3. Generate activity to create metrics
      for i <- 1..10 do
        frame = %{
          id: "metrics_frame_#{i}",
          type: :data,
          content: %{value: i * 10}
        }

        :ok = Blackboard.post_frame(frame)
      end

      # 4. Verify metrics update
      assert_eventually(view, "[data-test='frame-count'][data-count='10']", 3_000)

      # 5. Test chart data updates
      view
      |> element("[data-test='refresh-metrics']")
      |> render_click()

      # 6. Verify chart hook receives data
      assert_receive {:chart_data_updated, _data}, 2_000
    end

    @tag timeout: @test_timeout
    test "real-time visualization updates" do
      # 1. Subscribe to frame events
      {:ok, _ref} = Blackboard.subscribe(:all)

      # 2. Create frames with different types
      frame_types = [:hypothesis, :data, :goal, :plan, :result]

      for {type, i} <- Enum.with_index(frame_types, 1) do
        frame = %{
          id: "viz_frame_#{i}",
          type: type,
          content: %{
            description: "Visualization test frame #{i}",
            value: i * 20
          }
        }

        :ok = Blackboard.post_frame(frame)

        # 3. Verify subscription notification
        assert_receive {:blackboard_update, ^type, _frame}, 1_000
      end

      # 4. Verify frame distribution
      stats = Blackboard.get_stats()
      assert stats.total_frames >= 5
      assert stats.frame_types |> Map.values() |> Enum.sum() >= 5
    end
  end

  describe "Memory Integration with LLM Hub" do
    @tag timeout: @test_timeout
    test "BlackboardBridge integration with agent memories" do
      # 1. Create test agent memory scope
      agent_id = "test_agent_#{System.unique_integer()}"
      scope = {:agent_memory, agent_id}

      # 2. Store facts via BlackboardBridge
      facts = [
        %{
          type: :personal_info,
          content: "User prefers technical explanations",
          confidence: 0.9,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          type: :preference,
          content: "User works with Elixir and Phoenix",
          confidence: 0.95,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      for fact <- facts do
        :ok = BlackboardBridge.put_fact(scope, fact)
      end

      # 3. Retrieve facts
      {:ok, retrieved_facts} = BlackboardBridge.list_facts(scope)

      assert length(retrieved_facts) == 2
      assert Enum.any?(retrieved_facts, &(&1.content =~ "technical explanations"))
      assert Enum.any?(retrieved_facts, &(&1.content =~ "Elixir"))

      # 4. Test fact filtering
      {:ok, preference_facts} = BlackboardBridge.list_facts(scope, %{type: :preference})
      assert length(preference_facts) == 1
      assert hd(preference_facts).content =~ "Elixir"

      # 5. Clear scope
      :ok = BlackboardBridge.clear_facts(scope)
      {:ok, cleared_facts} = BlackboardBridge.list_facts(scope)
      assert Enum.empty?(cleared_facts)
    end

    @tag timeout: @test_timeout
    test "thread summarization and Blackboard storage" do
      # 1. Create test thread data
      thread_id = "test_thread_#{System.unique_integer()}"

      thread_messages = [
        %{role: "user", content: "What is machine learning?"},
        %{role: "assistant", content: "Machine learning is a subset of AI..."},
        %{role: "user", content: "How does supervised learning work?"},
        %{role: "assistant", content: "Supervised learning uses labeled data..."}
      ]

      # 2. Generate summary via BlackboardBridge
      {:ok, summary} = BlackboardBridge.summarize_thread(thread_id, %{
        messages: thread_messages,
        max_length: 200,
        focus: "key_concepts"
      })

      # 3. Verify summary structure
      assert %{
        thread_id: ^thread_id,
        summary: summary_text,
        key_concepts: concepts,
        confidence: confidence
      } = summary

      assert is_binary(summary_text)
      assert is_list(concepts)
      assert is_number(confidence)
      assert confidence >= 0.0 and confidence <= 1.0

      # 4. Verify summary was stored in Blackboard
      frames = Blackboard.list_frames()
      summary_frame = Enum.find(frames, fn frame ->
        frame.type == :thread_summary && frame.metadata.thread_id == thread_id
      end)

      assert summary_frame != nil
      assert summary_frame.content.summary == summary_text
    end
  end

  # Helper functions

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
          render(view)
          wait_fn.(wait_fn)
        end
      end
    end

    wait_loop.(wait_loop)
  end
end

# Test Knowledge Source for Blackboard integration testing
defmodule TestKnowledgeSource do
  @behaviour Prismatic.Blackboard.KnowledgeSource

  def can_activate?(frame) do
    frame.type == :data &&
    frame.content[:data_type] == "test_data" &&
    frame.content[:requires_processing] == true
  end

  def activate(frame) do
    # Send activation signal for test verification
    send(self(), {:ks_activated, __MODULE__, frame})

    # Process the frame and create response
    response_frame = %{
      id: "ks_response_#{frame.id}",
      type: :analysis,
      content: %{
        original_frame: frame.id,
        analysis: "Test KS processed data: #{frame.content.value}",
        confidence: 0.9,
        processing_time_ms: 100
      },
      metadata: %{
        knowledge_source: __MODULE__,
        processed_at: DateTime.truncate(DateTime.utc_now(), :second),
        activation_trigger: frame.type
      }
    }

    {:ok, response_frame}
  end

  def get_info do
    %{
      name: "Test Knowledge Source",
      description: "Knowledge source for integration testing",
      version: "1.0.0",
      capabilities: [:data_processing, :analysis, :real_time_processing],
      activation_patterns: [:data_with_test_type]
    }
  end
end
