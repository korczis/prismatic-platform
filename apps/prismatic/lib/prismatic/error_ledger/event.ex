# TACH:PROPERTY_OK - Struct module, tested via integration with LoggerBackend
defmodule Prismatic.ErrorLedger.Event do
  @moduledoc """
  Structured error event for the Prismatic Unified Error Ledger.

  Provides a consistent schema for all error events across the platform,
  with session awareness, rich metadata extraction, and JSONL serialization.

  ## Event Structure

      %Prismatic.ErrorLedger.Event{
        id: "evt_abc123",
        ts: ~U[2025-11-26 10:30:00.123456Z],
        level: :error,
        node: :"prismatic@localhost",
        component: "Prismatic.LLM.Orchestrator",
        message: "Connection timeout to provider",
        metadata: %{provider: "openai", timeout_ms: 30_000},
        stacktrace: "...",
        session_id: "session_xyz789",
        job_id: "job_123",
        artifact_id: "artifact_456"
      }

  ## JSONL Serialization

  Events serialize to single-line JSON for efficient append-only storage:

      {"id":"evt_abc123","ts":"2025-11-26T10:30:00.123456Z","level":"error",...}

  ## Integration Points

  - **Blackboard**: Posted as `%{type: :error, payload: event_map}`
  - **KnowledgeSaver**: Recorded with session_id when present
  - **PubSub**: Broadcast to "errors" topic for LiveView updates
  """

  @enforce_keys [:id, :ts, :level, :node, :message]
  defstruct [
    :id,
    :ts,
    :level,
    :node,
    :component,
    :message,
    :metadata,
    :stacktrace,
    :session_id,
    :job_id,
    :artifact_id,
    :file,
    :line,
    :function,
    :pid,
    :app
  ]

  @type level :: :debug | :info | :warning | :warn | :error | :fatal
  @type metadata :: map()

  @type t :: %__MODULE__{
          id: String.t(),
          ts: DateTime.t(),
          level: level(),
          node: node(),
          component: String.t() | nil,
          message: String.t(),
          metadata: metadata() | nil,
          stacktrace: String.t() | nil,
          session_id: String.t() | nil,
          job_id: String.t() | nil,
          artifact_id: String.t() | nil,
          file: String.t() | nil,
          line: non_neg_integer() | nil,
          function: String.t() | nil,
          pid: String.t() | nil,
          app: atom() | nil
        }

  @doc """
  Creates a new error event from Logger event data.

  ## Parameters

    - `level` - Log level atom (:error, :warning, :info, :debug)
    - `message` - The log message string
    - `timestamp` - Erlang timestamp tuple `{date, time}`
    - `metadata` - Logger metadata keyword list

  ## Returns

    - `%Prismatic.ErrorLedger.Event{}` struct

  ## Examples

      iex> event = Event.new(:error, "Connection failed", {{2025,11,26},{10,30,0}}, [module: MyApp])
      iex> event.level
      :error
  """
  @spec new(level(), String.t(), tuple(), keyword()) :: t()
  def new(level, message, timestamp, metadata) do
    ts = timestamp_to_datetime(timestamp)
    meta_map = Enum.into(metadata, %{})

    %__MODULE__{
      id: generate_event_id(),
      ts: ts,
      level: normalize_level(level),
      node: node(),
      component: extract_component(meta_map),
      message: format_message(message),
      metadata: extract_metadata(meta_map),
      stacktrace: extract_stacktrace(meta_map),
      session_id: Map.get(meta_map, :session_id),
      job_id: Map.get(meta_map, :job_id),
      artifact_id: Map.get(meta_map, :artifact_id),
      file: Map.get(meta_map, :file),
      line: Map.get(meta_map, :line),
      function: format_function(meta_map),
      pid: format_pid(meta_map),
      app: extract_app(meta_map)
    }
  end

  @doc """
  Converts the event to a map suitable for JSON encoding.

  ## Returns

    - Map with all event fields, DateTime converted to ISO8601 string

  ## Examples

      iex> event = %Event{id: "evt_1", ts: ~U[2025-11-26 10:00:00Z], level: :error, node: :node@host, message: "test"}
      iex> map = Event.to_map(event)
      iex> map.ts
      "2025-11-26T10:00:00Z"
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = event) do
    %{
      id: event.id,
      ts: DateTime.to_iso8601(event.ts),
      level: Atom.to_string(event.level),
      node: Atom.to_string(event.node),
      component: event.component,
      message: event.message,
      metadata: event.metadata,
      stacktrace: event.stacktrace,
      session_id: event.session_id,
      job_id: event.job_id,
      artifact_id: event.artifact_id,
      file: event.file,
      line: event.line,
      function: event.function,
      pid: event.pid,
      app: if(event.app, do: Atom.to_string(event.app))
    }
    |> Enum.reject(fn {_k, v} -> is_nil(v) end)
    |> Enum.into(%{})
  end

  @doc """
  Serializes the event to a JSONL line (single-line JSON with newline).

  ## Returns

    - `{:ok, json_line}` on success
    - `{:error, reason}` on encoding failure

  ## Examples

      iex> {:ok, json} = Event.to_jsonl(event)
      iex> String.ends_with?(json, "\\n")
      true
  """
  @spec to_jsonl(t()) :: {:ok, String.t()} | {:error, term()}
  def to_jsonl(%__MODULE__{} = event) do
    case Jason.encode(to_map(event)) do
      {:ok, json} -> {:ok, json <> "\n"}
      {:error, reason} -> {:error, {:json_encode_failed, reason}}
    end
  end

  @doc """
  Parses a JSONL line back into an Event struct.

  ## Parameters

    - `json_line` - Single JSON line string

  ## Returns

    - `{:ok, %Event{}}` on success
    - `{:error, reason}` on parse failure

  ## Examples

      iex> {:ok, event} = Event.from_jsonl(~s({"id":"evt_1","ts":"2025-11-26T10:00:00Z","level":"error","node":"node@host","message":"test"}))
      iex> event.id
      "evt_1"
  """
  @spec from_jsonl(String.t()) :: {:ok, t()} | {:error, term()}
  def from_jsonl(json_line) do
    line = String.trim(json_line)

    with {:ok, map} <- Jason.decode(line),
         {:ok, event} <- from_map(map) do
      {:ok, event}
    else
      {:error, reason} -> {:error, {:json_decode_failed, reason}}
    end
  end

  @doc """
  Creates an Event from a decoded JSON map.

  ## Parameters

    - `map` - Decoded JSON map with string keys

  ## Returns

    - `{:ok, %Event{}}` on success
    - `{:error, reason}` on validation failure
  """
  @spec from_map(map()) :: {:ok, t()} | {:error, term()}
  def from_map(map) when is_map(map) do
    with {:ok, ts} <- parse_timestamp(Map.get(map, "ts")),
         {:ok, level} <- parse_level(Map.get(map, "level")),
         {:ok, node_atom} <- parse_node(Map.get(map, "node")) do
      event = %__MODULE__{
        id: Map.get(map, "id"),
        ts: ts,
        level: level,
        node: node_atom,
        component: Map.get(map, "component"),
        message: Map.get(map, "message"),
        metadata: Map.get(map, "metadata"),
        stacktrace: Map.get(map, "stacktrace"),
        session_id: Map.get(map, "session_id"),
        job_id: Map.get(map, "job_id"),
        artifact_id: Map.get(map, "artifact_id"),
        file: Map.get(map, "file"),
        line: Map.get(map, "line"),
        function: Map.get(map, "function"),
        pid: Map.get(map, "pid"),
        app: parse_app(Map.get(map, "app"))
      }

      {:ok, event}
    end
  end

  # Private Functions

  defp generate_event_id do
    "evt_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp timestamp_to_datetime({{year, month, day}, {hour, minute, second}}) do
    {:ok, datetime} =
      NaiveDateTime.new(year, month, day, hour, minute, second)

    DateTime.from_naive!(datetime, "Etc/UTC")
  end

  defp timestamp_to_datetime({_date, _time, microseconds} = ts) do
    erl_datetime = :calendar.now_to_universal_time(ts)
    {{year, month, day}, {hour, minute, second}} = erl_datetime

    {:ok, datetime} =
      NaiveDateTime.new(year, month, day, hour, minute, second, microseconds)

    DateTime.from_naive!(datetime, "Etc/UTC")
  end

  defp normalize_level(:warn), do: :warning
  defp normalize_level(level) when level in [:debug, :info, :warning, :error, :fatal], do: level
  defp normalize_level(_), do: :error

  defp extract_component(meta) do
    case Map.get(meta, :module) do
      nil -> nil
      module when is_atom(module) -> inspect(module)
      module -> to_string(module)
    end
  end

  defp format_message(message) when is_binary(message), do: message
  defp format_message(message) when is_list(message), do: IO.chardata_to_string(message)
  defp format_message(message), do: inspect(message)

  defp extract_app(meta) do
    case Map.get(meta, :application) do
      nil ->
        case Map.get(meta, :domain) do
          nil -> nil
          [app | _rest] when is_atom(app) -> app
          domain when is_atom(domain) -> domain
          _ -> nil
        end

      app when is_atom(app) ->
        app

      _ ->
        nil
    end
  end

  defp parse_app(nil), do: nil

  defp parse_app(app) when is_binary(app) do
    try do
      String.to_existing_atom(app)
    rescue
      ArgumentError -> nil
    end
  end

  defp parse_app(app) when is_atom(app), do: app
  defp parse_app(_), do: nil

  defp extract_metadata(meta) do
    # Remove fields that are extracted to top-level event fields
    excluded_keys = [
      :module,
      :function,
      :file,
      :line,
      :pid,
      :session_id,
      :job_id,
      :artifact_id,
      :stacktrace,
      :crash_reason,
      :error_logger,
      :gl,
      :time,
      :domain,
      :application,
      :mfa,
      :initial_call,
      :registered_name,
      :ancestors,
      :callers
    ]

    meta
    |> Map.drop(excluded_keys)
    |> case do
      empty when empty == %{} -> nil
      filtered -> filtered
    end
  end

  defp extract_stacktrace(meta) do
    case Map.get(meta, :stacktrace) || Map.get(meta, :crash_reason) do
      nil -> nil
      {_reason, stacktrace} when is_list(stacktrace) -> Exception.format_stacktrace(stacktrace)
      stacktrace when is_list(stacktrace) -> Exception.format_stacktrace(stacktrace)
      other -> inspect(other)
    end
  end

  defp format_function(meta) do
    case {Map.get(meta, :function), Map.get(meta, :mfa)} do
      {nil, nil} ->
        nil

      {func, _} when is_binary(func) ->
        func

      {func, _} when is_atom(func) ->
        Atom.to_string(func)

      {nil, {_m, f, a}} ->
        "#{f}/#{a}"

      _ ->
        nil
    end
  end

  defp format_pid(meta) do
    case Map.get(meta, :pid) do
      nil -> nil
      pid when is_pid(pid) -> inspect(pid)
      other -> to_string(other)
    end
  end

  defp parse_timestamp(nil), do: {:error, :missing_timestamp}

  defp parse_timestamp(ts) when is_binary(ts) do
    case DateTime.from_iso8601(ts) do
      {:ok, datetime, _offset} -> {:ok, datetime}
      {:error, reason} -> {:error, {:invalid_timestamp, reason}}
    end
  end

  defp parse_level(nil), do: {:error, :missing_level}

  defp parse_level(level) when is_binary(level) do
    case level do
      "debug" -> {:ok, :debug}
      "info" -> {:ok, :info}
      "warning" -> {:ok, :warning}
      "warn" -> {:ok, :warning}
      "error" -> {:ok, :error}
      "fatal" -> {:ok, :fatal}
      _ -> {:error, {:invalid_level, level}}
    end
  end

  defp parse_node(nil), do: {:error, :missing_node}

  defp parse_node(node) when is_binary(node) do
    # Memory Safety: Try existing atom first (Erlang node names should exist)
    # Fall back to creating atom only for valid node name format
    try do
      {:ok, String.to_existing_atom(node)}
    rescue
      ArgumentError ->
        # Validate node name format before creating atom
        if valid_node_name?(node) do
          # Memory Safety: Use String.to_existing_atom to prevent unbounded atom creation
          # Only create atoms for known Erlang node names (current node or cluster nodes)
          case get_known_node_atom(node) do
            {:ok, atom} -> {:ok, atom}
            {:error, :unknown_node} -> {:error, {:unknown_node, node}}
          end
        else
          {:error, {:invalid_node, node}}
        end
    end
  end

  # Memory Safety: Get atom for known node names only
  # This prevents unbounded atom creation from arbitrary node strings
  defp get_known_node_atom(node_string) when is_binary(node_string) do
    # Check if this is the current node
    if node_string == Atom.to_string(node()) do
      {:ok, node()}
    else
      # Check if this is a connected cluster node
      connected_nodes = [node() | Node.list()]

      case Enum.find(connected_nodes, fn n ->
             Atom.to_string(n) == node_string
           end) do
        nil -> {:error, :unknown_node}
        atom -> {:ok, atom}
      end
    end
  end

  # Memory Safety: Validate Erlang node name format
  # Valid format: name@host where name is alphanumeric with underscores
  defp valid_node_name?(node) when is_binary(node) do
    # Node names: alphanumeric, underscores, hyphens, dots, @ symbol
    # Max length to prevent memory abuse
    String.length(node) <= 256 and
      Regex.match?(~r/^[a-zA-Z0-9_\-\.@]+$/, node)
  end
end
