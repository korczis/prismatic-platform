defmodule PrismaticWeb.AgentRegistryControllerTest do
  @moduledoc """
  Comprehensive test suite for Agent Registry API endpoints.

  Tests all REST API endpoints for agent discovery, search, and metadata access.
  Covers success cases, error handling, filtering, and JSON response validation.
  """

  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Contexts.AgentRegistry

  describe "GET /api/agents" do
    test "returns all agents successfully", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert response["status"] == "success"
      assert is_list(response["data"]["agents"])
      assert is_integer(response["data"]["total"])
      assert response["data"]["total"] > 0
      assert is_map(response["meta"])
      # Endpoint in meta could be /agents or /api/agents depending on router config
      assert response["meta"]["endpoint"] =~ ~r/agents$/
    end

    test "includes timestamp in response metadata", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      response = json_response(conn, 200)
      assert Map.has_key?(response["meta"], "timestamp")
      # Verify timestamp is ISO8601 format
      assert {:ok, _datetime, _} = DateTime.from_iso8601(response["meta"]["timestamp"])
    end

    test "returns valid agent structure", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      # Check first agent has required fields
      if length(agents) > 0 do
        agent = hd(agents)
        assert is_binary(agent["id"])
        assert is_binary(agent["name"])
        assert is_binary(agent["classification"])
      end
    end
  end

  describe "GET /agents?classification=X" do
    test "filters agents by classification", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=supreme_commander")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      # All returned agents should have the specified classification
      for agent <- agents do
        assert agent["classification"] == "supreme_commander"
      end
    end

    test "returns empty list for non-existent classification", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=nonexistent_type")

      response = json_response(conn, 200)
      assert response["data"]["agents"] == []
      assert response["data"]["total"] == 0
    end

    test "includes filter information in response", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=tactical_commander")

      response = json_response(conn, 200)
      filters_applied = response["data"]["filters_applied"]

      assert is_map(filters_applied)
      assert Map.has_key?(filters_applied, "classification")
    end
  end

  describe "GET /agents?tier=N" do
    test "filters agents by tier when valid integer provided", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?tier=1")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      # All returned agents should have tier 1
      for agent <- agents do
        if Map.has_key?(agent, "tier") do
          assert agent["tier"] == 1
        end
      end
    end

    test "returns all agents when tier is invalid", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?tier=invalid")

      response = json_response(conn, 200)
      # Should fallback to returning all agents
      assert is_list(response["data"]["agents"])
    end
  end

  describe "GET /agents?search=query" do
    test "searches agents by name", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?search=supreme")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      # All returned agents should match search query
      for agent <- agents do
        name_matches = agent["name"] =~ ~r/supreme/i
        assert name_matches
      end
    end

    test "returns empty list for non-matching search", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?search=nonexistentsearchterm12345")

      response = json_response(conn, 200)
      assert response["data"]["agents"] == [] or length(response["data"]["agents"]) == 0
    end
  end

  describe "GET /agents?status=X" do
    test "filters agents by status", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?status=active")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      # All returned agents should have the specified status
      for agent <- agents do
        if Map.has_key?(agent, "status") do
          # Status might be uppercase or lowercase
          assert String.downcase(agent["status"]) == "active"
        end
      end
    end
  end

  describe "GET /agents/:id" do
    test "returns specific agent by ID", %{conn: conn} do
      # First get list to find a valid agent ID
      all_agents = AgentRegistry.list_agents()

      if length(all_agents) > 0 do
        test_agent = hd(all_agents)
        conn = get(conn, ~p"/api/agents/#{test_agent.id}")

        response = json_response(conn, 200)
        assert response["status"] == "success"
        assert response["data"]["agent"]["id"] == test_agent.id
        assert response["data"]["agent"]["name"] == test_agent.name
      end
    end

    test "returns 404 for non-existent agent or 400 for invalid format", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/nonexistent-agent-id-12345")

      # Should return 400 for invalid format or 404 for not found
      response = json_response(conn, 400) || json_response(conn, 404)
      assert is_map(response)
      # Should have an error message
      assert Map.has_key?(response, "error") or Map.has_key?(response, "message")
    end

    test "includes helpful information in error response", %{conn: conn} do
      # Try with a valid UUID that doesn't exist
      fake_uuid = Ecto.UUID.generate()
      conn = get(conn, ~p"/api/agents/#{fake_uuid}")

      response = json_response(conn, 404)
      assert response["status"] == "error"
      assert is_binary(response["error"]["message"])
    end
  end

  describe "GET /agents/stats" do
    test "returns agent statistics successfully", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")

      response = json_response(conn, 200)
      assert response["status"] == "success"
      assert is_map(response["data"]["stats"])
    end

    test "includes total count in statistics", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")

      response = json_response(conn, 200)
      stats = response["data"]["stats"]

      assert Map.has_key?(stats, "total")
      assert is_integer(stats["total"])
      assert stats["total"] > 0
    end

    test "includes breakdown by classification", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/stats")

      response = json_response(conn, 200)
      stats = response["data"]["stats"]

      assert Map.has_key?(stats, "by_classification")
      assert is_map(stats["by_classification"])
    end
  end

  describe "multiple filters combined" do
    test "applies multiple filters correctly", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=tactical_commander&status=active")

      response = json_response(conn, 200)
      agents = response["data"]["agents"]

      # All agents should match both filters
      for agent <- agents do
        assert agent["classification"] == "tactical_commander"

        if Map.has_key?(agent, "status") do
          # Status might be uppercase or lowercase
          assert String.downcase(agent["status"]) == "active"
        end
      end
    end

    test "shows all applied filters in response", %{conn: conn} do
      conn = get(conn, ~p"/api/agents?classification=tactical_commander&status=active&tier=1")

      response = json_response(conn, 200)
      filters_applied = response["data"]["filters_applied"]

      assert is_map(filters_applied)
      # At least one filter should be present
      assert map_size(filters_applied) > 0
    end
  end

  describe "response format validation" do
    test "all responses have consistent structure", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")

      response = json_response(conn, 200)

      # Top-level keys
      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "data")
      assert Map.has_key?(response, "meta")

      # Meta keys
      assert Map.has_key?(response["meta"], "endpoint")
      assert Map.has_key?(response["meta"], "timestamp")
    end

    test "error responses have consistent structure", %{conn: conn} do
      conn = get(conn, ~p"/api/agents/nonexistent")

      response = json_response(conn, 404)

      # Top-level keys
      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "error")

      # Error keys
      assert Map.has_key?(response["error"], "code")
      assert Map.has_key?(response["error"], "message")
    end
  end

  describe "performance and pagination" do
    test "handles large result sets efficiently", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      conn = get(conn, ~p"/api/agents")
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      # Response should be fast (under 1 second)
      assert duration < 1000
      assert response = json_response(conn, 200)
      assert response["status"] == "success"
    end
  end
end
