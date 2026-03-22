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
      <!-- Breadcrumb -->
      <nav class="flex mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/hub/academy"}
              class="inline-flex items-center text-sm font-medium text-gray-300 hover:text-blue-600 text-gray-300 hover:text-blue-400"
            >
              <svg
                class="w-3 h-3 mr-2.5"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z" />
              </svg>
              Academy
            </.link>
          </li>
          <li>
            <div class="flex items-center">
              <svg
                class="w-3 h-3 mx-1 text-gray-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5l7 7-7 7"
                />
              </svg>
              <span class="text-sm font-medium text-gray-400">Cases</span>
            </div>
          </li>
        </ol>
      </nav>
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-white">
          Academy Cases
        </h1>
        <p class="mt-2 text-gray-400">
          Browse and start interactive learning cases
        </p>
      </div>
      <!-- Cases Grid (Flowbite Cards) -->
      <div class="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-6">
        <%= for academy_case <- @cases do %>
          <.link
            navigate={~p"/hub/academy/cases/#{academy_case.slug}"}
            class="block p-6 bg-white border border-gray-200 rounded-lg shadow-sm hover:bg-gray-100 dark:bg-gray-800 dark:border-gray-700 dark:hover:bg-gray-700 transition-colors cursor-pointer"
          >
            <div class="flex items-center justify-between mb-3">
              <h5 class="text-lg font-bold tracking-tight text-gray-900 dark:text-white">
                {academy_case.title}
              </h5>
              <span class={difficulty_badge_class(academy_case.difficulty)}>
                {academy_case.difficulty}
              </span>
            </div>
            <p class="mb-4 font-normal text-gray-700 dark:text-gray-400">
              {academy_case.description}
            </p>
            <div class="flex items-center gap-4 mb-4 text-sm text-gray-500 dark:text-gray-400">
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
                <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded dark:bg-blue-900 dark:text-blue-300">
                  {tag}
                </span>
              <% end %>
            </div>
            <div class="mt-4 inline-flex items-center text-sm font-medium text-blue-600 dark:text-blue-500">
              Start Case
              <svg class="w-3.5 h-3.5 ms-2 rtl:rotate-180" aria-hidden="true" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 14 10">
                <path stroke="currentColor" stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M1 5h12m0 0L9 1m4 4L9 9" />
              </svg>
            </div>
          </.link>
        <% end %>
      </div>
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
        "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

      :intermediate ->
        "#{base} bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

      :advanced ->
        "#{base} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

      _ ->
        "#{base} bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
    end
  end
end
