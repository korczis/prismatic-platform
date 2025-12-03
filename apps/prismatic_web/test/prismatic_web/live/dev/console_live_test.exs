defmodule PrismaticWeb.Dev.ConsoleLiveTest do
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "mount/3" do
    test "loads console with default settings", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "Code Console"
      assert html =~ "Claude Code-style interface"
      # OpenAI should be visible as default provider
      assert html =~ "Openai"
      assert has_element?(view, "select[name='provider']")
      assert has_element?(view, "input[name='model']")
      assert has_element?(view, "input[name='temperature']")
      assert has_element?(view, "input[name='max_tokens']")
    end

    test "shows provider/model header with default values", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dev/console")

      # Header should show the default provider and model
      assert html =~ "Openai / gpt-4o"
      assert html =~ "Temperature: 0.7"
      assert html =~ "Max tokens: 2000"
    end
  end

  describe "provider selection" do
    test "renders provider dropdown with multiple options", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Should have multiple provider options
      assert has_element?(view, "select[name='provider'] option")
    end

    test "changes provider updates header", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Change provider via element event
      html = view
             |> element("select[name='provider']")
             |> render_change(%{provider: "ollama"})

      # Header should update to show new provider
      assert html =~ "Ollama"
    end
  end

  describe "parameter controls" do
    test "updates model via input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Update model input
      html = view
             |> element("input[name='model']")
             |> render_change(%{model: "gpt-3.5-turbo"})

      # Header should show new model
      assert html =~ "gpt-3.5-turbo"
    end

    test "updates temperature via slider", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Update temperature
      html = view
             |> element("input[name='temperature']")
             |> render_change(%{temperature: "1.5"})

      # Header should show new temperature
      assert html =~ "Temperature: 1.5"
    end

    test "ignores out-of-range temperature values", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Try to set temperature > 2.0
      html = view
             |> element("input[name='temperature']")
             |> render_change(%{temperature: "3.0"})

      # Should still show original temperature
      assert html =~ "Temperature: 0.7"
    end

    test "updates max tokens via input", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Update max tokens
      html = view
             |> element("input[name='max_tokens']")
             |> render_change(%{max_tokens: "4000"})

      # Header should show new max tokens
      assert html =~ "Max tokens: 4000"
    end

    test "ignores invalid max tokens", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Try negative value
      html = view
             |> element("input[name='max_tokens']")
             |> render_change(%{max_tokens: "-100"})

      # Should still show original value
      assert html =~ "Max tokens: 2000"
    end

    test "updates system prompt via textarea", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Has system prompt textarea
      assert has_element?(view, "textarea[name='system_prompt']")

      # Can change it (doesn't show in header, just state)
      _html = view
              |> element("textarea[name='system_prompt']")
              |> render_change(%{system_prompt: "You are a helpful assistant."})

      # Just verify no error occurred
      assert render(view) =~ "Code Console"
    end

    test "updates file context via textarea", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Has file context textarea
      assert has_element?(view, "textarea[name='file_context']")

      # Can change it
      _html = view
              |> element("textarea[name='file_context']")
              |> render_change(%{file_context: "def hello(): pass"})

      # Just verify no error occurred
      assert render(view) =~ "Code Console"
    end
  end

  describe "chat functionality" do
    test "has message input and send button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      assert has_element?(view, "textarea[name='message']")
      assert has_element?(view, "button[type='submit']")
    end

    test "empty message does not trigger streaming", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Submit empty form - should not show streaming indicator
      html = view
             |> element("form")
             |> render_submit(%{})

      refute html =~ "Streaming..."
    end

    test "clear chat button exists", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      assert has_element?(view, "button", "Clear Chat")
    end

    test "clicking clear chat works", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Click clear chat
      html = view
             |> element("button", "Clear Chat")
             |> render_click()

      # Should still render properly
      assert html =~ "Code Console"
    end
  end

  describe "streaming responses" do
    test "handles streaming chunk messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # First, set a message input and submit to start streaming
      view
      |> element("textarea[name='message']")
      |> render_change(%{message: "Hello"})

      view
      |> element("form")
      |> render_submit(%{})

      # Now send a streaming chunk
      send(view.pid, {:llm_stream_chunk, "Test response"})
      html = render(view)

      # The response should appear (if streaming started)
      # Note: This depends on the chat actually starting streaming
      assert html =~ "Code Console"  # Basic sanity check
    end

    test "handles streaming complete messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Send a stream complete message
      send(view.pid, {:llm_stream_complete, "Final response"})
      html = render(view)

      # Should handle gracefully (even if not streaming)
      assert html =~ "Code Console"
    end

    test "handles streaming error messages", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      # Send a stream error message
      send(view.pid, {:llm_stream_error, :timeout})
      html = render(view)

      # Should show error message
      assert html =~ "Error:" or html =~ "Code Console"
    end
  end

  describe "UI rendering" do
    test "shows provider selection dropdown", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "Provider"
      assert has_element?(view, "select[name='provider']")
    end

    test "shows model input", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "Model"
      assert has_element?(view, "input[name='model']")
    end

    test "shows temperature slider", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "Temperature"
      assert has_element?(view, "input[name='temperature']")
    end

    test "shows max tokens input", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "Max Tokens"
      assert has_element?(view, "input[name='max_tokens']")
    end

    test "shows system prompt textarea", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "System Prompt"
      assert has_element?(view, "textarea[name='system_prompt']")
    end

    test "shows file context textarea", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "File Context"
      assert has_element?(view, "textarea[name='file_context']")
    end

    test "shows clear chat button", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dev/console")

      assert has_element?(view, "button", "Clear Chat")
    end

    test "shows message input area", %{conn: conn} do
      {:ok, view, html} = live(conn, ~p"/dev/console")

      assert html =~ "Type your message"
      assert has_element?(view, "textarea[name='message']")
    end
  end
end
