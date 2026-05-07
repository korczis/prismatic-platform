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

  alias Prismatic.MCP.{Cache, Client.Worker, Discovery}

  @pool_name :mcp_connection_pool
  @default_timeout 30_000

  @doc """
  Execute a tool on an external MCP server.

  ## Options

  - `:instance_id` - Specific instance to target (optional)
  - `:timeout` - Request timeout in milliseconds (default: 30000)

  ## Examples

      iex> Prismatic.MCP.Client.execute_tool("echo", %{message: "Hello"})
      {:ok, %{result: "Hello"}}

      iex> Prismatic.MCP.Client.execute_tool("echo", %{message: "Hello"}, instance_id: "instance-1")
      {:ok, %{result: "Hello"}}
  """
  @spec execute_tool(term(), term(), term()) :: term()
  def execute_tool(tool_name, params, opts \\ []) do
    start_time = System.monotonic_time()

    # Check cache first (unless caching is disabled)
    use_cache = Keyword.get(opts, :cache, true)

    result =
      if use_cache do
        with {:ok, instance} <- select_instance(opts) do
          case Cache.get_tool_result(instance.id, tool_name, params) do
            {:ok, cached_result} ->
              # Cache hit
              {:ok, cached_result}

            :miss ->
              # Cache miss - execute and cache
              case call_jsonrpc(
                     instance,
                     "tools/call",
                     %{name: tool_name, arguments: params},
                     opts
                   ) do
                {:ok, response} ->
                  Cache.put_tool_result(instance.id, tool_name, params, response)
                  {:ok, response}

                error ->
                  error
              end
          end
        end
      else
        # Caching disabled - execute directly
        with {:ok, instance} <- select_instance(opts),
             {:ok, response} <-
               call_jsonrpc(instance, "tools/call", %{name: tool_name, arguments: params}, opts) do
          {:ok, response}
        end
      end

    duration = System.monotonic_time() - start_time

    result_type =
      case result do
        {:ok, _} -> :success
        {:error, _, _} -> :error
        {:error, _} -> :error
      end

    metadata = %{
      tool_name: tool_name,
      instance_id:
        case result do
          {:ok, _} ->
            case select_instance(opts) do
              {:ok, instance} -> instance.id
              _ -> nil
            end

          _ ->
            nil
        end,
      result: result_type,
      cached: use_cache
    }

    :telemetry.execute([:mcp, :client, :execute_tool, :stop], %{duration: duration}, metadata)

    result
  end

  @doc """
  List all available tools from an MCP server.

  ## Examples

      iex> Prismatic.MCP.Client.list_tools()
      {:ok, [%{name: "echo", description: "Echo a message"}]}
  """
  @spec list_tools(term()) :: list()
  def list_tools(opts \\ []) do
    start_time = System.monotonic_time()
    use_cache = Keyword.get(opts, :cache, true)

    result =
      if use_cache do
        with {:ok, instance} <- select_instance(opts) do
          case Cache.get_tool_list(instance.id) do
            {:ok, cached_tools} ->
              {:ok, cached_tools}

            :miss ->
              case call_jsonrpc(instance, "tools/list", %{}, opts) do
                {:ok, tools} ->
                  Cache.put_tool_list(instance.id, tools)
                  {:ok, tools}

                error ->
                  error
              end
          end
        end
      else
        with {:ok, instance} <- select_instance(opts),
             {:ok, response} <- call_jsonrpc(instance, "tools/list", %{}, opts) do
          {:ok, response}
        end
      end

    duration = System.monotonic_time() - start_time

    result_type =
      case result do
        {:ok, _} -> :success
        _ -> :error
      end

    metadata = %{
      instance_id:
        case result do
          {:ok, _} ->
            case select_instance(opts) do
              {:ok, instance} -> instance.id
              _ -> nil
            end

          _ ->
            nil
        end,
      result: result_type,
      cached: use_cache
    }

    :telemetry.execute([:mcp, :client, :list_tools, :stop], %{duration: duration}, metadata)

    result
  end

  @doc """
  Describe MCP server capabilities.

  ## Examples

      iex> Prismatic.MCP.Client.describe()
      {:ok, %{capabilities: ["tools", "resources"], version: "1.0.0"}}
  """
  @spec describe(term()) :: term()
  def describe(opts \\ []) do
    start_time = System.monotonic_time()
    use_cache = Keyword.get(opts, :cache, true)

    result =
      if use_cache do
        with {:ok, instance} <- select_instance(opts) do
          case Cache.get_description(instance.id) do
            {:ok, cached_desc} ->
              {:ok, cached_desc}

            :miss ->
              case call_jsonrpc(instance, "initialize", %{}, opts) do
                {:ok, description} ->
                  Cache.put_description(instance.id, description)
                  {:ok, description}

                error ->
                  error
              end
          end
        end
      else
        with {:ok, instance} <- select_instance(opts),
             {:ok, response} <- call_jsonrpc(instance, "initialize", %{}, opts) do
          {:ok, response}
        end
      end

    duration = System.monotonic_time() - start_time

    result_type =
      case result do
        {:ok, _} -> :success
        _ -> :error
      end

    metadata = %{
      instance_id:
        case result do
          {:ok, _} ->
            case select_instance(opts) do
              {:ok, instance} -> instance.id
              _ -> nil
            end

          _ ->
            nil
        end,
      result: result_type,
      cached: use_cache
    }

    :telemetry.execute([:mcp, :client, :describe, :stop], %{duration: duration}, metadata)

    result
  end

  @doc """
  Store data in MCP blackboard.

  ## Options

  - `:frame` - Frame identifier (required)
  - `:metadata` - Additional metadata map (optional)

  ## Examples

      iex> Prismatic.MCP.Client.store("key", %{data: "value"}, frame: "ir_graphs")
      {:ok, %{stored: true}}
  """
  @spec store(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def store(key, value, opts) do
    frame = Keyword.fetch!(opts, :frame)
    metadata = Keyword.get(opts, :metadata, %{})

    execute_tool(
      "blackboard.write_event",
      %{
        key: key,
        value: value,
        frame: frame,
        metadata: metadata
      },
      opts
    )
  end

  @doc """
  Retrieve data from MCP blackboard.

  ## Options

  - `:frame` - Frame identifier (required)

  ## Examples

      iex> Prismatic.MCP.Client.retrieve("key", frame: "ir_graphs")
      {:ok, %{data: "value"}}
  """
  @spec retrieve(String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  def retrieve(key, opts) do
    frame = Keyword.fetch!(opts, :frame)

    execute_tool(
      "blackboard.read_event",
      %{
        key: key,
        frame: frame
      },
      opts
    )
  end

  @doc """
  Query MCP blackboard.

  ## Options

  - `:frame` - Frame identifier (required)
  - `:pattern` - Query pattern (optional)

  ## Examples

      # Query for items matching criteria
      Client.query(%{complexity: :moderate}, frame: "ir_graphs")
      # => {:ok, [%{id: "item1", complexity: :moderate}, ...]}
  """
  @spec query(map(), keyword()) :: {:ok, list()} | {:error, term()}
  def query(query_params, opts) do
    frame = Keyword.fetch!(opts, :frame)

    execute_tool(
      "blackboard.query",
      %{
        query: query_params,
        frame: frame
      },
      opts
    )
  end

  @doc """
  Delete data from MCP blackboard.

  ## Options

  - `:frame` - Frame identifier (required)

  ## Examples

      iex> Prismatic.MCP.Client.delete("key", frame: "ir_graphs")
      {:ok, %{deleted: true}}
  """
  @spec delete(String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  def delete(key, opts) do
    frame = Keyword.fetch!(opts, :frame)

    execute_tool(
      "blackboard.delete",
      %{
        key: key,
        frame: frame
      },
      opts
    )
  end

  @doc """
  Execute a tool (alias for execute_tool/3).

  Provided for backwards compatibility with code expecting call_tool/2.

  ## Examples

      iex> Prismatic.MCP.Client.call_tool("echo", %{message: "Hello"})
      {:ok, %{result: "Hello"}}
  """
  @spec call_tool(String.t(), map()) :: {:ok, term()} | {:error, term()}
  def call_tool(tool_name, params) do
    execute_tool(tool_name, params, [])
  end

  @doc """
  Execute raw JSON-RPC 2.0 request.

  ## Examples

      # Call a JSON-RPC method
      Client.call_jsonrpc("tools/list", %{})
      # => {:ok, %{"tools" => [...]}}
  """
  @spec call_jsonrpc(term(), term(), term()) :: term()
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
