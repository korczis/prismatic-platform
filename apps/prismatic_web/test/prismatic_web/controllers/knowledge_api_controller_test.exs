defmodule PrismaticWeb.KnowledgeApiControllerTest do
  use PrismaticWeb.ConnCase, async: false

  alias PrismaticStorage.DuckDB.ConnectionPool

  setup_all do
    # Ensure DuckDB connection pool is started
    start_supervised!(ConnectionPool)
    :ok
  end

  describe "GET /api/knowledge/agents/search" do
    test "returns agents with default pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search")

      assert %{
               "data" => agents,
               "meta" => meta,
               "performance" => performance
             } = json_response(conn, 200)

      assert is_list(agents)
      assert meta["per_page"] == 10
      assert meta["page"] == 1
      assert is_number(performance["query_time_ms"])
      assert performance["query_time_ms"] < 500
    end

    test "searches agents by query string", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?q=storage")

      assert %{"data" => agents} = json_response(conn, 200)
      assert is_list(agents)

      # All results should contain "storage" in name, spec, or capabilities
      for agent <- agents do
        assert String.contains?(String.downcase(inspect(agent)), "storage")
      end
    end

    test "filters agents by domain", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?domain=osint")

      assert %{"data" => agents} = json_response(conn, 200)

      for agent <- agents do
        assert agent["domain"] == "osint"
      end
    end

    test "filters agents by hierarchy level", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?hierarchy_level=2")

      assert %{"data" => agents} = json_response(conn, 200)

      for agent <- agents do
        assert agent["hierarchy_level"] == 2
      end
    end

    test "supports custom pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?page=2&per_page=20")

      assert %{"meta" => meta} = json_response(conn, 200)
      assert meta["page"] == 2
      assert meta["per_page"] == 20
    end

    test "validates page parameter", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?page=invalid")

      assert %{"error" => error} = json_response(conn, 400)
      assert error == "Invalid query parameters"
    end

    test "enforces max per_page limit", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?per_page=200")

      assert %{"error" => error, "details" => details} = json_response(conn, 400)
      assert error == "Invalid query parameters"
      assert String.contains?(details, "cannot exceed")
    end

    test "includes performance headers", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search")

      assert get_resp_header(conn, "x-query-time-ms") != []
      assert get_resp_header(conn, "x-database-engine") == ["duckdb"]
      assert get_resp_header(conn, "x-connection-pool") == ["persistent"]
    end
  end

  describe "GET /api/knowledge/agents/:name" do
    test "returns agent by exact name", %{conn: conn} do
      # First, get list of agents to find a valid name
      list_conn = get(conn, ~p"/api/knowledge/agents/search?per_page=1")
      %{"data" => [agent | _]} = json_response(list_conn, 200)
      agent_name = agent["name"]

      # Now fetch by exact name
      conn = get(conn, ~p"/api/knowledge/agents/#{agent_name}")

      assert %{"data" => returned_agent, "performance" => performance} =
               json_response(conn, 200)

      assert returned_agent["name"] == agent_name
      assert is_map(returned_agent["spec"])
      assert is_number(performance["query_time_ms"])
    end

    test "returns 404 for non-existent agent", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/non-existent-agent-xyz")

      assert %{"error" => "Agent not found", "name" => "non-existent-agent-xyz"} =
               json_response(conn, 404)
    end
  end

  describe "GET /api/knowledge/commands/search" do
    test "returns commands with pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/commands/search")

      assert %{
               "data" => commands,
               "meta" => meta,
               "performance" => performance
             } = json_response(conn, 200)

      assert is_list(commands)
      assert meta["per_page"] == 10
      assert is_number(performance["query_time_ms"])
    end

    test "searches commands by query string", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/commands/search?q=orchestrate")

      assert %{"data" => commands} = json_response(conn, 200)

      for command <- commands do
        assert String.contains?(String.downcase(inspect(command)), "orchestrate")
      end
    end

    test "filters commands by agent_id", %{conn: conn} do
      # First get a command to find its agent_id
      list_conn = get(conn, ~p"/api/knowledge/commands/search?per_page=50")
      %{"data" => all_commands} = json_response(list_conn, 200)

      # Find a command with an agent_id
      command_with_agent = Enum.find(all_commands, fn cmd -> cmd["agent_id"] != nil end)

      if command_with_agent do
        agent_id = command_with_agent["agent_id"]
        conn = get(conn, ~p"/api/knowledge/commands/search?agent_id=#{agent_id}")

        assert %{"data" => commands} = json_response(conn, 200)

        for command <- commands do
          assert command["agent_id"] == agent_id
        end
      end
    end
  end

  describe "GET /api/knowledge/commands/:name" do
    test "returns command by exact name", %{conn: conn} do
      # Get a valid command name first
      list_conn = get(conn, ~p"/api/knowledge/commands/search?per_page=1")
      %{"data" => [command | _]} = json_response(list_conn, 200)
      command_name = command["name"]

      # Fetch by exact name
      conn = get(conn, ~p"/api/knowledge/commands/#{command_name}")

      assert %{"data" => returned_command} = json_response(conn, 200)
      assert returned_command["name"] == command_name
      assert is_map(returned_command["definition"])
    end

    test "returns 404 for non-existent command", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/commands/non-existent-command-xyz")

      assert %{"error" => "Command not found"} = json_response(conn, 404)
    end
  end

  describe "GET /api/knowledge/docs/search" do
    test "returns documentation with pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/docs/search")

      assert %{
               "data" => docs,
               "meta" => meta,
               "performance" => performance
             } = json_response(conn, 200)

      assert is_list(docs)
      assert meta["per_page"] == 10
      assert is_number(performance["query_time_ms"])
    end

    test "searches documentation by query string", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/docs/search?q=architecture")

      assert %{"data" => docs} = json_response(conn, 200)

      for doc <- docs do
        content_str = String.downcase(inspect(doc))
        assert String.contains?(content_str, "architecture")
      end
    end

    test "filters documentation by category", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/docs/search?category=protocol")

      assert %{"data" => docs} = json_response(conn, 200)

      for doc <- docs do
        assert doc["category"] == "protocol"
      end
    end

    test "filters documentation by tags", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/docs/search?tags=testing,quality")

      assert %{"data" => docs} = json_response(conn, 200)

      for doc <- docs do
        tags = doc["tags"]
        assert is_list(tags)
        # At least one of the requested tags should be present
        assert Enum.any?(["testing", "quality"], fn tag -> tag in tags end)
      end
    end

    test "includes excerpt in results", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/docs/search?per_page=1")

      assert %{"data" => [doc | _]} = json_response(conn, 200)
      assert is_binary(doc["excerpt"])
      assert String.length(doc["excerpt"]) <= 200
    end
  end

  describe "GET /api/knowledge/search" do
    test "requires query parameter", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/search")

      assert %{"error" => "Missing required parameter", "parameter" => "q"} =
               json_response(conn, 400)
    end

    test "searches across all knowledge types", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/search?q=storage")

      assert %{
               "data" => results,
               "meta" => meta,
               "performance" => performance
             } = json_response(conn, 200)

      assert is_list(results)
      assert is_number(performance["query_time_ms"])

      # Results should include different types
      types = Enum.map(results, fn result -> result["type"] end)
      assert "agent" in types or "command" in types or "documentation" in types

      # Meta should show what was searched
      assert meta["query"] == "storage"
      assert is_list(meta["types_searched"])
    end

    test "filters by specific types", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/search?q=test&types=agent,command")

      assert %{"meta" => meta} = json_response(conn, 200)
      assert meta["types_searched"] == ["agent", "command"]
    end

    test "supports pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/search?q=test&page=1&per_page=5")

      assert %{"data" => results} = json_response(conn, 200)
      assert length(results) <= 5
    end
  end

  describe "GET /api/knowledge/analytics" do
    test "returns knowledge base statistics", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/analytics")

      assert %{"data" => data, "performance" => performance} = json_response(conn, 200)

      # Should have counts for all types
      assert is_integer(data["agents"])
      assert is_integer(data["commands"])
      assert is_integer(data["workflows"])
      assert is_integer(data["documentation"])
      assert is_integer(data["total"])

      # Should have domain distribution
      assert is_map(data["domains"])

      # Performance should be fast
      assert is_number(performance["query_time_ms"])
      assert performance["query_time_ms"] < 100
    end

    test "includes performance headers", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/analytics")

      assert get_resp_header(conn, "x-query-time-ms") != []
      assert get_resp_header(conn, "x-database-engine") == ["duckdb"]
    end
  end

  describe "Performance characteristics" do
    test "all endpoints respond in under 500ms", %{conn: conn} do
      endpoints = [
        ~p"/api/knowledge/agents/search",
        ~p"/api/knowledge/commands/search",
        ~p"/api/knowledge/docs/search",
        ~p"/api/knowledge/search?q=test",
        ~p"/api/knowledge/analytics"
      ]

      for endpoint <- endpoints do
        start_time = System.monotonic_time(:millisecond)
        conn = get(conn, endpoint)
        elapsed = System.monotonic_time(:millisecond) - start_time

        assert json_response(conn, 200)
        assert elapsed < 500, "Endpoint #{endpoint} took #{elapsed}ms (> 500ms)"
      end
    end

    test "query time reported in headers matches actual time", %{conn: conn} do
      start_time = System.monotonic_time(:microsecond)
      conn = get(conn, ~p"/api/knowledge/agents/search")
      total_elapsed = System.monotonic_time(:microsecond) - start_time

      [header_time] = get_resp_header(conn, "x-query-time-ms")
      query_time_ms = String.to_float(header_time)

      # Query time should be less than total time (excludes serialization)
      assert query_time_ms < total_elapsed / 1000.0
    end
  end

  describe "Error handling" do
    test "handles database errors gracefully", %{conn: conn} do
      # This test would require mocking the database to return errors
      # For now, we test that malformed queries don't crash

      conn = get(conn, ~p"/api/knowledge/agents/search?hierarchy_level=invalid")
      # Should either succeed with nil filter or return validation error
      assert %{"data" => _} = json_response(conn, 200)
    end

    test "returns proper error for missing resources", %{conn: conn} do
      endpoints = [
        ~p"/api/knowledge/agents/definitely-does-not-exist-xyz",
        ~p"/api/knowledge/commands/definitely-does-not-exist-xyz"
      ]

      for endpoint <- endpoints do
        conn = get(conn, endpoint)
        response = json_response(conn, 404)
        assert %{"error" => _} = response
      end
    end
  end

  describe "Pagination metadata" do
    test "includes correct pagination metadata", %{conn: conn} do
      conn = get(conn, ~p"/api/knowledge/agents/search?page=2&per_page=5")

      assert %{"meta" => meta} = json_response(conn, 200)

      assert meta["page"] == 2
      assert meta["per_page"] == 5
      assert is_integer(meta["total"])
      assert is_integer(meta["total_pages"])
      assert is_boolean(meta["has_next"])
      assert is_boolean(meta["has_prev"])
      assert meta["has_prev"] == true
    end

    test "calculates total_pages correctly", %{conn: conn} do
      # Get total count first
      conn = get(conn, ~p"/api/knowledge/agents/search?per_page=100")
      %{"meta" => %{"total" => total}} = json_response(conn, 200)

      # Test with different per_page values
      conn = get(conn, ~p"/api/knowledge/agents/search?per_page=10")
      %{"meta" => meta} = json_response(conn, 200)

      expected_pages = ceil(total / 10)
      assert meta["total_pages"] == expected_pages
    end
  end
end
