defmodule PrismaticWeb.MCP.Helpers do
  @moduledoc """
  Common helper functions for MCP controllers.

  Provides utilities for:
  - ID generation (execution IDs, client IDs, message IDs)
  - Error formatting and classification
  - HTTP header extraction
  - Status code determination
  - Resource listing

  ## Usage

      defmodule PrismaticWeb.MCP.SomeController do
        use PrismaticWeb, :controller
        import PrismaticWeb.MCP.Helpers

        @spec some_action(term(), term()) :: term()
        def some_action(conn, _params) do
          execution_id = generate_execution_id()
          # ... use execution_id
        end
      end
  """

  import Plug.Conn

  alias Prismatic.MCP.Blackboard

  @doc """
  Generate unique execution ID for tool execution tracking.

  Format: "exec_" + 16 hex characters (8 random bytes)

  ## Examples

      iex> id = generate_execution_id()
      iex> String.starts_with?(id, "exec_")
      true

      iex> id = generate_execution_id()
      iex> String.length(id)
      21  # "exec_" (5) + 16 hex chars
  """
  @spec generate_execution_id() :: term()
  def generate_execution_id do
    "exec_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  @doc """
  Generate unique client ID for SSE connection tracking.

  Format: "client_" + 16 hex characters (8 random bytes)

  ## Examples

      iex> id = generate_client_id()
      iex> String.starts_with?(id, "client_")
      true
  """
  @spec generate_client_id() :: term()
  def generate_client_id do
    "client_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  @doc """
  Generate unique message ID for chat messages.

  Format: "msg_" + 24 hex characters (12 random bytes)

  ## Examples

      iex> id = generate_message_id()
      iex> String.starts_with?(id, "msg_")
      true

      iex> id = generate_message_id()
      iex> String.length(id)
      28  # "msg_" (4) + 24 hex chars
  """
  @spec generate_message_id() :: term()
  def generate_message_id do
    "msg_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
  end

  @doc """
  Generate unique instance ID for MCP instance registration.

  Format: "mcp_instance_" + 32 hex characters (16 random bytes)

  ## Examples

      iex> id = generate_instance_id()
      iex> String.starts_with?(id, "mcp_instance_")
      true
  """
  @spec generate_instance_id() :: term()
  def generate_instance_id do
    "mcp_instance_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
  end

  @doc """
  Extract Last-Event-ID header from SSE connection.

  Used for reconnection handling in Server-Sent Events streams.

  ## Examples

      iex> get_last_event_id(conn)
      "event_123"

      iex> get_last_event_id(conn_without_header)
      nil
  """
  @spec get_last_event_id(term()) :: {:ok, term()} | {:error, term()}
  def get_last_event_id(conn) do
    case get_req_header(conn, "last-event-id") do
      [id] -> id
      _ -> nil
    end
  end

  @doc """
  Determine HTTP status code from error reason.

  Maps error reasons to appropriate HTTP status codes.

  ## Examples

      iex> determine_error_status(:not_found)
      :not_found

      iex> determine_error_status(:invalid_params)
      :bad_request

      iex> determine_error_status(:unknown_error)
      :internal_server_error
  """
  @spec determine_error_status(term()) :: term()
  def determine_error_status(reason) do
    case reason do
      :not_found -> :not_found
      :agent_not_found -> :not_found
      :tool_not_found -> :not_found
      :invalid_params -> :bad_request
      :invalid_tool -> :bad_request
      :validation_error -> :bad_request
      :unauthorized -> :unauthorized
      :forbidden -> :forbidden
      :timeout -> :request_timeout
      :rate_limited -> :too_many_requests
      :concurrency_limit -> :too_many_requests
      _ -> :internal_server_error
    end
  end

  @doc """
  Classify error reason into error type string.

  Maps error reasons to human-readable error types.

  ## Examples

      iex> classify_error(:not_found)
      "not_found"

      iex> classify_error(:validation_error)
      "validation_error"

      iex> classify_error(:unknown)
      "internal_error"
  """
  @spec classify_error(term()) :: term()
  def classify_error(reason) do
    case reason do
      :not_found -> "not_found"
      :agent_not_found -> "agent_not_found"
      :tool_not_found -> "tool_not_found"
      :invalid_params -> "validation_error"
      :invalid_tool -> "invalid_tool"
      :validation_error -> "validation_error"
      :unauthorized -> "unauthorized"
      :forbidden -> "forbidden"
      :timeout -> "timeout"
      :rate_limited -> "rate_limit_exceeded"
      :concurrency_limit -> "concurrency_limit_exceeded"
      _ -> "internal_error"
    end
  end

  @doc """
  Format error message for user-friendly display.

  Converts error reasons into clear, actionable messages.

  ## Examples

      iex> format_error_message(:not_found)
      "Resource not found"

      iex> format_error_message("Custom error message")
      "Custom error message"

      iex> format_error_message(%{message: "Detailed error"})
      "An unexpected error occurred"
  """
  @spec format_error_message(term()) :: term()
  def format_error_message(reason) when is_binary(reason), do: reason

  @spec format_error_message(term()) :: term()
  def format_error_message(reason) when is_atom(reason) do
    case reason do
      :not_found -> "Resource not found"
      :agent_not_found -> "Agent not found"
      :tool_not_found -> "Tool not found"
      :invalid_params -> "Invalid parameters provided"
      :invalid_tool -> "Invalid tool specified"
      :validation_error -> "Validation failed"
      :unauthorized -> "Authentication required"
      :forbidden -> "Insufficient permissions"
      :timeout -> "Request timed out"
      :rate_limited -> "Rate limit exceeded"
      :concurrency_limit -> "Too many concurrent requests"
      _ -> "An unexpected error occurred"
    end
  end

  def format_error_message(_), do: "An unexpected error occurred"

  @doc """
  Get list of blackboard frames.

  Retrieves all available blackboard frames from the blackboard service.

  ## Examples

      iex> get_blackboard_frames()
      ["agents", "tasks", "coordination", "artifacts"]
  """
  @spec get_blackboard_frames() :: {:ok, term()} | {:error, term()}
  def get_blackboard_frames do
    Blackboard.list_frames()
  end

  @doc """
  Get list of available societies.

  Returns predefined list of society names.

  ## Examples

      iex> get_available_societies()
      ["osint", "legal", "analytics", "development"]
  """
  @spec get_available_societies() :: {:ok, term()} | {:error, term()}
  def get_available_societies do
    # Will be implemented with Society/Room management
    ["osint", "legal", "analytics", "development"]
  end

  @doc """
  Get list of available rooms.

  Returns predefined list of room names.

  ## Examples

      iex> get_available_rooms()
      ["agents", "coordination", "chat", "tasks"]
  """
  @spec get_available_rooms() :: {:ok, term()} | {:error, term()}
  def get_available_rooms do
    # Will be implemented with Society/Room management
    ["agents", "coordination", "chat", "tasks"]
  end

  @doc """
  Get list of available PubSub topics.

  Builds topic list from configuration and defaults.

  ## Examples

      iex> get_available_topics(%{default_society: "osint", default_room: "agents"})
      ["mcp:broadcast", "mcp:system", ...]
  """
  @spec get_available_topics(term()) :: {:ok, term()} | {:error, term()}
  def get_available_topics(mcp_config) do
    default_society = get_mcp_config_value(mcp_config, :default_society, "osint")
    default_room = get_mcp_config_value(mcp_config, :default_room, "agents")

    [
      "mcp:broadcast",
      "mcp:system",
      "mcp:blackboard",
      "mcp:agents",
      "mcp:exec",
      "mcp:coordination",
      "mcp:artifacts",
      "mcp:discovery",
      "mcp:chat",
      "mcp:society:#{default_society}",
      "mcp:room:#{default_room}"
    ]
  end

  @doc """
  Get system capabilities map.

  Returns map describing available system capabilities.

  ## Examples

      iex> get_system_capabilities()
      %{
        tools: [...],
        adapters: [...],
        agents: [...],
        osint_sources: [...]
      }
  """
  @spec get_system_capabilities() :: {:ok, term()} | {:error, term()}
  def get_system_capabilities do
    %{
      tools: [
        "blackboard.put",
        "blackboard.get",
        "blackboard.query",
        "pubsub.pub",
        "pubsub.sub",
        "pubsub.unsub",
        "agent.invoke",
        "chat.post"
      ],
      adapters: ["ets", "ecto", "meilisearch", "kuzudb"],
      agents: ["550+ specialized agents across 10 domains"],
      osint_sources: ["27,000+ EU data sources"]
    }
  end

  @doc """
  Save diagnostic result to filesystem.

  Writes diagnostic data as JSON to tmp/diag directory with timestamp.

  ## Examples

      iex> save_diag("compile", %{warnings: []})
      :ok
  """
  @spec save_diag(term(), term()) :: term()
  def save_diag(kind, result) do
    dir = Path.join(["tmp", "diag"])
    File.mkdir_p!(dir)
    ts = :os.system_time(:second)
    File.write!(Path.join(dir, "#{kind}-#{ts}.json"), Jason.encode!(result))
  end

  @doc """
  Format datetime to ISO8601 string.

  ## Examples

      iex> format_datetime(~U[2025-10-24 12:00:00Z])
      "2025-10-24T12:00:00Z"
  """
  @spec format_datetime(term()) :: term()
  def format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  def format_datetime(_), do: nil

  @doc """
  Build success response map.

  Creates consistent success response structure.

  ## Examples

      iex> success_response(%{result: "ok"})
      %{success: true, result: "ok", timestamp: "2025-10-24T12:00:00Z"}
  """
  @spec success_response(term()) :: term()
  def success_response(data) do
    %{
      success: true,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  @doc """
  Build error response map.

  Creates consistent error response structure.

  ## Examples

      iex> error_response("validation_error", "Invalid input")
      %{error: %{type: "validation_error", message: "Invalid input"}}
  """
  @spec error_response(term(), term(), term()) :: term()
  def error_response(type, message, details \\ nil) do
    error_map = %{
      type: type,
      message: message
    }

    error_map =
      if details do
        Map.put(error_map, :details, details)
      else
        error_map
      end

    %{error: error_map}
  end

  @doc """
  Check if request accepts Server-Sent Events.

  ## Examples

      iex> accepts_sse?(conn)
      true
  """
  def accepts_sse?(conn) do
    case get_req_header(conn, "accept") do
      [accept] -> String.contains?(accept, "text/event-stream")
      _ -> false
    end
  end

  @doc """
  Extract JSON body from connection.

  ## Examples

      iex> get_json_body(conn)
      {:ok, %{"key" => "value"}}
  """
  @spec get_json_body(term()) :: {:ok, term()} | {:error, term()}
  def get_json_body(conn) do
    case conn.body_params do
      %Plug.Conn.Unfetched{} -> {:error, :no_body}
      params when is_map(params) -> {:ok, params}
      _ -> {:error, :invalid_body}
    end
  end

  @doc """
  Get configuration value from MCP config (handles both keyword list and map).

  MCP config can be a keyword list (from config files) or a map (from runtime).
  This helper provides consistent access regardless of the config format.

  ## Examples

      iex> get_mcp_config_value([enabled: true], :enabled, false)
      true

      iex> get_mcp_config_value(%{enabled: true}, :enabled, false)
      true
  """
  @spec get_mcp_config_value(keyword() | map() | nil, atom(), term()) :: term()
  def get_mcp_config_value(config, key, default \\ nil)

  def get_mcp_config_value(config, key, default) when is_list(config) do
    Keyword.get(config, key, default)
  end

  def get_mcp_config_value(config, key, default) when is_map(config) do
    Map.get(config, key, default)
  end

  def get_mcp_config_value(nil, _key, default), do: default
end
