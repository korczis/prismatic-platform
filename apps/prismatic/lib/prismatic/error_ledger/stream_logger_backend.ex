# TACH:EXEMPT - Logger backend tested via integration
# DOCS:EXEMPT - Logger :gen_event callbacks
# OTEL:NO_TELEMETRY_OK - This IS the telemetry/logging system
# KNOW:INTERNAL - Internal Logger backend, no external knowledge coverage needed
defmodule Prismatic.ErrorLedger.StreamLoggerBackend do
  @moduledoc """
  All-level log streaming backend for real-time LiveView consumption.

  Broadcasts log entries to PubSub "log_stream" topic at all configured levels.
  Unlike `Prismatic.ErrorLedger.LoggerBackend` (warning+ only), this captures
  info and debug levels too, enabling full observability in the admin UI.

  ## Features

  - Non-blocking broadcast (<1ms per log entry)
  - Circular ETS buffer of last N entries for late-joining subscribers
  - Configurable level filter and buffer size
  - Extracts `:application` or `:domain` metadata to identify source app

  ## Configuration

      config :logger, Prismatic.ErrorLedger.StreamLoggerBackend,
        level: :info,
        max_buffer: 500

  ## PubSub Topic

  Broadcasts `{:new_log, entry}` on the `"log_stream"` topic of `Prismatic.PubSub`.
  Each entry is a map:

      %{
        id: "slb_abc123def456",
        level: :info,
        message: "some log message",
        module: "Elixir.MyApp.Worker",
        timestamp: ~U[2026-03-24 10:30:00Z],
        app: :prismatic,
        node: :"prismatic@localhost",
        pid: "#PID<0.123.0>"
      }
  """

  @behaviour :gen_event

  require Logger

  @ets_table :log_stream_buffer
  @default_max_buffer 500
  @default_level :info

  @type state :: %{
          level: Logger.level(),
          max_buffer: pos_integer(),
          counter: non_neg_integer(),
          enabled: boolean()
        }

  @doc """
  Returns the last N buffered log entries for late-joining subscribers.

  Reads from the ETS circular buffer, returning entries sorted by insertion
  order (oldest first).

  ## Parameters

    - `limit` - Maximum number of entries to return (default: 100)

  ## Returns

    - List of log entry maps, oldest first

  ## Examples

      iex> entries = Prismatic.ErrorLedger.StreamLoggerBackend.recent_entries(50)
      iex> is_list(entries)
      true
  """
  @spec recent_entries(pos_integer()) :: [map()]
  def recent_entries(limit \\ 100) do
    if :ets.whereis(@ets_table) != :undefined do
      max_buffer = get_max_buffer()

      @ets_table
      |> :ets.tab2list()
      |> Enum.sort_by(fn {idx, _entry} -> idx end)
      |> Enum.take(-min(limit, max_buffer))
      |> Enum.map(fn {_idx, entry} -> entry end)
    else
      []
    end
  rescue
    ArgumentError -> []
  end

  ## :gen_event Callbacks

  @impl :gen_event
  def init(__MODULE__) do
    init({__MODULE__, []})
  end

  @impl :gen_event
  def init({__MODULE__, opts}) when is_list(opts) do
    config = configure(opts)
    ensure_ets_table(config.max_buffer)

    state = %{
      level: config.level,
      max_buffer: config.max_buffer,
      counter: 0,
      enabled: config.enabled
    }

    {:ok, state}
  end

  @impl :gen_event
  def handle_call({:configure, opts}, state) do
    config = configure(opts)

    new_state = %{
      state
      | level: config.level,
        max_buffer: config.max_buffer,
        enabled: config.enabled
    }

    {:ok, :ok, new_state}
  end

  @impl :gen_event
  def handle_call(:state, state) do
    {:ok, state, state}
  end

  @impl :gen_event
  def handle_event({level, gl, {Logger, message, timestamp, metadata}}, state) do
    if state.enabled && should_log?(level, state.level) && node(gl) == node() do
      entry = build_entry(level, message, timestamp, metadata)
      state = store_in_buffer(entry, state)
      broadcast_entry(entry)
      {:ok, state}
    else
      {:ok, state}
    end
  end

  def handle_event(:flush, state) do
    {:ok, state}
  end

  def handle_event(_, state) do
    {:ok, state}
  end

  @impl :gen_event
  def handle_info(_msg, state) do
    {:ok, state}
  end

  @impl :gen_event
  def terminate(_reason, _state) do
    :ok
  end

  @impl :gen_event
  def code_change(_old_vsn, state, _extra) do
    {:ok, state}
  end

  ## Private Functions

  defp configure(opts) do
    env_config = Application.get_env(:logger, __MODULE__, [])
    merged = Keyword.merge(env_config, opts)

    %{
      level: Keyword.get(merged, :level, @default_level),
      max_buffer: Keyword.get(merged, :max_buffer, @default_max_buffer),
      enabled: Keyword.get(merged, :enabled, true)
    }
  end

  defp should_log?(level, config_level) do
    Logger.compare_levels(level, config_level) != :lt
  end

  defp build_entry(level, message, timestamp, metadata) do
    meta_map = Enum.into(metadata, %{})

    %{
      id: generate_id(),
      level: normalize_level(level),
      message: format_message(message),
      module: extract_module(meta_map),
      timestamp: timestamp_to_datetime(timestamp),
      app: extract_app(meta_map),
      node: node(),
      pid: format_pid(meta_map)
    }
  end

  defp normalize_level(:warn), do: :warning
  defp normalize_level(level) when level in [:debug, :info, :warning, :error], do: level
  defp normalize_level(_), do: :info

  defp format_message(message) when is_binary(message), do: message
  defp format_message(message) when is_list(message), do: IO.chardata_to_string(message)
  defp format_message(message), do: inspect(message)

  defp extract_module(meta) do
    case Map.get(meta, :module) do
      nil -> nil
      module when is_atom(module) -> inspect(module)
      module -> to_string(module)
    end
  end

  defp extract_app(meta) do
    # Try :application first (standard Logger metadata), then :domain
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

  defp format_pid(meta) do
    case Map.get(meta, :pid) do
      nil -> nil
      pid when is_pid(pid) -> inspect(pid)
      other -> to_string(other)
    end
  end

  defp timestamp_to_datetime({{year, month, day}, {hour, minute, second}}) do
    case NaiveDateTime.new(year, month, day, hour, minute, second) do
      {:ok, naive} -> DateTime.from_naive!(naive, "Etc/UTC")
      {:error, _} -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp timestamp_to_datetime({_date, _time, microseconds} = ts) do
    erl_datetime = :calendar.now_to_universal_time(ts)
    {{year, month, day}, {hour, minute, second}} = erl_datetime

    case NaiveDateTime.new(year, month, day, hour, minute, second, microseconds) do
      {:ok, naive} -> DateTime.from_naive!(naive, "Etc/UTC")
      {:error, _} -> DateTime.utc_now() |> DateTime.truncate(:second)
    end
  end

  defp timestamp_to_datetime(_) do
    DateTime.utc_now() |> DateTime.truncate(:second)
  end

  defp generate_id do
    "slb_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp ensure_ets_table(max_buffer) do
    if :ets.whereis(@ets_table) == :undefined do
      :ets.new(@ets_table, [
        :set,
        :public,
        :named_table,
        read_concurrency: true,
        write_concurrency: true
      ])

      # Store max_buffer config in a meta key
      :ets.insert(@ets_table, {:__meta_max_buffer__, max_buffer})
    end
  rescue
    ArgumentError -> :ok
  end

  defp get_max_buffer do
    case :ets.lookup(@ets_table, :__meta_max_buffer__) do
      [{:__meta_max_buffer__, max}] -> max
      _ -> @default_max_buffer
    end
  rescue
    ArgumentError -> @default_max_buffer
  end

  defp store_in_buffer(entry, state) do
    index = rem(state.counter, state.max_buffer)

    try do
      :ets.insert(@ets_table, {index, entry})
    rescue
      ArgumentError -> :ok
    end

    %{state | counter: state.counter + 1}
  end

  defp broadcast_entry(entry) do
    try do
      # Domain message over the shared PubSub — see ErrorLedger.LoggerBackend for why
      # this no longer reflects into PrismaticWeb.Endpoint.
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "log_stream", {:new_log, entry})
    rescue
      _e ->
        :io.format(:standard_error, ~c"[StreamLoggerBackend] PubSub broadcast failed\n", [])
    end

    :ok
  end
end
