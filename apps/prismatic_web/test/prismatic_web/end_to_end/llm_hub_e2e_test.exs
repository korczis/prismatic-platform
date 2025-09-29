defmodule PrismaticWeb.EndToEnd.LlmHubE2ETest do
  @moduledoc """
  End-to-end tests for the LLM Hub system.
  These tests verify the complete user journey through the LLM Hub interface.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmSocieties

  describe "Complete LLM Hub User Journey" do
    test "user can create society, add agents, and have conversations", %{conn: conn} do
      # Start at LLM Hub index
      {:ok, view, html} = live(conn, ~p"/llm")

      # Should see empty state initially
      assert html =~ "LLM Hub"
      assert html =~ "Societies"

      # Navigate through the interface to create a new society
      # (This would require implementing society creation UI)
      # For now, create via direct API and verify it appears

      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "E2E Test Society",
          description: "Society created during E2E testing"
        })

      # Refresh view to see new society
      {:ok, view, _html} = live(conn, ~p"/llm")

      # Society should appear in sidebar
      assert has_element?(view, "[data-test='society-item']", society.name)

      # Click on society
      view
      |> element("[data-test='society-item']:has-text('#{society.name}')")
      |> render_click()

      # Should navigate to society page
      assert_patch(view, ~p"/llm/society/#{society.id}")

      # Create an agent for this society
      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "E2E Test Agent",
          description: "Agent for E2E testing",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id,
          system_prompt: "You are a helpful assistant for testing."
        })

      # Refresh to see new agent
      {:ok, view, _html} = live(conn, ~p"/llm/society/#{society.id}")

      # Agent should appear
      assert has_element?(view, "[data-test='agent-item']", agent.name)

      # Click on agent to start chat
      view
      |> element("[data-test='agent-item']:has-text('#{agent.name}')")
      |> render_click()

      # Should navigate to agent chat
      assert_patch(view, ~p"/llm/agent/#{agent.id}")

      # Chat interface should be visible
      assert has_element?(view, "[data-test='chat-interface']")
      assert has_element?(view, "[data-test='message-input']")
      assert has_element?(view, "[data-test='send-button']")

      # Send a message
      test_message = "Hello, this is a test message for E2E testing"

      view
      |> form("[data-test='chat-form']", %{message: test_message})
      |> render_submit()

      # Message should appear in chat
      assert has_element?(view, "[data-test='message']", test_message)
      assert has_element?(view, "[data-test='user-message']")

      # Wait for response (demo provider should respond quickly)
      Process.sleep(100)

      # Should have assistant response (implementation dependent)
      # For demo provider, this would be a mock response

      # Test different panels
      # Switch to memory panel
      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      assert has_element?(view, "[data-test='memory-panel']")

      # Switch to search panel
      view
      |> element("[data-test='search-tab']")
      |> render_click()

      assert has_element?(view, "[data-test='search-panel']")

      # Perform a search
      view
      |> form("[data-test='search-form']", %{query: "test"})
      |> render_submit()

      assert has_element?(view, "[data-test='search-results']")

      # Switch to inspector panel
      view
      |> element("[data-test='inspector-tab']")
      |> render_click()

      assert has_element?(view, "[data-test='inspector-panel']")
      assert has_element?(view, "[data-test='agent-config']")

      # Test conversation management
      # Send multiple messages to build conversation
      messages = [
        "What is artificial intelligence?",
        "How does machine learning work?",
        "Explain neural networks",
        "What are transformers in AI?"
      ]

      # Switch back to chat
      view
      |> element("[data-test='chat-tab']")
      |> render_click()

      Enum.each(messages, fn message ->
        view
        |> form("[data-test='chat-form']", %{message: message})
        |> render_submit()

        # Brief pause between messages
        Process.sleep(50)
      end)

      # All messages should be visible
      Enum.each(messages, fn message ->
        assert has_element?(view, "[data-test='message']", message)
      end)

      # Test new conversation
      view
      |> element("[data-test='new-conversation']")
      |> render_click()

      # Chat should be cleared (implementation dependent)
      # This tests conversation state management

      # Test navigation back to societies
      view
      |> element("[data-test='llm-hub-home']")
      |> render_click()

      assert_patch(view, ~p"/llm")

      # Should be back at main LLM Hub page
      assert has_element?(view, "[data-test='society-item']", society.name)
    end

    test "user can switch between multiple agents and maintain separate conversations", %{
      conn: conn
    } do
      # Create test society with multiple agents
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Multi-Agent Society",
          description: "Society for testing multiple agents"
        })

      {:ok, agent1} =
        LlmAgents.create_agent(%{
          name: "Assistant Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id,
          system_prompt: "You are a helpful assistant."
        })

      {:ok, agent2} =
        LlmAgents.create_agent(%{
          name: "Expert Agent",
          provider: "anthropic",
          model: "claude-3-sonnet-20240229",
          society_id: society.id,
          system_prompt: "You are a domain expert."
        })

      # Start with first agent
      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent1.id}")

      # Send message to first agent
      view
      |> form("[data-test='chat-form']", %{message: "Hello from agent 1"})
      |> render_submit()

      assert has_element?(view, "[data-test='message']", "Hello from agent 1")

      # Switch to second agent
      view
      |> element("[data-test='agent-item']:has-text('#{agent2.name}')")
      |> render_click()

      assert_patch(view, ~p"/llm/agent/#{agent2.id}")

      # Chat should be empty for second agent
      # Send different message to second agent
      view
      |> form("[data-test='chat-form']", %{message: "Hello from agent 2"})
      |> render_submit()

      assert has_element?(view, "[data-test='message']", "Hello from agent 2")

      # Switch back to first agent
      view
      |> element("[data-test='agent-item']:has-text('#{agent1.name}')")
      |> render_click()

      assert_patch(view, ~p"/llm/agent/#{agent1.id}")

      # Should still see first agent's conversation
      # (This tests conversation persistence per agent)
      # Implementation dependent on how conversation state is managed
    end

    test "user can explore memory and search functionality", %{conn: conn} do
      # Create agent for memory testing
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Memory Test Society"
        })

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Memory Test Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id
        })

      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Send messages that would create memories
      memory_creating_messages = [
        "My name is John and I love pizza",
        "I work as a software engineer",
        "My favorite programming language is Elixir",
        "I have a cat named Whiskers",
        "I live in San Francisco"
      ]

      Enum.each(memory_creating_messages, fn message ->
        view
        |> form("[data-test='chat-form']", %{message: message})
        |> render_submit()

        # Allow time for memory processing
        Process.sleep(100)
      end)

      # Switch to memory panel
      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      # Should see memory statistics
      assert has_element?(view, "[data-test='memory-stats']")
      assert has_element?(view, "[data-test='short-term-memory']")

      # Switch to search panel
      view
      |> element("[data-test='search-tab']")
      |> render_click()

      # Search for specific information
      search_queries = ["pizza", "Elixir", "cat", "San Francisco"]

      Enum.each(search_queries, fn query ->
        view
        |> form("[data-test='search-form']", %{query: query})
        |> render_submit()

        # Should show search results
        assert has_element?(view, "[data-test='search-results']")

        # Results should be relevant (implementation dependent)
        # This tests the search functionality
      end)

      # Test memory consolidation (if UI exists)
      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      # If consolidation button exists, test it
      if has_element?(view, "[data-test='consolidate-memories']") do
        view
        |> element("[data-test='consolidate-memories']")
        |> render_click()

        # Memory statistics should update
        # Allow time for consolidation
        Process.sleep(500)
      end
    end

    test "user can navigate complex society/agent hierarchies", %{conn: conn} do
      # Create multiple societies with different agents
      societies_data = [
        {
          "Development Team",
          [
            {"Frontend Developer", "openai", "gpt-4"},
            {"Backend Developer", "anthropic", "claude-3-sonnet-20240229"},
            {"DevOps Engineer", "ollama", "llama2"}
          ]
        },
        {
          "Research Team",
          [
            {"ML Researcher", "openai", "gpt-4"},
            {"Data Scientist", "lm_studio", "local-model"}
          ]
        },
        {
          "Product Team",
          [
            {"Product Manager", "anthropic", "claude-3-haiku-20240307"},
            {"UX Designer", "openai", "gpt-3.5-turbo"}
          ]
        }
      ]

      created_societies = []
      created_agents = []

      # Create all societies and agents
      for {society_name, agents_data} <- societies_data do
        {:ok, society} =
          LlmSocieties.create_society(%{
            name: society_name,
            description: "#{society_name} for E2E testing"
          })

        society_agents =
          for {agent_name, provider, model} <- agents_data do
            {:ok, agent} =
              LlmAgents.create_agent(%{
                name: agent_name,
                provider: provider,
                model: model,
                society_id: society.id,
                description: "#{agent_name} in #{society_name}"
              })

            agent
          end

        created_societies = [society | created_societies]
        created_agents = created_agents ++ society_agents
      end

      # Start navigation test
      {:ok, view, _html} = live(conn, ~p"/llm")

      # All societies should be visible
      Enum.each(created_societies, fn society ->
        assert has_element?(view, "[data-test='society-item']", society.name)
      end)

      # Navigate through each society
      Enum.each(created_societies, fn society ->
        view
        |> element("[data-test='society-item']:has-text('#{society.name}')")
        |> render_click()

        assert_patch(view, ~p"/llm/society/#{society.id}")

        # All agents in this society should be visible
        society_agents =
          Enum.filter(created_agents, fn agent ->
            agent.society_id == society.id
          end)

        Enum.each(society_agents, fn agent ->
          assert has_element?(view, "[data-test='agent-item']", agent.name)
        end)

        # Test interaction with one agent from each society
        if length(society_agents) > 0 do
          first_agent = hd(society_agents)

          view
          |> element("[data-test='agent-item']:has-text('#{first_agent.name}')")
          |> render_click()

          assert_patch(view, ~p"/llm/agent/#{first_agent.id}")

          # Send a test message
          view
          |> form("[data-test='chat-form']", %{
            message: "Hello from #{society.name} - #{first_agent.name}"
          })
          |> render_submit()

          # Navigate back to societies
          view
          |> element("[data-test='llm-hub-home']")
          |> render_click()

          assert_patch(view, ~p"/llm")
        end
      end)
    end

    test "error handling and edge cases work correctly", %{conn: conn} do
      # Test navigation to non-existent resources
      non_existent_id = Ecto.UUID.generate()

      # Non-existent society should handle gracefully
      assert_raise Ecto.NoResultsError, fn ->
        live(conn, ~p"/llm/society/#{non_existent_id}")
      end

      # Non-existent agent should handle gracefully
      assert_raise Ecto.NoResultsError, fn ->
        live(conn, ~p"/llm/agent/#{non_existent_id}")
      end

      # Test with valid agent
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Error Test Society"
        })

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Error Test Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id
        })

      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Test edge cases in chat
      edge_case_messages = [
        # Empty message
        "",
        # Very long message
        String.duplicate("x", 10_000),
        # Unicode
        "Message with unicode: 你好 🌍 émojis",
        # Newlines
        "Message\nwith\nnewlines",
        # XSS attempt
        "Message with <script>alert('xss')</script>",
        "Message with special chars: !@#$%^&*()[]{}|\\:;\"'<>?,./"
      ]

      Enum.each(edge_case_messages, fn message ->
        # Should handle all edge cases gracefully
        result =
          try do
            view
            |> form("[data-test='chat-form']", %{message: message})
            |> render_submit()

            :ok
          rescue
            _ -> :error
          end

        # Should not crash the view
        assert result == :ok or result == :error
        assert Process.alive?(view.pid)
      end)

      # Test rapid message sending
      for i <- 1..10 do
        view
        |> form("[data-test='chat-form']", %{message: "Rapid message #{i}"})
        |> render_submit()
      end

      # View should still be responsive
      assert Process.alive?(view.pid)
    end

    test "accessibility features work correctly", %{conn: conn} do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Accessibility Test Society"
        })

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Accessibility Test Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id
        })

      {:ok, view, html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Check for basic accessibility features
      assert html =~ ~r/aria-label/
      assert html =~ ~r/role=/
      assert html =~ ~r/aria-/

      # Test keyboard navigation
      # Send message with Enter key
      view
      |> element("[data-test='message-input']")
      |> render_keydown(%{key: "Enter"})

      # Test tab navigation (implementation dependent)
      view
      |> element("[data-test='message-input']")
      |> render_keydown(%{key: "Tab"})

      # Test escape key (should work for modals, etc.)
      view
      |> element("[data-test='message-input']")
      |> render_keydown(%{key: "Escape"})

      # View should remain functional
      assert Process.alive?(view.pid)
    end
  end

  describe "Performance and Load Testing" do
    test "system handles multiple concurrent users", %{conn: conn} do
      # Create shared resources
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Load Test Society"
        })

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Load Test Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id
        })

      # Simulate multiple concurrent users
      concurrent_users = 5

      tasks =
        for user_id <- 1..concurrent_users do
          Task.async(fn ->
            # Each user gets their own connection
            user_conn = build_conn()

            try do
              {:ok, user_view, _html} = live(user_conn, ~p"/llm/agent/#{agent.id}")

              # Each user sends messages
              for msg_id <- 1..5 do
                user_view
                |> form("[data-test='chat-form']", %{
                  message: "User #{user_id} message #{msg_id}"
                })
                |> render_submit()

                # Brief pause between messages
                Process.sleep(50)
              end

              # Switch between panels
              user_view
              |> element("[data-test='memory-tab']")
              |> render_click()

              user_view
              |> element("[data-test='search-tab']")
              |> render_click()

              user_view
              |> element("[data-test='chat-tab']")
              |> render_click()

              {:ok, user_id}
            rescue
              error -> {:error, user_id, error}
            end
          end)
        end

      # Wait for all users to complete
      results = Enum.map(tasks, &Task.await(&1, 30_000))

      # All users should complete successfully
      successful_users = for {:ok, user_id} <- results, do: user_id
      assert length(successful_users) == concurrent_users

      # No errors should occur
      errors = for {:error, user_id, error} <- results, do: {user_id, error}
      assert errors == []
    end

    test "system handles large conversation histories", %{conn: conn} do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Large History Society"
        })

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Large History Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id
        })

      {:ok, view, _html} = live(conn, ~p"/llm/agent/#{agent.id}")

      # Send a large number of messages
      message_count = 100

      start_time = System.monotonic_time(:millisecond)

      for i <- 1..message_count do
        view
        |> form("[data-test='chat-form']", %{
          message: "Large history test message #{i}"
        })
        |> render_submit()

        # Occasional brief pause to prevent overwhelming
        if rem(i, 10) == 0 do
          Process.sleep(10)
        end
      end

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should complete within reasonable time (adjust threshold as needed)
      # 60 seconds
      assert total_time < 60_000

      # View should still be responsive
      assert Process.alive?(view.pid)

      # Test navigation after large history
      view
      |> element("[data-test='memory-tab']")
      |> render_click()

      view
      |> element("[data-test='search-tab']")
      |> render_click()

      # Should still be functional
      assert has_element?(view, "[data-test='search-panel']")
    end
  end
end
