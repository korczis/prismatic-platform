defmodule PrismaticWeb.AgentCoordinationLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  alias PrismaticAgents.Coordination.TaskRouter

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket), do: schedule_refresh()
    {:ok, socket |> assign(:page_title, "Coordination") |> load_data()}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    {:noreply, load_data(socket)}
  end

  defp load_data(socket) do
    {:ok, stats} = TaskRouter.get_statistics()
    assign(socket, stats: stats, last_updated: DateTime.truncate(DateTime.utc_now(), :second))
  end

  defp schedule_refresh, do: Process.send_after(self(), :refresh, 5000)
end
