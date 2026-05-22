defmodule PrismaticEmbodiment.IdentityInvariantEngine.PersonaDriftDetector do
  @moduledoc """
  GenServer wrapper around AppAiEvoMonitor.DriftDetector.

  Holds rolling window of tonal vectors and detects drift via Page-Hinkley algorithm.
  On detection, broadcasts persona_drift events to PubSub.
  """

  use GenServer

  require Logger

  @observation_window_size 50

  defmodule State do
    @moduledoc false
    defstruct avatar_id: nil, observations: [], last_magnitude: 0.0
  end

  @spec start_link(integer()) :: GenServer.on_start()
  def start_link(avatar_id) do
    via = {:via, Registry, {PrismaticEmbodiment.Registry, {__MODULE__, avatar_id}}}
    GenServer.start_link(__MODULE__, avatar_id, name: via)
  end

  @impl true
  def init(avatar_id) do
    Logger.debug("PersonaDriftDetector.init for avatar_id=#{avatar_id}")
    state = %State{avatar_id: avatar_id, observations: []}
    {:ok, state}
  end

  @spec record_observation(integer(), [float()]) :: :ok
  def record_observation(avatar_id, tonal_vector) when is_list(tonal_vector) do
    via = {:via, Registry, {PrismaticEmbodiment.Registry, {__MODULE__, avatar_id}}}

    GenServer.cast(via, {:record_observation, tonal_vector})
  end

  @impl true
  def handle_cast({:record_observation, tonal_vector}, state) do
    new_observations = [tonal_vector | state.observations]
    trimmed_obs = Enum.take(new_observations, @observation_window_size)

    case detect_drift(trimmed_obs) do
      {true, magnitude, method} ->
        Logger.warning("Drift detected for avatar=#{state.avatar_id}, magnitude=#{magnitude}, method=#{method}")

        Phoenix.PubSub.broadcast(
          PrismaticEmbodiment.PubSub,
          "avatar:#{state.avatar_id}",
          {:persona_drift_detected, magnitude, method}
        )

        telemetry_event(state.avatar_id, magnitude, method)

        {:noreply, %{state | observations: trimmed_obs, last_magnitude: magnitude}}

      {false, _, _} ->
        {:noreply, %{state | observations: trimmed_obs}}
    end
  end

  defp detect_drift(observations) when length(observations) < 5 do
    {false, 0.0, :insufficient_data}
  end

  defp detect_drift(observations) do
    series = Enum.reverse(observations)
    result = AppAiEvoMonitor.DriftDetector.detect(series, method: :page_hinkley)

    if result.detected do
      {true, result.magnitude, result.type}
    else
      {false, 0.0, result.type}
    end
  end

  defp telemetry_event(avatar_id, magnitude, method) do
    :telemetry.execute(
      [:prismatic, :embodiment, :identity, :drift_detected],
      %{magnitude: magnitude},
      %{avatar_id: avatar_id, method: method}
    )
  end
end
