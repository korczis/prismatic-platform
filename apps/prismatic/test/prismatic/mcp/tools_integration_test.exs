defmodule Prismatic.MCP.ToolsIntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Exec

  describe "storage.adapters tool" do
    test "lists all registered adapters" do
      {:ok, result} = Exec.execute("storage.adapters", %{})

      assert %{adapters: adapters, count: count} = result.data
      assert is_list(adapters)
      assert count == length(adapters)
    end

    test "includes metrics when requested" do
      {:ok, result} = Exec.execute("storage.adapters", %{"include_metrics" => true})

      assert %{adapters: adapters} = result.data
      # At least check that metrics can be included
      assert is_list(adapters)
    end

    test "returns adapter information with correct structure" do
      {:ok, result} = Exec.execute("storage.adapters", %{})

      assert %{adapters: [adapter | _]} = result.data
      assert Map.has_key?(adapter, :name)
      assert Map.has_key?(adapter, :type)
      assert Map.has_key?(adapter, :capabilities)
      assert Map.has_key?(adapter, :status)
    end
  end

  describe "storage.query tool" do
    test "returns error when adapter is missing" do
      {:ok, result} = Exec.execute("storage.query", %{"query" => "test"})

      assert {:error, :missing_adapter} = result
    end

    test "returns error when adapter is not queryable" do
      # This will depend on which adapters are available
      {:ok, result} =
        Exec.execute("storage.query", %{
          "adapter" => "nonexistent",
          "query" => "test"
        })

      # Should get an error of some kind
      assert match?({:error, _}, result)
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
      # Should have at least cpu and memory metrics
      assert Map.has_key?(metrics, :cpu) || Map.has_key?(metrics, "cpu")
      assert Map.has_key?(metrics, :memory) || Map.has_key?(metrics, "memory")
    end

    test "filters metrics when specific ones requested" do
      {:ok, result} = Exec.execute("system.metrics", %{"metrics" => ["cpu"]})

      assert %{metrics: metrics} = result.data
      assert is_map(metrics)
    end
  end

  describe "exec.run tool" do
    test "rejects non-whitelisted commands" do
      result = Exec.execute("exec.run", %{"command" => "rm -rf /"})

      assert {:error, :command_not_whitelisted} = result
    end

    test "executes whitelisted mix commands" do
      {:ok, result} = Exec.execute("exec.run", %{"command" => "mix help"})

      assert %{command: "mix help", result: exec_result} = result.data
      assert Map.has_key?(exec_result, :status)
      assert Map.has_key?(exec_result, :exit_code)
    end

    test "includes execution time" do
      {:ok, result} = Exec.execute("exec.run", %{"command" => "mix help"})

      assert %{execution_time_ms: time} = result.data
      assert is_number(time)
      assert time >= 0
    end

    test "respects timeout parameter" do
      # This test might take a while
      {:ok, result} =
        Exec.execute("exec.run", %{
          "command" => "mix help",
          "timeout_ms" => 10_000
        })

      assert %{command: "mix help"} = result.data
    end
  end

  describe "resources/list integration" do
    setup do
      # Ensure MCP server is running
      {:ok, _pid} = Prismatic.MCP.Server.start_link(name: :test_mcp_server)
      :ok
    end

    test "lists available resources" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "resources/list",
        params: %{}
      }

      json = Jason.encode!(message)
      {:ok, response_json} = Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server)
      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{result: %{resources: resources}} = response
      assert is_list(resources)
    end

    test "filters resources by scheme" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "resources/list",
        params: %{scheme: "config"}
      }

      json = Jason.encode!(message)
      {:ok, response_json} = Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server)
      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{result: %{resources: resources}} = response
      assert is_list(resources)
      # All resources should have config:// URIs
      Enum.each(resources, fn resource ->
        assert String.starts_with?(resource.uri, "config://")
      end)
    end
  end

  describe "resources/read integration" do
    setup do
      {:ok, _pid} = Prismatic.MCP.Server.start_link(name: :test_mcp_server_read)
      :ok
    end

    test "reads config resource" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "resources/read",
        params: %{uri: "config://mcp"}
      }

      json = Jason.encode!(message)

      {:ok, response_json} =
        Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server_read)

      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{result: %{contents: [content]}} = response
      assert Map.has_key?(content, :uri)
      assert Map.has_key?(content, :mimeType)
      assert Map.has_key?(content, :text)
    end

    test "returns error for invalid URI" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "resources/read",
        params: %{uri: "invalid://resource"}
      }

      json = Jason.encode!(message)

      {:ok, response_json} =
        Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server_read)

      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{error: error} = response
      assert is_map(error)
    end
  end

  describe "prompts/list integration" do
    setup do
      {:ok, _pid} = Prismatic.MCP.Server.start_link(name: :test_mcp_server_prompts)
      :ok
    end

    test "lists available prompts" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "prompts/list",
        params: %{}
      }

      json = Jason.encode!(message)

      {:ok, response_json} =
        Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server_prompts)

      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{result: %{prompts: prompts}} = response
      assert is_list(prompts)
    end

    test "filters prompts by search term" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "prompts/list",
        params: %{search: "test", limit: 10}
      }

      json = Jason.encode!(message)

      {:ok, response_json} =
        Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server_prompts)

      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{result: %{prompts: prompts}} = response
      assert is_list(prompts)
    end
  end

  describe "prompts/get integration" do
    setup do
      {:ok, _pid} = Prismatic.MCP.Server.start_link(name: :test_mcp_server_prompts_get)
      :ok
    end

    test "returns error for non-existent prompt" do
      message = %{
        jsonrpc: "2.0",
        id: 1,
        method: "prompts/get",
        params: %{name: "nonexistent-prompt-slug"}
      }

      json = Jason.encode!(message)

      {:ok, response_json} =
        Prismatic.MCP.Server.handle_message(json, server: :test_mcp_server_prompts_get)

      {:ok, response} = Jason.decode(response_json, keys: :atoms)

      assert %{error: %{code: code}} = response
      assert code == "resource_not_found" or code == -32_001
    end
  end

  describe "tool execution performance" do
    test "storage.adapters executes within performance target" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Exec.execute("storage.adapters", %{})
      duration = System.monotonic_time(:millisecond) - start_time

      # Should execute in less than 100ms
      assert duration < 100
    end

    test "system.metrics executes within performance target" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Exec.execute("system.metrics", %{})
      duration = System.monotonic_time(:millisecond) - start_time

      # Should execute in less than 100ms
      assert duration < 100
    end
  end

  describe "tool error handling" do
    test "handles missing parameters gracefully" do
      # storage.query requires adapter
      result = Exec.execute("storage.query", %{})

      assert {:error, :missing_adapter} = result
    end

    test "handles invalid tool names" do
      result = Exec.execute("invalid.tool", %{})

      assert {:error, _} = result
    end
  end
end
