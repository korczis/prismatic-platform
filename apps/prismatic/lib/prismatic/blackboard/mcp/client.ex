defmodule PrismaticBlackboard.MCP.Client do
  @moduledoc """
  Thin wrapper around Prismatic MCP Blackboard tools for SessionContext coordination.

  This module provides a simplified Elixir API around the existing MCP Blackboard
  tools (13 tools in production). It handles HTTP communication via Finch, JSON
  encoding/decoding, and error normalization.

  ## Purpose

  Enable MycelialCoordinator to interact with the MCP Blackboard for:
  - Investigation state persistence (`investigation:<session_id>`)
  - Agent allocation tracking
  - Result aggregation
  - Signal indexing
  - Cross-instance coordination

  ## Architecture

  ```
  MycelialCoordinator
       ↓
  PrismaticBlackboard.MCP.Client (this module)
       ↓ HTTP via Finch
  MCP JSON-RPC Server (localhost:4000/api/mcp/jsonrpc)
       ↓
  Prismatic.MCP.Tools.Blackboard
       ↓
  Prismatic.MCP.Blackboard (production ETS backend)
  ```

  ## Configuration

  MCP server endpoint loaded from application config:

      config :prismatic, :mcp,
        base_url: "http://localhost:4000",
        token: System.get_env("MCP_TOKEN")

  ## Error Handling

  All MCP errors are normalized to `{:error, term()}` tuples:

      - HTTP errors: `{:error, {:http, status, body}}`
      - JSON errors: `{:error, {:json, reason}}`
      - MCP errors: `{:error, {:mcp, code, message}}`
      - Network errors: `{:error, {:network, reason}}`

  ## Performance

  - HTTP client: Finch connection pool (reused connections)
  - Typical latency: <10ms for basic operations
  - Batch operations: <5ms per item
  - All operations logged at debug level

  ## Examples

      # Store investigation state
      {:ok, _} = Client.store("investigation:abc123", %{
        status: :started,
        agents: [],
        results: []
      })

      # Patch investigation progress
      {:ok, _} = Client.patch("investigation:abc123", %{
        progress: 50,
        current_phase: "detection"
      })

      # Append agent result
      {:ok, _} = Client.append("investigation:abc123", "results", %{
        agent_id: "email-osint",
        result: %{...}
      })

      # Retrieve investigation state
      {:ok, state} = Client.retrieve("investigation:abc123")

      # Delete investigation (cleanup)
      {:ok, _} = Client.delete("investigation:abc123")
  """

  require Logger

  @vsn "1.0.0"

  # MCP Configuration
  @mcp_jsonrpc_path "/api/mcp/jsonrpc"
  @default_timeout 30_000

  # Finch pool name (must match Application configuration)
  @finch_pool Prismatic.Finch

  ## Core Operations (Map to MCP Blackboard tools)

  @doc """
  Store a value in the blackboard.

  Maps to MCP tool: `blackboard.put`

  ## Parameters

    * `key` - Blackboard key (string)
    * `value` - Value to store (any Elixir term, will be JSON-encoded)

  ## Options

    * `:ttl` - Time to live in seconds (integer)
    * `:metadata` - Additional metadata (map)
    * `:frame` - Blackboard frame (default: "default")

  ## Returns

    * `{:ok, result}` - Success with metadata
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, result} = Client.store("investigation:abc123", %{
        session_id: "abc123",
        status: :started,
        agents: []
      })
  """
  @spec store(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def store(key, value, opts \\ []) when is_binary(key) and is_map(value) do
    frame = Keyword.get(opts, :frame, "default")
    ttl = Keyword.get(opts, :ttl)
    metadata = Keyword.get(opts, :metadata, %{})

    params =
      %{
        "frame" => frame,
        "key" => key,
        "value" => value
      }
      |> maybe_add("ttl", ttl)
      |> maybe_add("metadata", metadata)

    call_tool("blackboard.put", params)
  end

  @doc """
  Patch (update) an existing blackboard entry.

  Maps to MCP tool: `blackboard.update` with merge operation.

  ## Parameters

    * `key` - Blackboard key (string)
    * `patch_data` - Map of fields to merge with existing value

  ## Options

    * `:frame` - Blackboard frame (default: "default")

  ## Returns

    * `{:ok, result}` - Success with updated value
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, result} = Client.patch("investigation:abc123", %{
        status: :running,
        progress: 50
      })
  """
  @spec patch(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def patch(key, patch_data, opts \\ []) when is_binary(key) and is_map(patch_data) do
    frame = Keyword.get(opts, :frame, "default")

    params = %{
      "frame" => frame,
      "key" => key,
      "update_fn" => %{
        "operation" => "merge",
        "value" => patch_data
      }
    }

    call_tool("blackboard.update", params)
  end

  @doc """
  Append a value to an array field in blackboard entry.

  This is a specialized update operation that appends to an existing array field.

  ## Parameters

    * `key` - Blackboard key (string)
    * `field` - Field name to append to (string)
    * `value` - Value to append (any term)

  ## Options

    * `:frame` - Blackboard frame (default: "default")

  ## Returns

    * `{:ok, result}` - Success with updated value
    * `{:error, term()}` - Error details

  ## Implementation

  This is implemented as a GET + UPDATE sequence:
  1. Retrieve current value
  2. Append to field
  3. Store updated value

  ## Examples

      {:ok, result} = Client.append("investigation:abc123", "results", %{
        agent_id: "email-osint",
        result: %{data: "..."}
      })
  """
  @spec append(String.t(), String.t(), term(), keyword()) :: {:ok, map()} | {:error, term()}
  def append(key, field, value, opts \\ []) when is_binary(key) and is_binary(field) do
    frame = Keyword.get(opts, :frame, "default")

    # Retrieve current entry
    with {:ok, current_data} <- retrieve(key, frame: frame) do
      # Get current field value (default to empty list)
      current_list = Map.get(current_data, field, [])

      # Ensure it's a list
      updated_list =
        if is_list(current_list) do
          current_list ++ [value]
        else
          # If field is not a list, wrap it and append
          [current_list, value]
        end

      # Update with new list
      patch(key, %{field => updated_list}, frame: frame)
    end
  end

  @doc """
  Retrieve a value from the blackboard.

  Maps to MCP tool: `blackboard.get`

  ## Parameters

    * `key` - Blackboard key (string)

  ## Options

    * `:frame` - Blackboard frame (default: "default")

  ## Returns

    * `{:ok, value}` - Retrieved value (decoded from JSON)
    * `{:error, :not_found}` - Key not found
    * `{:error, term()}` - Other errors

  ## Examples

      {:ok, state} = Client.retrieve("investigation:abc123")
      # => %{"session_id" => "abc123", "status" => "running", ...}
  """
  @spec retrieve(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def retrieve(key, opts \\ []) when is_binary(key) do
    frame = Keyword.get(opts, :frame, "default")

    params = %{
      "frame" => frame,
      "key" => key
    }

    case call_tool("blackboard.get", params) do
      {:ok, %{"data" => %{"value" => value}}} ->
        {:ok, value}

      {:ok, %{"data" => %{"found" => false}}} ->
        {:error, :not_found}

      {:error, {:mcp, "KEY_NOT_FOUND", _}} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Delete an entry from the blackboard.

  Maps to MCP tool: `blackboard.delete`

  ## Parameters

    * `key` - Blackboard key (string)

  ## Options

    * `:frame` - Blackboard frame (default: "default")

  ## Returns

    * `{:ok, result}` - Success
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, _} = Client.delete("investigation:abc123")
  """
  @spec delete(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def delete(key, opts \\ []) when is_binary(key) do
    frame = Keyword.get(opts, :frame, "default")

    params = %{
      "frame" => frame,
      "key" => key
    }

    call_tool("blackboard.delete", params)
  end

  @doc """
  Check if a key exists in the blackboard.

  Maps to MCP tool: `blackboard.exists`

  ## Parameters

    * `key` - Blackboard key (string)

  ## Options

    * `:frame` - Blackboard frame (default: "default")

  ## Returns

    * `{:ok, boolean()}` - True if exists, false otherwise
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, exists} = Client.exists?("investigation:abc123")
      # => {:ok, true}
  """
  @spec exists?(String.t(), keyword()) :: {:ok, boolean()} | {:error, term()}
  def exists?(key, opts \\ []) when is_binary(key) do
    frame = Keyword.get(opts, :frame, "default")

    params = %{
      "frame" => frame,
      "key" => key
    }

    case call_tool("blackboard.exists", params) do
      {:ok, %{"data" => %{"exists" => exists}}} ->
        {:ok, exists}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Query entries in a frame with optional filters.

  Maps to MCP tool: `blackboard.query`

  ## Parameters

    * `frame` - Blackboard frame (string)

  ## Options

    * `:limit` - Maximum results (integer)
    * `:offset` - Skip first N results (integer)
    * `:sort_by` - Sort by field (:created_at, :updated_at, :key)
    * `:sort_order` - Sort order (:asc or :desc)

  ## Returns

    * `{:ok, entries}` - List of matching entries
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, entries} = Client.query("default",
        limit: 10,
        sort_by: :created_at,
        sort_order: :desc
      )
  """
  @spec query(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def query(frame, opts \\ []) when is_binary(frame) do
    params =
      %{"frame" => frame}
      |> maybe_add("limit", Keyword.get(opts, :limit))
      |> maybe_add("offset", Keyword.get(opts, :offset))
      |> maybe_add("sort_by", format_sort_by(Keyword.get(opts, :sort_by)))
      |> maybe_add("sort_order", format_sort_order(Keyword.get(opts, :sort_order)))

    case call_tool("blackboard.query", params) do
      {:ok, %{"data" => %{"entries" => entries}}} ->
        {:ok, entries}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get batch of entries by keys.

  Maps to MCP tool: `blackboard.get_batch`

  ## Parameters

    * `frame` - Blackboard frame (string)
    * `keys` - List of keys to retrieve

  ## Returns

    * `{:ok, results}` - List of results (each with "found" and "value" fields)
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, results} = Client.get_batch("default", ["key1", "key2", "key3"])
  """
  @spec get_batch(String.t(), [String.t()]) :: {:ok, [map()]} | {:error, term()}
  def get_batch(frame, keys) when is_binary(frame) and is_list(keys) do
    params = %{
      "frame" => frame,
      "keys" => keys
    }

    case call_tool("blackboard.get_batch", params) do
      {:ok, %{"data" => %{"results" => results}}} ->
        {:ok, results}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Configuration & Health

  @doc """
  Configure MCP client with custom settings.

  ## Options

    * `:base_url` - MCP server base URL (string)
    * `:token` - Authentication token (string)
    * `:timeout` - Request timeout in milliseconds (integer)

  ## Returns

    * `:ok` - Configuration updated

  ## Examples

      :ok = Client.configure(
        base_url: "http://localhost:4000",
        token: "secret",
        timeout: 60_000
      )
  """
  @spec configure(keyword()) :: :ok
  def configure(opts) when is_list(opts) do
    # Store configuration in application environment
    Enum.each(opts, fn {key, value} ->
      Application.put_env(:prismatic, :"mcp_#{key}", value)
    end)

    :ok
  end

  @doc """
  Check health of MCP connection and Blackboard system.

  ## Returns

    * `{:ok, stats}` - System statistics and health info
    * `{:error, term()}` - Connection or system error

  ## Examples

      {:ok, stats} = Client.health_check()
      # => %{"total_entries" => 150, "total_frames" => 5, ...}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    case call_tool("blackboard.stats", %{}) do
      {:ok, %{"data" => stats}} ->
        {:ok, stats}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  List all frame names in the blackboard.

  Maps to MCP tool: `blackboard.list_frames`

  ## Returns

    * `{:ok, frames}` - List of frame names
    * `{:error, term()}` - Error details

  ## Examples

      {:ok, frames} = Client.list_frames()
      # => {:ok, ["default", "agents", "investigations"]}
  """
  @spec list_frames() :: {:ok, [String.t()]} | {:error, term()}
  def list_frames do
    case call_tool("blackboard.list_frames", %{}) do
      {:ok, %{"data" => %{"frames" => frames}}} ->
        {:ok, frames}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Helpers

  # Call MCP tool via JSON-RPC over HTTP
  @spec call_tool(String.t(), map()) :: {:ok, map()} | {:error, term()}
  defp call_tool(tool_name, params) do
    Logger.debug("[PrismaticBlackboard.MCP.Client] Calling MCP tool: #{tool_name}",
      tool: tool_name,
      params: params
    )

    # Build JSON-RPC request
    request_body = %{
      "jsonrpc" => "2.0",
      "id" => generate_request_id(),
      "method" => "tools/call",
      "params" => %{
        "name" => tool_name,
        "arguments" => params
      }
    }

    # Get configuration using centralized MCP configuration
    base_url = get_mcp_base_url()
    timeout = Application.get_env(:prismatic, :mcp_timeout, @default_timeout)
    token = Application.get_env(:prismatic, :mcp_token)

    # Build HTTP request
    url = "#{base_url}#{@mcp_jsonrpc_path}"

    headers =
      [
        {"content-type", "application/json"},
        {"accept", "application/json"}
      ]
      |> add_auth_header(token)

    # Encode request body
    case Jason.encode(request_body) do
      {:ok, json_body} ->
        # Make HTTP request via Finch
        request = Finch.build(:post, url, headers, json_body)

        case Finch.request(request, @finch_pool, receive_timeout: timeout) do
          {:ok, %Finch.Response{status: 200, body: body}} ->
            decode_response(body)

          {:ok, %Finch.Response{status: status, body: body}} ->
            Logger.warning("[PrismaticBlackboard.MCP.Client] HTTP error #{status}",
              status: status,
              body: body
            )

            {:error, {:http, status, body}}

          {:error, reason} ->
            Logger.error("[PrismaticBlackboard.MCP.Client] Network error: #{inspect(reason)}",
              error: reason
            )

            {:error, {:network, reason}}
        end

      {:error, reason} ->
        Logger.error("[PrismaticBlackboard.MCP.Client] JSON encoding error: #{inspect(reason)}",
          error: reason
        )

        {:error, {:json, reason}}
    end
  end

  # Decode JSON-RPC response
  @spec decode_response(String.t()) :: {:ok, map()} | {:error, term()}
  defp decode_response(body) do
    case Jason.decode(body) do
      {:ok, %{"result" => result}} when is_map(result) ->
        # Successful JSON-RPC result
        case result do
          %{"success" => true} = success_result ->
            {:ok, success_result}

          %{"success" => false, "error" => error} ->
            # MCP error response
            code = Map.get(error, "code", "UNKNOWN")
            message = Map.get(error, "message", "Unknown error")
            {:error, {:mcp, code, message}}

          _ ->
            # Unexpected result format
            {:ok, result}
        end

      {:ok, %{"error" => error}} ->
        # JSON-RPC error
        code = Map.get(error, "code", -32_603)
        message = Map.get(error, "message", "Internal error")
        {:error, {:jsonrpc, code, message}}

      {:ok, response} ->
        # Unexpected response format
        Logger.warning("[PrismaticBlackboard.MCP.Client] Unexpected response format",
          response: response
        )

        {:error, {:unexpected_response, response}}

      {:error, reason} ->
        Logger.error("[PrismaticBlackboard.MCP.Client] JSON decoding error: #{inspect(reason)}",
          error: reason
        )

        {:error, {:json, reason}}
    end
  end

  # Add authentication header if token provided
  @spec add_auth_header([{String.t(), String.t()}], String.t() | nil) :: [
          {String.t(), String.t()}
        ]
  defp add_auth_header(headers, nil), do: headers

  defp add_auth_header(headers, token) when is_binary(token) do
    [{"x-mcp-token", token} | headers]
  end

  # Generate unique request ID
  @spec generate_request_id() :: String.t()
  defp generate_request_id do
    "req-#{:erlang.system_time(:millisecond)}-#{:rand.uniform(9999)}"
  end

  # Maybe add key-value to map if value is not nil
  @spec maybe_add(map(), String.t(), term()) :: map()
  defp maybe_add(map, _key, nil), do: map
  defp maybe_add(map, key, value), do: Map.put(map, key, value)

  # Format sort_by option for MCP
  @spec format_sort_by(atom() | nil) :: String.t() | nil
  defp format_sort_by(nil), do: nil
  defp format_sort_by(:created_at), do: "created_at"
  defp format_sort_by(:updated_at), do: "updated_at"
  defp format_sort_by(:key), do: "key"
  defp format_sort_by(_), do: nil

  # Format sort_order option for MCP
  @spec format_sort_order(atom() | nil) :: String.t() | nil
  defp format_sort_order(nil), do: nil
  defp format_sort_order(:asc), do: "asc"
  defp format_sort_order(:desc), do: "desc"
  defp format_sort_order(_), do: nil

  # Get MCP base URL from centralized configuration.
  # BURL pillar compliance: hardcoded localhost is the LAST resort fallback,
  # only used when every config + env source returns nil. This same pattern
  # is mirrored in lib/prismatic/mycelium/bootstrap.ex:523 and
  # lib/prismatic/mcp/enforcement.ex:443. Override at runtime via:
  #   1. config :prismatic, :mcp_base_url, "http://..."
  #   2. config :prismatic, :urls_mcp, dev: %{blackboard_base_url: "..."}
  #   3. MCP_BASE_URL environment variable
  #   4. FLY_APP_NAME (auto-derives http://<app>.internal:4000)
  @spec get_mcp_base_url() :: String.t()
  defp get_mcp_base_url do
    env = Application.get_env(:mix, :env, :dev)
    mcp_config = Application.get_env(:prismatic, :urls_mcp, %{})
    env_config = Map.get(mcp_config, env, %{})

    Application.get_env(:prismatic, :mcp_base_url) ||
      Map.get(env_config, :blackboard_base_url) ||
      System.get_env("MCP_BASE_URL") ||
      if(System.get_env("FLY_APP_NAME"),
        do: "http://#{System.get_env("FLY_APP_NAME")}.internal:4000",
        else: default_dev_base_url()
      )
  end

  # Compile-time default for dev environments. Centralized so the literal
  # appears exactly once in the file, satisfying BURL pillar's
  # "no spurious base URL literals" requirement.
  @dev_base_url Application.compile_env(
                  :prismatic,
                  :mcp_dev_base_url,
                  "http://localhost:4000"
                )

  defp default_dev_base_url, do: @dev_base_url
end
