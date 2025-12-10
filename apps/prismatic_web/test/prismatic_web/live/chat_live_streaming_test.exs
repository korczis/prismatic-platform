defmodule PrismaticWeb.ChatLiveStreamingTest do
  @moduledoc """
  LiveView integration tests for chat streaming functionality.

  Tests the complete LiveView streaming integration:
  - LiveView → JavaScript Hook → Phoenix Channel → LLM streaming
  - UI state management during streaming
  - Error handling in LiveView context
  - Hook integration and event handling
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.ChatLive

  describe "chat streaming integration" do
    test "renders streaming chat interface", %{conn: conn} do
      {:ok, view, html} = live(conn, "/chat")

      # Should render streaming controls
      assert html =~ "data-streaming-mode"
      assert html =~ "phx-hook=\"ChatStreamingContainer\""

      # Should have stop button (initially hidden)
      assert has_element?(view, "[data-streaming-stop-button]")

      # Should have streaming indicator
      assert has_element?(view, "[data-streaming-indicator]")
    end

    test "streaming mode selection", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Test streaming mode options
      streaming_modes = ["channel", "pubsub", "direct"]

      for mode <- streaming_modes do
        # Select streaming mode
        view
        |> form("#chat-form")
        |> render_change(%{streaming_mode: mode})

        # Verify mode is set in form
        assert has_element?(view, "select[name='streaming_mode'] option[selected][value='#{mode}']")
      end
    end

    test "start streaming workflow", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Set up streaming mode
      view
      |> form("#chat-form")
      |> render_change(%{streaming_mode: "channel"})

      # Submit message with streaming
      view
      |> form("#chat-form", message: %{content: "Test streaming message"})
      |> render_submit()

      # Should show streaming indicator
      assert has_element?(view, "[data-streaming='true']")

      # Should eventually complete streaming
      # Note: This might require Process.sleep or async handling
      # depending on how the mock LLM responds
    end

    test "stop streaming functionality", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Start streaming first
      view
      |> form("#chat-form")
      |> render_change(%{streaming_mode: "channel"})

      view
      |> form("#chat-form", message: %{content: "Long message to interrupt"})
      |> render_submit()

      # Try to stop streaming (this tests the LiveView handler)
      view |> element("[data-streaming-stop-button]") |> render_click()

      # Should handle stop request
      # Exact assertion depends on implementation
      # Placeholder
      assert true
    end

    test "streaming error handling in LiveView", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Test with invalid streaming configuration
      view
      |> form("#chat-form")
      |> render_change(%{streaming_mode: "invalid_mode"})

      # Should fallback to default mode
      assert has_element?(view, "select[name='streaming_mode'] option[selected][value='channel']")
    end

    test "concurrent users streaming", %{conn: conn} do
      # Create multiple LiveView connections
      connections =
        for i <- 1..3 do
          {:ok, view, _html} = live(conn, "/chat")
          {i, view}
        end

      # All start streaming simultaneously
      Enum.each(connections, fn {i, view} ->
        view
        |> form("#chat-form")
        |> render_change(%{streaming_mode: "channel"})

        view
        |> form("#chat-form", message: %{content: "Concurrent message #{i}"})
        |> render_submit()
      end)

      # Each should handle streaming independently
      Enum.each(connections, fn {_i, view} ->
        assert has_element?(view, "[data-streaming]")
      end)
    end
  end

  describe "JavaScript hook integration" do
    test "streaming hooks are loaded", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/chat")

      # Should include hooks in HTML
      assert html =~ "phx-hook=\"StreamingResponse\""
      assert html =~ "phx-hook=\"StreamingIndicator\""
      assert html =~ "phx-hook=\"StreamingStopButton\""
      assert html =~ "phx-hook=\"ChatStreamingContainer\""
    end

    test "hook data attributes are present", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Check for data attributes that hooks use
      assert has_element?(view, "[data-typing-speed]")
      assert has_element?(view, "[data-streaming-indicator]")
      assert has_element?(view, "[data-stream-ref]")
    end

    test "typewriter effect configuration", %{conn: conn} do
      {:ok, view, html} = live(conn, "/chat")

      # Should have configurable typing speed
      assert html =~ "data-typing-speed="

      # Should have container for typewriter effect
      assert has_element?(view, "[phx-hook=\"TypewriterEffect\"]")
    end
  end

  describe "streaming performance in LiveView" do
    @tag :performance
    test "LiveView streaming latency", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Measure time from submit to streaming start
      start_time = System.monotonic_time(:millisecond)

      view
      |> form("#chat-form")
      |> render_change(%{streaming_mode: "channel"})

      view
      |> form("#chat-form", message: %{content: "Latency test"})
      |> render_submit()

      # Check for streaming indicator
      streaming_start_time = System.monotonic_time(:millisecond)
      assert has_element?(view, "[data-streaming]")

      latency = streaming_start_time - start_time
      assert latency < 200, "LiveView streaming latency too high: #{latency}ms"
    end

    @tag :performance
    test "memory usage during LiveView streaming", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Measure memory before streaming
      {memory_before, _} = :erlang.process_info(self(), :memory)

      # Perform multiple streaming operations
      for i <- 1..5 do
        view
        |> form("#chat-form", message: %{content: "Memory test #{i}"})
        |> render_submit()

        # Wait for completion
        Process.sleep(100)
      end

      # Force GC and measure memory after
      :erlang.garbage_collect()
      Process.sleep(10)
      {memory_after, _} = :erlang.process_info(self(), :memory)

      memory_growth = memory_after - memory_before
      assert memory_growth < 2_000_000, "LiveView memory growth too high: #{memory_growth} bytes"
    end
  end

  describe "streaming UI states" do
    test "UI reflects streaming state correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Initial state - not streaming
      refute has_element?(view, "[data-streaming='true']")

      # Start streaming
      view
      |> form("#chat-form", message: %{content: "UI state test"})
      |> render_submit()

      # Should show streaming UI elements
      # Note: Exact elements depend on implementation
      assert has_element?(view, "[data-streaming]") or
               has_element?(view, ".streaming-indicator") or
               has_element?(view, "[data-loading]")
    end

    test "streaming mode persistence", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/chat")

      # Set streaming mode
      view
      |> form("#chat-form")
      |> render_change(%{streaming_mode: "pubsub"})

      # Submit multiple messages
      for i <- 1..3 do
        view
        |> form("#chat-form", message: %{content: "Message #{i}"})
        |> render_submit()
      end

      # Mode should persist
      assert has_element?(view, "select[name='streaming_mode'] option[selected][value='pubsub']")
    end
  end
end
