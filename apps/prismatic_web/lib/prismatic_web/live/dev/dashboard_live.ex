defmodule PrismaticWeb.DevTools.DashboardLive do
  @moduledoc """
  Developer Tools hub — lists all registered DevTools with summary stats.

  Route: /dev
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  @impl true
  def mount(_params, _session, socket) do
    tools = PrismaticWeb.DevTools.Registry.list_tools()

    tools_with_summaries =
      Enum.map(tools, fn tool ->
        summary =
          case tool.module.get_summary() do
            {:ok, s} -> s
            _ -> %{}
          end

        Map.put(tool, :summary, summary)
      end)

    socket =
      socket
      |> assign(:page_title, "Developer Tools")
      |> assign(:tools, tools_with_summaries)

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-7xl mx-auto px-4 py-8">
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-white">Developer Tools</h1>
        <p class="mt-2 text-gray-400">Build, test, and analyze the platform</p>
      </div>

      <div :if={@tools == []} class="text-center py-12 text-gray-500">
        No developer tools registered yet.
      </div>

      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        <div
          :for={tool <- @tools}
          class="bg-gray-800 rounded-lg border border-gray-700 p-6 hover:border-indigo-500/50 transition-colors"
        >
          <div class="flex items-center gap-3 mb-3">
            <div class="p-2 bg-indigo-500/10 rounded-lg">
              <.icon name={tool.icon} class="w-6 h-6 text-indigo-400" />
            </div>
            <h3 class="text-lg font-semibold text-white">{tool.title}</h3>
          </div>
          <p class="text-gray-400 text-sm mb-4">{tool.description}</p>

          <%!-- Coverage-specific summary --%>
          <div :if={tool.slug == "coverage" and map_size(tool.summary) > 0} class="mb-4 space-y-2">
            <.coverage_bar percentage={tool.summary[:percentage] || 0.0} />
            <div class="flex justify-between text-xs text-gray-500">
              <span>{tool.summary[:total_apps] || 0} apps</span>
              <span>{tool.summary[:total_covered] || 0}/{tool.summary[:total_lines] || 0} lines</span>
            </div>
          </div>

          <.link
            :if={Map.has_key?(tool, :route)}
            navigate={tool.route}
            class="inline-flex items-center text-sm font-medium text-indigo-400 hover:text-indigo-300"
          >
            Open <.icon name="hero-arrow-right-mini" class="w-4 h-4 ml-1" />
          </.link>
        </div>
      </div>
    </div>
    """
  end
end
