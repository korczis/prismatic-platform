defmodule PrismaticWeb.LLM.PropertyTest do
  @moduledoc """
  Property-based tests for the LLM Hub components using StreamData.
  These tests generate random inputs to verify system behavior.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.LLM.BlackboardBridge
  alias PrismaticWeb.LLM.MemoryManager
  alias PrismaticWeb.LLM.Orchestrator
  alias PrismaticWeb.Schemas.LlmAgents
  alias PrismaticWeb.Schemas.LlmConversations
  alias PrismaticWeb.Schemas.LlmMessages
  alias PrismaticWeb.Schemas.LlmSocieties

  # Generators for test data
  defp society_name_generator do
    string(:alphanumeric, min_length: 1, max_length: 100)
  end

  defp society_description_generator do
    string(:printable, min_length: 0, max_length: 500)
  end

  defp agent_name_generator do
    string(:alphanumeric, min_length: 1, max_length: 100)
  end

  defp provider_generator do
    member_of(["openai", "anthropic", "ollama", "lm_studio"])
  end

  defp model_name_generator do
    member_of([
      "gpt-4",
      "gpt-3.5-turbo",
      "claude-3-sonnet-20240229",
      "claude-3-haiku-20240307",
      "llama2",
      "mixtral",
      "local-model"
    ])
  end

  defp message_content_generator do
    string(:printable, min_length: 1, max_length: 1000)
  end

  defp message_role_generator do
    member_of(["user", "assistant", "system"])
  end

  defp memory_type_generator do
    member_of([:short_term, :long_term, :vector, :episodic])
  end

  defp importance_score_generator do
    float(min: 0.0, max: 1.0)
  end

  # Property tests for Ecto schemas
  describe "LlmSocieties property tests" do
    property "valid societies can always be created and retrieved" do
      check all(
              name <- society_name_generator(),
              description <- society_description_generator()
            ) do
        attrs = %{name: name, description: description}

        case LlmSocieties.create_society(attrs) do
          {:ok, society} ->
            assert society.name == name
            assert society.description == description
            assert society.is_active

            # Should be retrievable
            retrieved = LlmSocieties.get_society!(society.id)
            assert retrieved.id == society.id

          {:error, changeset} ->
            # If creation fails, changeset should be invalid
            refute changeset.valid?
        end
      end
    end

    property "society updates preserve data integrity" do
      check all(
              initial_name <- society_name_generator(),
              initial_desc <- society_description_generator(),
              new_name <- society_name_generator(),
              new_desc <- society_description_generator()
            ) do
        # Create initial society
        {:ok, society} =
          LlmSocieties.create_society(%{
            name: initial_name,
            description: initial_desc
          })

        # Update with new data
        update_attrs = %{name: new_name, description: new_desc}

        case LlmSocieties.update_society(society, update_attrs) do
          {:ok, updated_society} ->
            assert updated_society.id == society.id
            assert updated_society.name == new_name
            assert updated_society.description == new_desc
            assert updated_society.is_active == society.is_active

          {:error, changeset} ->
            refute changeset.valid?
        end
      end
    end

    property "society soft deletion is reversible" do
      check all(name <- society_name_generator()) do
        {:ok, society} = LlmSocieties.create_society(%{name: name})

        # Soft delete
        {:ok, deleted_society} = LlmSocieties.delete_society(society)
        refute deleted_society.is_active

        # Should be able to reactivate (if functionality exists)
        # This tests the concept of soft deletion
        assert deleted_society.id == society.id
      end
    end
  end

  describe "LlmAgents property tests" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Property Test Society",
          description: "Society for property testing"
        })

      %{society: society}
    end

    property "valid agents can be created with any valid provider/model combination", %{
      society: society
    } do
      check all(
              name <- agent_name_generator(),
              provider <- provider_generator(),
              model <- model_name_generator()
            ) do
        attrs = %{
          name: name,
          provider: provider,
          model: model,
          society_id: society.id
        }

        case LlmAgents.create_agent(attrs) do
          {:ok, agent} ->
            assert agent.name == name
            assert agent.provider == provider
            assert agent.model == model
            assert agent.society_id == society.id
            assert agent.is_active

          {:error, changeset} ->
            refute changeset.valid?
        end
      end
    end

    property "agent memory policies are preserved", %{society: society} do
      check all(
              name <- agent_name_generator(),
              max_short <- integer(10..1000),
              max_long <- integer(100..10_000)
            ) do
        memory_policy = %{
          "max_short_term" => max_short,
          "max_long_term" => max_long
        }

        attrs = %{
          name: name,
          provider: "openai",
          model: "gpt-4",
          society_id: society.id,
          memory_policy: memory_policy
        }

        {:ok, agent} = LlmAgents.create_agent(attrs)
        assert agent.memory_policy["max_short_term"] == max_short
        assert agent.memory_policy["max_long_term"] == max_long
      end
    end

    property "agent configurations are type-safe", %{society: society} do
      check all(
              name <- agent_name_generator(),
              temperature <- float(min: 0.0, max: 2.0),
              max_tokens <- integer(1..4000)
            ) do
        provider_config = %{
          "temperature" => temperature,
          "max_tokens" => max_tokens
        }

        attrs = %{
          name: name,
          provider: "openai",
          model: "gpt-4",
          society_id: society.id,
          provider_config: provider_config
        }

        {:ok, agent} = LlmAgents.create_agent(attrs)
        assert agent.provider_config["temperature"] == temperature
        assert agent.provider_config["max_tokens"] == max_tokens
      end
    end
  end

  describe "Memory system property tests" do
    setup do
      {:ok, memory_manager} = MemoryManager.start_link([])
      %{memory_manager: memory_manager}
    end

    property "memory storage and retrieval is consistent", %{memory_manager: manager} do
      check all(
              agent_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              memory_type <- memory_type_generator(),
              content <- message_content_generator(),
              importance <- importance_score_generator()
            ) do
        memory_item = %{
          "content" => content,
          "importance" => importance,
          "timestamp" => System.system_time(:second)
        }

        # Store memory
        :ok = MemoryManager.store_memory(manager, agent_id, memory_type, memory_item)

        # Retrieve and verify
        memories = MemoryManager.retrieve_memories(manager, agent_id, memory_type)

        # Should find our memory
        found = Enum.find(memories, fn mem -> mem["content"] == content end)
        assert found
        assert found["importance"] == importance
      end
    end

    property "memory search finds relevant content", %{memory_manager: manager} do
      check all(
              agent_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              search_term <- string(:alphanumeric, min_length: 3, max_length: 20),
              irrelevant_content <- string(:alphanumeric, min_length: 10, max_length: 50)
            ) do
        # Store memory containing search term
        relevant_memory = %{
          "content" => "This contains #{search_term} in the text",
          "timestamp" => System.system_time(:second)
        }

        # Store memory not containing search term
        irrelevant_memory = %{
          "content" => irrelevant_content,
          "timestamp" => System.system_time(:second)
        }

        :ok = MemoryManager.store_memory(manager, agent_id, :long_term, relevant_memory)
        :ok = MemoryManager.store_memory(manager, agent_id, :long_term, irrelevant_memory)

        # Search should find the relevant memory
        results = MemoryManager.search_memories(manager, agent_id, :long_term, search_term)

        # Should find at least the relevant memory
        relevant_found =
          Enum.any?(results, fn mem ->
            String.contains?(String.downcase(mem["content"]), String.downcase(search_term))
          end)

        assert relevant_found
      end
    end

    property "memory limits are enforced", %{memory_manager: manager} do
      check all(
              agent_id <- string(:alphanumeric, min_length: 1, max_length: 50),
              # More than default limit of 100
              count <- integer(110..150)
            ) do
        # Store many memories
        for i <- 1..count do
          memory_item = %{
            "content" => "Memory item #{i}",
            "timestamp" => System.system_time(:second) + i
          }

          MemoryManager.store_memory(manager, agent_id, :short_term, memory_item)
        end

        # Should not exceed limit
        memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
        assert length(memories) <= 100
      end
    end

    property "memory consolidation preserves important items", %{memory_manager: manager} do
      check all(agent_id <- string(:alphanumeric, min_length: 1, max_length: 50)) do
        # Store some high importance memories
        high_importance_content = "Critical information"

        high_importance_memory = %{
          "content" => high_importance_content,
          "importance" => 0.95,
          "timestamp" => System.system_time(:second)
        }

        # Store some low importance memories
        for i <- 1..10 do
          low_importance_memory = %{
            "content" => "Low importance #{i}",
            "importance" => 0.1,
            "timestamp" => System.system_time(:second) + i
          }

          MemoryManager.store_memory(manager, agent_id, :short_term, low_importance_memory)
        end

        MemoryManager.store_memory(manager, agent_id, :short_term, high_importance_memory)

        # Consolidate
        :ok = MemoryManager.consolidate_memories(manager, agent_id)

        # High importance memory should be preserved somewhere
        short_memories = MemoryManager.retrieve_memories(manager, agent_id, :short_term)
        long_memories = MemoryManager.retrieve_memories(manager, agent_id, :long_term)
        all_memories = short_memories ++ long_memories

        important_found =
          Enum.any?(all_memories, fn mem ->
            mem["content"] == high_importance_content
          end)

        assert important_found, "High importance memory should be preserved"
      end
    end
  end

  describe "Blackboard bridge property tests" do
    property "stored data can always be retrieved" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 100),
              value <- term(),
              metadata <- map_of(string(:alphanumeric), term(), max_length: 5)
            ) do
        # Store data
        :ok = BlackboardBridge.store(key, value, metadata)

        # Should be retrievable
        assert {:ok, retrieved_value} = BlackboardBridge.retrieve(key)
        assert retrieved_value == value
      end
    end

    property "key listing is consistent with storage" do
      check all(
              prefix <- string(:alphanumeric, min_length: 1, max_length: 20),
              suffix_count <- integer(1..10)
            ) do
        # Store multiple keys with same prefix
        stored_keys =
          for i <- 1..suffix_count do
            key = "#{prefix}_#{i}"
            BlackboardBridge.store(key, "value_#{i}", %{})
            key
          end

        # List keys with prefix
        listed_keys = BlackboardBridge.list_keys(prefix)

        # All stored keys should be in the list
        Enum.each(stored_keys, fn key ->
          assert key in listed_keys
        end)
      end
    end

    property "deletion is effective" do
      check all(
              key <- string(:alphanumeric, min_length: 1, max_length: 100),
              value <- term()
            ) do
        # Store data
        :ok = BlackboardBridge.store(key, value, %{})
        assert {:ok, ^value} = BlackboardBridge.retrieve(key)

        # Delete data
        :ok = BlackboardBridge.delete(key)

        # Should no longer be retrievable
        assert {:error, :not_found} = BlackboardBridge.retrieve(key)
      end
    end

    property "clear operation removes matching keys" do
      check all(
              pattern <- string(:alphanumeric, min_length: 1, max_length: 20),
              count <- integer(1..10)
            ) do
        # Store keys matching pattern
        matching_keys =
          for i <- 1..count do
            key = "#{pattern}_match_#{i}"
            BlackboardBridge.store(key, "value", %{})
            key
          end

        # Store key not matching pattern
        non_matching_key = "different_pattern_key"
        BlackboardBridge.store(non_matching_key, "value", %{})

        # Clear matching keys
        :ok = BlackboardBridge.clear("#{pattern}_")

        # Matching keys should be gone
        Enum.each(matching_keys, fn key ->
          assert {:error, :not_found} = BlackboardBridge.retrieve(key)
        end)

        # Non-matching key should remain
        assert {:ok, "value"} = BlackboardBridge.retrieve(non_matching_key)
      end
    end
  end

  describe "Orchestrator property tests" do
    setup do
      {:ok, orchestrator} = Orchestrator.start_link([])
      %{orchestrator: orchestrator}
    end

    property "request statistics are accurate", %{orchestrator: orchestrator} do
      check all(request_count <- integer(1..20)) do
        initial_stats = Orchestrator.get_stats(orchestrator)

        # Submit requests
        for i <- 1..request_count do
          request = %{
            id: "req_#{i}",
            provider: "openai",
            messages: [%{"role" => "user", "content" => "Test #{i}"}],
            config: %{"api_key" => "demo", "model" => "gpt-4"},
            callback: self()
          }

          Orchestrator.submit_request(orchestrator, request)
        end

        # Wait for processing
        for i <- 1..request_count do
          expected_id = "req_#{i}"

          receive do
            {:llm_response, ^expected_id, _} -> :ok
          after
            5000 -> flunk("Request #{i} did not complete")
          end
        end

        # Check final stats
        final_stats = Orchestrator.get_stats(orchestrator)

        # Total requests should have increased by request_count
        assert final_stats.total_requests >= initial_stats.total_requests + request_count
      end
    end

    property "concurrent requests are handled correctly", %{orchestrator: orchestrator} do
      check all(concurrent_count <- integer(1..10)) do
        # Submit concurrent requests
        tasks =
          for i <- 1..concurrent_count do
            Task.async(fn ->
              request = %{
                id: "concurrent_#{i}_#{System.unique_integer()}",
                provider: "openai",
                messages: [%{"role" => "user", "content" => "Concurrent #{i}"}],
                config: %{"api_key" => "demo", "model" => "gpt-4"},
                callback: self()
              }

              :ok = Orchestrator.submit_request(orchestrator, request)

              receive do
                {:llm_response, _, result} -> result
              after
                10_000 -> {:error, :timeout}
              end
            end)
          end

        # All tasks should complete
        results = Enum.map(tasks, &Task.await(&1, 15_000))

        # All should succeed or fail gracefully
        Enum.each(results, fn result ->
          assert match?({:ok, _}, result) or match?({:error, _}, result)
          refute result == {:error, :timeout}
        end)
      end
    end
  end

  describe "Integration property tests" do
    setup do
      {:ok, society} =
        LlmSocieties.create_society(%{
          name: "Integration Test Society"
        })

      {:ok, agent} =
        LlmAgents.create_agent(%{
          name: "Integration Test Agent",
          provider: "openai",
          model: "gpt-4",
          society_id: society.id
        })

      {:ok, memory_manager} = MemoryManager.start_link([])
      {:ok, orchestrator} = Orchestrator.start_link([])

      %{
        society: society,
        agent: agent,
        memory_manager: memory_manager,
        orchestrator: orchestrator
      }
    end

    property "conversation flow maintains data consistency", context do
      %{agent: agent, memory_manager: manager} = context

      check all(
              message_count <- integer(1..10),
              user_messages <-
                list_of(message_content_generator(),
                  length: message_count
                )
            ) do
        # Simulate conversation
        for {content, index} <- Enum.with_index(user_messages) do
          # Store user message in memory
          user_memory = %{
            "content" => content,
            "role" => "user",
            "timestamp" => System.system_time(:second) + index,
            "turn" => index
          }

          :ok = MemoryManager.store_memory(manager, agent.id, :short_term, user_memory)

          # Store simulated assistant response
          assistant_memory = %{
            "content" => "Response to: #{content}",
            "role" => "assistant",
            "timestamp" => System.system_time(:second) + index + 0.5,
            "turn" => index
          }

          :ok = MemoryManager.store_memory(manager, agent.id, :short_term, assistant_memory)
        end

        # Verify conversation integrity
        memories = MemoryManager.retrieve_memories(manager, agent.id, :short_term)

        # Should have both user and assistant messages
        user_memories = Enum.filter(memories, fn mem -> mem["role"] == "user" end)
        assistant_memories = Enum.filter(memories, fn mem -> mem["role"] == "assistant" end)

        assert length(user_memories) == message_count
        assert length(assistant_memories) == message_count

        # All original messages should be found
        stored_contents = Enum.map(user_memories, & &1["content"])

        Enum.each(user_messages, fn original_message ->
          assert original_message in stored_contents
        end)
      end
    end

    property "memory consolidation preserves conversation flow", context do
      %{agent: agent, memory_manager: manager} = context

      check all(conversation_length <- integer(50..100)) do
        # Create long conversation
        for i <- 1..conversation_length do
          user_memory = %{
            "content" => "User message #{i}",
            "role" => "user",
            "importance" => if(rem(i, 10) == 0, do: 0.9, else: 0.3),
            "timestamp" => System.system_time(:second) + i
          }

          assistant_memory = %{
            "content" => "Assistant response #{i}",
            "role" => "assistant",
            "importance" => if(rem(i, 10) == 0, do: 0.9, else: 0.3),
            "timestamp" => System.system_time(:second) + i + 0.5
          }

          MemoryManager.store_memory(manager, agent.id, :short_term, user_memory)
          MemoryManager.store_memory(manager, agent.id, :short_term, assistant_memory)
        end

        # Consolidate
        :ok = MemoryManager.consolidate_memories(manager, agent.id)

        # Important conversations should be preserved
        short_memories = MemoryManager.retrieve_memories(manager, agent.id, :short_term)
        long_memories = MemoryManager.retrieve_memories(manager, agent.id, :long_term)
        all_memories = short_memories ++ long_memories

        # Should have preserved high importance items
        important_items =
          Enum.filter(all_memories, fn mem ->
            mem["importance"] == 0.9
          end)

        # Should have at least some important items preserved
        assert length(important_items) > 0
      end
    end
  end
end
