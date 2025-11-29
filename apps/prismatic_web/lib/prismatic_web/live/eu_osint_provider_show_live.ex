defmodule PrismaticWeb.EuOsintProviderShowLive do
  @moduledoc """
  EU OSINT Provider Detail View - Comprehensive provider information and testing interface.

  Provides detailed information about a specific OSINT provider including:
  - Complete provider metadata and capabilities
  - Real-time health monitoring and metrics
  - Interactive testing panel with live results
  - Performance charts and historical data
  - Configuration and integration details
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias PrismaticWeb.Contexts.EuOsintProviders
  alias PrismaticWeb.OSINTComponents

  # Valid time periods for metrics (prevents atom table exhaustion)
  @valid_period_strings ~w(hour day week month year)

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => provider_id}, _session, socket) do
    # Initialize the providers system
    EuOsintProviders.init()

    case EuOsintProviders.get_provider(provider_id) do
      {:ok, provider} ->
        # Subscribe to provider-specific updates
        PubSub.subscribe(Prismatic.PubSub, "eu_osint_provider:#{provider_id}")

        socket =
          socket
          |> assign(:page_title, provider.name)
          |> assign(:current_page, :osint_providers)
          |> assign(:provider, provider)
          |> assign(:provider_id, provider_id)
          |> assign(:test_running, false)
          |> assign(:test_result, Map.get(provider, :last_test_result))
          |> assign(:metrics_period, :last_24h)
          |> assign(:metrics, %{})
          |> assign(:loading_metrics, true)

        # Load metrics asynchronously
        send(self(), :load_metrics)

        {:ok, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> put_flash(:error, "Provider not found")
          |> push_navigate(to: ~p"/osint/eu/providers")

        {:ok, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("test_provider", _params, socket) do
    case EuOsintProviders.test_provider(socket.assigns.provider_id) do
      {:ok, :test_started} ->
        socket =
          socket
          |> assign(:test_running, true)
          |> assign(:test_result, nil)
          |> put_flash(:info, "Provider test started")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to start test: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_metrics_period", %{"period" => period}, socket) do
    period_atom = validate_period(period)

    socket =
      socket
      |> assign(:metrics_period, period_atom)
      |> assign(:loading_metrics, true)

    send(self(), :load_metrics)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_provider", _params, socket) do
    case EuOsintProviders.get_provider(socket.assigns.provider_id) do
      {:ok, provider} ->
        socket =
          socket
          |> assign(:provider, provider)
          |> assign(:test_result, Map.get(provider, :last_test_result))
          |> put_flash(:info, "Provider data refreshed")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to refresh provider: #{inspect(reason)}")}
    end
  end

  # Safe period validation to prevent atom table exhaustion
  defp validate_period(period) when period in @valid_period_strings do
    String.to_existing_atom(period)
  end

  defp validate_period(_invalid_period) do
    # Default fallback
    :day
  end

  # PubSub message handlers
  @impl true
  def handle_info({:provider_update, provider_id, event}, socket) do
    if provider_id == socket.assigns.provider_id do
      case event do
        :test_started ->
          {:noreply, assign(socket, :test_running, true)}

        :test_running ->
          {:noreply, socket}

        {:test_completed, result} ->
          # Refresh provider data to get latest test result
          case EuOsintProviders.get_provider(provider_id) do
            {:ok, provider} ->
              socket =
                socket
                |> assign(:test_running, false)
                |> assign(:test_result, result)
                |> assign(:provider, provider)

              {:noreply, socket}

            {:error, _} ->
              socket =
                socket
                |> assign(:test_running, false)
                |> assign(:test_result, result)

              {:noreply, socket}
          end

        _ ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:load_metrics, socket) do
    case EuOsintProviders.get_provider_metrics(
           socket.assigns.provider_id,
           socket.assigns.metrics_period
         ) do
      {:ok, metrics} ->
        socket =
          socket
          |> assign(:metrics, metrics)
          |> assign(:loading_metrics, false)

        {:noreply, socket}

      {:error, _reason} ->
        socket =
          socket
          |> assign(:loading_metrics, false)
          |> put_flash(:error, "Failed to load metrics")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Navigation -->
      <.nav_breadcrumb items={[
        %{label: "OSINT", href: "/osint"},
        %{label: "EU Providers", href: "/osint/eu/providers"},
        %{label: @provider.name, href: "#", current: true}
      ]} />
      
    <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <!-- Country flag -->
              <span class="text-3xl" title={@provider.country_name}>{@provider.country_flag}</span>

              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  {@provider.name}
                </h1>
                <div class="mt-2 flex items-center space-x-4">
                  <OSINTComponents.tier_badge
                    tier={@provider.tier}
                    color={@provider.tier_color}
                    size="lg"
                  />
                  <OSINTComponents.health_indicator status={@provider.health_status} show_text />
                  <span class="text-sm text-gray-500 dark:text-gray-400">
                    {@provider.country_name}
                  </span>
                </div>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <button
                type="button"
                phx-click="refresh_provider"
                class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
              </button>

              <a
                href={~p"/osint/eu/providers"}
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <.icon name="hero-arrow-left" class="w-4 h-4 mr-2" /> Back to Providers
              </a>
            </div>
          </div>
        </div>
      </div>

      <div class="px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
          <!-- Main Content -->
          <div class="lg:col-span-2 space-y-8">
            <!-- Provider Information -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                  Provider Information
                </h3>
              </div>
              <div class="px-6 py-4">
                <dl class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Description</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {@provider.description}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Provider ID</dt>
                    <dd class="mt-1 text-sm font-mono text-gray-900 dark:text-white">
                      {@provider.id}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Languages</dt>
                    <dd class="mt-1">
                      <div class="flex flex-wrap gap-1">
                        <%= for lang <- @provider.languages do %>
                          <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                            {String.upcase(lang)}
                          </span>
                        <% end %>
                      </div>
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Seen</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_datetime(@provider.last_seen)}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Created</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_datetime(@provider.created_at)}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Updated</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_datetime(@provider.updated_at)}
                    </dd>
                  </div>
                </dl>
              </div>
            </div>
            
    <!-- Categories -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Categories</h3>
              </div>
              <div class="px-6 py-4">
                <div class="flex flex-wrap gap-2">
                  <%= for category <- @provider.category_names do %>
                    <OSINTComponents.category_chip category={category} />
                  <% end %>
                </div>
              </div>
            </div>
            
    <!-- Capabilities -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Capabilities</h3>
              </div>
              <div class="px-6 py-4">
                <div class="grid grid-cols-2 sm:grid-cols-3 gap-3">
                  <%= for capability <- @provider.capabilities do %>
                    <div class="flex items-center">
                      <.icon name="hero-check-circle" class="h-4 w-4 text-green-500 mr-2" />
                      <span class="text-sm text-gray-900 dark:text-white">
                        {String.replace(capability, "_", " ") |> String.capitalize()}
                      </span>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
            
    <!-- Performance Metrics -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700 flex items-center justify-between">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Performance Metrics</h3>
                <select
                  phx-change="change_metrics_period"
                  class="block py-1 px-3 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white rounded-md shadow-sm text-sm focus:outline-none focus:ring-blue-500 focus:border-blue-500"
                >
                  <option value="last_hour" selected={@metrics_period == :last_hour}>
                    Last Hour
                  </option>
                  <option value="last_24h" selected={@metrics_period == :last_24h}>
                    Last 24 Hours
                  </option>
                  <option value="last_7d" selected={@metrics_period == :last_7d}>Last 7 Days</option>
                  <option value="last_30d" selected={@metrics_period == :last_30d}>
                    Last 30 Days
                  </option>
                </select>
              </div>
              <div class="px-6 py-4">
                <%= if @loading_metrics do %>
                  <div class="flex items-center justify-center py-8">
                    <div class="animate-spin rounded-full h-6 w-6 border-b-2 border-blue-600"></div>
                    <span class="ml-3 text-sm text-gray-600 dark:text-gray-400">
                      Loading metrics...
                    </span>
                  </div>
                <% else %>
                  <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
                    <div class="text-center">
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                        Response Time
                      </dt>
                      <dd class="mt-1 text-2xl font-semibold text-blue-600 dark:text-blue-400">
                        {@provider.response_time_ms}ms
                      </dd>
                    </div>

                    <div class="text-center">
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                        Success Rate
                      </dt>
                      <dd class="mt-1 text-2xl font-semibold text-green-600 dark:text-green-400">
                        {Float.round(@provider.success_rate, 1)}%
                      </dd>
                    </div>

                    <div class="text-center">
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Uptime</dt>
                      <dd class="mt-1 text-2xl font-semibold text-purple-600 dark:text-purple-400">
                        {Float.round(@provider.uptime_percentage, 1)}%
                      </dd>
                    </div>

                    <div class="text-center">
                      <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Rate Limit</dt>
                      <dd class="mt-1 text-2xl font-semibold text-orange-600 dark:text-orange-400">
                        {@provider.metadata.rate_limit.requests_per_minute}/min
                      </dd>
                    </div>
                  </div>
                  
    <!-- Charts -->
                  <%= if not Enum.empty?(@metrics) do %>
                    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
                      <div>
                        <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">
                          Request Volume
                        </h4>
                        <canvas
                          id="requests-chart"
                          phx-hook="ProviderChart"
                          data-chart-type="line"
                          data-chart-data={
                            Jason.encode!(%{
                              labels: Enum.map(@metrics.requests, & &1.timestamp),
                              datasets: [
                                %{
                                  label: "Requests",
                                  data: Enum.map(@metrics.requests, & &1.value),
                                  borderColor: "rgb(59, 130, 246)",
                                  backgroundColor: "rgba(59, 130, 246, 0.1)"
                                }
                              ]
                            })
                          }
                          class="w-full h-32"
                        >
                        </canvas>
                      </div>

                      <div>
                        <h4 class="text-sm font-medium text-gray-900 dark:text-white mb-3">
                          Response Times
                        </h4>
                        <canvas
                          id="response-times-chart"
                          phx-hook="ProviderChart"
                          data-chart-type="line"
                          data-chart-data={
                            Jason.encode!(%{
                              labels: Enum.map(@metrics.response_times, & &1.timestamp),
                              datasets: [
                                %{
                                  label: "Response Time (ms)",
                                  data: Enum.map(@metrics.response_times, & &1.value),
                                  borderColor: "rgb(16, 185, 129)",
                                  backgroundColor: "rgba(16, 185, 129, 0.1)"
                                }
                              ]
                            })
                          }
                          class="w-full h-32"
                        >
                        </canvas>
                      </div>
                    </div>
                  <% end %>
                <% end %>
              </div>
            </div>
            
    <!-- Technical Details -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
              <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
                <h3 class="text-lg font-medium text-gray-900 dark:text-white">Technical Details</h3>
              </div>
              <div class="px-6 py-4">
                <dl class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">API Version</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {@provider.metadata.api_version}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                      Authentication
                    </dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {String.replace(@provider.metadata.authentication, "_", " ")
                      |> String.capitalize()}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Data Format</dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {String.upcase(@provider.metadata.data_format)}
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                      Historical Data
                    </dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {@provider.metadata.historical_data} days
                    </dd>
                  </div>

                  <div>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">
                      Daily Rate Limit
                    </dt>
                    <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                      {format_number(@provider.metadata.rate_limit.requests_per_day)} requests
                    </dd>
                  </div>
                </dl>
              </div>
            </div>
          </div>
          
    <!-- Sidebar -->
          <div class="space-y-6">
            <!-- Test Panel -->
            <OSINTComponents.test_panel
              provider={@provider}
              test_running={@test_running}
              test_result={@test_result}
            />
            
    <!-- Quick Stats -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Quick Stats</h3>
              <div class="space-y-3">
                <div class="flex justify-between">
                  <span class="text-sm text-gray-500 dark:text-gray-400">Status</span>
                  <OSINTComponents.health_indicator status={@provider.health_status} show_text />
                </div>
                <div class="flex justify-between">
                  <span class="text-sm text-gray-500 dark:text-gray-400">Tier</span>
                  <OSINTComponents.tier_badge tier={@provider.tier} color={@provider.tier_color} />
                </div>
                <div class="flex justify-between">
                  <span class="text-sm text-gray-500 dark:text-gray-400">Categories</span>
                  <span class="text-sm font-medium text-gray-900 dark:text-white">
                    {length(@provider.categories)}
                  </span>
                </div>
                <div class="flex justify-between">
                  <span class="text-sm text-gray-500 dark:text-gray-400">Capabilities</span>
                  <span class="text-sm font-medium text-gray-900 dark:text-white">
                    {length(@provider.capabilities)}
                  </span>
                </div>
              </div>
            </div>
            
    <!-- Support Information -->
            <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Support</h3>
              <div class="space-y-3">
                <a
                  href="#"
                  class="flex items-center text-sm text-blue-600 dark:text-blue-400 hover:text-blue-500"
                >
                  <.icon name="hero-document-text" class="w-4 h-4 mr-2" /> Documentation
                </a>
                <a
                  href="#"
                  class="flex items-center text-sm text-blue-600 dark:text-blue-400 hover:text-blue-500"
                >
                  <.icon name="hero-bug-ant" class="w-4 h-4 mr-2" /> Report Issue
                </a>
                <a
                  href="#"
                  class="flex items-center text-sm text-blue-600 dark:text-blue-400 hover:text-blue-500"
                >
                  <.icon name="hero-chat-bubble-left" class="w-4 h-4 mr-2" /> Contact Support
                </a>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M:%S UTC")
  end

  defp format_number(number) when number >= 1_000_000 do
    "#{Float.round(number / 1_000_000, 1)}M"
  end

  defp format_number(number) when number >= 1_000 do
    "#{Float.round(number / 1_000, 1)}K"
  end

  defp format_number(number), do: to_string(number)
end
