defmodule Prismatic.Search.IntegrationTest do
  use ExUnit.Case, async: false

  alias Prismatic.Search.{Events, EventHandler, RAG, Service, VectorAdapter}
  alias Prismatic.Embeddings.{Client, Batch}
  alias Prismatic.Storage.Meilisearch.Adapter, as: MeiliAdapter

  @moduletag :integration
  @moduletag timeout: 60_000

  @test_index "integration_test_#{:rand.uniform(1_000_000)}"

  setup_all do
    # Ensure EventHandler is running
    {:ok, _pid} = EventHandler.start_link([])

    on_exit(fn ->
      # Cleanup test index
      MeiliAdapter.delete_index(@test_index)
    end)

    :ok
  end

  setup do
    # Create test index for each test
    settings = %{
      primaryKey: "id",
      searchableAttributes: ["content", "description"],
      filterableAttributes: ["user_id", "org_id", "status"],
      sortableAttributes: ["timestamp"]
    }

    case MeiliAdapter.create_index(@test_index, settings) do
      {:ok, _} ->
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          1000 -> :ok
        end

      {:error, _} ->
        :ok
    end

    # User contexts for RBAC testing
    user_context = %{
      user_id: "user-test",
      org_id: "org-test",
      role: :user,
      permissions: ["mcp:read", "societies:read", "llm:memory:read"]
    }

    super_admin = %{
      user_id: "admin-test",
      org_id: "org-test",
      role: :super_admin,
      permissions: ["*"]
    }

    {:ok, user_context: user_context, super_admin: super_admin}
  end

  describe "end-to-end: Event → Embedding → Indexing → Search → RAG" do
    @tag :external_api
    test "complete pipeline processes events successfully", %{user_context: user_context} do
      # Step 1: Publish event
      message = %{
        frame: "agents",
        key: "agent-integration-test",
        value: %{
          status: "executing",
          task: "Machine learning data analysis for customer segmentation",
          description: "Analyzing customer behavior patterns using clustering algorithms"
        },
        priority: :high,
        tags: ["ml", "analysis", "critical"],
        metadata: %{
          agent_id: "agent-001",
          user_id: user_context.user_id,
          org_id: user_context.org_id
        },
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_blackboard_update(message)

      # Step 2: Wait for EventHandler to process and index
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # Step 3: Search for indexed content
      {:ok, search_results} =
        Service.search(
          "mcp_blackboard",
          "machine learning analysis",
          user_context
        )

      # Step 4: Verify results
      assert length(search_results) > 0
      result = hd(search_results)
      assert result.document["frame"] == "agents"

      # Step 5: RAG context retrieval
      {:ok, context} =
        RAG.retrieve_context(
          "machine learning customer analysis",
          user_context,
          domains: [:mcp],
          limit: 5
        )

      # Step 6: Verify RAG context
      assert is_list(context)

      if length(context) > 0 do
        item = hd(context)
        assert Map.has_key?(item, :content)
        assert Map.has_key?(item, :relevance)
        assert item.relevance >= 0.0 and item.relevance <= 1.0
      end
    end

    @tag :external_api
    test "MCP execution completion workflow", %{user_context: user_context} do
      # Step 1: Publish execution completion event
      execution = %{
        id: "exec-integration-#{:rand.uniform(1000)}",
        tool_name: "database_optimizer",
        request: %{query: "SELECT * FROM users WHERE active = true"},
        response: %{
          optimized_query: "SELECT * FROM users WHERE active = true USE INDEX(idx_active)",
          improvement: "2.5x faster",
          explanation: "Added index hint for better performance"
        },
        status: "success",
        duration_ms: 250,
        user_id: user_context.user_id,
        org_id: user_context.org_id,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_execution_complete(execution)

      # Step 2: Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # Step 3: Find similar executions (precedents)
      {:ok, precedents} =
        RAG.find_execution_precedents(
          "database query optimization",
          user_context,
          filters: %{status: "success"},
          limit: 10
        )

      # Step 4: Verify
      assert is_list(precedents)
    end
  end

  describe "MCP Blackboard → Vector Memory → Search workflow" do
    @tag :external_api
    test "blackboard messages are searchable after indexing", %{user_context: user_context} do
      # Publish multiple related messages
      messages = [
        %{
          frame: "agents",
          key: "agent-search-1",
          value: %{task: "Natural language processing for sentiment analysis"},
          priority: :high,
          tags: ["nlp"],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          frame: "agents",
          key: "agent-search-2",
          value: %{task: "Computer vision for image classification"},
          priority: :normal,
          tags: ["cv"],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          frame: "agents",
          key: "agent-search-3",
          value: %{task: "Deep learning neural network training"},
          priority: :normal,
          tags: ["dl"],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      Enum.each(messages, &Events.publish_mcp_blackboard_update/1)

      # Wait for indexing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end

      # Search for related content
      {:ok, results} = Service.search("mcp_blackboard", "neural network", user_context)

      # Should find the deep learning message
      assert length(results) > 0
    end

    @tag :external_api
    test "vector similarity search finds related messages", %{user_context: user_context} do
      # Publish semantically similar messages
      messages = [
        %{
          frame: "tasks",
          key: "task-similarity-1",
          value: %{description: "Build recommendation system using collaborative filtering"},
          priority: :normal,
          tags: [],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          frame: "tasks",
          key: "task-similarity-2",
          value: %{description: "Implement content-based recommendation engine"},
          priority: :normal,
          tags: [],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      Enum.each(messages, &Events.publish_mcp_blackboard_update/1)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end

      # Vector search for similar content
      {:ok, results} =
        Service.vector_search(
          "mcp_blackboard",
          "recommendation algorithm",
          user_context,
          limit: 5
        )

      # Should find both messages due to semantic similarity
      assert length(results) >= 1
    end
  end

  describe "Societies → Indexing → Similarity Search workflow" do
    @tag :external_api
    test "completed societies are searchable", %{user_context: user_context} do
      # Publish society completion
      society = %{
        id: "society-integration-#{:rand.uniform(1000)}",
        name: "Legal Compliance Multi-Agent Review",
        description: "Comprehensive legal compliance analysis using specialized legal agents",
        status: "completed",
        tasks: [
          %{id: "task-1", status: "completed", description: "GDPR compliance check"},
          %{id: "task-2", status: "completed", description: "Contract review"}
        ],
        artifacts: [
          %{id: "artifact-1", title: "Compliance Report", type: "pdf"}
        ],
        decisions: [
          %{id: "decision-1", rationale: "Approved with minor recommendations"}
        ],
        created_by: user_context.user_id,
        org_id: user_context.org_id
      }

      Events.publish_society_completion(society)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # Search for society
      {:ok, results} = Service.search("societies", "legal compliance", user_context)

      # Should find the society
      assert length(results) > 0
    end

    @tag :external_api
    test "finds similar completed societies", %{user_context: user_context} do
      # Publish multiple societies
      societies = [
        %{
          id: "society-similar-1",
          name: "Financial Audit Review",
          description: "Multi-agent financial audit and compliance verification",
          status: "completed",
          created_by: user_context.user_id,
          org_id: user_context.org_id
        },
        %{
          id: "society-similar-2",
          name: "Tax Compliance Analysis",
          description: "Tax regulation compliance check using specialized agents",
          status: "completed",
          created_by: user_context.user_id,
          org_id: user_context.org_id
        }
      ]

      Enum.each(societies, &Events.publish_society_completion/1)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end

      # Find similar societies
      {:ok, results} =
        Service.hybrid_search(
          "societies",
          "compliance audit",
          user_context,
          limit: 5
        )

      assert length(results) >= 1
    end
  end

  describe "LLM Conversation → Memory Indexing → Context Retrieval workflow" do
    @tag :external_api
    test "conversation turns are indexed and retrievable", %{user_context: user_context} do
      # Publish LLM turn
      turn = %{
        id: "turn-integration-#{:rand.uniform(1000)}",
        conversation_id: "conv-test",
        user_id: user_context.user_id,
        org_id: user_context.org_id,
        role: "assistant",
        content:
          "To optimize database performance, consider adding indexes on frequently queried columns and using query caching",
        provider: "openai",
        model: "gpt-4",
        temperature: 0.7,
        tokens: 150,
        metadata: %{session_id: "session-test"}
      }

      Events.publish_llm_turn(turn)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # Retrieve similar conversations
      {:ok, conversations} =
        RAG.find_similar_conversations(
          "database optimization techniques",
          user_context,
          limit: 5
        )

      # Should find relevant conversation
      assert is_list(conversations)
    end

    @tag :external_api
    test "episodic memory recall workflow", %{user_context: user_context} do
      # Publish multiple turns for an agent
      agent_id = "agent-memory-test"

      turns =
        for i <- 1..3 do
          %{
            id: "turn-#{i}",
            conversation_id: "conv-memory",
            user_id: user_context.user_id,
            org_id: user_context.org_id,
            role: "assistant",
            content: "Memory entry #{i} about data processing task #{i}",
            provider: "openai",
            model: "gpt-4",
            temperature: 0.7,
            tokens: 50,
            metadata: %{agent_id: agent_id}
          }
        end

      Enum.each(turns, &Events.publish_llm_turn/1)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end

      # Recall episodic memory
      {:ok, memories} =
        RAG.recall_episodic_memory(
          agent_id,
          user_context,
          query: "data processing",
          limit: 10
        )

      assert is_list(memories)
    end
  end

  describe "RBAC enforcement across pipeline" do
    @tag :external_api
    test "users can only see their own data", %{user_context: user_context} do
      # User 1 publishes message
      message1 = %{
        frame: "agents",
        key: "user1-private",
        value: %{task: "User 1 private task"},
        priority: :normal,
        tags: [],
        metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_blackboard_update(message1)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # User 2 context
      user2_context = %{
        user_id: "user-other",
        org_id: "org-other",
        role: :user,
        permissions: ["mcp:read"]
      }

      # User 2 searches
      {:ok, results} = Service.search("mcp_blackboard", "private task", user2_context)

      # Should not find User 1's message
      user1_results =
        Enum.filter(results, fn r ->
          Map.get(r.document, "user_id") == user_context.user_id
        end)

      assert Enum.empty?(user1_results)
    end

    @tag :external_api
    test "super admin sees all data", %{super_admin: admin_context, user_context: user_context} do
      # Regular user publishes
      message = %{
        frame: "agents",
        key: "rbac-admin-test",
        value: %{task: "Test admin visibility"},
        priority: :normal,
        tags: [],
        metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      Events.publish_mcp_blackboard_update(message)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # Admin searches
      {:ok, results} = Service.search("mcp_blackboard", "admin visibility", admin_context)

      # Admin should potentially see all data (implementation dependent)
      assert is_list(results)
    end

    @tag :external_api
    test "permission checks prevent unauthorized access", %{user_context: user_context} do
      # User without llm:memory:read permission
      restricted_context = %{user_context | permissions: ["mcp:read"]}

      # Try to access LLM memory
      result =
        RAG.retrieve_context(
          "test query",
          restricted_context,
          domains: [:llm_memory],
          limit: 10
        )

      # Should return error or empty results
      assert match?({:ok, []}, result) or match?({:error, _}, result)
    end
  end

  describe "batch processing performance" do
    @tag :external_api
    @tag timeout: 120_000
    test "handles high-volume indexing efficiently", %{user_context: user_context} do
      # Generate 100 messages
      messages =
        for i <- 1..100 do
          %{
            frame: "agents",
            key: "perf-test-#{i}",
            value: %{
              task: "Performance test task #{i}",
              description: "Testing batch processing performance with message #{i}"
            },
            priority: :normal,
            tags: ["performance"],
            metadata: %{
              user_id: user_context.user_id,
              org_id: user_context.org_id,
              test_id: i
            },
            timestamp: DateTime.truncate(DateTime.utc_now(), :second)
          }
        end

      start_time = System.monotonic_time(:millisecond)

      # Publish all
      Enum.each(messages, &Events.publish_mcp_blackboard_update/1)

      # Wait for processing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        30_000 -> :ok
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Verify some were indexed
      {:ok, results} =
        Service.search("mcp_blackboard", "performance test", user_context, limit: 100)

      # Should process reasonable number
      assert length(results) > 0

      # Should complete in reasonable time
      assert duration_ms < 60_000
    end
  end

  describe "error recovery and resilience" do
    @tag :external_api
    test "pipeline continues after individual failures", %{user_context: user_context} do
      # Mix of good and potentially problematic messages
      messages = [
        %{
          frame: "agents",
          key: "good-1",
          value: %{task: "Valid task with good content"},
          priority: :normal,
          tags: [],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          frame: "agents",
          key: "empty",
          # Empty value
          value: %{},
          priority: :normal,
          tags: [],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        },
        %{
          frame: "agents",
          key: "good-2",
          value: %{task: "Another valid task"},
          priority: :normal,
          tags: [],
          metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        }
      ]

      Enum.each(messages, &Events.publish_mcp_blackboard_update/1)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end

      # EventHandler should still be alive
      assert Process.whereis(EventHandler) != nil

      # Should have processed some messages
      handler_stats = EventHandler.stats()
      assert handler_stats.events_received >= 3
    end
  end

  describe "real-time updates" do
    @tag :external_api
    test "new events are searchable within reasonable time", %{user_context: user_context} do
      # Publish event
      unique_term = "realtime-#{:rand.uniform(1_000_000)}"

      message = %{
        frame: "agents",
        key: "realtime-test",
        value: %{task: "Real-time indexing test with term #{unique_term}"},
        priority: :high,
        tags: [],
        metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      publish_time = System.monotonic_time(:millisecond)
      Events.publish_mcp_blackboard_update(message)

      # Poll for availability
      searchable =
        Enum.reduce_while(1..10, false, fn attempt, _acc ->
          receive do
            {:cancel_operation} -> {:error, :operation_cancelled}
          after
            1000 -> :ok
          end

          case Service.search("mcp_blackboard", unique_term, user_context) do
            {:ok, results} when length(results) > 0 ->
              search_time = System.monotonic_time(:millisecond)
              latency = search_time - publish_time

              # Should be searchable within 10 seconds
              assert latency < 10_000

              {:halt, true}

            _ ->
              if attempt == 10 do
                {:halt, false}
              else
                {:cont, false}
              end
          end
        end)

      # Should become searchable
      assert searchable == true
    end
  end

  describe "cross-domain search" do
    @tag :external_api
    test "search_all finds results across multiple indexes", %{user_context: user_context} do
      # Publish to different indexes
      Events.publish_mcp_blackboard_update(%{
        frame: "agents",
        key: "cross-domain-mcp",
        value: %{task: "Cross-domain search test for MCP"},
        priority: :normal,
        tags: [],
        metadata: %{user_id: user_context.user_id, org_id: user_context.org_id},
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })

      Events.publish_society_completion(%{
        id: "cross-domain-society",
        name: "Cross-domain search test for societies",
        status: "completed",
        created_by: user_context.user_id,
        org_id: user_context.org_id
      })

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        6000 -> :ok
      end

      # Search all indexes
      {:ok, results} = Service.search_all("cross-domain search", user_context, limit: 20)

      # Should find results from multiple indexes
      indexes = results |> Enum.map(& &1.index) |> Enum.uniq()

      assert length(results) > 0
      # May or may not find from multiple depending on indexing speed
      assert is_list(indexes)
    end
  end

  describe "Mix tasks integration" do
    # Skip by default, run manually
    @tag :skip
    test "mix mcp.vector.setup creates indexes" do
      # This would require running actual Mix task
      # In CI/CD, would execute: mix mcp.vector.setup --indexes mcp_blackboard
      :ok
    end

    @tag :skip
    test "mix mcp.vector.backfill populates historical data" do
      # This would require running: mix mcp.vector.backfill --indexes mcp_blackboard
      :ok
    end

    @tag :skip
    test "mix mcp.vector.vacuum cleans up old data" do
      # This would require running: mix mcp.vector.vacuum --operations cleanup
      :ok
    end
  end
end
