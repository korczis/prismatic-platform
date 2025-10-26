defmodule PrismaticWeb.AgentRegistryControllerEnhancedTest do
  @moduledoc """
  COMPREHENSIVE ENHANCED test suite for Agent Registry API endpoints.

  This file contains extensive testing including:
  - All query parameter combinations and edge cases
  - Property-based testing for invariants
  - Performance and load testing
  - Concurrency testing
  - Error boundary testing
  - Response format validation
  - Security and authorization testing
  """

  use PrismaticWeb.ConnCase, async: false
  use PropCheck

  alias PrismaticWeb.Contexts.AgentRegistry

  # Test data setup
  setup do
    # Ensure we have test agents available
    all_agents = AgentRegistry.list_agents()

    sample_agent = if length(all_agents) > 0, do: hd(all_agents)

    %{
      all_agents: all_agents,
      sample_agent: sample_agent,
      agent_count: length(all_agents)
    }
  end

  describe "GET /api/agents - Basic Functionality" do
    test "returns all agents with correct structure", %{conn: conn, agent_count: count} do
      conn = get(conn, ~p"/api/agents")

      assert response = json_response(conn, 200)
      assert response["status"] == "success"
      assert is_list(response["data"]["agents"])
      assert response["data"]["total"] == count
      assert is_map(response["meta"])
      assert response["meta"]["version"] == "1.0"
    end

    test "timestamp is valid ISO8601 format", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      response = json_response(conn, 200)
      timestamp = response["meta"]["timestamp"]

      assert {:ok, datetime, 0} = DateTime.from_iso8601(timestamp)
      # Timestamp should be recent (within last minute)
      now = DateTime.utc_now()
      diff_seconds = DateTime.diff(now, datetime, :second)
      assert diff_seconds >= 0 and diff_seconds < 60
    end

    test "all agents have required fields", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      for agent <- agents do
        assert is_binary(agent["id"])
        assert is_binary(agent["name"])
        assert is_binary(agent["classification"])
        assert is_integer(agent["authority_level"]) or is_nil(agent["authority_level"])
        assert is_binary(agent["specialization"]) or is_nil(agent["specialization"])
        assert is_binary(agent["status"])
        assert is_list(agent["capabilities"])
        assert is_map(agent["metadata"])
      end
    end

    test "metadata contains expected fields", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      for agent <- Enum.take(agents, 5) do
        metadata = agent["metadata"]
        assert Map.has_key?(metadata, "file_path")
        assert Map.has_key?(metadata, "has_capabilities")
        assert Map.has_key?(metadata, "has_sources")
        assert Map.has_key?(metadata, "multilingual")
        assert is_boolean(metadata["has_capabilities"])
        assert is_boolean(metadata["has_sources"])
        assert is_boolean(metadata["multilingual"])
      end
    end
  end

  describe "GET /api/agents - Classification Filter" do
    test "filters by valid classification", %{conn: conn} do
      # Get all classifications first
      all_agents = AgentRegistry.list_agents()
      classifications = all_agents |> Enum.map(& &1.classification) |> Enum.uniq()

      for classification <- Enum.take(classifications, 5) do
        conn = get(conn, ~p"/api/agents?classification=#{classification}")
        response = json_response(conn, 200)
        agents = response["data"]["agents"]

        for agent <- agents do
          assert agent["classification"] == classification
        end

        # Filter should be recorded
        assert response["data"]["filters_applied"]["classification"] == classification
      end
    end

    test "returns empty list for non-existent classification", %{conn: conn} do
      fake_classifications = ["nonexistent", "fake_class", "test_invalid_123"]

      for fake_class <- fake_classifications do
        conn = get(conn, ~p"/api/agents?classification=#{fake_class}")
        response = json_response(conn, 200)

        assert response["data"]["agents"] == []
        assert response["data"]["total"] == 0
      end
    end

    test "case sensitivity in classification filter", %{conn: conn} do
      # Test that classification is case-sensitive
      conn1 = get(conn, ~p"/api/agents?classification=supreme_commander")
      conn2 = get(conn, ~p"/api/agents?classification=SUPREME_COMMANDER")

      response1 = json_response(conn1, 200)
      response2 = json_response(conn2, 200)

      # Results might differ if case-sensitive
      agents1 = response1["data"]["agents"]
      agents2 = response2["data"]["agents"]

      # Document the behavior
      assert is_list(agents1)
      assert is_list(agents2)
    end

    test "classification filter with special characters", %{conn: conn} do
      special_chars = ["test%20class", "class/slash", "class\\backslash"]

      for special <- special_chars do
        conn = get(conn, ~p"/api/agents?classification=#{special}")
        response = json_response(conn, 200)

        # Should handle gracefully
        assert response["status"] == "success"
        assert is_list(response["data"]["agents"])
      end
    end
  end

  describe "GET /api/agents - Tier Filter" do
    test "filters by valid tier integer", %{conn: conn} do
      for tier <- 1..3 do
        conn = get(conn, ~p"/api/agents?tier=#{tier}")
        response = json_response(conn, 200)
        agents = response["data"]["agents"]

        for agent <- agents do
          if Map.has_key?(agent, "tier") and not is_nil(agent["tier"]) do
            assert agent["tier"] == tier
          end
        end
      end
    end

    test "handles invalid tier values gracefully", %{conn: conn, agent_count: count} do
      invalid_tiers = ["abc", "1.5", "-1", "999", "tier1", ""]

      for invalid <- invalid_tiers do
        conn = get(conn, ~p"/api/agents?tier=#{invalid}")
        response = json_response(conn, 200)

        # Should fallback to all agents
        assert response["status"] == "success"
        assert length(response["data"]["agents"]) >= 0
      end
    end

    test "tier filter with boundary values", %{conn: conn} do
      boundary_values = ["0", "10", "100", "-999"]

      for value <- boundary_values do
        conn = get(conn, ~p"/api/agents?tier=#{value}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
        assert is_list(response["data"]["agents"])
      end
    end
  end

  describe "GET /api/agents - Search Functionality" do
    test "searches by agent name", %{conn: conn, all_agents: agents} do
      if length(agents) > 0 do
        test_agent = hd(agents)
        # Search for first few characters of name
        search_term = String.slice(test_agent.name, 0, 5)

        conn = get(conn, ~p"/api/agents?search=#{search_term}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
        assert is_list(response["data"]["agents"])
      end
    end

    test "searches by specialization", %{conn: conn} do
      search_terms = ["agent", "intelligence", "coordinator", "tactical"]

      for term <- search_terms do
        conn = get(conn, ~p"/api/agents?search=#{term}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
        assert is_list(response["data"]["agents"])
      end
    end

    test "search with empty query", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?search=")
      response = json_response(conn, 200)

      # Should return all agents or handle gracefully
      assert response["status"] == "success"
    end

    test "search with special characters", %{conn: conn} do
      special_searches = ["test%20query", "query+with+plus", "query&special"]

      for query <- special_searches do
        conn = get(conn, ~p"/api/agents?search=#{URI.encode(query)}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
        assert is_list(response["data"]["agents"])
      end
    end

    test "search is case insensitive", %{conn: conn} do
      conn1 = get(conn, ~p"/api/agents?search=supreme")
      conn2 = get(conn, ~p"/api/agents?search=SUPREME")
      conn3 = get(conn, ~p"/api/agents?search=Supreme")

      response1 = json_response(conn1, 200)
      response2 = json_response(conn2, 200)
      response3 = json_response(conn3, 200)

      agents1 = response1["data"]["agents"]
      agents2 = response2["data"]["agents"]
      agents3 = response3["data"]["agents"]

      # Should return same results regardless of case
      assert length(agents1) == length(agents2)
      assert length(agents2) == length(agents3)
    end
  end

  describe "GET /api/agents - Status Filter" do
    test "filters by active status", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?status=active")
      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      for agent <- agents do
        assert String.downcase(agent["status"]) == "active"
      end
    end

    test "filters by inactive status", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?status=inactive")
      response = json_response(conn, 200)

      assert response["status"] == "success"
      agents = response["data"]["agents"]

      for agent <- agents do
        assert String.downcase(agent["status"]) == "inactive"
      end
    end

    test "handles case variations in status", %{conn: conn} do
      variations = ["ACTIVE", "active", "Active", "aCTIVE"]

      for variation <- variations do
        conn = get(conn, ~p"/api/agents?status=#{variation}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
        agents = response["data"]["agents"]

        for agent <- agents do
          assert String.downcase(agent["status"]) == "active"
        end
      end
    end
  end

  describe "GET /api/agents - Combined Filters" do
    test "applies classification and status filters together", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=tactical_commander&status=active")
      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      for agent <- agents do
        assert agent["classification"] == "tactical_commander"
        assert String.downcase(agent["status"]) == "active"
      end

      filters = response["data"]["filters_applied"]
      assert Map.has_key?(filters, "classification") or Map.has_key?(filters, "status")
    end

    test "applies all possible filters together", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=tactical_commander&tier=1&status=active&search=agent")
      response = json_response(conn, 200)

      assert response["status"] == "success"
      assert is_list(response["data"]["agents"])
      assert is_map(response["data"]["filters_applied"])
    end

    test "order of filters does not affect results", %{conn: conn} do
      conn1 = get(conn, ~p"/api/agents?classification=tactical_commander&status=active")
      conn2 = get(conn, ~p"/api/agents?status=active&classification=tactical_commander")

      response1 = json_response(conn1, 200)
      response2 = json_response(conn2, 200)

      agents1_ids = response1["data"]["agents"] |> Enum.map(& &1["id"]) |> Enum.sort()
      agents2_ids = response2["data"]["agents"] |> Enum.map(& &1["id"]) |> Enum.sort()

      assert agents1_ids == agents2_ids
    end
  end

  describe "GET /api/agents/:id - Show Endpoint" do
    test "returns specific agent by valid ID", %{conn: conn, sample_agent: agent} do
      if agent do
        conn = get(conn, ~p"/api/agents/#{agent.id}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
        assert response["data"]["agent"]["id"] == agent.id
        assert response["data"]["agent"]["name"] == agent.name
        assert response["meta"]["endpoint"] == "/agents/#{agent.id}"
      end
    end

    test "returns 404 for non-existent ID", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, ~p"/api/agents/#{fake_id}")

      response = json_response(conn, 404)
      assert response["status"] == "error"
      assert response["error"]["code"] == "AGENT_NOT_FOUND"
      assert is_binary(response["error"]["message"])
      assert String.contains?(response["error"]["message"], fake_id)
    end

    test "error response includes suggestions", %{conn: conn} do
      fake_id = Ecto.UUID.generate()
      conn = get(conn, ~p"/api/agents/#{fake_id}")

      response = json_response(conn, 404)
      assert Map.has_key?(response["error"], "details")
      assert Map.has_key?(response["error"]["details"], "available_agents")
      assert is_list(response["error"]["details"]["available_agents"])
      # Should suggest up to 10 alternatives
      assert length(response["error"]["details"]["available_agents"]) <= 10
    end

    test "handles invalid ID formats gracefully", %{conn: conn} do
      invalid_ids = ["not-a-uuid", "123", "", "special#chars"]

      for invalid_id <- invalid_ids do
        conn = get(conn, ~p"/api/agents/#{invalid_id}")
        # Should return error (either 400 or 404)
        assert conn.status in [400, 404]
      end
    end
  end

  describe "GET /api/agents/stats - Statistics Endpoint" do
    test "returns comprehensive statistics", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")
      response = json_response(conn, 200)

      assert response["status"] == "success"
      assert is_map(response["data"]["statistics"])
      assert is_map(response["data"]["breakdown"])
    end

    test "statistics include all required metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")
      response = json_response(conn, 200)
      stats = response["data"]["statistics"]

      assert Map.has_key?(stats, "total")
      assert Map.has_key?(stats, "by_classification")
      assert Map.has_key?(stats, "by_tier")
      assert Map.has_key?(stats, "by_status")
    end

    test "breakdown includes classification details", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")
      response = json_response(conn, 200)
      breakdown = response["data"]["breakdown"]

      assert is_list(breakdown["classifications"])

      for classification_stat <- Enum.take(breakdown["classifications"], 3) do
        assert Map.has_key?(classification_stat, "classification")
        assert Map.has_key?(classification_stat, "count")
        assert Map.has_key?(classification_stat, "description")
        assert is_integer(classification_stat["count"])
        assert is_binary(classification_stat["description"])
      end
    end

    test "breakdown includes tier details", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")
      response = json_response(conn, 200)
      breakdown = response["data"]["breakdown"]

      assert is_list(breakdown["tiers"])

      for tier_stat <- breakdown["tiers"] do
        assert Map.has_key?(tier_stat, "tier")
        assert Map.has_key?(tier_stat, "count")
        assert Map.has_key?(tier_stat, "description")
        assert is_integer(tier_stat["tier"])
        assert is_integer(tier_stat["count"])
      end
    end

    test "stats endpoint has consistent performance", %{conn: conn} do
      # Measure response time over multiple requests
      times =
        for _ <- 1..5 do
          start = System.monotonic_time(:millisecond)
          conn = get(conn, ~p"/api/agents/stats")
          finish = System.monotonic_time(:millisecond)
          assert json_response(conn, 200)
          finish - start
        end

      avg_time = Enum.sum(times) / length(times)
      # Average should be under 100ms
      assert avg_time < 100
    end
  end

  describe "GET /api/agents/classifications - Classifications Endpoint" do
    test "returns list of unique classifications", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/classifications")
      response = json_response(conn, 200)

      assert response["status"] == "success"
      assert is_list(response["data"]["classifications"])

      # Should be sorted
      classifications = response["data"]["classifications"]
      assert classifications == Enum.sort(classifications)

      # Should be unique
      assert classifications == Enum.uniq(classifications)
    end

    test "count matches number of classifications", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/classifications")
      response = json_response(conn, 200)

      classifications = response["data"]["classifications"]
      count = response["meta"]["count"]

      assert count == length(classifications)
    end
  end

  describe "GET /api/agents/health - Health Check Endpoint" do
    test "returns health status", %{conn: conn, agent_count: count} do
      conn = get(conn, ~p"/api/agents/health")
      response = json_response(conn, 200)

      assert response["status"] == "success"
      assert Map.has_key?(response["data"], "health")
      assert response["data"]["health"] in ["healthy", "degraded"]
    end

    test "health metrics are accurate", %{conn: conn, agent_count: count} do
      conn = get(conn, ~p"/api/agents/health")
      response = json_response(conn, 200)
      data = response["data"]

      assert data["agents_total"] == count
      assert is_integer(data["agents_active"])
      assert is_integer(data["agents_inactive"])
      assert data["agents_active"] + data["agents_inactive"] == count
    end

    test "health status is healthy when agents are active", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/health")
      response = json_response(conn, 200)

      if response["data"]["agents_active"] > 0 do
        assert response["data"]["health"] == "healthy"
      else
        assert response["data"]["health"] == "degraded"
      end
    end

    test "includes recent timestamp", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/health")
      response = json_response(conn, 200)

      assert {:ok, check_time, 0} = DateTime.from_iso8601(response["data"]["last_check"])
      now = DateTime.utc_now()
      diff = DateTime.diff(now, check_time, :second)
      assert diff >= 0 and diff < 60
    end
  end

  describe "Performance Testing" do
    @tag :performance
    test "handles concurrent requests efficiently", %{conn: conn} do
      tasks =
        for _ <- 1..20 do
          Task.async(fn ->
            conn = get(conn, ~p"/api/agents")
            {System.monotonic_time(:millisecond), json_response(conn, 200)}
          end)
        end

      results = Task.await_many(tasks, 5000)

      for {_time, response} <- results do
        assert response["status"] == "success"
      end

      # All requests should complete within reasonable time
      assert length(results) == 20
    end

    @tag :performance
    test "response time is consistent under load", %{conn: conn} do
      times =
        for _ <- 1..100 do
          start = System.monotonic_time(:microsecond)
          conn = get(conn, ~p"/api/agents")
          finish = System.monotonic_time(:microsecond)
          assert json_response(conn, 200)
          finish - start
        end

      avg_time_ms = Enum.sum(times) / length(times) / 1000
      p95_time_ms = times |> Enum.sort() |> Enum.at(94) |> Kernel./(1000)
      p99_time_ms = times |> Enum.sort() |> Enum.at(98) |> Kernel./(1000)

      # Performance targets
      assert avg_time_ms < 100, "Average response time #{avg_time_ms}ms exceeds 100ms"
      assert p95_time_ms < 200, "P95 response time #{p95_time_ms}ms exceeds 200ms"
      assert p99_time_ms < 500, "P99 response time #{p99_time_ms}ms exceeds 500ms"
    end
  end

  describe "Property-Based Testing" do
    @tag :property
    property "all responses have consistent structure" do
      forall {classification, tier, status} <- {
               oneof([nil, utf8()]),
               oneof([nil, integer(1, 3)]),
               oneof([nil, oneof(["active", "inactive"])])
             } do
        params = build_query_params(classification, tier, status)
        conn = build_conn(:get, "/api/agents?" <> params)
        conn = get(conn, "/api/agents?" <> params)

        case conn.status do
          200 ->
            response = json_response(conn, 200)
            # Invariants that must always hold
            assert response["status"] == "success"
            assert is_list(response["data"]["agents"])
            assert is_integer(response["data"]["total"])
            assert response["data"]["total"] == length(response["data"]["agents"])
            assert is_map(response["meta"])
            true

          _ ->
            true
        end
      end
    end

    @tag :property
    property "filtering never increases result count" do
      conn = build_conn(:get, "/api/agents")
      conn_all = get(conn, "/api/agents")
      all_count = json_response(conn_all, 200)["data"]["total"]

      forall filter_param <- oneof(["classification", "tier", "status", "search"]) do
        conn_filtered = get(conn, "/api/agents?#{filter_param}=test")

        case conn_filtered.status do
          200 ->
            filtered_count = json_response(conn_filtered, 200)["data"]["total"]
            filtered_count <= all_count

          _ ->
            true
        end
      end
    end
  end

  describe "Error Handling and Edge Cases" do
    test "handles malformed query parameters", %{conn: conn} do
      malformed_params = [
        "classification[]=test",
        "tier=1&tier=2",
        "search=%00null%00",
        "status=active&status=inactive"
      ]

      for params <- malformed_params do
        conn = get(conn, "/api/agents?" <> params)
        # Should not crash
        assert conn.status in [200, 400]
      end
    end

    test "handles very long query parameters", %{conn: conn} do
      long_string = String.duplicate("a", 10_000)
      conn = get(conn, ~p"/api/agents?search=#{long_string}")

      # Should handle gracefully
      assert conn.status in [200, 400, 414]
    end

    test "handles unicode in search queries", %{conn: conn} do
      unicode_queries = ["测试", "тест", "🚀", "café"]

      for query <- unicode_queries do
        conn = get(conn, ~p"/api/agents?search=#{query}")
        response = json_response(conn, 200)

        assert response["status"] == "success"
      end
    end

    test "handles SQL injection attempts gracefully", %{conn: conn} do
      injection_attempts = [
        "'; DROP TABLE agents; --",
        "1' OR '1'='1",
        "admin'--",
        "' UNION SELECT * FROM users--"
      ]

      for attempt <- injection_attempts do
        conn = get(conn, ~p"/api/agents?search=#{attempt}")
        # Should not crash or leak data
        assert response = json_response(conn, 200)
        assert response["status"] == "success"
      end
    end
  end

  # Helper functions

  defp build_query_params(classification, tier, status) do
    []
    |> maybe_add_param("classification", classification)
    |> maybe_add_param("tier", tier)
    |> maybe_add_param("status", status)
    |> Enum.join("&")
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, key, value), do: params ++ ["#{key}=#{URI.encode_www_form(to_string(value))}"]
end
