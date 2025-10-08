defmodule Prismatic.MCP.P1ToolsTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.{Exec, Resources}

  setup do
    # Configure whitelist for tests
    Application.put_env(:prismatic, :mcp,
      exec_whitelist: [
        "blackboard.list",
        "blackboard.get",
        "blackboard.post",
        "agent.list",
        "agent.ping",
        "agent.status",
        "system.health",
        "system.info",
        "system.metrics",
        "storage.adapters",
        "storage.query",
        "exec.run"
      ]
    )

    :ok
  end

  describe "storage.adapters tool" do
    test "lists all registered adapters" do
      {:ok, result} = Exec.execute("storage.adapters", %{})

      assert %{adapters: adapters, count: count} = result.data
      assert is_list(adapters)
      assert count == length(adapters)
    end

    test "includes correct adapter structure" do
      {:ok, result} = Exec.execute("storage.adapters", %{})

      assert %{adapters: adapters} = result.data

      if length(adapters) > 0 do
        adapter = List.first(adapters)
        assert Map.has_key?(adapter, :name)
        assert Map.has_key?(adapter, :type)
        assert Map.has_key?(adapter, :capabilities)
        assert Map.has_key?(adapter, :status)
      end
    end

    test "executes quickly" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Exec.execute("storage.adapters", %{})
      duration = System.monotonic_time(:millisecond) - start_time

      # Should execute in less than 100ms
      assert duration < 100
    end
  end

  describe "storage.query tool" do
    test "returns error when adapter is missing" do
      result = Exec.execute("storage.query", %{"query" => "test"})

      assert {:error, :missing_adapter} = result
    end
  end

  describe "system.metrics tool" do
    test "returns metrics with default period" do
      {:ok, result} = Exec.execute("system.metrics", %{})

      assert %{period: period, metrics: metrics, timestamp: timestamp} = result.data
      assert period == "5m"
      assert is_map(metrics)
      assert is_binary(timestamp)
    end

    test "accepts custom period" do
      {:ok, result} = Exec.execute("system.metrics", %{"period" => "15m"})

      assert %{period: "15m"} = result.data
    end

    test "returns basic system metrics" do
      {:ok, result} = Exec.execute("system.metrics", %{})

      assert %{metrics: metrics} = result.data
      # Should have at least some metrics
      assert map_size(metrics) > 0
    end

    test "executes quickly" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Exec.execute("system.metrics", %{})
      duration = System.monotonic_time(:millisecond) - start_time

      # Should execute in less than 100ms
      assert duration < 100
    end
  end

  describe "exec.run tool" do
    test "rejects non-whitelisted commands" do
      result = Exec.execute("exec.run", %{"command" => "rm -rf /"})

      assert {:error, :command_not_whitelisted} = result
    end

    test "accepts whitelisted mix commands" do
      result = Exec.execute("exec.run", %{"command" => "mix help"})

      # Command should at least not be rejected for whitelist reasons
      case result do
        {:ok, data} ->
          assert %{command: "mix help"} = data.data

        {:error, reason} ->
          # If it failed, it shouldn't be due to whitelist
          refute reason == :command_not_whitelisted
      end
    end
  end

  describe "Resources module" do
    test "list_resources returns list" do
      resources = Resources.list_resources()

      assert is_list(resources)
    end

    test "list_resources filters by scheme" do
      resources = Resources.list_resources(scheme: "config")

      assert is_list(resources)

      Enum.each(resources, fn resource ->
        assert String.starts_with?(resource.uri, "config://")
      end)
    end

    test "read_resource reads config" do
      {:ok, content} = Resources.read_resource("config://mcp")

      assert Map.has_key?(content, :uri)
      assert Map.has_key?(content, :mimeType)
      assert Map.has_key?(content, :text)
      assert content.mimeType == "application/json"
      # Should be valid JSON
      assert {:ok, _} = Jason.decode(content.text)
    end

    test "read_resource returns error for invalid URI" do
      result = Resources.read_resource("invalid://resource")

      assert {:error, :invalid_uri_scheme} = result
    end
  end

  describe "tool whitelisting" do
    test "all P1 tools are whitelisted" do
      p1_tools = [
        "storage.adapters",
        "storage.query",
        "system.metrics",
        "exec.run"
      ]

      Enum.each(p1_tools, fn tool ->
        assert Exec.tool_whitelisted?(tool), "Tool #{tool} should be whitelisted"
      end)
    end
  end
end
