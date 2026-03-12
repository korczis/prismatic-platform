defmodule PrismaticWeb.Apps.IndexLive do
  @moduledoc """
  Concept Apps - Production cognitive applications.
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Concept Apps")
      |> assign(:current_page, :apps)
      |> assign(:apps, get_mock_apps())
      |> assign(:stats, %{total_apps: 3, running_apps: 2, deployments: 5})

    {:ok, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class="md:flex md:items-center md:justify-between">
          <div class="min-w-0 flex-1">
            <h1 class="text-3xl font-bold text-white">
              📱 Concept Apps
            </h1>
            <p class="mt-2 text-gray-400">
              Production cognitive applications built from lab concepts
            </p>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mb-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-device-phone-mobile" class="h-6 w-6 text-blue-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-400 truncate">
                      Total Apps
                    </dt>
                    <dd class="text-lg font-medium text-white">
                      {Map.get(@stats, :total_apps, 0)}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-play" class="h-6 w-6 text-green-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-400 truncate">
                      Running Apps
                    </dt>
                    <dd class="text-lg font-medium text-white">
                      {Map.get(@stats, :running_apps, 0)}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>

          <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <.icon name="hero-rocket-launch" class="h-6 w-6 text-purple-400" />
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-400 truncate">
                      Deployments
                    </dt>
                    <dd class="text-lg font-medium text-white">
                      {Map.get(@stats, :deployments, 0)}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
          <%= for app <- @apps do %>
            <.app_card app={app} />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp app_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg hover:shadow-lg transition-shadow duration-200">
      <div class="p-6">
        <div class="flex items-center justify-between mb-4">
          <div class="flex items-center">
            <div class="flex-shrink-0 w-10 h-10 rounded-lg bg-green-500/10 flex items-center justify-center">
              <span class="text-lg">📱</span>
            </div>
            <div class="ml-4">
              <h3 class="text-lg font-medium text-white">
                {@app.name}
              </h3>
              <p class="text-sm text-gray-400">
                Version {@app.version}
              </p>
            </div>
          </div>
          <.app_status_badge status={@app.status} />
        </div>

        <p class="text-sm text-gray-300 mb-4">
          {@app.description}
        </p>

        <div class="flex space-x-2">
          <.link
            navigate={~p"/apps/#{@app.id}"}
            class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-white/10 shadow-sm text-sm font-medium rounded-md text-gray-300 bg-white hover:bg-white/5"
          >
            <.icon name="hero-eye" class="w-4 h-4 mr-1" /> View
          </.link>

          <button class="flex-1 inline-flex justify-center items-center px-3 py-2 border border-blue-300 shadow-sm text-sm font-medium rounded-md text-blue-700 bg-blue-50 hover:bg-blue-100">
            <.icon name="hero-play" class="w-4 h-4 mr-1" /> Launch
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp get_mock_apps do
    [
      %{
        id: Ecto.UUID.generate(),
        name: "OSINT Intelligence Hub",
        version: "1.2.0",
        status: :prod,
        description: "Production OSINT analysis application with real-time threat detection"
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Cognitive Analytics Dashboard",
        version: "0.8.1",
        status: :beta,
        description: "Advanced analytics for cognitive system performance monitoring"
      },
      %{
        id: Ecto.UUID.generate(),
        name: "Agent Coordination Platform",
        version: "0.3.0",
        status: :dev,
        description: "Multi-agent coordination and task distribution system"
      }
    ]
  end

  defp app_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      app_status_class(@status)
    ]}>
      {String.upcase(to_string(@status))}
    </span>
    """
  end

  defp app_status_class(:prod), do: "bg-green-500/10 text-green-300"
  defp app_status_class(:beta), do: "bg-yellow-500/10 text-yellow-300"
  defp app_status_class(:dev), do: "bg-blue-500/10 text-blue-300"
  defp app_status_class(_), do: "bg-gray-500/10 text-gray-300"
end
