defmodule PrismaticTelemetry.Measurement.PeriodicReporter do
  @moduledoc """
  GenServer for periodic metric reporting.

  Executes measurement functions at regular intervals and emits telemetry events.
  """

  use GenServer
  require Logger

  @type state :: %{
          event_name: [atom()],
          interval_ms: pos_integer(),
          measurement_fun: (-> term()),
          timer_ref: reference() | nil
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @spec start_link({[atom()], pos_integer(), (-> term())}) :: {:ok, pid()}
  def start_link({event_name, interval_ms, measurement_fun}) do
    GenServer.start_link(__MODULE__, {event_name, interval_ms, measurement_fun})
  end

  @spec stop(pid()) :: :ok
  def stop(pid) do
    GenServer.stop(pid)
  end

  @spec change_interval(pid(), pos_integer()) :: :ok
  def change_interval(pid, new_interval_ms) do
    GenServer.cast(pid, {:change_interval, new_interval_ms})
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init({[atom()], pos_integer(), (-> term())}) :: {:ok, state()}
  def init({event_name, interval_ms, measurement_fun}) do
    state = %{
      event_name: event_name,
      interval_ms: interval_ms,
      measurement_fun: measurement_fun,
      timer_ref: nil
    }

    # Schedule first measurement
    {:ok, schedule_next_measurement(state)}
  end

  @impl true
  def handle_info(:measure, state) do
    # Execute measurement
    perform_measurement(state)

    # Schedule next measurement
    {:noreply, schedule_next_measurement(state)}
  end

  @impl true
  def handle_cast({:change_interval, new_interval_ms}, state) do
    # Cancel current timer
    state = cancel_timer(state)

    # Update interval and reschedule
    new_state = %{state | interval_ms: new_interval_ms}
    {:noreply, schedule_next_measurement(new_state)}
  end

  @impl true
  def terminate(_reason, state) do
    cancel_timer(state)
    :ok
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec perform_measurement(state()) :: :ok
  defp perform_measurement(%{event_name: event_name, measurement_fun: fun}) do
    try do
      measurement = fun.()

      measurements = case measurement do
        value when is_number(value) -> %{value: value}
        measurements when is_map(measurements) -> measurements
        _ -> %{value: 1}
      end

      :telemetry.execute(
        [:prismatic | event_name],
        measurements,
        %{source: :periodic_reporter, timestamp: System.system_time()}
      )
    rescue
      exception ->
        Logger.warning("Periodic measurement failed",
          event: event_name,
          error: Exception.message(exception)
        )

        :telemetry.execute(
          [:prismatic | event_name] ++ [:error],
          %{count: 1},
          %{
            error: Exception.message(exception),
            error_type: exception.__struct__
          }
        )
    end
  end

  @spec schedule_next_measurement(state()) :: state()
  defp schedule_next_measurement(%{interval_ms: interval_ms} = state) do
    timer_ref = Process.send_after(self(), :measure, interval_ms)
    %{state | timer_ref: timer_ref}
  end

  @spec cancel_timer(state()) :: state()
  defp cancel_timer(%{timer_ref: nil} = state), do: state

  defp cancel_timer(%{timer_ref: timer_ref} = state) do
    Process.cancel_timer(timer_ref)
    %{state | timer_ref: nil}
  end
end
