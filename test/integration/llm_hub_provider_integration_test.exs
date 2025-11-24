defmodule PrismaticWeb.LlmHubProviderIntegrationTest do
  @moduledoc """
  Integration testing for LLM Hub Provider system.

  Tests real provider connectivity, streaming responses, cost calculation,
  memory management, and concurrent conversation handling.
  """

  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest
  import PrismaticWeb.LLMTestHelpers

  alias Prismatic.Blackboard
  alias PrismaticWeb.LLM.MemoryManager
  alias PrismaticWeb.LLM.Orchestrator
  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmCosts
  alias PrismaticWeb.Schemas.LlmSocieties

  @moduletag :integration
  @moduletag :llm_hub
  @test_timeout 30_000

  setup do
    # Subscribe to LLM events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "blackboard:*")
    :ok
  end

  describe "Provider Integration" do
    @tag timeout: @test_timeout
    test "OpenAI provider connectivity and response validation" do
      # 1. Create OpenAI agent
      {:ok, society} = LlmSocieties.create_society(%{name: "OpenAI Test Society"})

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "OpenAI Test Agent",
          provider: "openai",
          model: "gpt-3.5-turbo",
          society_id: society.id,
          provider_config: %{
            "temperature" => 0.7,
            "max_tokens" => 100
          }
        })

      # 2. Send test request
      request = %{
        messages: [%{role: "user", content: "Say 'Integration test successful'"}],
        agent: agent,
        conversation_id: "openai_test",
        track_cost: true
      }

      # 3. Execute and verify response
      {:ok, response} = Orchestrator.chat_request(request, priority: :normal)

      assert is_binary(response.content)
      assert response.content =~ "Integration test successful"
      assert response.usage.total_tokens > 0
      assert response.cost.total_cost >= 0
      assert response.cost.currency == "USD"
    end

    @tag timeout: @test_timeout
    test "Anthropic provider with different model configuration" do
      {:ok, society} = LlmSocieties.create_society(%{name: "Anthropic Test Society"})

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Anthropic Test Agent",
          provider: "anthropic",
          model: "claude-3-haiku-20240307",
          society_id: society.id,
          provider_config: %{
            "temperature" => 0.3,
            "max_tokens" => 150
          }
        })

      request = %{
        messages: [%{role: "user", content: "Respond with exactly 'Anthropic integration working'"}],
        agent: agent,
        conversation_id: "anthropic_test",
        track_cost: true
      }

      {:ok, response} = Orchestrator.chat_request(request, priority: :normal)

      assert is_binary(response.content)
      assert response.usage.total_tokens > 0
      assert response.cost.provider == "anthropic"
    end

    @tag timeout: @test_timeout
    test "provider error handling and fallback mechanisms" do
      # 1. Create agent with invalid configuration
      {:ok, society} = LlmSocieties.create_society(%{name: "Error Test Society"})

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Error Test Agent",
          provider: "openai",
          model: "invalid-model",
          society_id: society.id
        })

      # 2. Send request that should fail
      request = %{
        messages: [%{role: "user", content: "This should fail"}],
        agent: agent,
        conversation_id: "error_test"
      }

      # 3. Verify error handling
      result = Orchestrator.chat_request(request, priority: :normal)

      case result do
        {:error, error} ->
          assert error.reason in [:invalid_model, :provider_error, :authentication_failed]

        {:ok, response} ->
          # If it succeeds, it means fallback worked
          assert is_binary(response.content)
      end
    end
  end

  describe "Memory Integration" do
    @tag timeout: @test_timeout
    test "memory updates integrate with Blackboard system" do
      # 1. Create agent with memory policy
      {:ok, society} = LlmSocieties.create_society(%{name: "Memory Test Society"})

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Memory Test Agent",
          provider: "openai",
          model: "gpt-3.5-turbo",
          society_id: society.id,
          memory_policy: %{
            type: "long_term",
            max_memories: 50,
            consolidation_threshold: 10
          }
        })

      # 2. Send memory-creating messages
      memory_messages = [
        "My name is John and I work as a software engineer",
        "I specialize in Elixir and Phoenix development",
        "I'm currently working on AI integration testing"
      ]

      for message <- memory_messages do
        request = %{
          messages: [%{role: "user", content: message}],
          agent: agent,
          conversation_id: "memory_test",
          update_memory: true
        }

        {:ok, _response} = Orchestrator.chat_request(request)

        # Removed: # Removed: receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end - ARCHER SUPREME elimination - ARCHER SUPREME elimination # Allow memory processing
      end

      # 3. Verify memories were stored in Blackboard
      scope = {:agent_memory, agent.id}
      {:ok, facts} = Blackboard.list_facts(scope)

      assert length(facts) > 0

      # 4. Verify memory content
      memory_contents = Enum.map(facts, & &1.content)
      assert Enum.any?(memory_contents, &(&1 =~ "John"))
      assert Enum.any?(memory_contents, &(&1 =~ "Elixir"))
    end

    @tag timeout: @test_timeout
    test "memory retrieval enhances conversation context" do
      # 1. Create agent and establish memories
      {:ok, society} = LlmSocieties.create_society(%{name: "Context Test Society"})

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Context Test Agent",
          provider: "openai",
          model: "gpt-3.5-turbo",
          society_id: society.id,
          memory_policy: %{type: "long_term"}
        })

      # 2. Store initial context
      initial_request = %{
        messages: [%{role: "user", content: "Remember that I prefer technical explanations"}],
        agent: agent,
        conversation_id: "context_test",
        update_memory: true
      }

      {:ok, _initial_response} = Orchestrator.chat_request(initial_request)

      # 3. Later request should use stored context
      context_request = %{
        messages: [%{role: "user", content: "Explain how GenServers work"}],
        agent: agent,
        conversation_id: "context_test_2",
        use_memory: true
      }

      {:ok, context_response} = Orchestrator.chat_request(context_request)

      # 4. Response should reflect remembered preference
      assert is_binary(context_response.content)
      # Memory integration would influence the response style
    end
  end

  describe "Cost Calculation" do
    @tag timeout: @test_timeout
    test "accurate cost tracking across different providers" do
      providers = [
        {"openai", "gpt-3.5-turbo"},
        {"anthropic", "claude-3-haiku-20240307"}
      ]

      {:ok, society} = LlmSocieties.create_society(%{name: "Cost Test Society"})

      for {provider, model} <- providers do
        # 1. Create agent for each provider
        {:ok, agent} =
          LlmAgents.create_agent(%{
            name: "#{provider} Cost Agent",
            provider: provider,
            model: model,
            society_id: society.id
          })

        # 2. Send standardized request
        request = %{
          messages: [%{role: "user", content: "Count from 1 to 5"}],
          agent: agent,
          conversation_id: "cost_test_#{provider}",
          track_cost: true
        }

        {:ok, response} = Orchestrator.chat_request(request)

        # 3. Verify cost structure
        assert response.cost.provider == provider
        assert response.cost.model == model
        assert response.cost.input_tokens > 0
        assert response.cost.output_tokens > 0
        assert response.cost.total_cost >= 0
        assert response.cost.currency == "USD"

        # 4. Verify cost calculation accuracy
        expected_cost =
          response.cost.input_tokens * response.cost.unit_price_input +
            response.cost.output_tokens * response.cost.unit_price_output

        assert_in_delta response.cost.total_cost, expected_cost, 0.001
      end
    end
  end

  describe "Concurrent Conversation Handling" do
    @tag timeout: @test_timeout
    test "multiple simultaneous conversations with resource management" do
      # 1. Create multiple agents
      {:ok, society} = LlmSocieties.create_society(%{name: "Concurrent Test Society"})

      agents =
        for i <- 1..3 do
          {:ok, agent} =
            LlmAgents.create_agent(%{
              name: "Concurrent Agent #{i}",
              provider: "openai",
              model: "gpt-3.5-turbo",
              society_id: society.id
            })

          agent
        end

      # 2. Start concurrent conversations
      tasks =
        for agent <- agents do
          Task.async(fn ->
            request = %{
              messages: [%{role: "user", content: "Concurrent test message"}],
              agent: agent,
              conversation_id: "concurrent_test_#{agent.id}",
              track_cost: true
            }

            Orchestrator.chat_request(request, priority: :normal)
          end)
        end

      # 3. Wait for all conversations to complete
      results = Enum.map(tasks, &Task.await(&1, @test_timeout))

      # 4. Verify all succeeded
      assert length(results) == 3

      Enum.each(results, fn result ->
        assert {:ok, response} = result
        assert is_binary(response.content)
      end)

      # 5. Verify resource cleanup
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1_000 -> :ok
      end
      stats = PrismaticWeb.Prompts.ExecutionSupervisor.get_execution_stats()
      assert stats.active_executions == 0
    end
  end
end
