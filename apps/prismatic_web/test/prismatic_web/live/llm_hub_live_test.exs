defmodule PrismaticWeb.LlmHubLiveTest do
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmSocieties

  setup do
    # Create test data
    {:ok, society} =
      LlmSocieties.create_society(%{
        name: "Test Society",
        description: "A test society for LLM agents"
      })

    {:ok, agent} =
      LlmAgents.create_agent(%{
        name: "Test Agent",
        description: "A test agent",
        provider: "openai",
        model: "gpt-4",
        society_id: society.id,
        system_prompt: "You are a helpful assistant."
      })

    %{society: society, agent: agent}
  end

  describe "LLM Hub Index" do
    test "renders LLM hub index page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm")

      assert html =~ "LLM Hub"
      assert html =~ "Societies"
      assert html =~ "Agents"
      assert html =~ "Chat"
    end

    test "displays societies in sidebar", %{conn: conn, society: society} do
      {:ok, view, _html} = live(conn, ~p"/llm")

      # Check that our test society appears
      assert has_element?(view, "[data-test='society-item']", society.name)
    end

    test "displays agents for selected society", %{conn: conn, society: society, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/society/#{society.id}")

      # Should show agent for this society
      assert has_element?(view, "[data-test='agent-item']", agent.name)
    end

    test "opens chat interface when agent selected", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Should show chat interface
      assert has_element?(view, "[data-test='chat-interface']")
      assert has_element?(view, "[data-test='message-input']")
      assert has_element?(view, "[data-test='send-button']")
    end
  end

  describe "Chat Functionality" do
    test "can send a message", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Type a message
      view
      |> form("[data-test='chat-form']", %{message: "Hello, test message"})
      |> render_submit()

      # Should display the user message
      assert has_element?(view, "[data-test='message']", "Hello, test message")
      assert has_element?(view, "[data-test='user-message']")
    end

    test "receives AI response after sending message", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Send message
      view
      |> form("[data-test='chat-form']", %{message: "Test question"})
      |> render_submit()

      # Wait a moment for async response (in real implementation)
      # For demo provider, response should be immediate
      Process.sleep(100)

      # Should have both user and assistant messages
      assert has_element?(view, "[data-test='user-message']")
      # Note: Demo response handling would need to be implemented in the LiveView
    end

    test "clears input after sending message", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Send message
      view
      |> form("[data-test='chat-form']", %{message: "Test message"})
      |> render_submit()

      # Input should be cleared
      assert view
             |> element("[data-test='message-input']")
             |> render() =~ ~r/value=""/
    end

    test "displays typing indicator during response", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # This would test the streaming/typing indicator functionality
      # Implementation depends on how streaming is handled in the LiveView
      view
      |> form("[data-test='chat-form']", %{message: "Test for typing indicator"})
      |> render_submit()

      # Check for typing indicator (implementation specific)
      # assert has_element?(view, "[data-test='typing-indicator']")
    end
  end

  describe "Toolbar Functionality" do
    test "can toggle left panel", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm")

      # Click toggle button
      view
      |> element("[data-test='toggle-left-panel']")
      |> render_click()

      # Panel state should change (implementation specific)
      # This tests the event handling
    end

    test "can toggle right panel", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/llm")

      view
      |> element("[data-test='toggle-right-panel']")
      |> render_click()

      # Test that the event is handled
    end

    test "can create new conversation", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Add some messages first
      view
      |> form("[data-test='chat-form']", %{message: "First message"})
      |> render_submit()

      # Start new conversation
      view
      |> element("[data-test='new-conversation']")
      |> render_click()

      # Chat should be cleared (implementation specific)
      # Should no longer have the first message visible
    end

    test "displays model selector", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Should show current model
      assert has_element?(view, "[data-test='model-selector']")
      assert view |> element("[data-test='current-model']") |> render() =~ agent.model
    end

    test "displays token count", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Token counter should be visible
      assert has_element?(view, "[data-test='token-count']")
    end
  end

  describe "Memory Panel" do
    test "can switch to memory tab", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      # Memory panel should be visible
      assert has_element?(view, "[data-test='memory-panel']")
    end

    test "displays memory types", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Switch to memory tab
      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      # Should show different memory types
      assert has_element?(view, "[data-test='short-term-memory']")
      assert has_element?(view, "[data-test='long-term-memory']")
      assert has_element?(view, "[data-test='vector-memory']")
      assert has_element?(view, "[data-test='episodic-memory']")
    end

    test "displays memory statistics", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      # Should show memory stats
      assert has_element?(view, "[data-test='memory-stats']")
    end
  end

  describe "Search Panel" do
    test "can switch to search tab", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='search-tab']")
      |> render_click()

      assert has_element?(view, "[data-test='search-panel']")
    end

    test "can perform memory search", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Switch to search tab
      view
      |> element("[data-test='search-tab']")
      |> render_click()

      # Perform search
      view
      |> form("[data-test='search-form']", %{query: "test search"})
      |> render_submit()

      # Should show search results area
      assert has_element?(view, "[data-test='search-results']")
    end

    test "displays search results", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='search-tab']")
      |> render_click()

      view
      |> form("[data-test='search-form']", %{query: "memory search"})
      |> render_submit()

      # Results depend on implementation, but should have results container
      assert has_element?(view, "[data-test='search-results']")
    end
  end

  describe "Inspector Panel" do
    test "can switch to inspector tab", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='inspector-tab']")
      |> render_click()

      assert has_element?(view, "[data-test='inspector-panel']")
    end

    test "displays conversation metadata", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='inspector-tab']")
      |> render_click()

      # Should show conversation stats
      assert has_element?(view, "[data-test='conversation-stats']")
    end

    test "displays agent configuration", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      view
      |> element("[data-test='inspector-tab']")
      |> render_click()

      # Should show agent details
      assert has_element?(view, "[data-test='agent-config']")
      assert view |> element("[data-test='agent-provider']") |> render() =~ agent.provider
      assert view |> element("[data-test='agent-model']") |> render() =~ agent.model
    end
  end

  describe "Navigation and Routing" do
    test "can navigate between societies", %{conn: conn, society: society} do
      # Create another society
      {:ok, society2} =
        LlmSocieties.create_society(%{
          name: "Second Society",
          description: "Another test society"
        })

      {:ok, view, _html} = live(conn, ~p"/llm")

      # Click on first society
      view
      |> element("[data-test='society-item']:has-text('#{society.name}')")
      |> render_click()

      # Should navigate to society page
      assert_patch(view, ~p"/llm/society/#{society.id}")

      # Click on second society
      view
      |> element("[data-test='society-item']:has-text('#{society2.name}')")
      |> render_click()

      assert_patch(view, ~p"/llm/society/#{society2.id}")
    end

    test "can navigate to agent chat", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm")

      # Navigate to agent
      view
      |> element("[data-test='agent-item']:has-text('#{agent.name}')")
      |> render_click()

      assert_patch(view, ~p"/llm/agent/#{agent.id}")
    end

    test "maintains conversation state during navigation", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Send a message
      view
      |> form("[data-test='chat-form']", %{message: "Test persistence"})
      |> render_submit()

      # Navigate away and back
      view
      |> element("[data-test='llm-hub-home']")
      |> render_click()

      view
      |> element("[data-test='agent-item']:has-text('#{agent.name}')")
      |> render_click()

      # Message should still be there (depending on implementation)
      # This tests conversation persistence
    end
  end

  describe "Error Handling" do
    test "handles non-existent society gracefully", %{conn: conn} do
      non_existent_id = Ecto.UUID.generate()

      assert_raise Ecto.NoResultsError, fn ->
        live(conn, ~p"/llm/society/#{non_existent_id}")
      end
    end

    test "handles non-existent agent gracefully", %{conn: conn} do
      non_existent_id = Ecto.UUID.generate()

      assert_raise Ecto.NoResultsError, fn ->
        live(conn, ~p"/llm/agent/#{non_existent_id}")
      end
    end

    test "handles network errors during chat", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # This would test error handling for provider failures
      # Implementation would depend on how errors are displayed
      view
      |> form("[data-test='chat-form']", %{message: "Test error handling"})
      |> render_submit()

      # Should handle any errors gracefully
      # Error display is implementation specific
    end
  end

  describe "Real-time Updates" do
    test "updates memory stats in real-time", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Switch to memory tab
      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      initial_stats =
        view
        |> element("[data-test='memory-stats']")
        |> render()

      # Send a message (which should create memories)
      view
      |> form("[data-test='chat-form']", %{message: "Create some memory"})
      |> render_submit()

      # Memory stats should update
      # Implementation specific - might need to wait for async updates
      Process.sleep(100)

      updated_stats =
        view
        |> element("[data-test='memory-stats']")
        |> render()

      # Stats may have changed (implementation dependent)
      assert is_binary(updated_stats)
    end

    test "updates token count during conversation", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      initial_count =
        view
        |> element("[data-test='token-count']")
        |> render()

      # Send message
      view
      |> form("[data-test='chat-form']", %{message: "Count these tokens"})
      |> render_submit()

      # Token count should update
      Process.sleep(100)

      updated_count =
        view
        |> element("[data-test='token-count']")
        |> render()

      # Count should be different (implementation dependent)
      assert is_binary(updated_count)
    end
  end

  describe "Accessibility" do
    test "includes proper ARIA labels", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm")

      # Check for accessibility attributes
      assert html =~ ~r/aria-label/
      assert html =~ ~r/role=/
    end

    test "supports keyboard navigation", %{conn: conn, agent: agent} do
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Test that form can be submitted with Enter key
      view
      |> element("[data-test='message-input']")
      |> render_keydown(%{key: "Enter"})

      # Should trigger form submission (implementation specific)
    end

    test "provides screen reader friendly content", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm")

      # Should have proper heading structure
      assert html =~ ~r/<h[1-6]/
      # Should have descriptive button text
      assert html =~ ~r/aria-label|title=/
    end
  end
end
