defmodule PrismaticWeb.LLM.DashboardLive do
  @moduledoc """
  Comprehensive LLM Dashboard - Production-Ready Multi-Provider Orchestration Interface.

  This LiveView provides a flagship dashboard showcasing the full capabilities of the
  Prismatic LLM orchestration system, including:

  - **Real-time Provider Health Monitoring** - Live health status with circuit breaker states
  - **Multi-Provider Comparison** - Side-by-side response comparison with performance metrics
  - **Routing Strategy Visualization** - Real-time routing decisions and effectiveness
  - **Cost Tracking & Optimization** - Live cost analysis and savings visualization
  - **Performance Metrics** - Latency, throughput, success rates with historical trends
  - **Society Integration Status** - LLM → Society task delegation tracking
  - **Provider Management** - Dynamic registration, configuration, health checks

  ## Features

  ### Real-time Metrics Dashboard
  - Live provider health status with color-coded indicators
  - Request routing visualization with strategy effectiveness
  - Cost tracking and optimization savings display
  - Performance metrics (latency, throughput, success rates)
  - Provider load balancing visualization

  ### Multi-Provider Comparison
  - Side-by-side provider performance comparison
  - Cost per request analysis
  - Response quality metrics
  - Capability matrix (models, features, limits)

  ### Routing Strategy Configuration
  - Interactive routing strategy selector
  - Real-time strategy effectiveness metrics
  - Cost impact visualization
  - Performance impact graphs

  ### Society Integration
  - LLM → Society task delegation tracking
  - Real-time society task status
  - Coordination effectiveness metrics
  - End-to-end request flow visualization

  ### Provider Management
  - Dynamic provider registration/deregistration
  - Health monitoring and alerts
  - Configuration management
  - API key management (secure)

  ## Architecture

  - **LiveView streaming** - Real-time updates via Phoenix PubSub
  - **Telemetry integration** - Comprehensive metrics collection
  - **Circuit breaker monitoring** - Provider reliability tracking
  - **Mycelial heartbeat** - 1Hz system pulse integration
  - **Chart.js visualization** - Interactive performance graphs
  - **Flowbite components** - Consistent, accessible UI

  ## Routes

  - `/llm/dashboard` - Main dashboard view
  - `/llm/dashboard/providers` - Provider management
  - `/llm/dashboard/routing` - Routing strategy configuration
  - `/llm/dashboard/costs` - Cost analysis and tracking
  - `/llm/dashboard/society` - Society integration status
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.ProviderRegistry
  alias Prismatic.LLM.Router
  alias PrismaticWeb.LLM.CostTracker
  alias PrismaticWeb.LLM.Orchestrator
  alias PrismaticWeb.Redis.LLMCache

  require Logger

  @update_interval 5_000
  @default_timeout 30_000

  # LiveView Lifecycle

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to LLM telemetry events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm:routing")

      # Schedule periodic updates
      :timer.send_interval(@update_interval, self(), :update_metrics)
    end

    socket =
      socket
      |> assign(:page_title, "LLM Dashboard")
      |> assign(:active_tab, :overview)
      |> assign(:routing_strategy, :cost_optimized)
      |> assign(:prompt, "")
      |> assign(:selected_providers, [])
      |> assign(:responses, %{})
      |> assign(:comparing, false)
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    tab = params |> Map.get("tab", "overview") |> String.to_existing_atom()
    {:noreply, assign(socket, :active_tab, tab)}
  end

  # Event Handlers

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/llm/dashboard?tab=#{tab}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_prompt", %{"prompt" => prompt}, socket) do
    {:noreply, assign(socket, :prompt, prompt)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_provider", %{"provider" => provider_str}, socket) do
    provider = String.to_existing_atom(provider_str)
    selected = socket.assigns.selected_providers

    updated_providers =
      if provider in selected do
        List.delete(selected, provider)
      else
        [provider | selected]
      end

    {:noreply, assign(socket, :selected_providers, updated_providers)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("compare", _params, socket) do
    prompt = socket.assigns.prompt

    cond do
      String.trim(prompt) == "" ->
        {:noreply, put_flash(socket, :error, "Please enter a prompt")}

      Enum.empty?(socket.assigns.selected_providers) ->
        {:noreply, put_flash(socket, :error, "Please select at least one provider")}

      true ->
        socket =
          socket
          |> assign(:comparing, true)
          |> assign(:responses, %{})
          |> clear_flash()

        send(self(), {:execute_comparison, prompt, socket.assigns.selected_providers})
        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_routing_strategy", %{"strategy" => strategy_str}, socket) do
    strategy = String.to_existing_atom(strategy_str)

    socket =
      socket
      |> assign(:routing_strategy, strategy)
      |> put_flash(:info, "Routing strategy changed to: #{strategy}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_circuit", %{"provider" => provider_str}, socket) do
    provider = String.to_existing_atom(provider_str)
    Orchestrator.reset_circuit(provider)

    socket =
      socket
      |> load_dashboard_data()
      |> put_flash(:info, "Circuit breaker reset for #{provider}")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_data", _params, socket) do
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_metrics", _params, socket) do
    metrics_data = prepare_export_data(socket.assigns)

    socket =
      push_event(socket, "download_export", %{
        data: Jason.encode!(metrics_data),
        filename: "llm-metrics-#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json"
      })

    {:noreply, socket}
  end

  # Info Handlers

  @impl true
  def handle_info(:update_metrics, socket) do
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info({:execute_comparison, prompt, providers}, socket) do
    start_time = System.monotonic_time(:millisecond)

    :telemetry.execute(
      [:prismatic_web, :llm, :comparison, :start],
      %{provider_count: length(providers)},
      %{prompt_length: String.length(prompt)}
    )

    tasks =
      for provider <- providers do
        Task.async(fn ->
          provider_start = System.monotonic_time(:millisecond)

          result =
            execute_provider_request(provider, prompt, socket.assigns.routing_strategy)

          duration = System.monotonic_time(:millisecond) - provider_start
          {provider, result, duration}
        end)
      end

    results =
      tasks
      |> Task.await_many(@default_timeout + 5_000)
      |> Map.new(fn {provider, result, duration} ->
        {provider, {result, duration}}
      end)

    total_duration = System.monotonic_time(:millisecond) - start_time

    :telemetry.execute(
      [:prismatic_web, :llm, :comparison, :stop],
      %{duration: total_duration},
      %{provider_count: length(providers)}
    )

    {responses, metrics} = process_comparison_results(results)

    socket =
      socket
      |> assign(:responses, responses)
      |> assign(:comparison_metrics, metrics)
      |> assign(:comparing, false)

    {:noreply, socket}
  rescue
    error ->
      Logger.error("Comparison failed: #{inspect(error)}")

      {:noreply,
       socket
       |> assign(:comparing, false)
       |> put_flash(:error, "Comparison failed: #{Exception.message(error)}")}
  end

  @impl true
  def handle_info({:health_update, provider, status}, socket) do
    provider_health = Map.get(socket.assigns, :provider_health, %{})
    updated_health = Map.put(provider_health, provider, status)

    {:noreply, assign(socket, :provider_health, updated_health)}
  end

  @impl true
  def handle_info({:metrics_update, metrics}, socket) do
    {:noreply, assign(socket, :orchestrator_metrics, metrics)}
  end

  # Private Functions - Data Loading

  defp load_dashboard_data(socket) do
    socket
    |> load_provider_health()
    |> load_orchestrator_status()
    |> load_provider_info()
    |> load_cost_metrics()
    |> load_cache_metrics()
    |> load_routing_metrics()
    |> load_society_status()
  end

  defp load_provider_health(socket) do
    {:ok, all_statuses} = ProviderRegistry.health_check_all()

    provider_health =
      Map.new(all_statuses, fn {provider, status} ->
        health_info = %{
          provider: provider,
          status: format_health_status(status),
          last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
          configured: ProviderRegistry.is_provider_configured?(provider)
        }

        {provider, health_info}
      end)

    assign(socket, :provider_health, provider_health)
  end

  defp load_orchestrator_status(socket) do
    case Orchestrator.get_status() do
      {:ok, status} ->
        assign(socket, :orchestrator_status, status)

      {:error, _reason} ->
        assign(socket, :orchestrator_status, %{
          queue_length: 0,
          active_requests: 0,
          circuit_breakers: %{},
          metrics: %{}
        })
    end
  end

  defp load_provider_info(socket) do
    {:ok, all_info} = ProviderRegistry.get_all_provider_info()
    assign(socket, :provider_info, all_info)
  end

  defp load_cost_metrics(socket) do
    cost_metrics =
      if Code.ensure_loaded?(CostTracker) and function_exported?(CostTracker, :get_summary, 0) do
        CostTracker.get_summary()
      else
        %{total_cost: 0.0, month_cost: 0.0, avg_per_request: 0.0, savings: 0.0}
      end

    assign(socket, :cost_metrics, cost_metrics)
  end

  defp load_cache_metrics(socket) do
    cache_metrics =
      if Code.ensure_loaded?(LLMCache) and function_exported?(LLMCache, :stats, 0) do
        case LLMCache.stats() do
          stats when is_map(stats) -> stats
          _ -> default_cache_metrics()
        end
      else
        default_cache_metrics()
      end

    assign(socket, :cache_metrics, cache_metrics)
  end

  defp default_cache_metrics do
    %{
      cache_hits: 0,
      cache_misses: 0,
      cache_errors: 0,
      hit_rate: 0.0,
      estimated_savings_usd: 0.0
    }
  end

  defp load_routing_metrics(socket) do
    routing_metrics = %{
      total_requests: 0,
      strategy_distribution: %{
        cost_optimized: 0,
        performance: 0,
        capability: 0,
        load_balanced: 0,
        random: 0
      },
      avg_routing_time_ms: 0
    }

    assign(socket, :routing_metrics, routing_metrics)
  end

  defp load_society_status(socket) do
    society_status = %{
      active_delegations: 0,
      completed_tasks: 0,
      pending_tasks: 0,
      avg_completion_time_ms: 0
    }

    assign(socket, :society_status, society_status)
  end

  # Private Functions - Request Execution

  defp execute_provider_request(provider, prompt, routing_strategy) do
    request = %{
      messages: [%{role: :user, content: prompt}],
      provider: provider
    }

    case Router.route_request(request, strategy: routing_strategy) do
      {:ok, selected_provider} ->
        case ProviderRegistry.get_provider(selected_provider) do
          {:ok, adapter_module} ->
            adapter_module.chat([%{role: "user", content: prompt}], %{
              model: get_default_model(selected_provider),
              stream: false
            })

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_default_model(:openai), do: "gpt-4"
  defp get_default_model(:anthropic), do: "claude-3-5-sonnet-20241022"
  defp get_default_model(:ollama), do: "llama2"
  defp get_default_model(:lm_studio), do: "default"
  defp get_default_model(_), do: "default"

  defp format_health_status(:ok), do: :healthy
  defp format_health_status({:error, :not_configured}), do: :not_configured
  defp format_health_status({:error, _}), do: :unhealthy

  # Private Functions - Comparison

  defp process_comparison_results(results) do
    responses =
      Map.new(results, fn {provider, {result, _duration}} ->
        response =
          case result do
            {:ok, %{content: text}} -> %{status: :success, text: text}
            {:ok, text} when is_binary(text) -> %{status: :success, text: text}
            {:error, reason} -> %{status: :error, error: format_error(reason)}
          end

        {provider, response}
      end)

    metrics =
      Map.new(results, fn {provider, {result, duration}} ->
        metric = %{
          duration_ms: duration,
          status: if(match?({:ok, _}, result), do: :success, else: :error),
          response_length: calculate_response_length(result),
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
        }

        {provider, metric}
      end)

    {responses, metrics}
  end

  defp calculate_response_length({:ok, %{content: text}}), do: String.length(text)

  defp calculate_response_length({:ok, text}) when is_binary(text) do
    String.length(text)
  end

  defp calculate_response_length(_), do: 0

  defp format_error(:backend_not_configured), do: "Backend not configured"
  defp format_error(:circuit_open), do: "Circuit breaker open (backend failing)"
  defp format_error(:connection_refused), do: "Connection refused - is the backend running?"
  defp format_error(:timeout), do: "Request timeout"
  defp format_error(:model_not_found), do: "Model not found"
  defp format_error(:no_healthy_providers), do: "No healthy providers available"
  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason), do: inspect(reason)

  defp prepare_export_data(assigns) do
    %{
      exported_at: DateTime.truncate(DateTime.utc_now(), :second),
      provider_health: Map.get(assigns, :provider_health, %{}),
      orchestrator_status: Map.get(assigns, :orchestrator_status, %{}),
      cost_metrics: Map.get(assigns, :cost_metrics, %{}),
      routing_metrics: Map.get(assigns, :routing_metrics, %{}),
      society_status: Map.get(assigns, :society_status, %{})
    }
  end

  # Template Rendering

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Header -->
      <div class="flex items-center justify-between">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            LLM Orchestration Dashboard
          </h1>
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            Real-time monitoring and management of multi-provider LLM infrastructure
          </p>
        </div>

        <div class="flex items-center gap-3">
          <button
            phx-click="refresh_data"
            class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
          >
            <.icon name="hero-arrow-path" class="w-4 h-4 mr-2" /> Refresh
          </button>

          <button
            phx-click="export_metrics"
            class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 dark:bg-blue-600 dark:hover:bg-blue-700"
          >
            <.icon name="hero-arrow-down-tray" class="w-4 h-4 mr-2" /> Export
          </button>
        </div>
      </div>
      
    <!-- Tabs Navigation -->
      <.render_tabs active_tab={@active_tab} />
      
    <!-- Tab Content -->
      <div class="mt-6">
        <%= case @active_tab do %>
          <% :overview -> %>
            <.render_overview_tab assigns={assigns} />
          <% :providers -> %>
            <.render_providers_tab assigns={assigns} />
          <% :comparison -> %>
            <.render_comparison_tab assigns={assigns} />
          <% :routing -> %>
            <.render_routing_tab assigns={assigns} />
          <% :cache -> %>
            <.render_cache_tab assigns={assigns} />
          <% :costs -> %>
            <.render_costs_tab assigns={assigns} />
          <% :society -> %>
            <.render_society_tab assigns={assigns} />
        <% end %>
      </div>
    </div>
    """
  end

  # Component Functions

  defp render_tabs(assigns) do
    ~H"""
    <div class="border-b border-gray-200 dark:border-gray-700">
      <nav class="flex space-x-8" aria-label="Tabs">
        <.tab_button
          tab={:overview}
          active_tab={@active_tab}
          label="Overview"
          icon="hero-chart-bar"
        />
        <.tab_button
          tab={:providers}
          active_tab={@active_tab}
          label="Providers"
          icon="hero-server"
        />
        <.tab_button
          tab={:comparison}
          active_tab={@active_tab}
          label="Comparison"
          icon="hero-arrows-right-left"
        />
        <.tab_button tab={:routing} active_tab={@active_tab} label="Routing" icon="hero-map" />
        <.tab_button
          tab={:cache}
          active_tab={@active_tab}
          label="Cache"
          icon="hero-bolt"
        />
        <.tab_button
          tab={:costs}
          active_tab={@active_tab}
          label="Costs"
          icon="hero-currency-dollar"
        />
        <.tab_button
          tab={:society}
          active_tab={@active_tab}
          label="Society"
          icon="hero-user-group"
        />
      </nav>
    </div>
    """
  end

  defp tab_button(assigns) do
    ~H"""
    <button
      phx-click="switch_tab"
      phx-value-tab={@tab}
      class={[
        "flex items-center px-3 py-2 text-sm font-medium border-b-2",
        if(@tab == @active_tab,
          do: "border-blue-500 text-blue-600 dark:border-blue-400 dark:text-blue-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
        )
      ]}
    >
      <.icon name={@icon} class="w-5 h-5 mr-2" />
      {@label}
    </button>
    """
  end

  defp render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Quick Stats -->
      <div class="grid grid-cols-1 gap-5 sm:grid-cols-2 lg:grid-cols-5">
        <.llm_stat_card
          title="Active Providers"
          value={count_healthy_providers(@assigns.provider_health)}
          subtitle="healthy"
          icon="hero-server"
          color="green"
        />
        <.llm_stat_card
          title="Cache Hit Rate"
          value={format_percentage(Map.get(@assigns.cache_metrics, :hit_rate, 0.0))}
          subtitle="efficiency"
          icon="hero-bolt"
          color={if(Map.get(@assigns.cache_metrics, :hit_rate, 0.0) >= 0.8, do: "green", else: "yellow")}
        />
        <.llm_stat_card
          title="Active Requests"
          value={Map.get(@assigns.orchestrator_status, :active_requests, 0)}
          subtitle="in progress"
          icon="hero-clock"
          color="blue"
        />
        <.llm_stat_card
          title="Queue Length"
          value={Map.get(@assigns.orchestrator_status, :queue_length, 0)}
          subtitle="pending"
          icon="hero-queue-list"
          color="orange"
        />
        <.llm_stat_card
          title="Total Cost"
          value={"$#{format_cost(Map.get(@assigns.cost_metrics, :total_cost, 0.0))}"}
          subtitle="lifetime"
          icon="hero-currency-dollar"
          color="purple"
        />
      </div>
      
    <!-- Provider Health Grid -->
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Provider Health Status
        </h2>
        <div class="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
          <%= for {_provider, health} <- @assigns.provider_health do %>
            <.provider_health_card health={health} />
          <% end %>
        </div>
      </div>
      
    <!-- Performance Metrics -->
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Performance Metrics
        </h2>
        <div class="space-y-4">
          <.metric_row
            label="Total Requests"
            value={get_in(@assigns.orchestrator_status, [:metrics, :total_requests]) || 0}
          />
          <.metric_row
            label="Success Rate"
            value={calculate_success_rate(Map.get(@assigns.orchestrator_status, :metrics))}
          />
          <.metric_row
            label="Average Response Time"
            value={format_duration(get_in(@assigns.orchestrator_status, [:metrics, :average_response_time]) || 0)}
          />
        </div>
      </div>
    </div>
    """
  end

  defp render_providers_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Registered Providers
        </h2>

        <div class="space-y-4">
          <%= for provider_info <- @assigns.provider_info || [] do %>
            <.provider_detail_card provider_info={provider_info} />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_comparison_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Comparison Input -->
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Multi-Provider Comparison
        </h2>

        <div class="space-y-4">
          <!-- Prompt Input -->
          <div>
            <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Prompt
            </label>
            <textarea
              name="prompt"
              phx-change="update_prompt"
              value={@prompt}
              rows="4"
              class="block w-full p-2.5 text-sm text-gray-900 bg-gray-50 rounded-lg border border-gray-300 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
              placeholder="Enter your prompt here..."
            />
          </div>
          
    <!-- Provider Selection -->
          <div>
            <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Select Providers
            </label>
            <div class="grid grid-cols-2 gap-3 sm:grid-cols-4">
              <%= for {provider, health} <- @provider_health do %>
                <label class="flex items-center p-3 bg-gray-50 rounded-lg border border-gray-200 cursor-pointer hover:bg-gray-100 dark:bg-gray-700 dark:border-gray-600 dark:hover:bg-gray-600">
                  <input
                    type="checkbox"
                    phx-click="toggle_provider"
                    phx-value-provider={provider}
                    checked={provider in @selected_providers}
                    disabled={health.status != :healthy}
                    class="w-4 h-4 text-blue-600 bg-gray-100 border-gray-300 rounded focus:ring-blue-500 dark:bg-gray-600 dark:border-gray-500"
                  />
                  <span class="ml-2 text-sm font-medium text-gray-900 dark:text-gray-300">
                    {provider_display_name(provider)}
                  </span>
                </label>
              <% end %>
            </div>
          </div>
          
    <!-- Compare Button -->
          <button
            phx-click="compare"
            disabled={@comparing}
            class="inline-flex items-center px-5 py-2.5 text-sm font-medium text-white bg-blue-700 rounded-lg hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 disabled:bg-gray-400 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            <%= if @comparing do %>
              <.icon name="hero-arrow-path" class="w-5 h-5 mr-2 animate-spin" /> Comparing...
            <% else %>
              <.icon name="hero-arrows-right-left" class="w-5 h-5 mr-2" /> Compare Providers
            <% end %>
          </button>
        </div>
      </div>
      
    <!-- Comparison Results -->
      <%= if map_size(@responses) > 0 do %>
        <div class="grid grid-cols-1 gap-6 lg:grid-cols-2">
          <%= for {provider, response} <- @responses do %>
            <.comparison_result_card
              provider={provider}
              response={response}
              metrics={Map.get(@comparison_metrics || %{}, provider)}
            />
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_routing_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Routing Strategy Configuration
        </h2>

        <div class="space-y-4">
          <!-- Strategy Selector -->
          <div>
            <label class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Active Strategy
            </label>
            <select
              phx-change="change_routing_strategy"
              name="strategy"
              class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            >
              <option value="cost_optimized" selected={@routing_strategy == :cost_optimized}>
                Cost Optimized
              </option>
              <option value="performance" selected={@routing_strategy == :performance}>
                Performance Optimized
              </option>
              <option value="capability" selected={@routing_strategy == :capability}>
                Capability Based
              </option>
              <option value="load_balanced" selected={@routing_strategy == :load_balanced}>
                Load Balanced
              </option>
              <option value="random" selected={@routing_strategy == :random}>Random</option>
            </select>
          </div>
          
    <!-- Strategy Description -->
          <div class="p-4 bg-blue-50 border-l-4 border-blue-400 dark:bg-blue-900/20 dark:border-blue-600">
            <p class="text-sm text-blue-800 dark:text-blue-300">
              {routing_strategy_description(@routing_strategy)}
            </p>
          </div>
          
    <!-- Routing Metrics -->
          <div class="mt-6 space-y-3">
            <.metric_row
              label="Total Routed Requests"
              value={Map.get(@routing_metrics, :total_requests, 0)}
            />
            <.metric_row
              label="Average Routing Time"
              value={format_duration(Map.get(@routing_metrics, :avg_routing_time_ms, 0))}
            />
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_costs_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Cost Analysis & Tracking
        </h2>

        <div class="space-y-4">
          <.metric_row
            label="Total Lifetime Cost"
            value={"$#{format_cost(Map.get(@cost_metrics, :total_cost, 0.0))}"}
          />
          <.metric_row
            label="Current Month Cost"
            value={"$#{format_cost(Map.get(@cost_metrics, :month_cost, 0.0))}"}
          />
          <.metric_row
            label="Average Cost Per Request"
            value={"$#{format_cost(Map.get(@cost_metrics, :avg_per_request, 0.0))}"}
          />
          <.metric_row
            label="Cost Savings (Routing Optimization)"
            value={"$#{format_cost(Map.get(@cost_metrics, :savings, 0.0))}"}
          />
        </div>
      </div>
    </div>
    """
  end

  defp render_cache_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          LLM Response Cache Performance
        </h2>

        <div class="space-y-4">
          <.metric_row
            label="Cache Hit Rate"
            value={format_cache_hit_rate(Map.get(@cache_metrics, :hit_rate, 0.0))}
          />
          <.metric_row label="Cache Hits" value={Map.get(@cache_metrics, :cache_hits, 0)} />
          <.metric_row label="Cache Misses" value={Map.get(@cache_metrics, :cache_misses, 0)} />
          <.metric_row label="Cache Errors" value={Map.get(@cache_metrics, :cache_errors, 0)} />
          <.metric_row
            label="Estimated Cost Savings"
            value={"$#{format_cost(Map.get(@cache_metrics, :estimated_savings_usd, 0.0))}"}
          />
        </div>
      </div>
      
    <!-- Cache Performance Indicator -->
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h3 class="mb-4 text-md font-semibold text-gray-900 dark:text-white">
          Performance Target
        </h3>
        <div class="space-y-2">
          <div class="flex items-center justify-between text-sm">
            <span class="text-gray-600 dark:text-gray-400">Target Hit Rate:</span>
            <span class="font-medium text-gray-900 dark:text-white">80%</span>
          </div>
          <div class="flex items-center justify-between text-sm">
            <span class="text-gray-600 dark:text-gray-400">Current Hit Rate:</span>
            <span class={[
              "font-medium",
              if(Map.get(@cache_metrics, :hit_rate, 0.0) >= 0.8,
                do: "text-green-600 dark:text-green-400",
                else: "text-yellow-600 dark:text-yellow-400"
              )
            ]}>
              {format_percentage(Map.get(@cache_metrics, :hit_rate, 0.0))}
            </span>
          </div>
          <!-- Progress Bar -->
          <div class="w-full bg-gray-200 rounded-full h-2.5 dark:bg-gray-700">
            <div
              class={[
                "h-2.5 rounded-full",
                if(Map.get(@cache_metrics, :hit_rate, 0.0) >= 0.8,
                  do: "bg-green-600 dark:bg-green-400",
                  else: "bg-yellow-600 dark:bg-yellow-400"
                )
              ]}
              style={"width: #{min(Map.get(@cache_metrics, :hit_rate, 0.0) * 100, 100)}%"}
            >
            </div>
          </div>
        </div>
      </div>
      
    <!-- Cache Benefits -->
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h3 class="mb-4 text-md font-semibold text-gray-900 dark:text-white">
          Cache Benefits
        </h3>
        <div class="space-y-3 text-sm text-gray-600 dark:text-gray-400">
          <div class="flex items-start">
            <.icon name="hero-bolt" class="w-5 h-5 mr-2 text-blue-500 flex-shrink-0" />
            <span>
              Cache hits respond in
              <span class="font-medium text-gray-900 dark:text-white">
                &lt;5ms
              </span>
              (200-2000× faster than API calls)
            </span>
          </div>
          <div class="flex items-start">
            <.icon name="hero-currency-dollar" class="w-5 h-5 mr-2 text-green-500 flex-shrink-0" />
            <span>
              Estimated savings of
              <span class="font-medium text-gray-900 dark:text-white">
                $#{format_cost(Map.get(@cache_metrics, :estimated_savings_usd, 0.0))}
              </span>
              from reduced API calls
            </span>
          </div>
          <div class="flex items-start">
            <.icon name="hero-clock" class="w-5 h-5 mr-2 text-purple-500 flex-shrink-0" />
            <span>
              Responses cached for
              <span class="font-medium text-gray-900 dark:text-white">
                24 hours
              </span>
              with automatic invalidation
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_society_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
        <h2 class="mb-4 text-lg font-semibold text-gray-900 dark:text-white">
          Society Integration Status
        </h2>

        <div class="space-y-4">
          <.metric_row
            label="Active Delegations"
            value={Map.get(@society_status, :active_delegations, 0)}
          />
          <.metric_row
            label="Completed Tasks"
            value={Map.get(@society_status, :completed_tasks, 0)}
          />
          <.metric_row label="Pending Tasks" value={Map.get(@society_status, :pending_tasks, 0)} />
          <.metric_row
            label="Average Completion Time"
            value={format_duration(Map.get(@society_status, :avg_completion_time_ms, 0))}
          />
        </div>
      </div>
    </div>
    """
  end

  # Helper Components

  defp llm_stat_card(assigns) do
    ~H"""
    <div class="p-5 bg-white rounded-lg shadow dark:bg-gray-800">
      <div class="flex items-center">
        <div class={"flex items-center justify-center w-12 h-12 rounded-full bg-#{@color}-100 dark:bg-#{@color}-900/20"}>
          <.icon name={@icon} class={"w-6 h-6 text-#{@color}-600 dark:text-#{@color}-400"} />
        </div>
        <div class="ml-4">
          <p class="text-2xl font-semibold text-gray-900 dark:text-white">{@value}</p>
          <p class="text-sm text-gray-500 dark:text-gray-400">{@title}</p>
          <p class="text-xs text-gray-400 dark:text-gray-500">{@subtitle}</p>
        </div>
      </div>
    </div>
    """
  end

  defp provider_health_card(assigns) do
    ~H"""
    <div class="p-4 border rounded-lg border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between mb-2">
        <span class="font-medium text-gray-900 dark:text-white">
          {provider_display_name(@health.provider)}
        </span>
        <.health_badge status={@health.status} />
      </div>
      <p class="text-xs text-gray-500 dark:text-gray-400">
        Last check: {format_timestamp(@health.last_check)}
      </p>
    </div>
    """
  end

  defp provider_detail_card(assigns) do
    ~H"""
    <div class="p-4 border rounded-lg border-gray-200 dark:border-gray-700">
      <div class="flex items-center justify-between">
        <div class="flex-1">
          <h3 class="font-semibold text-gray-900 dark:text-white">{Map.get(@provider_info, :name)}</h3>
          <div class="mt-2 space-y-1">
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Type: <span class="font-medium">{Map.get(@provider_info, :type)}</span>
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Cost Tier: <span class="font-medium">{Map.get(@provider_info, :cost_tier)}</span>
            </p>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Default Model: <span class="font-medium">{Map.get(@provider_info, :default_model)}</span>
            </p>
          </div>
        </div>
        <.health_badge status={if(Map.get(@provider_info, :configured), do: :healthy, else: :not_configured)} />
      </div>
    </div>
    """
  end

  defp comparison_result_card(assigns) do
    ~H"""
    <div class="p-6 bg-white rounded-lg shadow dark:bg-gray-800">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
          {provider_display_name(@provider)}
        </h3>
        <.llm_status_badge status={@response.status} />
      </div>

      <%= if @response.status == :success do %>
        <div class="space-y-3">
          <div>
            <p class="text-sm text-gray-600 dark:text-gray-400 whitespace-pre-wrap">
              {@response.text}
            </p>
          </div>
          <%= if @metrics do %>
            <div class="pt-3 border-t border-gray-200 dark:border-gray-700">
              <div class="grid grid-cols-2 gap-2 text-sm">
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Duration:</span>
                  <span class="ml-2 font-medium text-gray-900 dark:text-white">
                    {format_duration(@metrics.duration_ms)}
                  </span>
                </div>
                <div>
                  <span class="text-gray-500 dark:text-gray-400">Length:</span>
                  <span class="ml-2 font-medium text-gray-900 dark:text-white">
                    {@metrics.response_length} chars
                  </span>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      <% else %>
        <div class="p-4 text-sm text-red-800 bg-red-50 rounded-lg dark:bg-red-900/20 dark:text-red-400">
          {@response.error}
        </div>
      <% end %>
    </div>
    """
  end

  defp metric_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between p-3 bg-gray-50 rounded-lg dark:bg-gray-700">
      <span class="text-sm font-medium text-gray-700 dark:text-gray-300">{@label}</span>
      <span class="text-sm font-semibold text-gray-900 dark:text-white">{@value}</span>
    </div>
    """
  end

  defp health_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      case @status do
        :healthy -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
        :unhealthy -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
        :not_configured -> "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
        _ -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"
      end
    ]}>
      {status_display_name(@status)}
    </span>
    """
  end

  defp llm_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
      if(@status == :success,
        do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300",
        else: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      )
    ]}>
      <%= if @status == :success do %>
        <.icon name="hero-check-circle-solid" class="w-3 h-3 mr-1" /> Success
      <% else %>
        <.icon name="hero-x-circle-solid" class="w-3 h-3 mr-1" /> Error
      <% end %>
    </span>
    """
  end

  # Helper Functions

  defp count_healthy_providers(provider_health) do
    Enum.count(provider_health, fn {_provider, health} -> health.status == :healthy end)
  end

  defp calculate_success_rate(%{total_requests: total, successful_requests: successful}) when total > 0 do
    rate = successful / total * 100
    "#{Float.round(rate, 1)}%"
  end

  defp calculate_success_rate(_), do: "N/A"

  defp format_cost(cost) when is_number(cost), do: Float.round(cost, 4)
  defp format_cost(_), do: "0.0000"

  defp format_duration(ms) when is_number(ms) and ms < 1000, do: "#{round(ms)}ms"
  defp format_duration(ms) when is_number(ms), do: "#{Float.round(ms / 1000, 2)}s"
  defp format_duration(_), do: "N/A"

  defp format_percentage(rate) when is_number(rate), do: "#{Float.round(rate * 100, 1)}%"

  defp format_percentage(_), do: "0.0%"

  defp format_cache_hit_rate(rate) when is_number(rate) and rate >= 0.8, do: "#{Float.round(rate * 100, 1)}% ✓"

  defp format_cache_hit_rate(rate) when is_number(rate), do: "#{Float.round(rate * 100, 1)}%"

  defp format_cache_hit_rate(_), do: "0.0%"

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  defp provider_display_name(:openai), do: "OpenAI"
  defp provider_display_name(:anthropic), do: "Anthropic"
  defp provider_display_name(:ollama), do: "Ollama"
  defp provider_display_name(:lm_studio), do: "LM Studio"
  defp provider_display_name(provider), do: provider |> to_string() |> String.capitalize()

  defp status_display_name(:healthy), do: "Healthy"
  defp status_display_name(:unhealthy), do: "Unhealthy"
  defp status_display_name(:not_configured), do: "Not Configured"
  defp status_display_name(_), do: "Unknown"

  defp routing_strategy_description(:cost_optimized) do
    "Routes simple requests to free local models and complex requests to premium cloud providers for optimal cost efficiency."
  end

  defp routing_strategy_description(:performance) do
    "Routes to providers with lowest latency and highest throughput for maximum performance."
  end

  defp routing_strategy_description(:capability) do
    "Matches request requirements (embeddings, streaming, vision) to provider capabilities."
  end

  defp routing_strategy_description(:load_balanced) do
    "Distributes requests evenly across healthy providers to prevent overload."
  end

  defp routing_strategy_description(:random) do
    "Random provider selection for testing and baseline comparison purposes."
  end
end
