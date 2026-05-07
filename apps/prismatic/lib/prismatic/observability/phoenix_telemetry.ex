defmodule Prismatic.Observability.PhoenixTelemetry do
  @moduledoc """
  Telemetry handler covering the full Phoenix HTTP + LiveView lifecycle.

  Attaches to:

    * `[:phoenix, :endpoint, :start | :stop | :exception]`
    * `[:phoenix, :live_view, :mount, :start | :stop | :exception]`
    * `[:phoenix, :live_view, :handle_event, :start | :stop | :exception]`

  At `:endpoint, :start` we set `Logger.metadata` (`request_id`,
  `route`, `method`) on the request process so that subsequent logs
  inherit it. At `:endpoint, :stop` we emit the canonical request log
  line (`info` 2xx/3xx, `warning` 4xx, `error` ≥ 5xx).

  At `:live_view, :mount, :start` we set `view`, `transport`, and try
  to inherit `request_id` from the LV process metadata (set by
  `PrismaticWeb.Hooks.ObservabilityHook`).

  ## Configuration

      config :prismatic, Prismatic.Observability.PhoenixTelemetry,
        enabled: true,
        endpoint_log_level: :info,
        endpoint_error_status_threshold: 500,
        lv_mount_log_level: :info,
        lv_event_log_level: :debug,
        slow_event_ms: 200

  ## Failure isolation

  Every callback wrapped in `try/rescue + try/catch`; internal
  failures bump a `:persistent_term` counter (`failure_count/0`).
  """

  require Logger

  @handler_id :prismatic_observability_phoenix

  @events [
    [:phoenix, :endpoint, :start],
    [:phoenix, :endpoint, :stop],
    [:phoenix, :endpoint, :exception],
    [:phoenix, :live_view, :mount, :start],
    [:phoenix, :live_view, :mount, :stop],
    [:phoenix, :live_view, :mount, :exception],
    [:phoenix, :live_view, :handle_event, :start],
    [:phoenix, :live_view, :handle_event, :stop],
    [:phoenix, :live_view, :handle_event, :exception]
  ]

  @default_endpoint_log_level :info
  @default_endpoint_error_threshold 500
  @default_lv_mount_log_level :info
  @default_lv_event_log_level :debug
  @default_slow_event_ms 200

  @spec attach() :: :ok
  def attach, do: attach(Application.get_env(:prismatic, __MODULE__, []))

  @spec attach(keyword()) :: :ok
  def attach(opts) when is_list(opts) do
    if Keyword.get(opts, :enabled, true) do
      config = %{
        endpoint_log_level: Keyword.get(opts, :endpoint_log_level, @default_endpoint_log_level),
        endpoint_error_status_threshold:
          Keyword.get(opts, :endpoint_error_status_threshold, @default_endpoint_error_threshold),
        lv_mount_log_level: Keyword.get(opts, :lv_mount_log_level, @default_lv_mount_log_level),
        lv_event_log_level: Keyword.get(opts, :lv_event_log_level, @default_lv_event_log_level),
        slow_event_ms: Keyword.get(opts, :slow_event_ms, @default_slow_event_ms)
      }

      case :telemetry.attach_many(@handler_id, @events, &__MODULE__.handle_event/4, config) do
        :ok ->
          :ok

        {:error, :already_exists} ->
          :ok

        {:error, reason} ->
          :logger.warning("[observability.phoenix_telemetry] attach failed: ~p", [reason])
          :ok
      end
    else
      :ok
    end
  end

  @spec detach() :: :ok
  def detach do
    case :telemetry.detach(@handler_id) do
      :ok -> :ok
      {:error, _} -> :ok
    end
  end

  @spec configure(keyword()) :: :ok
  def configure(opts) do
    detach()
    attach(opts)
  end

  @spec failure_count() :: non_neg_integer()
  def failure_count, do: :persistent_term.get({__MODULE__, :failures}, 0)

  @doc false
  def handle_event(event, measurements, metadata, config) do
    handle_safely(event, measurements, metadata, config)
  rescue
    e ->
      bump_failure()
      :logger.debug("[observability.phoenix_telemetry] handler crash: ~p", [Exception.message(e)])
      :ok
  catch
    kind, reason ->
      bump_failure()
      :logger.debug("[observability.phoenix_telemetry] handler #{kind}: ~p", [reason])
      :ok
  end

  # ---- endpoint events

  defp handle_safely([:phoenix, :endpoint, :start], _m, %{conn: conn}, _config) do
    request_id = conn_request_id(conn) || Logger.metadata()[:request_id]

    Logger.metadata(
      request_id: request_id,
      method: conn.method,
      route: conn.request_path,
      transport: :http
    )

    :ok
  end

  defp handle_safely([:phoenix, :endpoint, :stop], measurements, %{conn: conn}, config) do
    duration_ms =
      measurements |> Map.get(:duration, 0) |> System.convert_time_unit(:native, :millisecond)

    status = conn.status || 0

    level = endpoint_log_level(status, config)

    Logger.metadata(status: status, duration_ms: duration_ms)

    Logger.log(
      level,
      fn ->
        [
          conn.method,
          ?\s,
          conn.request_path,
          " → ",
          to_string(status),
          " in ",
          to_string(duration_ms),
          "ms"
        ]
      end,
      subsystem: :http,
      method: conn.method,
      route: conn.request_path,
      status: status,
      duration_ms: duration_ms,
      request_id: Logger.metadata()[:request_id]
    )
  end

  defp handle_safely([:phoenix, :endpoint, :exception], measurements, metadata, _config) do
    duration_ms =
      measurements |> Map.get(:duration, 0) |> System.convert_time_unit(:native, :millisecond)

    conn = Map.get(metadata, :conn) || %{method: nil, request_path: nil}

    Logger.error(
      fn -> ["[phoenix.endpoint.exception] ", inspect(Map.get(metadata, :reason))] end,
      subsystem: :http,
      kind: Map.get(metadata, :kind, :error),
      reason: inspect(Map.get(metadata, :reason), limit: 5),
      method: Map.get(conn, :method),
      route: Map.get(conn, :request_path),
      duration_ms: duration_ms,
      request_id: Logger.metadata()[:request_id]
    )
  end

  # ---- LiveView mount events

  defp handle_safely([:phoenix, :live_view, :mount, :start], _measurements, metadata, _config) do
    socket = Map.get(metadata, :socket)

    Logger.metadata(
      view: socket && socket.view && format_module(socket.view),
      transport: :live_view,
      live_view: socket && socket.view && format_module(socket.view)
    )

    :ok
  end

  defp handle_safely([:phoenix, :live_view, :mount, :stop], measurements, metadata, config) do
    duration_ms =
      measurements |> Map.get(:duration, 0) |> System.convert_time_unit(:native, :millisecond)

    socket = Map.get(metadata, :socket)
    view = socket && socket.view && format_module(socket.view)

    Logger.metadata(duration_ms: duration_ms)

    Logger.log(
      config.lv_mount_log_level,
      fn -> ["[live_view.mount] ", view || "?", " mounted in ", to_string(duration_ms), "ms"] end,
      subsystem: :live_view,
      view: view,
      duration_ms: duration_ms,
      request_id: Logger.metadata()[:request_id]
    )
  end

  defp handle_safely([:phoenix, :live_view, :mount, :exception], _measurements, metadata, _config) do
    socket = Map.get(metadata, :socket)
    view = socket && socket.view && format_module(socket.view)

    Logger.error(
      fn ->
        ["[live_view.mount.exception] ", view || "?", ": ", inspect(Map.get(metadata, :reason))]
      end,
      subsystem: :live_view,
      kind: Map.get(metadata, :kind, :error),
      reason: inspect(Map.get(metadata, :reason), limit: 5),
      view: view,
      request_id: Logger.metadata()[:request_id]
    )
  end

  # ---- LiveView handle_event events

  defp handle_safely(
         [:phoenix, :live_view, :handle_event, :start],
         _measurements,
         metadata,
         _config
       ) do
    Logger.metadata(event: Map.get(metadata, :event))
    :ok
  end

  defp handle_safely([:phoenix, :live_view, :handle_event, :stop], measurements, metadata, config) do
    duration_ms =
      measurements |> Map.get(:duration, 0) |> System.convert_time_unit(:native, :millisecond)

    socket = Map.get(metadata, :socket)
    view = socket && socket.view && format_module(socket.view)
    event = Map.get(metadata, :event)

    level =
      if duration_ms >= config.slow_event_ms, do: :warning, else: config.lv_event_log_level

    Logger.log(
      level,
      fn ->
        [
          "[live_view.event] ",
          view || "?",
          "/",
          to_string(event),
          " ",
          to_string(duration_ms),
          "ms"
        ]
      end,
      subsystem: :live_view,
      event: to_string(event),
      view: view,
      duration_ms: duration_ms,
      request_id: Logger.metadata()[:request_id]
    )
  end

  defp handle_safely(
         [:phoenix, :live_view, :handle_event, :exception],
         _measurements,
         metadata,
         _config
       ) do
    socket = Map.get(metadata, :socket)
    view = socket && socket.view && format_module(socket.view)
    event = Map.get(metadata, :event)

    Logger.error(
      fn ->
        [
          "[live_view.event.exception] ",
          view || "?",
          "/",
          to_string(event),
          ": ",
          inspect(Map.get(metadata, :reason))
        ]
      end,
      subsystem: :live_view,
      kind: Map.get(metadata, :kind, :error),
      reason: inspect(Map.get(metadata, :reason), limit: 5),
      view: view,
      event: to_string(event),
      request_id: Logger.metadata()[:request_id]
    )
  end

  defp handle_safely(_event, _measurements, _metadata, _config), do: :ok

  # ---- helpers

  defp conn_request_id(%{resp_headers: headers}) when is_list(headers) do
    case List.keyfind(headers, "x-request-id", 0) do
      {_, id} -> id
      _ -> nil
    end
  end

  defp conn_request_id(_), do: nil

  defp endpoint_log_level(status, _config) when status >= 500, do: :error
  defp endpoint_log_level(status, _config) when status >= 400, do: :warning
  defp endpoint_log_level(_, config), do: config.endpoint_log_level

  defp format_module(mod) when is_atom(mod),
    do: mod |> Atom.to_string() |> String.replace_prefix("Elixir.", "")

  defp format_module(v) when is_binary(v), do: v
  defp format_module(_), do: nil

  defp bump_failure do
    counter = :persistent_term.get({__MODULE__, :failures}, 0)
    :persistent_term.put({__MODULE__, :failures}, counter + 1)
    :ok
  rescue
    _ -> :ok
  end
end
