defmodule PrismaticEmbodiment.IdentityInvariantEngine.PersonaRollbackManager do
  @moduledoc """
  GenServer subscriber listening for drift events and deciding rollbacks.

  Maintains checkpointed versions and triggers rollback decisions via PubSub
  when drift magnitude exceeds threshold.
  """

  use GenServer

  require Logger

  @rollback_threshold 0.5
  @max_checkpoints 10

  defmodule State do
    @moduledoc false
    defstruct avatar_id: nil, checkpoints: []
  end

  @spec start_link(integer()) :: GenServer.on_start()
  def start_link(avatar_id) do
    via = {:via, Registry, {PrismaticEmbodiment.Registry, {__MODULE__, avatar_id}}}
    GenServer.start_link(__MODULE__, avatar_id, name: via)
  end

  @impl true
  def init(avatar_id) do
    Logger.debug("PersonaRollbackManager.init for avatar_id=#{avatar_id}")

    Phoenix.PubSub.subscribe(PrismaticEmbodiment.PubSub, "avatar:#{avatar_id}")

    state = %State{avatar_id: avatar_id, checkpoints: []}
    {:ok, state}
  end

  @spec record_checkpoint(integer(), map()) :: :ok
  def record_checkpoint(avatar_id, checkpoint_data) do
    via = {:via, Registry, {PrismaticEmbodiment.Registry, {__MODULE__, avatar_id}}}
    GenServer.cast(via, {:record_checkpoint, checkpoint_data})
  end

  @impl true
  def handle_info({:persona_drift_detected, magnitude, method}, state) do
    if magnitude >= @rollback_threshold do
      Logger.warning("Rollback triggered for avatar=#{state.avatar_id}, magnitude=#{magnitude}")

      target_version = select_rollback_target(state.checkpoints)

      Phoenix.PubSub.broadcast(
        PrismaticEmbodiment.PubSub,
        "avatar:#{state.avatar_id}",
        {:persona_rollback, target_version, magnitude}
      )

      telemetry_event(state.avatar_id, magnitude, method)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:record_checkpoint, checkpoint_data}, state) do
    new_checkpoints = [checkpoint_data | state.checkpoints]
    trimmed = Enum.take(new_checkpoints, @max_checkpoints)
    {:noreply, %{state | checkpoints: trimmed}}
  end

  defp select_rollback_target(checkpoints) when is_list(checkpoints) and checkpoints != [] do
    # Pick the oldest known-stable checkpoint (tail) rather than the most recent
    # one (head), which may itself already be drifted.
    checkpoints |> List.last() |> Map.get(:version, "unknown")
  end

  defp select_rollback_target(_), do: "baseline"

  defp telemetry_event(avatar_id, magnitude, method) do
    :telemetry.execute(
      [:prismatic, :embodiment, :identity, :rollback],
      %{magnitude: magnitude},
      %{avatar_id: avatar_id, method: method}
    )
  end
end
