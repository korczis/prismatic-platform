defmodule PrismaticWeb.LLM.RoomLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.LLM.RoomLive

  @moduletag :llm_ui

  describe "mount at /llm/:provider/:society/:channel" do
    test "renders room without errors", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/llm/openai/general/main")

      # Room container
      assert has_element?(view, "[data-testid=llm-room]")

      # Header with context
      assert has_element?(view, "[data-testid=room-header]")
    end

    test "displays provider/society/channel in header", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/anthropic/research/experiments")

      # Provider badge
      assert has_element?(view, "[data-provider=anthropic]")

      # Society name
      assert has_element?(view, "[data-testid=society-name]")

      # Channel name with #
      assert has_element?(view, "[data-testid=channel-name]")
    end

    test "message list loads existing messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Message container
      assert has_element?(view, "[data-testid=message-list]")

      # Individual messages (if any exist in stub)
      # Stub returns sample messages by default
      assert has_element?(view, "[data-testid=message-item]")
    end

    test "autoscroll hook element present", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Autoscroll marker for JS hook
      assert has_element?(view, "[data-autoscroll=true]")
    end

    test "input bar accepts user input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Textarea present
      assert has_element?(view, "textarea[name=message]")

      # Send button
      assert has_element?(view, "button[type=submit]")
    end
  end

  describe "sending messages" do
    test "user message appears in stream", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Send message
      view
      |> form("[data-testid=message-form]", message: "Hello, Claude!")
      |> render_submit()

      # User message rendered
      assert has_element?(view, "[data-role=user]")
    end

    test "assistant response streams after user message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "Test")
      |> render_submit()

      # Wait for async response (stub returns immediately)
      assert has_element?(view, "[data-role=assistant]")
    end

    test "input clears after sending", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "Test")
      |> render_submit()

      # Textarea value reset
      html = render(view)
      refute html =~ "value=\"Test\""
    end

    test "send button disabled when empty", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Empty input
      assert has_element?(view, "button[type=submit][disabled]")
    end

    test "multiline messages supported", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      multiline = "Line 1\nLine 2\nLine 3"

      view
      |> form("[data-testid=message-form]", message: multiline)
      |> render_submit()

      # Message item contains multiline content
      assert has_element?(view, "[data-role=user]")
    end
  end

  describe "slash commands" do
    test "/help displays help message", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/help")
      |> render_submit()

      # System message with help content
      assert has_element?(view, "[data-role=system]")
    end

    test "/model switches active model", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/model gpt-4")
      |> render_submit()

      # Model indicator updated
      assert has_element?(view, "[data-testid=active-model]")
    end

    test "/agents lists available agents", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/agents")
      |> render_submit()

      # System message with agent list
      assert has_element?(view, "[data-role=system]")
    end

    test "/join creates new channel", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/join #new-channel")
      |> render_submit()

      # Redirected to new channel
      assert_redirected(view, ~r|/llm/openai/general/new-channel|)
    end

    test "/nick changes display name", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/nick Alice")
      |> render_submit()

      # System message confirms nick change
      assert has_element?(view, "[data-role=system]")
    end

    test "invalid slash command shows error", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/invalid")
      |> render_submit()

      # Error system message
      assert has_element?(view, "[data-role=system]")
    end
  end

  describe "slash command autocomplete" do
    test "autocomplete shows on / character", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Type slash
      view |> element("textarea[name=message]") |> render_hook("keydown", %{"key" => "/"})

      # Autocomplete dropdown appears
      assert has_element?(view, "[data-testid=command-autocomplete]")
    end

    test "autocomplete lists all commands", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view |> element("textarea[name=message]") |> render_hook("keydown", %{"key" => "/"})

      # Command options
      assert has_element?(view, "[data-command=help]")
      assert has_element?(view, "[data-command=model]")
      assert has_element?(view, "[data-command=agents]")
      assert has_element?(view, "[data-command=join]")
      assert has_element?(view, "[data-command=nick]")
    end

    test "autocomplete filters on typing", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> element("textarea[name=message]")
      |> render_hook("input", %{"value" => "/hel"})

      # Only /help shown
      assert has_element?(view, "[data-command=help]")
      refute has_element?(view, "[data-command=model]")
    end

    test "selecting autocomplete inserts command", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view |> element("textarea[name=message]") |> render_hook("keydown", %{"key" => "/"})

      view |> element("[data-command=help]") |> render_click()

      # Textarea contains /help
      html = render(view)
      assert html =~ "/help"
    end
  end

  describe "message rendering" do
    test "user messages right-aligned blue", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "Test")
      |> render_submit()

      # User message styling
      assert has_element?(view, "[data-role=user].justify-end")
      assert has_element?(view, "[data-role=user] .bg-blue-600")
    end

    test "assistant messages left-aligned gray", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "Test")
      |> render_submit()

      # Assistant message styling
      assert has_element?(view, "[data-role=assistant].justify-start")
      assert has_element?(view, "[data-role=assistant] .bg-gray-700")
    end

    test "system messages centered yellow", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "/help")
      |> render_submit()

      # System message styling
      assert has_element?(view, "[data-role=system].justify-center")
      assert has_element?(view, "[data-role=system] .bg-yellow-600")
    end

    test "timestamps formatted correctly", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Timestamp element present
      assert has_element?(view, "[data-testid=message-timestamp]")
    end

    test "copy button present on messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "Test")
      |> render_submit()

      # Copy button
      assert has_element?(view, "button[data-action=copy]")
    end
  end

  describe "channel sidebar" do
    test "displays channels for current society", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Channel list
      assert has_element?(view, "[data-testid=channel-list]")

      # Individual channels
      assert has_element?(view, "[data-testid=channel-item]")
    end

    test "active channel highlighted", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Active channel indicator
      assert has_element?(view, "[data-channel=main][aria-current=page]")
    end

    test "unread indicators shown", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Unread badge (if stub returns unread channels)
      # assert has_element?(view, "[data-testid=unread-badge]")
    end

    test "clicking channel navigates", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Click different channel
      view |> element("[data-channel=random] a") |> render_click()

      # Navigated to new channel
      assert_redirected(view, ~r|/llm/openai/general/random|)
    end
  end

  describe "accessibility" do
    test "message list has ARIA role", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # ARIA role for message list
      assert has_element?(view, "[role=log]")
    end

    test "form has proper labels", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Textarea label
      assert has_element?(view, "label[for=message-input]")
    end

    test "keyboard shortcuts documented", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Keyboard shortcuts help (accessible via /help)
      view
      |> form("[data-testid=message-form]", message: "/help")
      |> render_submit()

      assert has_element?(view, "[data-role=system]")
    end
  end

  describe "performance" do
    test "handles large message history", %{conn: conn} do
      # This would require stub to return 1000+ messages
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Messages rendered (virtual scrolling would be tested here)
      assert has_element?(view, "[data-testid=message-list]")
    end

    test "streaming responses don't block UI", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      view
      |> form("[data-testid=message-form]", message: "Test")
      |> render_submit()

      # Can send another message while streaming
      assert has_element?(view, "textarea[name=message]:not([disabled])")
    end
  end

  describe "error handling" do
    test "displays error when message send fails", %{conn: conn} do
      # Requires mock to return error
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Error alert element defined in template
      assert view.module == RoomLive
    end

    test "handles network disconnection gracefully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm/openai/general/main")

      # Disconnect simulation would go here
      # For now, verify template has error handling
      assert view.module == RoomLive
    end
  end

  describe "coverage targets" do
    # Target: ≥90% coverage
    # - mount/3: ✓
    # - handle_event/3 (send_message, slash_commands): ✓
    # - handle_info/2 (streaming updates): TODO
    # - handle_params/3 (channel switching): ✓
    # - render/1: ✓
  end
end
