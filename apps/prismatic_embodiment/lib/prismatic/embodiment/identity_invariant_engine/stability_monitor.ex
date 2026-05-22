defmodule PrismaticEmbodiment.IdentityInvariantEngine.StabilityMonitor do
  @moduledoc """
  GenServer emitting identity stability score via telemetry.

  Maintains sliding window of recent drift events and computes:
  stability_score = 1.0 - (drift_count / window_size)
  """

  use GenServer

  require Logger

  @observation_window_size 20
  @telemetry_interval_ms 5000

  defmodule State do
    @moduledoc false
    defstruct avatar_id: nil, drift_events: [], last_telemetry: nil
  end

  @spec start_link(integer()) :: GenServer.on_start()
  def start_link(avatar_id) do
    via = {:via, Registry, {PrismaticEmbodiment.Registry, {__MODULE__, avatar_id}}}
    GenServer.start_link(__MODULE__, avatar_id, name: via)
  end

  @impl true
  def init(avatar_id) do
    Logger.debug("StabilityMonitor.init for avatar_id=#{avatar_id}")

    Phoenix.PubSub.subscribe(PrismaticEmbodiment.PubSub, "avatar:#{avatar_id}")

    Process.send_after(self(), :emit_stability, @telemetry_interval_ms)

    state = %State{
      avatar_id: avatar_id,
      drift_events: [],
      last_telemetry: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_info({:persona_drift_detected, magnitude, _method}, state) do
    new_events = [magnitude | state.drift_events]
    trimmed = Enum.take(new_events, @observation_window_size)
    {:noreply, %{state | drift_events: trimmed}}
  end

  @impl true
  def handle_info(:emit_stability, state) do
    score = stability_score(state.drift_events)

    telemetry_event(state.avatar_id, score, length(state.drift_events))

    Process.send_after(self(), :emit_stability, @telemetry_interval_ms)
    {:noreply, %{state | last_telemetry: DateTime.utc_now()}}
  end

  defp stability_score([]), do: 1.0
  defp stability_score(events), do: 1.0 - length(events) / @observation_window_size

  defp telemetry_event(avatar_id, score, drifts_count) do
    :telemetry.execute(
      [:prismatic, :embodiment, :identity, :stability],
      %{score: score},
      %{avatar_id: avatar_id, drifts_count: drifts_count}
    )
  end
end
