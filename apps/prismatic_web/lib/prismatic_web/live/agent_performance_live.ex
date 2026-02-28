defmodule PrismaticWeb.AgentPerformanceLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket), do: schedule_refresh()
    {:ok, socket |> assign(:page_title, "Performance") |> load_data()}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    {:noreply, load_data(socket)}
  end

  defp load_data(socket) do
    {:ok, performance} = PrismaticAgents.system_performance()
    {:ok, agents} = PrismaticAgents.list_agents()
    total_tasks = Enum.sum(Enum.map(agents, & &1.task_count))

    assign(socket,
      performance: performance,
      total_tasks: total_tasks,
      last_updated: DateTime.truncate(DateTime.utc_now(), :second)
    )
  end

  defp schedule_refresh, do: Process.send_after(self(), :refresh, 5000)
end
