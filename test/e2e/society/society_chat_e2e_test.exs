defmodule PrismaticWeb.E2E.SocietyChatTest do
  @moduledoc """
  Comprehensive E2E tests for Society Chat LiveView.

  Tests cover:
  - Chat interface rendering and real-time updates
  - Agent coordination messaging
  - Message sending and receiving
  - Chat history loading
  - Agent status indicators
  - Response streaming
  - Error handling in chat

  ## Test Categories
  - **Chat Interface**: UI elements, layout, responsiveness
  - **Messaging**: Send/receive, real-time updates
  - **Agent Coordination**: Agent status, routing
  - **History**: Loading, pagination, search
  - **Error Handling**: Network errors, agent unavailable
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :society
  @moduletag :chat

  describe "Society Chat - Interface" do
    @tag :authenticated
    test "chat interface is visible with all components", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".chat-container"))
      |> assert_has(css(".message-input"))
      |> assert_has(css(".send-button"))
      |> assert_has(css(".agent-list"))
    end

    @tag :authenticated
    test "displays welcome message on load", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".chat-messages"))
      |> assert_has(css(".system-message", text: "Welcome"))
    end

    @tag :authenticated
    test "shows available agents in sidebar", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".agent-list"))
      |> assert_has(css(".agent-card", count: :any))
    end

    @tag :authenticated
    test "agent cards display status indicators", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".agent-card .status-indicator"))
    end

    @tag :authenticated
    test "chat input has focus on load", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".message-input:focus"))
    end
  end

  describe "Society Chat - Message Sending" do
    @tag :authenticated
    test "can send message via button click", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Hello, agents!")
      |> click(css(".send-button"))
      |> assert_has(css(".user-message", text: "Hello, agents!"))
    end

    @tag :authenticated
    test "can send message via Enter key", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Test message via Enter")
      |> send_keys([:enter])
      |> assert_has(css(".user-message", text: "Test message via Enter"))
    end

    @tag :authenticated
    test "clears input after sending message", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Message to be cleared")
      |> click(css(".send-button"))
      |> assert_has(css(".message-input[value='']"))
    end

    @tag :authenticated
    test "cannot send empty message", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".send-button"))
      |> assert_element_not_present(css(".user-message"))
    end

    @tag :authenticated
    test "shows sending indicator while processing", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Processing test")
      |> click(css(".send-button"))
      |> assert_has(css(".sending-indicator"))
    end
  end

  describe "Society Chat - Agent Selection" do
    @tag :authenticated
    test "can select specific agent for conversation", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".agent-card:first-child"))
      |> assert_has(css(".agent-card.selected"))
      |> assert_has(css(".chat-header .selected-agent"))
    end

    @tag :authenticated
    test "selected agent name appears in header", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> assert_has(css(".chat-header", text: "Analyst"))
    end

    @tag :authenticated
    test "can switch between agents", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> assert_has(css(".agent-card[data-agent='analyst'].selected"))
      |> click(css(".agent-card[data-agent='researcher']"))
      |> assert_has(css(".agent-card[data-agent='researcher'].selected"))
      |> assert_element_not_present(css(".agent-card[data-agent='analyst'].selected"))
    end

    @tag :authenticated
    test "broadcast mode allows multi-agent messaging", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".broadcast-toggle"))
      |> assert_has(css(".broadcast-mode.active"))
      |> fill_in(css(".message-input"), with: "Broadcast message")
      |> click(css(".send-button"))
      |> assert_has(css(".broadcast-message", text: "Broadcast message"))
    end
  end

  describe "Society Chat - Message Responses" do
    @tag :authenticated
    @tag timeout: 30_000
    test "receives agent response after sending message", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "What is the current time?")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 20_000)
      |> assert_has(css(".agent-response"))
    end

    @tag :authenticated
    test "agent response shows agent name", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Test query")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 20_000)
      |> assert_has(css(".agent-response .agent-name"))
    end

    @tag :authenticated
    test "streaming response shows typing indicator", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Generate a long response")
      |> click(css(".send-button"))
      |> assert_has(css(".typing-indicator"))
    end

    @tag :authenticated
    test "messages are timestamped", %{session: session} do
      session
      |> visit("/society-chat")
      |> fill_in(css(".message-input"), with: "Timestamp test")
      |> click(css(".send-button"))
      |> assert_has(css(".message .timestamp"))
    end
  end

  describe "Society Chat - History" do
    @tag :authenticated
    @tag :fixtures, [:chat_history]
    test "loads chat history on page visit", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".chat-messages .message", count: :any))
    end

    @tag :authenticated
    test "scrolls to latest message on load", %{session: session} do
      session
      |> visit("/society-chat")
      |> execute_script("return document.querySelector('.chat-messages').scrollTop > 0")
    end

    @tag :authenticated
    @tag :fixtures, [:chat_history]
    test "can scroll up to load more history", %{session: session} do
      session
      |> visit("/society-chat")
      |> execute_script("document.querySelector('.chat-messages').scrollTop = 0")
      |> assert_has(css(".load-more-indicator"))
    end

    @tag :authenticated
    test "can search chat history", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".search-toggle"))
      |> fill_in(css(".search-input"), with: "investigation")
      |> assert_has(css(".search-results"))
    end
  end

  describe "Society Chat - Error Handling" do
    @tag :authenticated
    test "shows error when agent unavailable", %{session: session} do
      session
      |> visit("/society-chat")
      |> click(css(".agent-card[data-agent='offline-agent']"))
      |> fill_in(css(".message-input"), with: "Test message")
      |> click(css(".send-button"))
      |> assert_has(css(".error-message", text: "Agent unavailable"))
    end

    @tag :authenticated
    test "shows retry option on message failure", %{session: session} do
      session
      |> visit("/society-chat?simulate_error=true")
      |> fill_in(css(".message-input"), with: "Fail test")
      |> click(css(".send-button"))
      |> wait_for(css(".message-failed"), timeout: 10_000)
      |> assert_has(css(".retry-button"))
    end

    @tag :authenticated
    test "can retry failed message", %{session: session} do
      session
      |> visit("/society-chat?simulate_error=true")
      |> fill_in(css(".message-input"), with: "Retry test")
      |> click(css(".send-button"))
      |> wait_for(css(".retry-button"), timeout: 10_000)
      |> click(css(".retry-button"))
      |> assert_element_not_present(css(".message-failed"))
    end

    @tag :authenticated
    test "handles connection loss gracefully", %{session: session} do
      session
      |> visit("/society-chat")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".connection-lost-indicator"))
    end

    @tag :authenticated
    test "reconnects automatically after connection loss", %{session: session} do
      session
      |> visit("/society-chat")
      |> execute_script("window.liveSocket.disconnect()")
      |> assert_has(css(".connection-lost-indicator"))
      |> execute_script("window.liveSocket.connect()")
      |> wait_for_disappear(css(".connection-lost-indicator"))
    end
  end

  describe "Society Chat - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "chat interface is keyboard navigable", %{session: session} do
      session
      |> visit("/society-chat")
      |> send_keys([:tab])
      |> assert_has(css(".agent-card:focus"))
      |> send_keys([:tab])
      |> assert_has(css(".message-input:focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "messages have proper ARIA labels", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".chat-messages[role='log']"))
      |> assert_has(css(".message[role='listitem']"))
    end

    @tag :authenticated
    @tag :a11y
    test "send button has accessible name", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".send-button[aria-label]"))
    end

    @tag :authenticated
    @tag :a11y
    test "agent status is announced to screen readers", %{session: session} do
      session
      |> visit("/society-chat")
      |> assert_has(css(".agent-card .status-indicator[aria-label]"))
    end
  end

  describe "Society Chat - Responsive Design" do
    @tag :authenticated
    @tag :responsive
    test "mobile layout (375x667)", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/society-chat")
      |> assert_has(css(".chat-container.mobile"))
      |> assert_element_not_present(css(".agent-sidebar"))
      |> assert_has(css(".mobile-agent-toggle"))
    end

    @tag :authenticated
    @tag :responsive
    test "tablet layout (768x1024)", %{session: session} do
      session
      |> resize_window(768, 1024)
      |> visit("/society-chat")
      |> assert_has(css(".chat-container.tablet"))
      |> assert_has(css(".agent-sidebar.collapsed"))
    end

    @tag :authenticated
    @tag :responsive
    test "desktop layout (1920x1080)", %{session: session} do
      session
      |> resize_window(1920, 1080)
      |> visit("/society-chat")
      |> assert_has(css(".chat-container.desktop"))
      |> assert_has(css(".agent-sidebar.expanded"))
    end

    @tag :authenticated
    @tag :responsive
    test "mobile agent drawer opens on toggle", %{session: session} do
      session
      |> resize_window(375, 667)
      |> visit("/society-chat")
      |> click(css(".mobile-agent-toggle"))
      |> assert_has(css(".agent-drawer.open"))
    end
  end
end
