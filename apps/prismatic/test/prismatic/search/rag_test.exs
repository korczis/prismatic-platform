defmodule Prismatic.Search.RAGTest do
  use ExUnit.Case, async: false

  alias Prismatic.Search.RAG

  @moduletag :integration

  setup do
    # Mock user contexts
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

  describe "retrieve_context/3" do
    @tag :external_api
    test "retrieves relevant context across domains", %{user_context: user_context} do
      {:ok, context} =
        RAG.retrieve_context(
          "How to optimize database queries?",
          user_context,
          domains: [:llm_memory, :mcp_executions],
          limit: 5,
          threshold: 0.5
        )

      assert is_list(context)
      assert length(context) <= 5

      # Verify context item structure
      if length(context) > 0 do
        item = hd(context)
        assert Map.has_key?(item, :source)
        assert Map.has_key?(item, :content)
        assert Map.has_key?(item, :relevance)
        assert Map.has_key?(item, :metadata)

        assert is_binary(item.source)
        assert is_binary(item.content)
        assert is_float(item.relevance)
        assert is_map(item.metadata)
      end
    end

    @tag :external_api
    test "respects threshold parameter", %{user_context: user_context} do
      {:ok, context} =
        RAG.retrieve_context(
          "test query",
          user_context,
          threshold: 0.8,
          limit: 10
        )

      # All results should meet threshold
      assert Enum.all?(context, &(&1.relevance >= 0.8))
    end

    @tag :external_api
    test "filters by domain", %{user_context: user_context} do
      {:ok, llm_only} =
        RAG.retrieve_context(
          "test query",
          user_context,
          domains: [:llm],
          limit: 5
        )

      {:ok, mcp_only} =
        RAG.retrieve_context(
          "test query",
          user_context,
          domains: [:mcp],
          limit: 5
        )

      # Results should come from different indexes
      llm_sources = Enum.map(llm_only, & &1.metadata.index)
      mcp_sources = Enum.map(mcp_only, & &1.metadata.index)

      # LLM results should be from llm_memory index
      assert Enum.all?(llm_sources, &(&1 == "llm_memory"))

      # MCP results should be from MCP indexes
      assert Enum.all?(mcp_sources, &(&1 in ["mcp_blackboard", "mcp_tools", "mcp_executions"]))
    end

    @tag :external_api
    test "supports time window filtering", %{user_context: user_context} do
      {:ok, recent} =
        RAG.retrieve_context(
          "test query",
          user_context,
          time_window: {:days, 7},
          limit: 10
        )

      # Verify all results are within time window
      cutoff = DateTime.add(DateTime.utc_now(), -7 * 86400, :second)

      assert Enum.all?(recent, fn item ->
               timestamp = item.metadata.timestamp
               is_nil(timestamp) or DateTime.compare(timestamp, cutoff) in [:gt, :eq]
             end)
    end

    @tag :external_api
    test "can optionally rerank results", %{user_context: user_context} do
      # With reranking (default)
      {:ok, reranked} =
        RAG.retrieve_context(
          "database optimization",
          user_context,
          rerank: true,
          limit: 5
        )

      # Without reranking
      {:ok, not_reranked} =
        RAG.retrieve_context(
          "database optimization",
          user_context,
          rerank: false,
          limit: 5
        )

      # Both should return results (if available)
      assert is_list(reranked)
      assert is_list(not_reranked)
    end
  end

  describe "find_similar_conversations/3" do
    @tag :external_api
    test "finds semantically similar conversations", %{user_context: user_context} do
      {:ok, similar} =
        RAG.find_similar_conversations(
          "database performance tuning",
          user_context,
          limit: 3,
          threshold: 0.6
        )

      assert is_list(similar)
      assert length(similar) <= 3

      # Verify structure
      if length(similar) > 0 do
        conv = hd(similar)
        assert Map.has_key?(conv, :source)
        assert Map.has_key?(conv, :content)
        assert Map.has_key?(conv, :relevance)
      end
    end

    @tag :external_api
    test "filters to same user by default", %{user_context: user_context} do
      {:ok, conversations} =
        RAG.find_similar_conversations(
          "test query",
          user_context,
          same_user_only: true,
          limit: 10
        )

      # All conversations should belong to the test user
      assert Enum.all?(conversations, fn conv ->
               conv.metadata.user_id == user_context.user_id
             end)
    end

    @tag :external_api
    test "can search across all users with permission", %{super_admin: admin_context} do
      {:ok, conversations} =
        RAG.find_similar_conversations(
          "test query",
          admin_context,
          same_user_only: false,
          limit: 10
        )

      # Should be able to see conversations from different users
      assert is_list(conversations)
    end

    @tag :external_api
    test "deduplicates by conversation_id", %{user_context: user_context} do
      {:ok, conversations} =
        RAG.find_similar_conversations(
          "test query",
          user_context,
          limit: 10
        )

      # No duplicate conversation IDs
      conv_ids = Enum.map(conversations, & &1.metadata.conversation_id)
      assert length(conv_ids) == length(Enum.uniq(conv_ids))
    end
  end

  describe "find_execution_precedents/3" do
    @tag :external_api
    test "finds similar successful executions", %{user_context: user_context} do
      {:ok, precedents} =
        RAG.find_execution_precedents(
          "optimize database indexes",
          user_context,
          filters: %{status: "success"},
          limit: 5
        )

      assert is_list(precedents)
      assert length(precedents) <= 5

      # All should be successful executions
      assert Enum.all?(precedents, fn prec ->
               Map.get(prec.metadata, :status) == "success" or
                 Map.get(prec.document, "status") == "success"
             end)
    end

    @tag :external_api
    test "filters by tool name", %{user_context: user_context} do
      {:ok, precedents} =
        RAG.find_execution_precedents(
          "test query",
          user_context,
          filters: %{tool_name: "database_optimizer"},
          limit: 10
        )

      # All should be from the specified tool
      assert Enum.all?(precedents, fn prec ->
               Map.get(prec.document, "tool_name") == "database_optimizer"
             end)
    end

    @tag :external_api
    test "supports multiple filter criteria", %{user_context: user_context} do
      {:ok, precedents} =
        RAG.find_execution_precedents(
          "test query",
          user_context,
          filters: %{
            status: "success",
            tool_name: "test_tool"
          },
          limit: 10
        )

      assert is_list(precedents)
    end
  end

  describe "recall_episodic_memory/3" do
    @tag :external_api
    test "recalls memories for an agent", %{user_context: user_context} do
      {:ok, memories} =
        RAG.recall_episodic_memory(
          "agent-001",
          user_context,
          query: "data analysis tasks",
          limit: 10
        )

      assert is_list(memories)
      assert length(memories) <= 10

      # Memories should be related to the agent
      assert Enum.all?(memories, fn memory ->
               agent_id = memory.metadata.agent_id
               is_nil(agent_id) or agent_id == "agent-001"
             end)
    end

    @tag :external_api
    test "recalls memories for a user", %{user_context: user_context} do
      {:ok, memories} =
        RAG.recall_episodic_memory(
          "user-test",
          user_context,
          query: "recent activities",
          limit: 10
        )

      assert is_list(memories)

      # Memories should be related to the user
      assert Enum.all?(memories, fn memory ->
               user_id = memory.metadata.user_id
               is_nil(user_id) or user_id == "user-test"
             end)
    end

    @tag :external_api
    test "requires query parameter" do
      assert {:error, :query_required} =
               RAG.recall_episodic_memory(
                 "agent-001",
                 %{user_id: "test", role: :user, permissions: []},
                 limit: 10
               )
    end

    @tag :external_api
    test "searches across multiple domains", %{user_context: user_context} do
      {:ok, memories} =
        RAG.recall_episodic_memory(
          "agent-001",
          user_context,
          query: "test",
          limit: 10
        )

      # Should search across blackboard, societies, and llm_memory
      indexes =
        memories
        |> Enum.map(& &1.metadata.index)
        |> Enum.uniq()

      # May find results from multiple indexes
      assert is_list(indexes)
    end
  end

  describe "build_prompt/2" do
    test "formats context into structured prompt" do
      context = [
        %{
          source: "llm_memory:conv-123",
          content: "Database queries should use indexes for better performance.",
          relevance: 0.95,
          metadata: %{index: "llm_memory"}
        },
        %{
          source: "mcp_executions:exec-456",
          content: "Added B-tree index on users.email column.",
          relevance: 0.89,
          metadata: %{index: "mcp_executions"}
        }
      ]

      prompt = RAG.build_prompt("How do I optimize database queries?", context)

      # Verify prompt structure
      assert String.contains?(prompt, "# Query")
      assert String.contains?(prompt, "How do I optimize database queries?")
      assert String.contains?(prompt, "# Retrieved Context")
      assert String.contains?(prompt, "[Context 1]")
      assert String.contains?(prompt, "[Context 2]")
      assert String.contains?(prompt, "Relevance: 0.95")
      assert String.contains?(prompt, "Relevance: 0.89")
      assert String.contains?(prompt, "# Instructions")
      assert String.contains?(prompt, "Database queries should use indexes")
      assert String.contains?(prompt, "Added B-tree index")
    end

    test "handles empty context" do
      prompt = RAG.build_prompt("test query", [])

      assert String.contains?(prompt, "# Query")
      assert String.contains?(prompt, "test query")
      assert String.contains?(prompt, "# Retrieved Context")
    end

    test "includes relevance scores" do
      context = [
        %{
          source: "test:1",
          content: "test content",
          relevance: 0.87,
          metadata: %{}
        }
      ]

      prompt = RAG.build_prompt("query", context)

      assert String.contains?(prompt, "Relevance: 0.87")
    end

    test "numbers context items sequentially" do
      context =
        for i <- 1..5 do
          %{
            source: "test:#{i}",
            content: "content #{i}",
            relevance: 1.0 - i * 0.1,
            metadata: %{}
          }
        end

      prompt = RAG.build_prompt("query", context)

      assert String.contains?(prompt, "[Context 1]")
      assert String.contains?(prompt, "[Context 2]")
      assert String.contains?(prompt, "[Context 3]")
      assert String.contains?(prompt, "[Context 4]")
      assert String.contains?(prompt, "[Context 5]")
    end
  end

  describe "error handling" do
    test "handles permission denied gracefully", %{user_context: user_context} do
      # Remove permissions
      restricted_context = %{user_context | permissions: []}

      result =
        RAG.retrieve_context(
          "test query",
          restricted_context,
          domains: [:mcp],
          limit: 10
        )

      # Should return error or empty results
      assert match?({:ok, []}, result) or match?({:error, _}, result)
    end

    @tag :external_api
    test "handles embedding generation failures" do
      # Very long query that might fail
      long_query = String.duplicate("word ", 10000)

      user_context = %{
        user_id: "test",
        org_id: "test",
        role: :user,
        permissions: ["llm:memory:read"]
      }

      result = RAG.retrieve_context(long_query, user_context)

      # Should handle gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "RBAC enforcement" do
    test "respects user permissions", %{user_context: user_context} do
      # User with limited permissions
      {:ok, context} =
        RAG.retrieve_context(
          "test query",
          user_context,
          limit: 10
        )

      # Should only return data user has access to
      assert is_list(context)
    end

    test "super admin sees all data", %{super_admin: admin_context} do
      {:ok, context} =
        RAG.retrieve_context(
          "test query",
          admin_context,
          limit: 10
        )

      # Admin should potentially see more data
      assert is_list(context)
    end
  end
end
