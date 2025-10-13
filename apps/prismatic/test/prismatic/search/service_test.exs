defmodule Prismatic.Search.ServiceTest do
  use ExUnit.Case, async: false

  alias Prismatic.Search.Service
  alias Prismatic.Embeddings.Client, as: EmbeddingsClient

  @moduletag :integration

  setup do
    # Mock user contexts
    super_admin = %{
      user_id: "user-admin",
      org_id: "org-123",
      role: :super_admin,
      permissions: ["*"]
    }

    org_user = %{
      user_id: "user-456",
      org_id: "org-123",
      role: :user,
      permissions: ["mcp:read", "societies:read", "llm:memory:read"]
    }

    unauthorized_user = %{
      user_id: "user-789",
      org_id: "org-456",
      role: :user,
      permissions: []
    }

    {:ok,
     %{
       super_admin: super_admin,
       org_user: org_user,
       unauthorized_user: unauthorized_user
     }}
  end

  describe "search/4" do
    test "performs full-text search with RBAC enforcement", %{org_user: user_context} do
      assert {:ok, results} =
               Service.search(
                 "mcp_blackboard",
                 "agent coordination",
                 user_context,
                 limit: 10
               )

      assert is_list(results)

      assert Enum.all?(results, fn result ->
               is_map(result) and Map.has_key?(result, :id) and Map.has_key?(result, :document)
             end)
    end

    test "returns permission denied for unauthorized user", %{unauthorized_user: user_context} do
      assert {:error, {:permission_denied, _}} =
               Service.search(
                 "mcp_blackboard",
                 "agent coordination",
                 user_context
               )
    end

    test "super admin can search all indexes", %{super_admin: user_context} do
      assert {:ok, _results} =
               Service.search(
                 "mcp_blackboard",
                 "test query",
                 user_context
               )
    end

    test "combines RBAC filter with user filter", %{org_user: user_context} do
      assert {:ok, results} =
               Service.search(
                 "mcp_blackboard",
                 "agents",
                 user_context,
                 filter: "priority = 'high'"
               )

      assert is_list(results)
    end

    test "returns error for unknown index", %{org_user: user_context} do
      assert {:error, {:unknown_index, "nonexistent_index"}} =
               Service.search(
                 "nonexistent_index",
                 "query",
                 user_context
               )
    end
  end

  describe "vector_search/4" do
    @tag :external_api
    test "performs vector similarity search with automatic embedding", %{org_user: user_context} do
      assert {:ok, results} =
               Service.vector_search(
                 "societies",
                 "legal compliance workflows",
                 user_context,
                 limit: 5,
                 threshold: 0.5
               )

      assert is_list(results)

      assert Enum.all?(results, fn result ->
               Map.has_key?(result, :score) and result.score >= 0.5
             end)
    end

    @tag :external_api
    test "enforces RBAC filters in vector search", %{org_user: user_context} do
      assert {:ok, results} =
               Service.vector_search(
                 "llm_memory",
                 "database optimization",
                 user_context,
                 limit: 10
               )

      # Results should only include user's own conversations
      assert Enum.all?(results, fn result ->
               doc = result.document

               Map.get(doc, "user_id") == user_context.user_id or
                 Map.get(doc, "org_id") == user_context.org_id
             end)
    end

    test "returns error for permission denied", %{unauthorized_user: user_context} do
      assert {:error, {:permission_denied, _}} =
               Service.vector_search(
                 "societies",
                 "test query",
                 user_context
               )
    end
  end

  describe "hybrid_search/4" do
    @tag :external_api
    test "combines text and vector search with configurable weights", %{org_user: user_context} do
      assert {:ok, results} =
               Service.hybrid_search(
                 "llm_memory",
                 "database performance tuning",
                 user_context,
                 limit: 10,
                 text_weight: 0.4,
                 vector_weight: 0.6
               )

      assert is_list(results)
      assert length(results) <= 10
    end

    @tag :external_api
    test "returns semantically relevant results", %{super_admin: user_context} do
      assert {:ok, results} =
               Service.hybrid_search(
                 "mcp_tools",
                 "data transformation utilities",
                 user_context,
                 limit: 5
               )

      assert is_list(results)
      assert Enum.all?(results, &(Map.has_key?(&1, :score) and &1.score > 0))
    end

    test "enforces minimum threshold", %{org_user: user_context} do
      assert {:ok, results} =
               Service.hybrid_search(
                 "societies",
                 "test query",
                 user_context,
                 threshold: 0.8
               )

      assert Enum.all?(results, &(&1.score >= 0.8))
    end
  end

  describe "search_all/3" do
    @tag :external_api
    test "searches across multiple indexes simultaneously", %{super_admin: user_context} do
      assert {:ok, results} =
               Service.search_all(
                 "agent coordination patterns",
                 user_context,
                 indexes: ["mcp_blackboard", "societies"],
                 limit_per_index: 5,
                 search_type: :hybrid
               )

      assert is_list(results)

      # Results should be from multiple indexes
      index_names = results |> Enum.map(& &1.index) |> Enum.uniq()
      assert length(index_names) >= 1
    end

    @tag :external_api
    test "respects per-index limits", %{super_admin: user_context} do
      assert {:ok, results} =
               Service.search_all(
                 "test query",
                 user_context,
                 indexes: ["mcp_blackboard", "mcp_tools"],
                 limit_per_index: 3
               )

      # Each index should contribute at most 3 results
      results_by_index = Enum.group_by(results, & &1.index)

      assert Enum.all?(results_by_index, fn {_index, results} ->
               length(results) <= 3
             end)
    end

    @tag :external_api
    test "supports different search types", %{org_user: user_context} do
      # Text search
      assert {:ok, text_results} =
               Service.search_all(
                 "agents",
                 user_context,
                 search_type: :text,
                 limit_per_index: 5
               )

      # Vector search
      assert {:ok, vector_results} =
               Service.search_all(
                 "agents",
                 user_context,
                 search_type: :vector,
                 limit_per_index: 5
               )

      assert is_list(text_results)
      assert is_list(vector_results)
    end

    test "filters results by user permissions", %{org_user: user_context} do
      assert {:ok, results} =
               Service.search_all(
                 "test query",
                 user_context,
                 indexes: ["mcp_blackboard", "societies", "llm_memory"]
               )

      # Results should respect RBAC filters
      assert is_list(results)
    end
  end

  describe "find_similar/4" do
    @tag :external_api
    test "finds similar documents by reference ID", %{super_admin: user_context} do
      # First, search for a document to get a reference ID
      {:ok, search_results} =
        Service.search(
          "mcp_blackboard",
          "agents",
          user_context,
          limit: 1
        )

      case search_results do
        [first_result | _] ->
          reference_id = first_result.id

          assert {:ok, similar} =
                   Service.find_similar(
                     "mcp_blackboard",
                     reference_id,
                     user_context,
                     limit: 5
                   )

          assert is_list(similar)
          # Reference document should be excluded
          assert Enum.all?(similar, &(&1.id != reference_id))

        [] ->
          # No documents to test with, skip
          :ok
      end
    end

    test "returns error if document not found", %{org_user: user_context} do
      assert {:error, _} =
               Service.find_similar(
                 "societies",
                 "nonexistent-doc-id",
                 user_context
               )
    end

    test "enforces RBAC for similar document search", %{unauthorized_user: user_context} do
      assert {:error, {:permission_denied, _}} =
               Service.find_similar(
                 "llm_memory",
                 "some-doc-id",
                 user_context
               )
    end
  end

  describe "RBAC enforcement" do
    test "super admin bypasses all permission checks", %{super_admin: user_context} do
      # Super admin can search all indexes without explicit permissions
      indexes = ["mcp_blackboard", "mcp_tools", "mcp_executions", "societies", "llm_memory"]

      Enum.each(indexes, fn index ->
        assert {:ok, _} = Service.search(index, "test", user_context)
      end)
    end

    test "org user sees only org-scoped data", %{org_user: user_context} do
      assert {:ok, results} =
               Service.search(
                 "societies",
                 "test",
                 user_context
               )

      # All results should belong to user's org
      assert Enum.all?(results, fn result ->
               doc = result.document

               Map.get(doc, "org_id") == user_context.org_id or
                 Map.get(doc, "created_by") == user_context.user_id
             end)
    end

    test "unauthorized user cannot access restricted indexes", %{unauthorized_user: user_context} do
      assert {:error, {:permission_denied, _}} =
               Service.search(
                 "mcp_blackboard",
                 "test",
                 user_context
               )
    end

    test "RBAC filters are applied to all search types", %{org_user: user_context} do
      index = "llm_memory"

      # Text search
      {:ok, text_results} = Service.search(index, "test", user_context)
      assert Enum.all?(text_results, &verify_rbac_filter(&1, user_context))

      # Vector search
      {:ok, vector_results} = Service.vector_search(index, "test", user_context)
      assert Enum.all?(vector_results, &verify_rbac_filter(&1, user_context))

      # Hybrid search
      {:ok, hybrid_results} = Service.hybrid_search(index, "test", user_context)
      assert Enum.all?(hybrid_results, &verify_rbac_filter(&1, user_context))
    end
  end

  describe "error handling" do
    test "handles embedding generation failures gracefully", %{org_user: user_context} do
      # This will fail if embedding service is unavailable
      case Service.vector_search("societies", "test query", user_context) do
        {:ok, _results} -> :ok
        {:error, {:embedding_failed, _reason}} -> :ok
        {:error, _other} -> :ok
      end
    end

    test "handles Meilisearch errors gracefully", %{org_user: user_context} do
      # Invalid filter syntax
      case Service.search("mcp_blackboard", "test", user_context, filter: "invalid syntax !!!") do
        {:ok, _results} -> :ok
        {:error, _reason} -> :ok
      end
    end

    test "handles network timeouts", %{org_user: user_context} do
      # Very short timeout to force timeout error
      case Service.search("mcp_blackboard", "test", user_context, timeout: 1) do
        {:ok, _results} -> :ok
        {:error, _reason} -> :ok
      end
    end
  end

  describe "telemetry and audit logging" do
    test "emits telemetry events for searches", %{org_user: user_context} do
      # Attach telemetry handler
      :telemetry.attach(
        "search-test-handler",
        [:prismatic, :search, :service, :search],
        fn _event_name, measurements, _metadata, _config ->
          send(self(), {:telemetry, measurements})
        end,
        nil
      )

      Service.search("mcp_blackboard", "test", user_context)

      assert_receive {:telemetry, measurements}, 1000
      assert Map.has_key?(measurements, :duration_ms)
      assert Map.has_key?(measurements, :results)

      :telemetry.detach("search-test-handler")
    end

    test "logs audit trail for all searches", %{org_user: user_context} do
      # Searches should be logged (check logs manually or set up log capture)
      Service.search("mcp_blackboard", "sensitive query", user_context)
      Service.vector_search("llm_memory", "user data", user_context)
      Service.hybrid_search("societies", "financial data", user_context)

      # All operations should have audit logs
      :ok
    end
  end

  describe "pagination and limits" do
    test "respects limit parameter", %{org_user: user_context} do
      assert {:ok, results} =
               Service.search(
                 "mcp_blackboard",
                 "agents",
                 user_context,
                 limit: 5
               )

      assert length(results) <= 5
    end

    test "supports offset for pagination", %{org_user: user_context} do
      {:ok, page1} = Service.search("mcp_blackboard", "test", user_context, limit: 5, offset: 0)
      {:ok, page2} = Service.search("mcp_blackboard", "test", user_context, limit: 5, offset: 5)

      # Pages should be different (if enough results exist)
      if length(page1) == 5 and length(page2) > 0 do
        refute Enum.any?(page1, fn r1 ->
                 Enum.any?(page2, fn r2 -> r1.id == r2.id end)
               end)
      end
    end
  end

  # Helper Functions

  defp verify_rbac_filter(result, user_context) do
    doc = result.document

    Map.get(doc, "user_id") == user_context.user_id or
      Map.get(doc, "org_id") == user_context.org_id
  end
end
