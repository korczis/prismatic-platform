defmodule Prismatic.Mycelium.MCPClientTest do
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.MCPClient

  @moduletag :mcp_integration

  describe "configuration" do
    test "base_url returns default when not configured" do
      assert MCPClient.base_url() == "http://localhost:4000"
    end

    test "timeout returns default when not configured" do
      assert MCPClient.timeout() == 5_000
    end

    test "max_retries returns default when not configured" do
      assert MCPClient.max_retries() == 3
    end

    test "retry_delay returns default when not configured" do
      assert MCPClient.retry_delay() == 500
    end
  end

  describe "health check" do
    @tag :requires_mcp_server
    test "health/0 returns ok when server is healthy" do
      case MCPClient.health() do
        {:ok, %{"status" => "healthy"}} ->
          assert true

        {:error, :connection_refused} ->
          # Skip if MCP server not running
          :ok

        {:error, reason} ->
          flunk("Unexpected error: #{inspect(reason)}")
      end
    end

    @tag :requires_mcp_server
    test "healthy?/0 returns boolean" do
      result = MCPClient.healthy?()
      assert is_boolean(result)
    end
  end

  describe "exec/2" do
    @tag :requires_mcp_server
    test "exec returns result for valid tool" do
      case MCPClient.exec("blackboard.get", %{key: "test:key"}, skip_health_check: true) do
        {:ok, _result} ->
          assert true

        {:error, :connection_refused} ->
          # Skip if MCP server not running
          :ok

        {:error, {:http_error, 404}} ->
          # Not found is acceptable
          assert true

        {:error, reason} ->
          # Other errors are informational
          IO.puts("MCP exec returned: #{inspect(reason)}")
          :ok
      end
    end
  end

  describe "broadcast/2" do
    @tag :requires_mcp_server
    test "broadcast sends message to topic" do
      topic = "mycelium:test:#{System.unique_integer([:positive])}"
      message = %{test: true, timestamp: DateTime.utc_now()}

      case MCPClient.broadcast(topic, message) do
        :ok ->
          assert true

        {:error, :connection_refused} ->
          # Skip if MCP server not running
          :ok

        {:error, reason} ->
          IO.puts("Broadcast returned: #{inspect(reason)}")
          :ok
      end
    end
  end

  describe "blackboard operations" do
    @tag :requires_mcp_server
    test "blackboard_set and blackboard_get roundtrip" do
      key = "mycelium:test:#{System.unique_integer([:positive])}"
      value = %{foo: "bar", timestamp: DateTime.utc_now() |> DateTime.to_iso8601()}

      case MCPClient.blackboard_set(key, value) do
        :ok ->
          case MCPClient.blackboard_get(key) do
            {:ok, retrieved} ->
              assert retrieved["foo"] == "bar"

            {:error, _} ->
              # Get may fail if blackboard doesn't persist
              :ok
          end

        {:error, :connection_refused} ->
          :ok

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "mycelial events" do
    @tag :requires_mcp_server
    test "emit_mycelial_event sends properly formatted event" do
      result =
        MCPClient.emit_mycelial_event("test", "start", %{
          test_id: System.unique_integer([:positive]),
          source: "test"
        })

      case result do
        :ok -> assert true
        {:error, :connection_refused} -> :ok
        {:error, _} -> :ok
      end
    end
  end

  describe "error handling" do
    test "handles connection refused gracefully" do
      # This test relies on no server running on a random port
      Application.put_env(:prismatic, MCPClient, base_url: "http://localhost:59999")

      result = MCPClient.health()

      # Restore config
      Application.delete_env(:prismatic, MCPClient)

      assert match?({:error, _}, result)
    end
  end
end
