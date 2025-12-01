defmodule PrismaticWeb.MCP.Validation do
  @moduledoc """
  Parameter validation and safe parsing for MCP controllers.

  Provides memory-safe atom parsing, parameter validation, and option building
  to prevent atom exhaustion attacks and ensure type safety.

  ## Memory Safety

  This module follows strict memory safety practices:
  - **NO dynamic atom creation** via `String.to_atom/1`
  - **Explicit whitelists** for all valid values
  - **Safe parsing** via `String.to_existing_atom/1`
  - **Fallback to defaults** on invalid input

  ## Usage

      defmodule PrismaticWeb.MCP.SomeController do
        use PrismaticWeb, :controller
        import PrismaticWeb.MCP.Validation

        @spec some_action(term(), term()) :: term()
        def some_action(conn, params) do
          with {:ok, priority} <- validate_priority(params["priority"]),
               {:ok, opts} <- build_query_opts(params) do
            json(conn, %{opts: opts})
          else
            {:error, reason} -> {:error, reason}
          end
        end
      end
  """

  # Valid priority levels (memory safety - pre-registered atoms)
  @valid_priorities ~w(low normal high critical)a

  # Valid order_by fields (memory safety - pre-registered atoms)
  @valid_order_by ~w(created_at updated_at priority namespace timestamp)a

  # Valid scope values for state endpoint
  @valid_scopes ~w(all system agents storage blackboard)a

  # Valid detail levels for state endpoint
  @valid_details ~w(minimal normal detailed)a

  # Valid message types for chat
  @valid_message_types ~w(system agent user error info warning success)a

  @doc """
  Parse priority string to atom safely.

  Only allows whitelisted priority values to prevent atom exhaustion.
  Falls back to :normal for invalid values.

  ## Examples

      iex> parse_priority("high")
      {:ok, :high}

      iex> parse_priority("invalid")
      {:ok, :normal}  # Fallback to default

      iex> parse_priority(nil)
      {:ok, :normal}
  """
  def parse_priority(nil), do: {:ok, :normal}

  @spec parse_priority(term()) :: term()
  def parse_priority(priority) when is_binary(priority) do
    case priority do
      "low" -> {:ok, :low}
      "normal" -> {:ok, :normal}
      "high" -> {:ok, :high}
      "critical" -> {:ok, :critical}
      # Fallback to default for safety
      _ -> {:ok, :normal}
    end
  end

  def parse_priority(_), do: {:ok, :normal}

  @doc """
  Parse order_by field string to atom safely.

  Only allows whitelisted field names to prevent atom exhaustion.
  Falls back to :created_at for invalid values.

  ## Examples

      iex> parse_order_by("updated_at")
      {:ok, :updated_at}

      iex> parse_order_by("invalid_field")
      {:ok, :created_at}  # Fallback to default
  """
  def parse_order_by(nil), do: {:ok, :created_at}

  @spec parse_order_by(term()) :: term()
  def parse_order_by(field) when is_binary(field) do
    case field do
      "created_at" -> {:ok, :created_at}
      "updated_at" -> {:ok, :updated_at}
      "priority" -> {:ok, :priority}
      "namespace" -> {:ok, :namespace}
      "timestamp" -> {:ok, :timestamp}
      # Fallback to default for safety
      _ -> {:ok, :created_at}
    end
  end

  def parse_order_by(_), do: {:ok, :created_at}

  @doc """
  Parse scope string to atom safely.

  Only allows whitelisted scope values.

  ## Examples

      iex> parse_scope("system")
      {:ok, :system}

      iex> parse_scope("invalid")
      {:error, :invalid_scope}
  """
  def parse_scope(nil), do: {:ok, :all}

  @spec parse_scope(term()) :: term()
  def parse_scope(scope) when is_binary(scope) do
    case scope do
      "all" -> {:ok, :all}
      "system" -> {:ok, :system}
      "agents" -> {:ok, :agents}
      "storage" -> {:ok, :storage}
      "blackboard" -> {:ok, :blackboard}
      _ -> {:error, :invalid_scope}
    end
  end

  def parse_scope(_), do: {:error, :invalid_scope}

  @doc """
  Parse detail level string to atom safely.

  Only allows whitelisted detail values.

  ## Examples

      iex> parse_detail("detailed")
      {:ok, :detailed}

      iex> parse_detail(nil)
      {:ok, :normal}
  """
  def parse_detail(nil), do: {:ok, :normal}

  @spec parse_detail(term()) :: term()
  def parse_detail(detail) when is_binary(detail) do
    case detail do
      "minimal" -> {:ok, :minimal}
      "normal" -> {:ok, :normal}
      "detailed" -> {:ok, :detailed}
      _ -> {:ok, :normal}
    end
  end

  def parse_detail(_), do: {:ok, :normal}

  @doc """
  Parse message type string to atom safely.

  Only allows whitelisted message types.

  ## Examples

      iex> parse_message_type("error")
      {:ok, :error}

      iex> parse_message_type(nil)
      {:ok, :system}
  """
  def parse_message_type(nil), do: {:ok, :system}

  @spec parse_message_type(term()) :: term()
  def parse_message_type(type) when is_binary(type) do
    case type do
      "system" -> {:ok, :system}
      "agent" -> {:ok, :agent}
      "user" -> {:ok, :user}
      "error" -> {:ok, :error}
      "info" -> {:ok, :info}
      "warning" -> {:ok, :warning}
      "success" -> {:ok, :success}
      _ -> {:ok, :system}
    end
  end

  def parse_message_type(_), do: {:ok, :system}

  @doc """
  Validate priority string.

  Returns error tuple for invalid values instead of falling back.

  ## Examples

      iex> validate_priority("high")
      {:ok, :high}

      iex> validate_priority("invalid")
      {:error, :invalid_priority}
  """
  def validate_priority(nil), do: {:ok, :normal}

  @spec validate_priority(term()) :: :ok | {:error, term()}
  def validate_priority(priority) when is_binary(priority) do
    if priority in ["low", "normal", "high", "critical"] do
      {:ok, String.to_existing_atom(priority)}
    else
      {:error, :invalid_priority}
    end
  end

  def validate_priority(_), do: {:error, :invalid_priority}

  @doc """
  Validate topic string.

  Ensures topic starts with "mcp:" prefix.

  ## Examples

      iex> validate_topic("mcp:broadcast")
      {:ok, "mcp:broadcast"}

      iex> validate_topic("invalid")
      {:error, "Topic must start with 'mcp:'"}
  """
  @spec validate_topic(term()) :: :ok | {:error, term()}
  def validate_topic(topic) when is_binary(topic) do
    if String.starts_with?(topic, "mcp:") do
      {:ok, topic}
    else
      {:error, "Topic must start with 'mcp:'"}
    end
  end

  def validate_topic(_), do: {:error, "Topic must be a string"}

  @doc """
  Validate instance ID format.

  Ensures instance_id starts with "mcp_instance_" prefix.

  ## Examples

      iex> validate_instance_id("mcp_instance_abc123")
      {:ok, "mcp_instance_abc123"}

      iex> validate_instance_id("invalid")
      {:error, "Invalid instance_id format"}
  """
  @spec validate_instance_id(term()) :: :ok | {:error, term()}
  def validate_instance_id(instance_id) when is_binary(instance_id) do
    if String.starts_with?(instance_id, "mcp_instance_") do
      {:ok, instance_id}
    else
      {:error, "Invalid instance_id format"}
    end
  end

  def validate_instance_id(_), do: {:error, "instance_id must be a string"}

  @doc """
  Validate handshake parameters.

  Ensures required fields are present and non-empty.

  ## Examples

      iex> validate_handshake_params(%{"name" => "test", "host" => "localhost"})
      {:ok, %{name: "test", host: "localhost", capabilities: []}}

      iex> validate_handshake_params(%{"name" => ""})
      {:error, :missing_name}
  """
  @spec validate_handshake_params(term()) :: :ok | {:error, term()}
  def validate_handshake_params(params) do
    cond do
      not is_binary(params["name"]) or String.trim(params["name"]) == "" ->
        {:error, :missing_name}

      not is_binary(params["host"]) or String.trim(params["host"]) == "" ->
        {:error, :missing_host}

      true ->
        {:ok,
         %{
           name: String.trim(params["name"]),
           host: String.trim(params["host"]),
           capabilities: params["capabilities"] || []
         }}
    end
  end

  @doc """
  Build blackboard options from params map.

  Safely parses and validates all blackboard-related options.

  ## Examples

      iex> build_blackboard_opts(%{"priority" => "high", "ttl" => 300})
      [priority: :high, ttl: 300]
  """
  @spec build_blackboard_opts(term()) :: term()
  def build_blackboard_opts(params) do
    []
    |> maybe_add_opt(:priority, params["priority"], &parse_priority_value/1)
    |> maybe_add_opt(:ttl, params["ttl"])
    |> maybe_add_opt(:tags, params["tags"])
    |> maybe_add_opt(:metadata, params["metadata"])
  end

  @doc """
  Build query options from params map.

  Safely parses and validates all query-related options.

  ## Examples

      iex> build_query_opts(%{"priority" => "high", "limit" => 50})
      [priority: :high, limit: 50]
  """
  @spec build_query_opts(term()) :: term()
  def build_query_opts(params) do
    []
    |> maybe_add_opt(:priority, params["priority"], &parse_priority_value/1)
    |> maybe_add_opt(:tags, params["tags"])
    |> maybe_add_opt(:since, params["since"])
    |> maybe_add_opt(:limit, params["limit"])
    |> maybe_add_opt(:order_by, params["order_by"], &parse_order_by_value/1)
  end

  @doc """
  Build agent invocation options from params map.

  Safely parses and validates all agent-related options.

  ## Examples

      iex> build_agent_invoke_opts(%{"priority" => "high", "timeout" => 5000})
      [priority: :high, timeout: 5000]
  """
  @spec build_agent_invoke_opts(term()) :: term()
  def build_agent_invoke_opts(params) do
    []
    |> maybe_add_opt(:priority, params["priority"], &parse_priority_value/1)
    |> maybe_add_opt(:timeout, params["timeout"])
    |> maybe_add_opt(:async, params["async"])
    |> maybe_add_opt(:metadata, params["metadata"])
  end

  @doc """
  Build PubSub event from params map.

  Constructs event map with timestamp and source.

  ## Examples

      iex> build_pubsub_event(%{"event_type" => "test", "data" => %{}})
      {:ok, %{event_type: "test", data: %{}, timestamp: ~U[...], source: "unknown"}}
  """
  @spec build_pubsub_event(term()) :: term()
  def build_pubsub_event(params) do
    {:ok,
     %{
       event_type: params["event_type"],
       data: params["data"],
       correlation_id: params["correlation_id"],
       reply_to: params["reply_to"],
       timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
       source: params["instance_id"] || "unknown"
     }}
  end

  # Private helper functions

  defp parse_priority_value(priority) do
    case parse_priority(priority) do
      {:ok, value} -> value
      _ -> :normal
    end
  end

  defp parse_order_by_value(field) do
    case parse_order_by(field) do
      {:ok, value} -> value
      _ -> :created_at
    end
  end

  # Helper functions for building opts - grouped by arity

  # 3-arity version
  defp maybe_add_opt(opts, _key, nil), do: opts

  defp maybe_add_opt(opts, key, value) do
    Keyword.put(opts, key, value)
  end

  # 4-arity version with transform
  defp maybe_add_opt(opts, _key, nil, _transform), do: opts

  defp maybe_add_opt(opts, key, value, transform) when is_function(transform, 1) do
    Keyword.put(opts, key, transform.(value))
  end

  @doc """
  Get list of valid priorities.

  ## Examples

      iex> valid_priorities()
      [:low, :normal, :high, :critical]
  """
  def valid_priorities, do: @valid_priorities

  @doc """
  Get list of valid order_by fields.

  ## Examples

      iex> valid_order_by()
      [:created_at, :updated_at, :priority, :namespace, :timestamp]
  """
  def valid_order_by, do: @valid_order_by

  @doc """
  Get list of valid scopes.

  ## Examples

      iex> valid_scopes()
      [:all, :system, :agents, :storage, :blackboard]
  """
  def valid_scopes, do: @valid_scopes

  @doc """
  Get list of valid detail levels.

  ## Examples

      iex> valid_details()
      [:minimal, :normal, :detailed]
  """
  def valid_details, do: @valid_details

  @doc """
  Get list of valid message types.

  ## Examples

      iex> valid_message_types()
      [:system, :agent, :user, :error, :info, :warning, :success]
  """
  def valid_message_types, do: @valid_message_types
end
