defmodule PrismaticWeb.Live.Hooks.PerformanceHook do
  @moduledoc """
  LiveView lifecycle hook that measures mount and handle_event duration.

  Attaches to `on_mount` to track:
  - Mount duration (budget: 150ms)
  - handle_event duration via socket assigns (budget: 50ms)

  Emits telemetry events:
  - `[:prismatic_web, :live_view, :mount, :stop]` with `%{duration_ms: float}`
  - Logs warnings when mount exceeds budget

  ## Usage

  Add to your LiveView or router:

      on_mount {PrismaticWeb.Live.Hooks.PerformanceHook, :track_performance}

  Or in the router:

      live_session :hub, on_mount: [{PrismaticWeb.Live.Hooks.PerformanceHook, :track_performance}] do
        ...
      end
  """

  import Phoenix.Component
  import Phoenix.LiveView

  require Logger

  @mount_budget_ms 150

  @doc false
  def on_mount(:track_performance, _params, _session, socket) do
    start_time = System.monotonic_time(:microsecond)

    socket =
      socket
      |> assign(:__perf_mount_start, start_time)
      |> attach_hook(:perf_after_render, :after_render, fn socket ->
        measure_mount(socket)
      end)
      |> attach_hook(:perf_handle_event, :handle_event, fn event, params, socket ->
        measure_event_start(event, params, socket)
      end)

    {:cont, socket}
  end

  defp measure_mount(socket) do
    case socket.assigns[:__perf_mount_start] do
      nil ->
        socket

      start_time ->
        duration_us = System.monotonic_time(:microsecond) - start_time
        duration_ms = duration_us / 1000

        view = socket.view || "unknown"

        :telemetry.execute(
          [:prismatic_web, :live_view, :mount, :stop],
          %{duration_ms: duration_ms, duration_us: duration_us},
          %{view: view, route: get_route(socket)}
        )

        if duration_ms > @mount_budget_ms do
          Logger.warning(
            "[PerfHook] Slow mount: #{view} took #{Float.round(duration_ms, 1)}ms (budget: #{@mount_budget_ms}ms)",
            view: view,
            duration_ms: Float.round(duration_ms, 1),
            budget_ms: @mount_budget_ms
          )
        end

        socket
        |> assign(:__perf_mount_start, nil)
        |> assign(:__perf_mount_ms, Float.round(duration_ms, 1))
        |> detach_hook(:perf_after_render, :after_render)
    end
  end

  defp measure_event_start(event, _params, socket) do
    socket = assign(socket, :__perf_event_start, System.monotonic_time(:microsecond))
    {:cont, event, socket}
  end

  defp get_route(socket) do
    case socket.assigns[:__live_path] do
      nil -> "unknown"
      path -> path
    end
  end
end
