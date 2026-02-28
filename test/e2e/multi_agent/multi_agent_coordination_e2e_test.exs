defmodule PrismaticWeb.E2E.MultiAgentCoordinationTest do
  @moduledoc """
  Comprehensive E2E tests for Multi-Agent Coordination interface.

  Tests cover:
  - Agent panel display and interaction
  - Multi-agent chat conversations
  - Task delegation and coordination
  - Agent handoff workflows
  - Collaborative investigations
  - Real-time agent status

  ## Test Categories
  - **Panel**: Agent list, status, selection
  - **Chat**: Multi-agent conversations
  - **Coordination**: Task routing, handoffs
  - **Collaboration**: Joint investigations
  """

  use PrismaticPlatform.E2ECase, async: false

  @moduletag :e2e
  @moduletag :multi_agent
  @moduletag :coordination

  describe "Multi-Agent - Agent Panel" do
    @tag :authenticated
    test "agent panel displays available agents", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".agent-panel"))
      |> assert_has(css(".agent-card", count: :any))
    end

    @tag :authenticated
    test "agents grouped by capability", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".agent-group[data-group='research']"))
      |> assert_has(css(".agent-group[data-group='analysis']"))
      |> assert_has(css(".agent-group[data-group='osint']"))
    end

    @tag :authenticated
    test "agent cards show status indicators", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".agent-card .status-indicator"))
    end

    @tag :authenticated
    test "agent cards show capability badges", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card:first-child"))
      |> assert_has(css(".capability-badge", count: :any))
    end

    @tag :authenticated
    test "can filter agents by capability", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".capability-filter"))
      |> click(css(".filter-option[data-capability='research']"))
      |> assert_has(css(".agent-card[data-capability*='research']"))
    end

    @tag :authenticated
    test "can search agents by name", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> fill_in(css(".agent-search"), with: "analyst")
      |> assert_has(css(".agent-card", text: "Analyst"))
    end
  end

  describe "Multi-Agent - Agent Selection" do
    @tag :authenticated
    test "can select single agent", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> assert_has(css(".agent-card[data-agent='analyst'].selected"))
      |> assert_has(css(".selected-agents-count", text: "1"))
    end

    @tag :authenticated
    test "can select multiple agents", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> click(css(".agent-card[data-agent='researcher']"))
      |> click(css(".agent-card[data-agent='osint-specialist']"))
      |> assert_has(css(".agent-card.selected", count: 3))
      |> assert_has(css(".selected-agents-count", text: "3"))
    end

    @tag :authenticated
    test "selected agents appear in chat header", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> click(css(".agent-card[data-agent='researcher']"))
      |> assert_has(css(".chat-header .agent-avatar", count: 2))
    end

    @tag :authenticated
    test "can deselect agent", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> assert_has(css(".agent-card[data-agent='analyst'].selected"))
      |> click(css(".agent-card[data-agent='analyst']"))
      |> assert_element_not_present(css(".agent-card[data-agent='analyst'].selected"))
    end

    @tag :authenticated
    test "clear selection button works", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> click(css(".agent-card[data-agent='researcher']"))
      |> click(css(".clear-selection-button"))
      |> assert_element_not_present(css(".agent-card.selected"))
    end
  end

  describe "Multi-Agent - Conversation" do
    @tag :authenticated
    test "can send message to selected agents", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "Analyze this data")
      |> click(css(".send-button"))
      |> assert_has(css(".user-message", text: "Analyze this data"))
    end

    @tag :authenticated
    @tag timeout: 60_000
    test "receives responses from multiple agents", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> click(css(".agent-card[data-agent='researcher']"))
      |> fill_in(css(".message-input"), with: "What do you think?")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response[data-agent='analyst']"), timeout: 30_000)
      |> wait_for(css(".agent-response[data-agent='researcher']"), timeout: 30_000)
    end

    @tag :authenticated
    test "responses labeled with agent name", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "Test")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 30_000)
      |> assert_has(css(".agent-response .agent-name"))
    end

    @tag :authenticated
    test "conversation history maintained", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "First message")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 30_000)
      |> fill_in(css(".message-input"), with: "Second message")
      |> click(css(".send-button"))
      |> assert_has(css(".user-message", count: 2))
    end

    @tag :authenticated
    test "can start new conversation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "Test")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 30_000)
      |> click(css(".new-conversation-button"))
      |> assert_element_not_present(css(".user-message"))
      |> assert_element_not_present(css(".agent-response"))
    end
  end

  describe "Multi-Agent - Task Delegation" do
    @tag :authenticated
    test "can delegate task to specific agent", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".delegate-task-button"))
      |> assert_has(css(".delegation-modal"))
      |> click(css(".agent-option[data-agent='researcher']"))
      |> fill_in(css("#task-description"), with: "Research this topic")
      |> click(css(".delegate-button"))
      |> assert_has(css(".task-delegated-indicator"))
    end

    @tag :authenticated
    test "delegated tasks show in task list", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".view-tasks-button"))
      |> assert_has(css(".task-list"))
      |> assert_has(css(".task-item"))
    end

    @tag :authenticated
    test "task status updates in real-time", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".view-tasks-button"))
      |> assert_has(css(".task-item .status-indicator"))
      |> wait_for(css(".task-item .status-indicator.completed"), timeout: 60_000)
    end

    @tag :authenticated
    test "can view task results", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".view-tasks-button"))
      |> click(css(".task-item.completed:first-child"))
      |> assert_has(css(".task-results"))
    end
  end

  describe "Multi-Agent - Agent Handoff" do
    @tag :authenticated
    @tag timeout: 60_000
    test "agent suggests handoff when appropriate", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "I need legal research on this company")
      |> click(css(".send-button"))
      |> wait_for(css(".handoff-suggestion"), timeout: 30_000)
    end

    @tag :authenticated
    test "can accept handoff suggestion", %{session: session} do
      session
      |> visit("/multi-agent-chat?trigger_handoff=true")
      |> wait_for(css(".handoff-suggestion"), timeout: 10_000)
      |> click(css(".accept-handoff-button"))
      |> assert_has(css(".agent-card[data-agent='legal-expert'].selected"))
    end

    @tag :authenticated
    test "can decline handoff suggestion", %{session: session} do
      session
      |> visit("/multi-agent-chat?trigger_handoff=true")
      |> wait_for(css(".handoff-suggestion"), timeout: 10_000)
      |> click(css(".decline-handoff-button"))
      |> assert_element_not_present(css(".handoff-suggestion"))
    end

    @tag :authenticated
    test "handoff preserves context", %{session: session} do
      session
      |> visit("/multi-agent-chat?trigger_handoff=true")
      |> wait_for(css(".handoff-suggestion"), timeout: 10_000)
      |> click(css(".accept-handoff-button"))
      |> assert_has(css(".context-preserved-indicator"))
    end
  end

  describe "Multi-Agent - Collaborative Investigation" do
    @tag :authenticated
    test "can start collaborative investigation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".start-investigation-button"))
      |> assert_has(css(".investigation-setup-modal"))
    end

    @tag :authenticated
    test "auto-selects relevant agents", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".start-investigation-button"))
      |> click(css(".investigation-type[data-type='email']"))
      |> assert_has(css(".suggested-agents"))
      |> assert_has(css(".agent-suggestion[data-agent='email-analyst']"))
    end

    @tag :authenticated
    test "shows agent roles in investigation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".start-investigation-button"))
      |> click(css(".investigation-type[data-type='company']"))
      |> click(css(".start-button"))
      |> assert_has(css(".agent-role-indicator"))
    end

    @tag :authenticated
    test "agents coordinate automatically", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".start-investigation-button"))
      |> click(css(".investigation-type[data-type='company']"))
      |> fill_in(css("#investigation-target"), with: "12345678")
      |> click(css(".start-button"))
      |> wait_for(css(".coordination-event"), timeout: 30_000)
    end

    @tag :authenticated
    test "shows investigation progress", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".start-investigation-button"))
      |> click(css(".investigation-type[data-type='company']"))
      |> fill_in(css("#investigation-target"), with: "12345678")
      |> click(css(".start-button"))
      |> assert_has(css(".investigation-progress"))
      |> assert_has(css(".progress-bar"))
    end
  end

  describe "Multi-Agent - Real-time Status" do
    @tag :authenticated
    test "agent status updates in real-time", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".agent-card .status-indicator"))
      |> execute_script("""
        window.dispatchEvent(new CustomEvent('agent-status', {
          detail: {agent: 'analyst', status: 'busy'}
        }))
      """)
      |> assert_has(css(".agent-card[data-agent='analyst'] .status-indicator.busy"))
    end

    @tag :authenticated
    test "shows typing indicator for agents", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "Test")
      |> click(css(".send-button"))
      |> assert_has(css(".typing-indicator[data-agent='analyst']"))
    end

    @tag :authenticated
    test "shows agent workload", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> hover(css(".agent-card[data-agent='analyst']"))
      |> assert_has(css(".workload-tooltip"))
    end

    @tag :authenticated
    test "agent unavailable shown appropriately", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".agent-card.unavailable"))
      |> assert_has(css(".agent-card.unavailable .unavailable-reason"))
    end
  end

  describe "Multi-Agent - Conversation Management" do
    @tag :authenticated
    test "can save conversation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "Save this")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 30_000)
      |> click(css(".save-conversation-button"))
      |> assert_has(css(".alert-success", text: "Conversation saved"))
    end

    @tag :authenticated
    test "can load saved conversation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".load-conversation-button"))
      |> assert_has(css(".saved-conversations-modal"))
      |> click(css(".conversation-item:first-child"))
      |> assert_has(css(".user-message"))
      |> assert_has(css(".agent-response"))
    end

    @tag :authenticated
    test "can export conversation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".agent-card[data-agent='analyst']"))
      |> fill_in(css(".message-input"), with: "Export test")
      |> click(css(".send-button"))
      |> wait_for(css(".agent-response"), timeout: 30_000)
      |> click(css(".export-conversation-button"))
      |> assert_has(css(".export-format-select"))
    end

    @tag :authenticated
    test "can share conversation", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> click(css(".share-conversation-button"))
      |> assert_has(css(".share-modal"))
      |> assert_has(css(".share-link"))
    end
  end

  describe "Multi-Agent - Accessibility" do
    @tag :authenticated
    @tag :a11y
    test "agent panel is keyboard navigable", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> send_keys([:tab])
      |> assert_has(css(".agent-card:focus"))
      |> send_keys([:arrow_down])
      |> assert_has(css(".agent-card:nth-child(2):focus"))
    end

    @tag :authenticated
    @tag :a11y
    test "agent selection announced", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".agent-card[role='checkbox']"))
      |> assert_has(css(".agent-card[aria-checked]"))
    end

    @tag :authenticated
    @tag :a11y
    test "messages have proper ARIA labels", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css(".chat-messages[role='log']"))
    end

    @tag :authenticated
    @tag :a11y
    test "status changes announced", %{session: session} do
      session
      |> visit("/multi-agent-chat")
      |> assert_has(css("[aria-live]"))
    end
  end
end
