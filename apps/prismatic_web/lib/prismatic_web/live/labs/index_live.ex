defmodule PrismaticWeb.Labs.IndexLive do
  @moduledoc """
  Concept Labs - Experimental cognitive model development environment.
  """

  use PrismaticWeb, :live_view
  import PrismaticWeb.Components.Navigation

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Concept Labs")
      |> assign(:current_page, :labs)
      |> assign(:concepts, get_mock_concepts())
      |> assign(:stats, %{total_concepts: 5, active_experiments: 2, successful_runs: 8})

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="md:flex md:items-center md:justify-between">
          <div class="min-w-0 flex-1">
            <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
              🧪 Concept Labs
            </h1>
            <p class="mt-2 text-gray-600 dark:text-gray-400">
              Experimental environment for cognitive model development
            </p>
          </div>
          <div class="mt-4 flex md:ml-4 md:mt-0 space-x-3">
            <.link
              navigate="/labs/new"
              class="inline-flex items-center px-4 py-2 border border-transparent rounded-md shadow-sm text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700"
            >
              <.icon name="hero-plus" class="w-4 h-4 mr-2" />
              New Concept
            </.link>
          </div>
        </div>
      </div>

      <%!-- Statistics Cards --%>
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mb-8">
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-beaker" class="h-6 w-6 text-blue-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Total Concepts
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {@stats[:total_concepts]}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-play" class="h-6 w-6 text-green-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Active Experiments
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {@stats[:active_experiments]}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-chart-bar" class="h-6 w-6 text-purple-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Successful Runs
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {@stats[:successful_runs]}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <%!-- Concepts Grid --%>
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <%= for concept <- @concepts do %>
            <.concept_card concept={concept} />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp concept_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg hover:shadow-lg transition-shadow duration-200">
      <div class="p-6">
        <div class="flex items-center justify-between mb-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 w-10 h-10 rounded-lg bg-blue-100 dark:bg-blue-900 flex items-center justify-center">
              <span class="text-lg">{concept_type_icon(@concept.type)}</span>
            </div>
            <div class="ml-4">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                {@concept.name}
              </h3>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                {String.capitalize(to_string(@concept.type))} Concept
              </p>
            </div>
          </div>
          <.lab_status_badge status={@concept.status} />
        </div>

        <p class="text-sm text-gray-600 dark:text-gray-300 mb-4">
          {@concept.description}
        </p>

        <div class="flex space-x-2">
          <.link
            navigate={~p"/labs/#{@concept.id}"}
            class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-gray-300 shadow-sm text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50"
          >
            <.icon name="hero-eye" class="w-4 h-4 mr-1" />
            View
          </.link>

          <button
            phx-click="run_experiment"
            phx-value-concept-id={@concept.id}
            class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-green-300 shadow-sm text-sm font-medium rounded-md text-green-700 bg-green-50 hover:bg-green-100"
          >
            <.icon name="hero-play" class="w-4 h-4 mr-1" />
            Run
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp load_concepts(socket) do
    concepts = get_mock_concepts()
    assign(socket, :concepts, concepts)
  end

  defp load_stats(socket) do
    stats = %{
      total_concepts: 5,
      active_experiments: 2,
      successful_runs: 8
    }
    assign(socket, :stats, stats)
  end

  defp filter_concepts(socket) do
    # TODO: Implement filtering
    socket
  end

  defp get_mock_concepts do
    [
      %{
        id: Ecto.UUID.generate(),
        name: "Adaptive Focus Model",
        type: :modality,
        status: :active,
        description: "Dynamic focus adjustment based on task complexity and environmental factors"
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Collaborative Intelligence Trait",
        type: :trait,
        status: :draft,
        description: "Enhanced collaboration capabilities for multi-agent coordination"
      },
      %{
        id: Ecto.UUID.generate(),
        name: "OSINT Investigation Agent",
        type: :agent,
        status: :active,
        description: "Specialized agent for open source intelligence gathering and analysis"
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Threat Analysis Society",
        type: :society,
        status: :deprecated,
        description: "Coordinated threat analysis and response society model"
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Cognitive Load Balancer",
        type: :other,
        status: :active,
        description: "Intelligent workload distribution across agent networks"
      }
    ]
  end

  defp concept_type_icon(:trait), do: "🧬"
  defp concept_type_icon(:modality), do: "📊"
  defp concept_type_icon(:agent), do: "🤖"
  defp concept_type_icon(:society), do: "🤝"
  defp concept_type_icon(:other), do: "⚙️"
  defp concept_type_icon(_), do: "🧪"

  defp lab_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      status_badge_class(@status)
    ]}>
      {String.capitalize(to_string(@status))}
    </span>
    """
  end

  defp status_badge_class(:active), do: "bg-green-100 text-green-800"
  defp status_badge_class(:draft), do: "bg-yellow-100 text-yellow-800"
  defp status_badge_class(:deprecated), do: "bg-red-100 text-red-800"
  defp status_badge_class(_), do: "bg-gray-100 text-gray-800"
end
