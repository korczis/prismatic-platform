defmodule PrismaticWeb.CustomerDiscoveryLive do
  @moduledoc """
  Customer Discovery Management Dashboard - Week 2 Beta Launch
  """
  use PrismaticWeb, :live_view

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    prospects = list_prospects()

    socket =
      socket
      |> assign(:prospects, prospects)
      |> assign(:selected_segment, :all)
      |> assign(:stats, calculate_stats(prospects))

    {:ok, socket}
  end

  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-6">
        Customer Discovery Dashboard
      </h1>

      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-6">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <p class="text-sm text-gray-600 dark:text-gray-400">Total Prospects</p>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.total}</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <p class="text-sm text-gray-600 dark:text-gray-400">Contacted</p>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.contacted}</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <p class="text-sm text-gray-600 dark:text-gray-400">Responded</p>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.responded}</p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <p class="text-sm text-gray-600 dark:text-gray-400">Interviews</p>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.interviews}</p>
        </div>
      </div>

      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Prospect Pipeline</h2>
        <table class="w-full text-sm text-left">
          <thead class="text-xs uppercase bg-gray-50 dark:bg-gray-700">
            <tr>
              <th class="px-6 py-3">Company</th>
              <th class="px-6 py-3">Contact</th>
              <th class="px-6 py-3">Segment</th>
              <th class="px-6 py-3">Status</th>
              <th class="px-6 py-3">Priority</th>
            </tr>
          </thead>
          <tbody>
            <%= for prospect <- @prospects do %>
              <tr class="border-b dark:border-gray-700">
                <td class="px-6 py-4">{prospect.company}</td>
                <td class="px-6 py-4">{prospect.contact_name}</td>
                <td class="px-6 py-4">{prospect.segment}</td>
                <td class="px-6 py-4">{prospect.status}</td>
                <td class="px-6 py-4">{prospect.priority}</td>
              </tr>
            <% end %>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  defp list_prospects do
    [
      %{
        id: 1,
        company: "FBI Cyber Division",
        contact_name: "John Smith",
        segment: "Law Enforcement",
        status: "Identified",
        priority: "High"
      },
      %{
        id: 2,
        company: "Microsoft MSRC",
        contact_name: "Sarah Chen",
        segment: "Corporate",
        status: "Contacted",
        priority: "High"
      },
      %{
        id: 3,
        company: "Kroll Associates",
        contact_name: "Michael Rodriguez",
        segment: "Private Investigation",
        status: "Responded",
        priority: "Medium"
      }
    ]
  end

  defp calculate_stats(prospects) do
    %{
      total: length(prospects),
      contacted: Enum.count(prospects, &(&1.status in ["Contacted", "Responded"])),
      responded: Enum.count(prospects, &(&1.status == "Responded")),
      interviews: 0
    }
  end
end
