defmodule PrismaticWeb.DevTools.DashboardLive do
  @moduledoc """
  Developer Tools hub — unified dashboard with summary stats, quick navigation,
  and cross-tool overview.

  Route: /dev/tools
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.DevToolsComponents

  alias PrismaticWeb.DevTools.DocBrowser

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

    doc_stats = fetch_doc_stats()

    socket =
      socket
      |> assign(:page_title, "Developer Tools")
      |> assign(:tools, tools_with_summaries)
      |> assign(:doc_stats, doc_stats)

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

      <!-- Summary Stats Row -->
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
        <.dev_stat_card
          label="Modules"
          value={to_string(@doc_stats.total_modules)}
          icon="hero-cube"
          color="indigo"
        />
        <.dev_stat_card
          label="Spec Coverage"
          value={"#{@doc_stats.spec_coverage}%"}
          icon="hero-clipboard-document-list"
          color={spec_coverage_color(@doc_stats.spec_coverage)}
        />
        <.dev_stat_card
          label="Functions"
          value={to_string(@doc_stats.total_functions)}
          icon="hero-code-bracket"
          color="blue"
        />
        <.dev_stat_card
          label="Apps"
          value={to_string(@doc_stats.total_apps)}
          icon="hero-squares-2x2"
          color="green"
        />
      </div>

      <!-- Quick Navigation -->
      <div class="grid grid-cols-2 md:grid-cols-4 gap-3 mb-8">
        <.link
          navigate="/dev/docs"
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-indigo-500/50 transition-colors"
        >
          <.icon name="hero-book-open" class="w-5 h-5 text-indigo-400" />
          <span class="text-sm font-medium text-white">Documentation</span>
        </.link>
        <.link
          navigate="/dev/coverage"
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-green-500/50 transition-colors"
        >
          <.icon name="hero-shield-check" class="w-5 h-5 text-green-400" />
          <span class="text-sm font-medium text-white">Coverage</span>
        </.link>
        <.link
          navigate="/dev/tests"
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-blue-500/50 transition-colors"
        >
          <.icon name="hero-beaker" class="w-5 h-5 text-blue-400" />
          <span class="text-sm font-medium text-white">Tests</span>
        </.link>
        <.link
          navigate="/dev/benchmarks"
          class="flex items-center gap-3 p-4 bg-gray-800 border border-gray-700 rounded-lg hover:border-amber-500/50 transition-colors"
        >
          <.icon name="hero-bolt" class="w-5 h-5 text-amber-400" />
          <span class="text-sm font-medium text-white">Benchmarks</span>
        </.link>
      </div>

      <div :if={@tools == []} class="text-center py-12 text-gray-500">
        No developer tools registered yet.
      </div>

      <!-- Tool Cards -->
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

  defp fetch_doc_stats do
    try do
      stats = DocBrowser.get_stats()

      spec_coverage =
        if stats.total_functions > 0 do
          Float.round(stats.specs_count / stats.total_functions * 100.0, 1)
        else
          0.0
        end

      Map.put(stats, :spec_coverage, spec_coverage)
    rescue
      _ ->
        %{
          total_modules: 0,
          documented_modules: 0,
          total_functions: 0,
          specs_count: 0,
          total_apps: 0,
          spec_coverage: 0.0
        }
    end
  end

  defp spec_coverage_color(pct) when pct >= 80, do: "green"
  defp spec_coverage_color(pct) when pct >= 60, do: "yellow"
  defp spec_coverage_color(pct) when pct >= 40, do: "yellow"
  defp spec_coverage_color(_pct), do: "red"
end
