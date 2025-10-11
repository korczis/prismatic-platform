defmodule Prismatic.MCP.Client do
  @moduledoc """
  MCP Client Adapter - Phase 2 (with Telemetry).

  High-level interface for communicating with external MCP servers via JSON-RPC 2.0.
  Uses connection pooling (Poolboy) and automatic instance discovery.

  ## Usage

      # Execute tool on any available instance
      Client.execute_tool("echo", %{message: "Hello"})

      # Execute on specific instance
      Client.execute_tool("echo", %{message: "Hello"}, instance_id: "instance-1")

      # List available tools
      Client.list_tools()

      # Describe server capabilities
      Client.describe()

  ## Telemetry Events

  This module emits the following telemetry events:

  - `[:mcp, :client, :execute_tool, :start]` - Tool execution started
  - `[:mcp, :client, :execute_tool, :stop]` - Tool execution completed (success or error)
  - `[:mcp, :client, :execute_tool, :exception]` - Tool execution raised exception
  - `[:mcp, :client, :list_tools, :start]` - List tools started
  - `[:mcp, :client, :list_tools, :stop]` - List tools completed
  - `[:mcp, :client, :describe, :start]` - Describe started
  - `[:mcp, :client, :describe, :stop]` - Describe completed

  Measurements: `%{duration: native_time}` (for :stop events)
  Metadata: `%{tool_name: string, instance_id: string, result: atom}` (varies by event)
  """

  require Logger

  alias Prismatic.MCP.Discovery
  alias Prismatic.MCP.Client.Worker

  @pool_name :mcp_connection_pool
  @default_timeout 30_000

  @doc """
  Execute a tool on an external MCP server.

  ## Options

  - `:instance_id` - Specific instance to target (optional)
  - `:timeout` - Request timeout in milliseconds (default: 30000)

  ## Examples

      iex> Client.execute_tool("echo", %{message: "Hello"})
      {:ok, %{result: "Hello"}}

      iex> Client.execute_tool("echo", %{message: "Hello"}, instance_id: "instance-1")
      {:ok, %{result: "Hello"}}
  """
  def execute_tool(tool_name, params, opts \\ []) do
    start_time = System.monotonic_time()

    metadata = %{
      tool_name: tool_name,
      instance_id: Keyword.get(opts, :instance_id)
    }

    :telemetry.execute([:mcp, :client, :execute_tool, :start], %{}, metadata)

    result = with {:ok, instance} <- select_instance(opts),
                  {:ok, response} <- call_jsonrpc(instance, "tools/call", %{name: tool_name, arguments: params}, opts) do
      {:ok, response}
    end

    duration = System.monotonic_time() - start_time
    result_type = case result do
      {:ok, _} -> :success
      {:error, _, _} -> :error
      {:error, _} -> :error
    end

    :telemetry.execute(
      [:mcp, :client, :execute_tool, :stop],
      %{duration: duration},
      Map.merge(metadata, %{result: result_type, instance_id: metadata.instance_id})
    )

    result
  end

  @doc """
  List all available tools from an MCP server.

  ## Examples

      iex> Client.list_tools()
      {:ok, [%{name: "echo", description: "Echo a message"}]}
  """
  def list_tools(opts \\ []) do
    start_time = System.monotonic_time()
    metadata = %{instance_id: Keyword.get(opts, :instance_id)}

    :telemetry.execute([:mcp, :client, :list_tools, :start], %{}, metadata)

    result = with {:ok, instance} <- select_instance(opts),
                  {:ok, response} <- call_jsonrpc(instance, "tools/list", %{}, opts) do
      {:ok, response}
    end

    duration = System.monotonic_time() - start_time
    result_type = case result do
      {:ok, _} -> :success
      _ -> :error
    end

    :telemetry.execute(
      [:mcp, :client, :list_tools, :stop],
      %{duration: duration},
      Map.put(metadata, :result, result_type)
    )

    result
  end

  @doc """
  Describe MCP server capabilities.

  ## Examples

      iex> Client.describe()
      {:ok, %{capabilities: ["tools", "resources"], version: "1.0.0"}}
  """
  def describe(opts \\ []) do
    start_time = System.monotonic_time()
    metadata = %{instance_id: Keyword.get(opts, :instance_id)}

    :telemetry.execute([:mcp, :client, :describe, :start], %{}, metadata)

    result = with {:ok, instance} <- select_instance(opts),
                  {:ok, response} <- call_jsonrpc(instance, "initialize", %{}, opts) do
      {:ok, response}
    end

    duration = System.monotonic_time() - start_time
    result_type = case result do
      {:ok, _} -> :success
      _ -> :error
    end

    :telemetry.execute(
      [:mcp, :client, :describe, :stop],
      %{duration: duration},
      Map.put(metadata, :result, result_type)
    )

    result
  end

  @doc """
  Execute raw JSON-RPC 2.0 request.

  ## Examples

      iex> Client.call_jsonrpc("tools/list", %{})
      {:ok, %{...}}
  """
  def call_jsonrpc(method, params, opts \\ []) do
    with {:ok, instance} <- select_instance(opts) do
      call_jsonrpc(instance, method, params, opts)
    end
  end

  # Private Helpers

  defp call_jsonrpc(instance, method, params, opts) do
    timeout = Keyword.get(opts, :timeout, @default_timeout)

    request = %{
      jsonrpc: "2.0",
      method: method,
      params: params,
      id: generate_request_id()
    }

    result =
      :poolboy.transaction(
        @pool_name,
        fn worker ->
          Worker.request(worker, :post, instance.url, request, timeout: timeout)
        end,
        timeout
      )

    case result do
      {:ok, %{"result" => result}} ->
        {:ok, result}

      {:ok, %{"error" => error}} ->
        {:error, :jsonrpc_error, error}

      # Worker returns 3-tuple errors - pass through
      {:error, type, details} ->
        {:error, type, details}

      # Handle 2-tuple errors
      {:error, reason} ->
        {:error, reason}

      other ->
        Logger.warning("Unexpected response format: #{inspect(other)}")
        {:error, :invalid_response, other}
    end
  catch
    :exit, {:timeout, _} ->
      {:error, :pool_timeout}

    kind, error ->
      Logger.error("MCP client error (#{kind}): #{inspect(error)}")
      {:error, :client_error, inspect(error)}
  end

  defp select_instance(opts) do
    case Keyword.get(opts, :instance_id) do
      nil ->
        # Use round-robin from discovery
        Discovery.next_instance()

      instance_id ->
        # Use specific instance
        Discovery.get_instance(instance_id)
    end
  end

  defp generate_request_id do
    System.system_time(:microsecond)
  end
end
