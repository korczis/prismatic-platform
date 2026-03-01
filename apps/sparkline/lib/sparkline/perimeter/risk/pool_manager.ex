defmodule Sparkline.Perimeter.Risk.PoolManager do
  @moduledoc """
  Manager process for the worker pool.

  Handles pool lifecycle, dynamic resizing, and health monitoring.
  """

  use GenServer
  require Logger

  defstruct [
    :pool_size,
    :min_size,
    :max_size,
    :auto_scale,
    :metrics
  ]

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(opts) do
    state = %__MODULE__{
      pool_size: Keyword.get(opts, :pool_size, System.schedulers_online() * 2),
      min_size: Keyword.get(opts, :min_size, 2),
      max_size: Keyword.get(opts, :max_size, 50),
      auto_scale: Keyword.get(opts, :auto_scale, true),
      metrics: %{
        scale_ups: 0,
        scale_downs: 0,
        last_scale_time: nil
      }
    }

    # Schedule periodic health checks
    if state.auto_scale do
      Process.send_after(self(), :check_scaling, :timer.seconds(30))
    end

    {:ok, state}
  end

  @impl true
  def handle_info(:check_scaling, state) do
    # Auto-scaling logic based on load
    current_load = get_average_load()

    new_state =
      cond do
        current_load > 0.8 and state.pool_size < state.max_size ->
          scale_up(state)

        current_load < 0.2 and state.pool_size > state.min_size ->
          scale_down(state)

        true ->
          state
      end

    # Schedule next check
    Process.send_after(self(), :check_scaling, :timer.seconds(30))

    {:noreply, new_state}
  end

  defp get_average_load do
    # Get load from worker pool metrics
    case Sparkline.Perimeter.Risk.WorkerPool.get_pool_metrics() do
      %{active_workers: active, pool_size: total} when total > 0 ->
        active / total

      _ ->
        0.5
    end
  end

  defp scale_up(state) do
    new_size = min(state.pool_size + 2, state.max_size)

    if new_size != state.pool_size do
      Logger.info("Scaling up worker pool from #{state.pool_size} to #{new_size}")
      Sparkline.Perimeter.Risk.WorkerPool.adjust_pool_size(new_size)

      %{
        state
        | pool_size: new_size,
          metrics: %{
            state.metrics
            | scale_ups: state.metrics.scale_ups + 1,
              last_scale_time: DateTime.utc_now()
          }
      }
    else
      state
    end
  end

  defp scale_down(state) do
    new_size = max(state.pool_size - 1, state.min_size)

    if new_size != state.pool_size do
      Logger.debug("Scaling down worker pool from #{state.pool_size} to #{new_size}")
      Sparkline.Perimeter.Risk.WorkerPool.adjust_pool_size(new_size)

      %{
        state
        | pool_size: new_size,
          metrics: %{
            state.metrics
            | scale_downs: state.metrics.scale_downs + 1,
              last_scale_time: DateTime.utc_now()
          }
      }
    else
      state
    end
  end
end
