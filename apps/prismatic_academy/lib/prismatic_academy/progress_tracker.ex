defmodule PrismaticAcademy.ProgressTracker do
  @moduledoc """
  GenServer for tracking user progress across Academy cases.

  Maintains user progress state, handles evidence updates,
  and provides real-time progress notifications.
  """

  use GenServer

  @name __MODULE__

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: @name)
  end

  def track_progress(user_id, case_slug, progress_data) do
    GenServer.cast(@name, {:track_progress, user_id, case_slug, progress_data})
  end

  def get_user_progress(user_id) do
    GenServer.call(@name, {:get_user_progress, user_id}, 5_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    {:ok, %{user_progress: %{}, evidence_history: %{}}}
  end

  @impl true
  def handle_call({:get_user_progress, user_id}, _from, state) do
    progress = Map.get(state.user_progress, user_id, %{})
    {:reply, {:ok, progress}, state}
  end

  @impl true
  def handle_cast({:track_progress, user_id, case_slug, progress_data}, state) do
    updated_progress =
      update_user_progress(state.user_progress, user_id, case_slug, progress_data)

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_academy, :progress, :updated],
      %{progress_count: 1},
      %{user_id: user_id, case_slug: case_slug, data: progress_data}
    )

    new_state = %{state | user_progress: updated_progress}
    {:noreply, new_state}
  end

  # Private functions

  defp update_user_progress(user_progress, user_id, case_slug, progress_data) do
    user_cases = Map.get(user_progress, user_id, %{})

    updated_case =
      Map.merge(
        Map.get(user_cases, case_slug, %{}),
        Map.put(progress_data, :updated_at, DateTime.utc_now())
      )

    updated_user_cases = Map.put(user_cases, case_slug, updated_case)
    Map.put(user_progress, user_id, updated_user_cases)
  end
end
