defmodule PrismaticWeb.E2E.LLMAgents.LLMChatInterfaceTest do
  @moduledoc """
  E2E tests for LLM Chat Interface.

  Tests the complete user flow for LLM chat sessions including:
  - Chat session creation
  - Message send/receive flow
  - Streaming response display
  - Conversation history
  - Model selection
  - Token usage tracking
  - Error handling (rate limits, timeouts)

  **Category**: LLM Chat Interface E2E Tests (15 tests)
  **Mock Services**: OpenAI, Anthropic, Ollama mocked (zero API costs)
  **Fixtures**: chat_sessions, users
  """

  use PrismaticPlatform.E2ECase, async: false

  alias PrismaticPlatform.MockServices.LLMMocks

  @moduletag :e2e
  @moduletag :llm_agents
  @moduletag timeout: 60_000

  setup do
    # Configure all LLM mocks with success scenario
    LLMMocks.configure_all_llm(scenario: :success, latency_ms: 200)

    :ok
  end

  @tag :smoke
  @tag :authenticated
  feature "user creates new chat session and sends first message", %{session: session} do
    session
    |> visit("/llm/chat")
    |> assert_has(css("h1", text: "LLM Chat"))
    |> click(button("New Chat"))
    |> wait_for(css(".chat-session-created"))
    |> fill_in(css("#message-input"), with: "Hello, AI assistant!")
    |> click(button("Send"))
    |> wait_for(css(".streaming-response"), timeout: 5000)
    |> wait_for(css(".response-complete"), timeout: 10_000)
    |> assert_has(css(".message.user", text: "Hello, AI assistant!"))
    |> assert_has(css(".message.assistant", text: "Mock response"))

    # Verify LLM was called
    assert length(LLMMocks.openai_requests()) > 0
  end

  @tag :authenticated
  feature "streaming response display shows progressive tokens", %{session: session} do
    # Configure streaming mock
    LLMMocks.configure_openai(scenario: :success, stream: true, latency_ms: 100)

    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Tell me a story")
    |> click(button("Send"))
    |> wait_for(css(".streaming-indicator"), timeout: 3000)
    |> assert_has(css(".streaming-indicator.active"))
    |> wait_for(css(".response-complete"), timeout: 10_000)
    |> assert_has(css(".message.assistant"))

    # Verify streaming was used
    [request | _] = LLMMocks.openai_requests()
    assert request.params[:stream] == true
  end

  @tag :authenticated
  feature "conversation history displays correctly", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    # Send first message
    |> fill_in(css("#message-input"), with: "First message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    # Send second message
    |> fill_in(css("#message-input"), with: "Second message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    # Send third message
    |> fill_in(css("#message-input"), with: "Third message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)

    # Verify all messages present
    session
    |> assert_has(css(".message", count: 6))  # 3 user + 3 assistant
    |> assert_has(css(".message.user", text: "First message"))
    |> assert_has(css(".message.user", text: "Second message"))
    |> assert_has(css(".message.user", text: "Third message"))
  end

  @tag :authenticated
  feature "model selection changes active LLM provider", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> click(css("#model-selector"))
    |> click(css("option[value='claude-3-5-sonnet']"))
    |> fill_in(css("#message-input"), with: "Test message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)

    # Verify Anthropic API was called (not OpenAI)
    assert length(LLMMocks.anthropic_requests()) > 0
    assert length(LLMMocks.openai_requests()) == 0
  end

  @tag :authenticated
  feature "token usage tracking displays correctly", %{session: session} do
    LLMMocks.configure_openai(
      scenario: :success,
      response_content: "This is a test response",
      latency_ms: 200
    )

    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Test message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    |> assert_has(css(".token-usage"))
    |> assert_has(css(".token-usage .prompt-tokens"))
    |> assert_has(css(".token-usage .completion-tokens"))
    |> assert_has(css(".token-usage .total-tokens"))
  end

  @tag :authenticated
  feature "rate limit error displays gracefully", %{session: session} do
    LLMMocks.configure_openai(scenario: :rate_limited)

    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Test message")
    |> click(button("Send"))
    |> wait_for(css(".alert-warning"), timeout: 5000)
    |> assert_has(css(".alert-warning", text: "Rate limit"))
    |> assert_has(css(".retry-button"))
  end

  @tag :authenticated
  feature "timeout error displays with retry option", %{session: session} do
    LLMMocks.configure_openai(scenario: :timeout)

    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Test message")
    |> click(button("Send"))
    |> wait_for(css(".alert-error"), timeout: 35_000)  # Allow for timeout
    |> assert_has(css(".alert-error", text: "timeout"))
    |> assert_has(css(".retry-button"))
  end

  @tag :authenticated
  feature "user can switch between chat sessions", %{session: session} do
    session
    |> visit("/llm/chat")
    # Create first session
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "First session message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    # Create second session
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Second session message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    # Verify session list
    |> assert_has(css(".session-list .session", count: 2))
    # Switch back to first session
    |> click(css(".session-list .session:first-child"))
    |> assert_has(css(".message.user", text: "First session message"))
  end

  @tag :authenticated
  feature "chat session persists across page reloads", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Persisted message")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)

    # Store session ID
    session_id = session |> find(css(".chat-session-id")) |> Element.text()

    # Reload page
    session
    |> visit("/llm/chat")
    |> assert_has(css(".session-list .session"))
    |> click(css(".session-list .session:first-child"))
    |> assert_has(css(".message.user", text: "Persisted message"))

    # Verify same session ID
    reloaded_session_id = session |> find(css(".chat-session-id")) |> Element.text()
    assert session_id == reloaded_session_id
  end

  @tag :authenticated
  feature "user can delete chat session", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "To be deleted")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    |> click(css(".delete-session-button"))
    |> wait_for(css(".confirm-delete-modal"))
    |> click(button("Confirm Delete"))
    |> wait_for_disappear(css(".confirm-delete-modal"))
    |> assert_has(css(".alert-success", text: "Session deleted"))
    |> refute_has(css(".message.user", text: "To be deleted"))
  end

  @tag :authenticated
  feature "system prompt configuration updates behavior", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("Settings"))
    |> fill_in(css("#system-prompt"), with: "You are a helpful coding assistant.")
    |> click(button("Save Settings"))
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Help me code")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)

    # Verify system prompt was sent in request
    [request | _] = LLMMocks.openai_requests()
    messages = request.params[:messages]
    system_message = Enum.find(messages, fn msg -> msg[:role] == "system" end)
    assert system_message[:content] == "You are a helpful coding assistant."
  end

  @tag :authenticated
  feature "temperature slider affects response creativity", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("Settings"))
    |> Element.execute_script(css("#temperature-slider"), "this.value = 1.5")
    |> click(button("Save Settings"))
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Be creative")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)

    # Verify temperature parameter
    [request | _] = LLMMocks.openai_requests()
    assert request.params[:temperature] == 1.5
  end

  @tag :authenticated
  feature "export conversation as markdown", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Export test")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    |> click(button("Export"))
    |> click(css("option[value='markdown']"))
    |> click(button("Download"))
    |> wait_for(css(".alert-success", text: "Exported"))

    # Note: Actual file download verification requires browser automation
    # This verifies the UI flow completes successfully
  end

  @tag :authenticated
  feature "keyboard shortcuts work correctly", %{session: session} do
    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Shortcut test")
    # Send with Cmd+Enter
    |> Element.send_keys(css("#message-input"), [:command, :enter])
    |> wait_for(css(".response-complete"), timeout: 5000)
    |> assert_has(css(".message.user", text: "Shortcut test"))

    # New chat with Cmd+N
    session
    |> Element.send_keys(css("body"), [:command, "n"])
    |> wait_for(css(".chat-session-created"))
    |> assert_has(css(".session-list .session", count: 2))
  end

  @tag :authenticated
  feature "code block syntax highlighting works", %{session: session} do
    LLMMocks.configure_openai(
      scenario: :success,
      response_content: """
      ```elixir
      def hello do
        IO.puts("Hello, world!")
      end
      ```
      """
    )

    session
    |> visit("/llm/chat")
    |> click(button("New Chat"))
    |> fill_in(css("#message-input"), with: "Show me code")
    |> click(button("Send"))
    |> wait_for(css(".response-complete"), timeout: 5000)
    |> assert_has(css(".code-block"))
    |> assert_has(css(".code-block.language-elixir"))
    |> assert_has(css(".code-block .keyword", text: "def"))
  end
end
