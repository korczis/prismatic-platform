defmodule PrismaticWeb.Academy.CasesLive do
  @moduledoc """
  Academy Cases listing page.

  Displays all available Academy cases with filtering and search capabilities.

  Route: /academy/cases
  """

  use PrismaticWeb, :live_view

  require Logger

  @impl true
  def mount(_params, _session, socket) do
    cases = load_cases()
    Logger.debug("[Academy] CasesLive mounted, loaded #{length(cases)} cases")

    socket =
      socket
      |> assign(:page_title, "Academy Cases")
      |> assign(:cases, cases)

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <.page_chrome
        title="Academy Cases"
        subtitle="Browse and start interactive learning cases"
        breadcrumbs={[
          %{label: "Academy", href: ~p"/hub/academy"},
          %{label: "Cases", href: ~p"/hub/academy/cases"}
        ]}
      >
        <!-- Cases Grid (Flowbite Cards) -->
        <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-6">
          <%= for academy_case <- @cases do %>
            <.link
              navigate={~p"/hub/academy/cases/#{academy_case.slug}"}
              class="block p-6 bg-white/[0.03] border border-white/5 rounded-lg shadow-sm hover:bg-white/[0.06] transition-colors cursor-pointer"
            >
              <div class="flex items-center justify-between mb-3">
                <h5 class="text-lg font-bold tracking-tight text-white">
                  {academy_case.title}
                </h5>
                <span class={difficulty_badge_class(academy_case.difficulty)}>
                  {academy_case.difficulty}
                </span>
              </div>
              <p class="mb-4 font-normal text-gray-400">
                {academy_case.description}
              </p>
              <div class="flex items-center gap-4 mb-4 text-sm text-gray-400">
                <span class="inline-flex items-center gap-1">
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                    />
                  </svg>
                  {academy_case.estimated_duration} min
                </span>
                <span class="inline-flex items-center gap-1">
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M19.428 15.428a2 2 0 00-1.022-.547l-2.387-.477a6 6 0 00-3.86.517l-.318.158a6 6 0 01-3.86.517L6.05 15.21a2 2 0 00-1.806.547M8 4h8l-1 1v5.172a2 2 0 00.586 1.414l5 5c1.26 1.26.367 3.414-1.415 3.414H4.828c-1.782 0-2.674-2.154-1.414-3.414l5-5A2 2 0 009 10.172V5L8 4z"
                    />
                  </svg>
                  {academy_case.lab_type}
                </span>
              </div>
              <div class="flex flex-wrap gap-1.5">
                <%= for tag <- academy_case.tags do %>
                  <span class="bg-blue-500/20 text-blue-300 text-xs font-medium px-2.5 py-0.5 rounded border border-blue-500/20">
                    {tag}
                  </span>
                <% end %>
              </div>
              <div class="mt-4 inline-flex items-center text-sm font-medium text-blue-400">
                Start Case
                <svg
                  class="w-3.5 h-3.5 ms-2 rtl:rotate-180"
                  aria-hidden="true"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 14 10"
                >
                  <path
                    stroke="currentColor"
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M1 5h12m0 0L9 1m4 4L9 9"
                  />
                </svg>
              </div>
            </.link>
          <% end %>
        </div>
      </.page_chrome>
    </div>
    """
  end

  @spec load_cases() :: [map()]
  defp load_cases do
    # Load hardcoded cases from Case module
    hardcoded_cases =
      case PrismaticAcademy.list_cases() do
        {:ok, cases} -> cases
        {:error, _reason} -> []
      end

    # Load dynamically registered topics from TopicRegistry
    registry_cases =
      case PrismaticAcademy.list_cases_filtered(%{}, %{per_page: 100}) do
        {:ok, %{topics: topics}} ->
          Enum.map(topics, fn {_module, config} ->
            %{
              slug: config.slug,
              title: config.title,
              description: config.description,
              difficulty: config.difficulty,
              estimated_duration: config.estimated_duration,
              lab_type: config.lab_type,
              category: config[:category],
              tags: config[:tags] || []
            }
          end)

        _ ->
          []
      end

    # Merge both sources, deduplicating by slug (registry topics take precedence)
    hardcoded_slugs = MapSet.new(hardcoded_cases, & &1.slug)

    extra_registry_cases =
      Enum.reject(registry_cases, fn c -> MapSet.member?(hardcoded_slugs, c.slug) end)

    hardcoded_cases ++ extra_registry_cases
  end

  @spec difficulty_badge_class(atom()) :: String.t()
  defp difficulty_badge_class(difficulty) do
    base = "text-xs font-medium px-2.5 py-0.5 rounded"

    case difficulty do
      :beginner ->
        "#{base} bg-green-500/20 text-green-300 border border-green-500/20"

      :intermediate ->
        "#{base} bg-yellow-500/20 text-yellow-300 border border-yellow-500/20"

      :advanced ->
        "#{base} bg-red-500/20 text-red-300 border border-red-500/20"

      _ ->
        "#{base} bg-gray-500/20 text-gray-300 border border-gray-500/20"
    end
  end
end
