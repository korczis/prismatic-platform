defmodule PrismaticWeb.AiAssistantLiveTest do
  @moduledoc """
  Tests for the AI Assistant LiveView with AgentCoordinator integration.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.AIAssistant.AgentCoordinator

  setup do
    # Start AgentCoordinator if not already started
    case GenServer.whereis(AgentCoordinator) do
      nil ->
        {:ok, _pid} = start_supervised(AgentCoordinator)

      _pid ->
        :ok
    end

    :ok
  end

  describe "mount/3" do
    test "renders the AI Assistant page", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ai-assistant")

      assert html =~ "AI Assistant"
      assert html =~ "Mode:"
      assert html =~ "Provider:"
      assert has_element?(view, "select[name='type']")
      assert has_element?(view, "select[name='provider']")
    end

    test "initializes with default agent type and provider", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view.assigns.agent_type == :conversation
      assert view.assigns.current_provider == :anthropic
      assert view.assigns.messages == []
      assert view.assigns.streaming == false
    end

    test "generates unique session ID", %{conn: conn} do
      {:ok, view1, _html} = live(conn, "/ai-assistant")
      {:ok, view2, _html} = live(conn, "/ai-assistant")

      assert view1.assigns.session_id != view2.assigns.session_id
      assert String.starts_with?(view1.assigns.session_id, "session_")
    end

    test "initializes provider health status", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert is_map(view.assigns.provider_health)
      assert Map.has_key?(view.assigns.provider_health, :anthropic)
      assert Map.has_key?(view.assigns.provider_health, :openai)
      assert Map.has_key?(view.assigns.provider_health, :ollama)
      assert Map.has_key?(view.assigns.provider_health, :lmstudio)
    end
  end

  describe "agent type selection" do
    test "changes agent type when selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view.assigns.agent_type == :conversation

      view
      |> element("select[name='type']")
      |> render_change(%{"type" => "analysis"})

      assert view.assigns.agent_type == :analysis
    end

    test "supports all agent types", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      agent_types = [:conversation, :analysis, :task_execution, :society_delegation]

      for agent_type <- agent_types do
        view
        |> element("select[name='type']")
        |> render_change(%{"type" => Atom.to_string(agent_type)})

        assert view.assigns.agent_type == agent_type
      end
    end
  end

  describe "provider selection" do
    test "changes provider when selected", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view.assigns.current_provider == :anthropic

      view
      |> element("select[name='provider']")
      |> render_change(%{"provider" => "openai"})

      assert view.assigns.current_provider == :openai
    end

    test "supports all providers", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      providers = [:anthropic, :openai, :ollama, :lmstudio]

      for provider <- providers do
        view
        |> element("select[name='provider']")
        |> render_change(%{"provider" => Atom.to_string(provider)})

        assert view.assigns.current_provider == provider
      end
    end

    test "displays provider health indicators", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-assistant")

      # Health indicators should be present (✓, ⚠, ✗, or ?)
      assert html =~ ~r/[✓⚠✗?]/
    end
  end

  describe "message input" do
    test "updates input value on change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view.assigns.input_value == ""

      view
      |> element("textarea[name='message']")
      |> render_change(%{"message" => "Hello AI"})

      assert view.assigns.input_value == "Hello AI"
    end

    test "clears input after sending message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("textarea[name='message']")
      |> render_change(%{"message" => "Test message"})

      assert view.assigns.input_value == "Test message"

      view
      |> element("form")
      |> render_submit(%{"message" => "Test message"})

      assert view.assigns.input_value == ""
    end

    test "does not send empty messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      initial_message_count = length(view.assigns.messages)

      view
      |> element("form")
      |> render_submit(%{"message" => ""})

      assert length(view.assigns.messages) == initial_message_count
    end

    test "trims whitespace from messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("form")
      |> render_submit(%{"message" => "  "})

      # Empty after trim - should not be sent
      assert length(view.assigns.messages) == 0
    end
  end

  describe "message display" do
    test "displays user message immediately after send", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("form")
      |> render_submit(%{"message" => "Hello AI"})

      messages = view.assigns.messages

      assert length(messages) == 2
      assert Enum.at(messages, 0).role == :user
      assert Enum.at(messages, 0).content == "Hello AI"
    end

    test "sets streaming state during request", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view.assigns.streaming == false

      view
      |> element("form")
      |> render_submit(%{"message" => "Test"})

      assert view.assigns.streaming == true
    end

    test "creates streaming assistant message", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("form")
      |> render_submit(%{"message" => "Test"})

      messages = view.assigns.messages

      # Should have user message + empty assistant message
      assert length(messages) == 2
      assert Enum.at(messages, 1).role == :assistant
      assert Enum.at(messages, 1).content == ""
    end
  end

  describe "session controls" do
    test "toggles session controls visibility", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view.assigns.show_session_controls == false

      view
      |> element("button[phx-click='toggle_session_controls']")
      |> render_click()

      assert view.assigns.show_session_controls == true

      view
      |> element("button[phx-click='toggle_session_controls']")
      |> render_click()

      assert view.assigns.show_session_controls == false
    end

    test "displays session info when expanded", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ai-assistant")

      # Session controls not visible initially
      refute html =~ "Session:"

      view
      |> element("button[phx-click='toggle_session_controls']")
      |> render_click()

      html = render(view)

      # Session controls now visible
      assert html =~ "Session:"
      assert html =~ "Messages:"
      assert html =~ "Stats:"
      assert has_element?(view, "button[phx-click='clear_session']")
      assert has_element?(view, "button[phx-click='export_session']")
    end

    test "clears session on clear button", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      # Send a message first
      view
      |> element("form")
      |> render_submit(%{"message" => "Test message"})

      assert length(view.assigns.messages) > 0

      # Show session controls
      view
      |> element("button[phx-click='toggle_session_controls']")
      |> render_click()

      # Clear session
      view
      |> element("button[phx-click='clear_session']")
      |> render_click()

      assert view.assigns.messages == []
      assert view.assigns.error_message == nil
    end
  end

  describe "error handling" do
    test "does not display error message initially", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ai-assistant")

      assert view.assigns.error_message == nil
      refute html =~ "Retry"
    end

    test "clears error when new message sent", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      # Simulate error
      send(view.pid, {:chat_error, :no_healthy_provider})

      assert view.assigns.error_message

      # Send new message
      view
      |> element("form")
      |> render_submit(%{"message" => "New message"})

      assert view.assigns.error_message == nil
    end
  end

  describe "different agent types" do
    test "uses correct placeholder for conversation mode", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-assistant")

      assert html =~ "Type your message..."
    end

    test "uses correct placeholder for analysis mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("select[name='type']")
      |> render_change(%{"type" => "analysis"})

      html = render(view)

      assert html =~ "Enter data or query to analyze..."
    end

    test "uses correct placeholder for task_execution mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("select[name='type']")
      |> render_change(%{"type" => "task_execution"})

      html = render(view)

      assert html =~ "Describe the task to execute..."
    end

    test "uses correct placeholder for society_delegation mode", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("select[name='type']")
      |> render_change(%{"type" => "society_delegation"})

      html = render(view)

      assert html =~ "Describe the task to delegate..."
    end
  end

  describe "UI elements" do
    test "has disabled send button when input is empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert view
             |> element("button[type='submit']")
             |> render()
             |> String.contains?("disabled")
    end

    test "has enabled send button when input is not empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("textarea[name='message']")
      |> render_change(%{"message" => "Test"})

      refute view
             |> element("button[type='submit']")
             |> render()
             |> String.contains?("disabled")
    end

    test "displays streaming indicator during streaming", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      view
      |> element("form")
      |> render_submit(%{"message" => "Test"})

      html = render(view)

      assert html =~ "Sending..."
      assert view.assigns.streaming == true
    end
  end

  describe "accessibility" do
    test "has proper form structure", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/ai-assistant")

      assert has_element?(view, "form[phx-submit='send_message']")
      assert has_element?(view, "textarea[name='message']")
      assert has_element?(view, "button[type='submit']")
    end

    test "has proper semantic HTML", %{conn: conn} do
      {:ok, view, html} = live(conn, "/ai-assistant")

      assert has_element?(view, "h1")
      assert html =~ "AI Assistant"
    end

    test "has proper labels for selectors", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/ai-assistant")

      assert html =~ "Mode:"
      assert html =~ "Provider:"
    end
  end
end
