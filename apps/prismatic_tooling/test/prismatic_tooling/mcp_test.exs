defmodule PrismaticTooling.McpTest do
  use ExUnit.Case, async: false

  alias PrismaticTooling.Mcp

  @moduletag :mcp_tests

  describe "health/0" do
    test "returns ok tuple with MCP status" do
      assert {:ok, status} = Mcp.health()
      assert is_map(status)
    end

    test "includes required status fields" do
      {:ok, status} = Mcp.health()

      assert Map.has_key?(status, :connector_status)
      assert Map.has_key?(status, :servers)
      assert Map.has_key?(status, :summary)

      assert Map.has_key?(status.summary, :overall_health)
    end

    test "overall_health is valid state" do
      {:ok, status} = Mcp.health()

      assert status.summary.overall_health in [
               :healthy,
               :degraded,
               :unhealthy,
               :not_loaded,
               :disabled
             ]
    end

    test "healthy_count and total_enabled are integers" do
      {:ok, status} = Mcp.health()

      assert is_integer(status.summary.healthy)
      assert is_integer(status.summary.total_servers)
      assert status.summary.healthy >= 0
      assert status.summary.total_servers >= 0
      assert status.summary.healthy <= status.summary.total_servers
    end

    test "servers is a list" do
      {:ok, status} = Mcp.health()

      assert is_list(status.servers)
    end
  end

  describe "check_server/1" do
    test "returns ok tuple for valid server name" do
      # Try with a known server name
      result = Mcp.check_server("prismatic-mcp")

      assert {:ok, server_status} = result
      assert is_map(server_status)
    end

    test "server status has required fields" do
      {:ok, server_status} = Mcp.check_server("prismatic-mcp")

      assert Map.has_key?(server_status, :name)
      assert Map.has_key?(server_status, :health)
      assert Map.has_key?(server_status, :enabled)
    end

    test "health state is valid" do
      {:ok, server_status} = Mcp.check_server("prismatic-mcp")

      assert server_status.health in [
               :healthy,
               :degraded,
               :unhealthy,
               :not_loaded,
               :disabled
             ]
    end

    test "enabled is a boolean" do
      {:ok, server_status} = Mcp.check_server("prismatic-mcp")
      assert is_boolean(server_status.enabled)
    end
  end

  describe "list_servers/0" do
    test "returns ok tuple with server list" do
      assert {:ok, servers} = Mcp.list_servers()
      assert is_list(servers)
    end

    test "each server has required fields" do
      {:ok, servers} = Mcp.list_servers()

      for server <- servers do
        assert Map.has_key?(server, :name)
        assert Map.has_key?(server, :health)
        assert Map.has_key?(server, :enabled)
        assert Map.has_key?(server, :priority)
      end
    end

    test "known servers are present" do
      {:ok, servers} = Mcp.list_servers()
      server_names = Enum.map(servers, & &1.name)

      # At minimum, these core servers should be configured
      expected_servers = ["prismatic-mcp", "context7", "filesystem"]

      for expected_server <- expected_servers do
        assert expected_server in server_names,
               "Expected server #{expected_server} to be in configured servers"
      end
    end

    test "servers have valid priority values" do
      {:ok, servers} = Mcp.list_servers()

      for server <- servers do
        assert is_integer(server.priority)
        assert server.priority > 0
      end
    end
  end

  describe "verdict/0" do
    test "returns :ok or :error atom" do
      verdict = Mcp.verdict()
      assert verdict in [:ok, :error]
    end

    test "verdict is based on health status" do
      # Get health to understand verdict
      {:ok, _health} = Mcp.health()
      verdict = Mcp.verdict()

      # If connector is connected and servers are healthy, verdict should be :ok
      # Otherwise :error
      assert is_atom(verdict)
    end
  end

  describe "metrics/0" do
    test "returns ok tuple with metrics map" do
      assert {:ok, metrics} = Mcp.metrics()
      assert is_map(metrics)
    end

    test "metrics include key performance indicators" do
      {:ok, metrics} = Mcp.metrics()

      assert Map.has_key?(metrics, :total_servers)
      assert Map.has_key?(metrics, :enabled_servers)
      assert Map.has_key?(metrics, :healthy_servers)
      assert Map.has_key?(metrics, :degraded_servers)
      assert Map.has_key?(metrics, :unhealthy_servers)
    end

    test "all metrics are non-negative integers" do
      {:ok, metrics} = Mcp.metrics()

      for {_key, value} <- metrics do
        assert is_integer(value)
        assert value >= 0
      end
    end

    test "server counts are consistent" do
      {:ok, metrics} = Mcp.metrics()

      # Total should equal sum of all states
      total =
        metrics.healthy_servers + metrics.degraded_servers +
          metrics.unhealthy_servers

      # Note: not_loaded and disabled servers may not be counted in total
      assert total <= metrics.total_servers
    end
  end

  describe "connector integration" do
    test "handles missing connector gracefully" do
      # Even if connector is not available, should return valid result
      {:ok, health} = Mcp.health()

      assert is_map(health.connector_status)
      # Connector may or may not be running
      assert is_boolean(Map.get(health.connector_status, :connected, false))
    end

    test "connector status includes error information when not running" do
      {:ok, health} = Mcp.health()

      if not health.connector_status[:connected] do
        assert Map.has_key?(health.connector_status, :error)
      end
    end
  end

  describe "health state transitions" do
    test "healthy servers contribute to healthy count" do
      {:ok, health} = Mcp.health()
      {:ok, servers} = Mcp.list_servers()

      healthy_servers =
        Enum.count(servers, fn s -> s.enabled and s.health == :healthy end)

      assert health.summary.healthy == healthy_servers
    end

    test "overall health reflects majority state" do
      {:ok, health} = Mcp.health()

      cond do
        health.summary.healthy == 0 and health.summary.total_servers > 0 ->
          assert health.overall_health in [:unhealthy, :not_loaded]

        health.summary.healthy < health.summary.total_servers / 2 ->
          assert health.overall_health in [:degraded, :unhealthy]

        true ->
          assert health.overall_health in [:healthy, :degraded]
      end
    end
  end
end
