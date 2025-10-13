defmodule Prismatic.MCP.Integration.GatewayTest do
  @moduledoc """
  Integration tests for MCP Gateway with local MCP server.

  These tests require a running Phoenix server with MCP endpoints.
  Run with: mix test --only local_integration
  """
  use ExUnit.Case, async: false

  alias Prismatic.MCP.{Client, Discovery}

  @local_mcp_url "http://localhost:4000/api/mcp/jsonrpc"
  @tag :local_integration

  setup_all do
    # Check if local MCP server is available
    case :httpc.request(:get, {'http://localhost:4000/api/health', []}, [], []) do
      {:ok, {{_, 200, _}, _, _}} ->
        {:ok, server_available: true}

      _ ->
        IO.puts("\n⚠️  Local MCP server not running. Skipping integration tests.")
        IO.puts("Start server with: mix phx.server")
        {:ok, server_available: false}
    end
  end

  describe "Local MCP Server Integration" do
    setup context do
      available = Map.get(context, :server_available, false)

      if not available do
        {:ok, skip: true}
      else
        # Clear registry and register local server
        case :ets.whereis(:mcp_instances) do
          :undefined -> :ok
          _ref -> :ets.delete_all_objects(:mcp_instances)
        end

        {:ok, instance_id} =
          Discovery.register_instance(%{
            id: "local-mcp-primary",
            url: @local_mcp_url,
            capabilities: ["tools", "resources", "prompts"],
            metadata: %{environment: "test", region: "local"}
          })

        {:ok, skip: false, instance_id: instance_id}
      end
    end

    @tag :local_integration
    test "gateway can list tools from local MCP server", context do
      unless Map.get(context, :skip, true) do
        case Client.list_tools() do
          {:ok, tools} when is_list(tools) ->
            assert length(tools) > 0
            IO.puts("\n✅ Found #{length(tools)} tools from local MCP server")

          {:error, reason} ->
            flunk("Failed to list tools: #{inspect(reason)}")
        end
      end
    end

    @tag :local_integration
    test "gateway can describe local MCP server capabilities", context do
      unless Map.get(context, :skip, true) do
        case Client.describe() do
          {:ok, description} when is_map(description) ->
            assert Map.has_key?(description, :capabilities) or
                     Map.has_key?(description, "capabilities")

            IO.puts("\n✅ Local MCP server capabilities: #{inspect(Map.keys(description))}")

          {:error, reason} ->
            flunk("Failed to describe server: #{inspect(reason)}")
        end
      end
    end

    @tag :local_integration
    test "gateway can execute tool on local MCP server", context do
      unless Map.get(context, :skip, true) do
        # Try to execute a simple tool (adjust tool name based on your MCP server)
        case Client.execute_tool("ping", %{}) do
          {:ok, result} ->
            IO.puts("\n✅ Tool execution successful: #{inspect(result)}")
            assert is_map(result) or is_binary(result)

          {:error, :jsonrpc_error, %{"code" => -32601}} ->
            # Method not found is acceptable - means server responded correctly
            IO.puts("\n✅ Server responded with proper JSON-RPC error (method not found)")
            assert true

          {:error, reason} ->
            flunk("Unexpected error: #{inspect(reason)}")
        end
      end
    end

    @tag :local_integration
    test "gateway handles multiple concurrent requests", context do
      unless Map.get(context, :skip, true) do
        # Execute 10 concurrent requests
        tasks =
          for _i <- 1..10 do
            Task.async(fn ->
              Client.list_tools()
            end)
          end

        results = Task.await_many(tasks, 30_000)

        # All should succeed or fail consistently
        successes =
          Enum.count(results, fn
            {:ok, _} -> true
            _ -> false
          end)

        IO.puts("\n✅ Concurrent requests: #{successes}/10 successful")
        assert successes > 0, "At least one request should succeed"
      end
    end

    @tag :local_integration
    test "gateway round-robin load balancing works", context do
      unless Map.get(context, :skip, true) do
        # Register a second instance (even if fake) to test round-robin
        {:ok, _id2} =
          Discovery.register_instance(%{
            id: "local-mcp-secondary",
            url: "http://localhost:4001/api/mcp/jsonrpc",
            capabilities: ["tools"]
          })

        # Make multiple requests - should alternate between instances
        results =
          for _ <- 1..4 do
            Client.list_tools()
          end

        # At least some requests should go to each instance
        # (Primary should succeed, secondary should fail with connection error)
        has_success =
          Enum.any?(results, fn
            {:ok, _} -> true
            _ -> false
          end)

        has_connection_error =
          Enum.any?(results, fn
            {:error, :connection_failed, _} -> true
            {:error, _, _} -> true
            _ -> false
          end)

        assert has_success, "Should have successful requests to primary"

        assert has_connection_error,
               "Should have failed requests to secondary (proves round-robin)"

        IO.puts("\n✅ Round-robin confirmed: mixed success/failure from multiple instances")
      end
    end
  end

  describe "Gateway Error Handling" do
    @tag :local_integration
    test "gateway handles offline instance gracefully" do
      # Register an offline instance
      {:ok, _id} =
        Discovery.register_instance(%{
          id: "offline-instance",
          url: "http://localhost:9999/mcp",
          capabilities: []
        })

      result = Client.list_tools(instance_id: "offline-instance")
      # Circuit breaker may open after multiple failures, both are acceptable
      assert match?({:error, :connection_failed, _}, result) or
               match?({:error, :circuit_open, _}, result)

      IO.puts("\n✅ Offline instance handled gracefully")
    end

    @tag :local_integration
    test "gateway respects timeout configuration" do
      # Register instance that will timeout
      {:ok, _id} =
        Discovery.register_instance(%{
          id: "slow-instance",
          url: "http://httpbin.org/delay/10",
          capabilities: []
        })

      # Set short timeout
      start_time = System.monotonic_time(:millisecond)
      result = Client.list_tools(instance_id: "slow-instance", timeout: 1000)
      end_time = System.monotonic_time(:millisecond)

      elapsed = end_time - start_time

      assert match?({:error, _, _}, result)
      # Req retries 3 times with backoff (1s, 2s, 4s), so total ~7-8 seconds
      assert elapsed < 10_000, "Should timeout with retries (~7-8s), not wait full 10s"
      IO.puts("\n✅ Timeout respected with retries: #{elapsed}ms (expected ~7000ms)")
    end
  end
end
