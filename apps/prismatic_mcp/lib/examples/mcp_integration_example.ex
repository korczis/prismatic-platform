defmodule PrismaticMcp.Examples.MCPIntegrationExample do
  @moduledoc """
  Complete MCP Client Integration Example.

  This module demonstrates how to use the MCP client to:
  1. Discover available MCP endpoints
  2. Perform handshake and authentication
  3. Subscribe to real-time events
  4. Execute tools
  5. Register slash commands

  ## Usage

      # Start the example
      PrismaticMcp.Examples.MCPIntegrationExample.run()

      # Run specific demo scenarios
      PrismaticMcp.Examples.MCPIntegrationExample.demo_discovery()
      PrismaticMcp.Examples.MCPIntegrationExample.demo_handshake()
      PrismaticMcp.Examples.MCPIntegrationExample.demo_events()
      PrismaticMcp.Examples.MCPIntegrationExample.demo_tools()
      PrismaticMcp.Examples.MCPIntegrationExample.demo_commands()
  """

  alias PrismaticMcp.Client
  require Logger

  @default_base_url "http://localhost:4000"

  @doc """
  Complete MCP integration demo.

  Runs through the full lifecycle of MCP client operations.
  """
  @spec run(term()) :: term()
  def run(base_url \\ @default_base_url) do
    Logger.info("🚀 Starting MCP Integration Demo")
    Logger.info("Target URL: #{base_url}")

    with {:ok, client} <- start_client(base_url),
         {:ok, endpoints} <- demo_discovery(client),
         {:ok, capabilities} <- demo_handshake(client),
         {:ok, _stream_pid} <- demo_events(client),
         {:ok, _tool_result} <- demo_tools(client),
         {:ok, _command_result} <- demo_commands(client) do
      Logger.info("✅ Complete MCP integration demo successful!")

      # Show final status
      status = Client.status(client)
      Logger.info("Final client status: #{inspect(status)}")

      {:ok,
       %{
         client: client,
         endpoints: endpoints,
         capabilities: capabilities,
         status: status
       }}
    else
      {:error, reason} = error ->
        Logger.error("❌ MCP integration demo failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Start MCP client with configuration.
  """
  @spec start_client(term()) :: {:ok, pid()} | {:error, term()}
  def start_client(base_url \\ @default_base_url) do
    Logger.info("📡 Starting MCP client...")

    config = %{
      base_url: base_url,
      timeout: 30_000,
      auth: %{
        type: :api_key,
        api_key: System.get_env("MCP_API_KEY") || "demo-key-123"
      }
    }

    case Client.start_link(config) do
      {:ok, client} ->
        Logger.info("✅ MCP client started successfully")
        {:ok, client}

      {:error, reason} = error ->
        Logger.error("❌ Failed to start MCP client: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Demonstrate endpoint discovery.
  """
  @spec demo_discovery(term()) :: term()
  def demo_discovery(client \\ nil) do
    Logger.info("🔍 Starting endpoint discovery demo...")

    client = client || elem(start_client(), 1)

    case Client.discover(client) do
      {:ok, endpoints} ->
        Logger.info("✅ Discovery successful!")
        Logger.info("Found endpoints:")

        Enum.each(endpoints, fn {type, url} ->
          Logger.info("  - #{type}: #{url}")
        end)

        {:ok, endpoints}

      {:error, :no_endpoints} ->
        Logger.warning("⚠️ No MCP endpoints found")
        Logger.info("This might be expected if MCP server is not running")
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("❌ Discovery failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Demonstrate handshake and authentication.
  """
  @spec demo_handshake(term()) :: term()
  def demo_handshake(client \\ nil) do
    Logger.info("🤝 Starting handshake demo...")

    client = client || elem(start_client(), 1)

    case Client.handshake(client) do
      {:ok, capabilities} ->
        Logger.info("✅ Handshake successful!")
        Logger.info("Server capabilities:")

        Map.keys(capabilities)
        |> Enum.each(fn key ->
          Logger.info("  - #{key}: #{inspect(Map.get(capabilities, key))}")
        end)

        {:ok, capabilities}

      {:error, :no_endpoints} ->
        Logger.warning("⚠️ Handshake skipped - no endpoints available")
        {:ok, %{}}

      {:error, reason} = error ->
        Logger.error("❌ Handshake failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Demonstrate event streaming.
  """
  @spec demo_events(term()) :: term()
  def demo_events(client \\ nil) do
    Logger.info("📡 Starting event streaming demo...")

    client = client || elem(start_client(), 1)

    # Subscribe to events
    case Client.subscribe_events(client, self()) do
      {:ok, stream_pid} ->
        Logger.info("✅ Event streaming started!")
        Logger.info("Stream PID: #{inspect(stream_pid)}")

        # Wait for a few events (demo purposes)
        spawn(fn ->
          receive_events(5)
        end)

        {:ok, stream_pid}

      {:error, :no_endpoints} ->
        Logger.warning("⚠️ Event streaming skipped - no endpoints available")
        {:ok, nil}

      {:error, reason} = error ->
        Logger.error("❌ Event streaming failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Demonstrate tool execution.
  """
  @spec demo_tools(term()) :: term()
  def demo_tools(client \\ nil) do
    Logger.info("🔧 Starting tool execution demo...")

    client = client || elem(start_client(), 1)

    # Try to execute a system health tool
    tool_call = %{
      tool: "system.health",
      arguments: %{
        component: "api"
      }
    }

    case Client.execute_tool(client, tool_call) do
      {:ok, result} ->
        Logger.info("✅ Tool execution successful!")
        Logger.info("Tool result: #{inspect(result)}")
        {:ok, result}

      {:error, :no_endpoints} ->
        Logger.warning("⚠️ Tool execution skipped - no endpoints available")
        {:ok, %{status: "skipped"}}

      {:error, :tool_not_found} ->
        Logger.warning("⚠️ Demo tool 'system.health' not available")
        {:ok, %{status: "tool_not_found"}}

      {:error, reason} = error ->
        Logger.error("❌ Tool execution failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Demonstrate slash command registration.
  """
  @spec demo_commands(term()) :: term()
  def demo_commands(client \\ nil) do
    Logger.info("⚡ Starting command registration demo...")

    client = client || elem(start_client(), 1)

    # Register a demo slash command
    command_spec = %{
      name: "demo:status",
      description: "Show demo system status",
      parameters: [
        %{
          name: "component",
          type: "string",
          required: false,
          description: "Component to check (api, db, cache)",
          default: "all"
        }
      ],
      visibility: "public"
    }

    case Client.register_command(client, command_spec) do
      {:ok, result} ->
        Logger.info("✅ Command registration successful!")
        Logger.info("Command result: #{inspect(result)}")
        {:ok, result}

      {:error, :no_endpoints} ->
        Logger.warning("⚠️ Command registration skipped - no endpoints available")
        {:ok, %{status: "skipped"}}

      {:error, reason} = error ->
        Logger.error("❌ Command registration failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Utility function to receive and log events.
  """
  @spec receive_events(term()) :: term()
  def receive_events(count \\ 10) do
    receive_events_loop(count, 0)
  end

  defp receive_events_loop(max_count, received_count) when received_count >= max_count do
    Logger.info("📡 Finished receiving #{received_count} events")
  end

  defp receive_events_loop(max_count, received_count) do
    receive do
      {:mcp_event, type, payload} ->
        Logger.info("📨 Received MCP event: #{type}")
        Logger.debug("Event payload: #{inspect(payload)}")
        receive_events_loop(max_count, received_count + 1)

      other ->
        Logger.debug("📨 Received other message: #{inspect(other)}")
        receive_events_loop(max_count, received_count)
    after
      5000 ->
        Logger.info("📡 Event demo timeout after receiving #{received_count} events")
    end
  end

  @doc """
  Monitor client health and status.
  """
  @spec monitor_client(term(), term()) :: term()
  def monitor_client(client, duration_seconds \\ 30) do
    Logger.info("💓 Starting client health monitor for #{duration_seconds} seconds...")

    end_time = System.system_time(:second) + duration_seconds
    monitor_loop(client, end_time)
  end

  defp monitor_loop(client, end_time) do
    current_time = System.system_time(:second)

    if current_time >= end_time do
      Logger.info("💓 Health monitoring completed")
    else
      status = Client.status(client)
      Logger.info("💓 Client status: #{inspect(status)}")

      # FOFR-SUPREME MCP SQUAD: Non-blocking MCP health monitoring
      # Uses receive/after pattern for interruptible monitoring loop
      # Enables immediate status checks and graceful shutdown
      receive do
        :immediate_check ->
          # Immediate health check override
          Logger.info("💓 Immediate health check requested")
          monitor_loop(client, end_time)

        :stop_monitoring ->
          Logger.info("💓 Health monitoring stopped")
          :ok
      after
        5000 ->
          monitor_loop(client, end_time)
      end
    end
  end

  @doc """
  Clean up demo resources.
  """
  @spec cleanup(term()) :: term()
  def cleanup(client) do
    Logger.info("🧹 Cleaning up demo resources...")

    # Stop the client if it's running
    if Process.alive?(client) do
      GenServer.stop(client)
      Logger.info("✅ Client stopped")
    end

    Logger.info("✅ Cleanup completed")
  end

  @doc """
  Run automated tests of the integration.
  """
  @spec test_integration(term()) :: term()
  def test_integration(base_url \\ @default_base_url) do
    Logger.info("🧪 Starting integration tests...")

    tests = [
      {"Discovery", &demo_discovery/1},
      {"Handshake", &demo_handshake/1},
      {"Events", &demo_events/1},
      {"Tools", &demo_tools/1},
      {"Commands", &demo_commands/1}
    ]

    {:ok, client} = start_client(base_url)

    results =
      Enum.map(tests, fn {name, test_fn} ->
        Logger.info("🧪 Testing #{name}...")

        case test_fn.(client) do
          {:ok, _result} ->
            Logger.info("✅ #{name} test passed")
            {name, :passed}

          {:error, reason} ->
            Logger.error("❌ #{name} test failed: #{inspect(reason)}")
            {name, {:failed, reason}}
        end
      end)

    cleanup(client)

    passed = Enum.count(results, fn {_name, result} -> result == :passed end)
    total = length(results)

    Logger.info("🧪 Integration tests completed: #{passed}/#{total} passed")

    if passed == total do
      Logger.info("🎉 All integration tests passed!")
      {:ok, results}
    else
      Logger.error("❌ Some integration tests failed")
      {:error, results}
    end
  end
end
