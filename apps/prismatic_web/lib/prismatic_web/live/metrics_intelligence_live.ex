defmodule PrismaticWeb.MetricsIntelligenceLive do
  @moduledoc """
  Advanced Metrics Intelligence Dashboard with 3NL and NABLA Integration.

  ## Overview

  This LiveView provides an interactive, AI-powered metrics dashboard that
  demonstrates the future of metrics systems through:

  - Real-time 3NL analysis (Logic, Neural, Linguistic layers)
  - NABLA epistemic processing with uncertainty visualization
  - AI-powered natural language metric queries
  - Interactive metric exploration with autocomplete
  - Live anomaly detection and alerting
  - Gradient-based optimization recommendations

  ## Features

  1. **Interactive Query Interface**
     - Natural language metric queries
     - Smart autocomplete suggestions
     - Query history and favorites

  2. **Real-time Analysis Dashboard**
     - Live metric visualization with Chart.js
     - Uncertainty bands and confidence intervals
     - Anomaly highlighting

  3. **3NL Intelligence Panel**
     - L1 Logic: Pattern detection visualization
     - L2 Neural: ML analysis results
     - L3 Linguistic: Natural language insights

  4. **NABLA Epistemic Status**
     - Uncertainty quantification display
     - Belief state visualization
     - Axiom compliance status
     - Improvement gradient direction

  5. **Developer Experience**
     - Dark mode support
     - Mobile responsive design
     - Accessibility compliant (WCAG 2.1)
     - Smooth animations and transitions
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Metrics.HistoryManager
  alias PrismaticWeb.Metrics.NablaInfinityEngine
  alias PrismaticWeb.Metrics.ThreeNLEngine

  @refresh_interval 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "metrics_intelligence")
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Metrics Intelligence")
      |> assign(:selected_metric, nil)
      |> assign(:available_metrics, get_available_metrics())
      |> assign(:query_input, "")
      |> assign(:query_result, nil)
      |> assign(:analysis_result, nil)
      |> assign(:nabla_state, nil)
      |> assign(:three_nl_state, nil)
      |> assign(:loading, false)
      |> assign(:error, nil)
      |> assign(:dark_mode, true)
      |> assign(:last_updated, DateTime.utc_now())
      |> assign(:query_history, [])
      |> assign(:suggestions, [])

    {:ok, socket}
  end

  @impl true
  def handle_event("select_metric", %{"metric" => metric_name}, socket) do
    socket =
      socket
      # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
      |> assign(:selected_metric, PrismaticSafety.AtomSafety.safe_to_atom!(metric_name, :metric_names, :unknown_metric))
      |> assign(:loading, true)

    send(
      self(),
      {:analyze_metric, PrismaticSafety.AtomSafety.safe_to_atom!(metric_name, :metric_names, :unknown_metric)}
    )

    {:noreply, socket}
  end

  @impl true
  def handle_event("submit_query", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:query_input, query)
      |> assign(:loading, true)
      |> update(:query_history, &[query | Enum.take(&1, 9)])

    send(self(), {:process_query, query})

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_query_input", %{"value" => value}, socket) do
    suggestions = generate_suggestions(value, socket.assigns.available_metrics)

    {:noreply, assign(socket, query_input: value, suggestions: suggestions)}
  end

  @impl true
  def handle_event("apply_suggestion", %{"suggestion" => suggestion}, socket) do
    socket =
      socket
      |> assign(:query_input, suggestion)
      |> assign(:suggestions, [])

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_dark_mode", _, socket) do
    {:noreply, assign(socket, dark_mode: !socket.assigns.dark_mode)}
  end

  @impl true
  def handle_event("refresh", _, socket) do
    if socket.assigns.selected_metric do
      send(self(), {:analyze_metric, socket.assigns.selected_metric})
    end

    {:noreply, assign(socket, loading: true)}
  end

  @impl true
  def handle_event("clear_error", _, socket) do
    {:noreply, assign(socket, error: nil)}
  end

  @impl true
  def handle_info({:analyze_metric, metric_name}, socket) do
    socket =
      case perform_full_analysis(metric_name) do
        {:ok, result} ->
          socket
          |> assign(:analysis_result, result.analysis)
          |> assign(:nabla_state, result.nabla)
          |> assign(:three_nl_state, result.three_nl)
          |> assign(:loading, false)
          |> assign(:last_updated, DateTime.utc_now())
          |> assign(:error, nil)

        {:error, reason} ->
          socket
          |> assign(:loading, false)
          |> assign(:error, "Analysis failed: #{inspect(reason)}")
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:process_query, query}, socket) do
    socket =
      case process_natural_language_query(query) do
        {:ok, result} ->
          socket
          |> assign(:query_result, result)
          |> assign(:loading, false)
          |> assign(:error, nil)

        {:error, reason} ->
          socket
          |> assign(:loading, false)
          |> assign(:error, "Query failed: #{inspect(reason)}")
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()

    if socket.assigns.selected_metric do
      send(self(), {:analyze_metric, socket.assigns.selected_metric})
    end

    {:noreply, socket}
  end

  @impl true
  def handle_info({:metrics_update, _update}, socket) do
    socket = assign(socket, available_metrics: get_available_metrics())
    {:noreply, socket}
  end

  ## Render

  @impl true
  def render(assigns) do
    ~H"""
    <div class={["min-h-screen transition-colors duration-300", @dark_mode && "bg-gray-900", !@dark_mode && "bg-gray-100"]}>
      <!-- Header -->
      <header class={[
        "sticky top-0 z-50 border-b",
        @dark_mode && "bg-gray-800 border-gray-700",
        !@dark_mode && "bg-white border-gray-200"
      ]}>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between h-16">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                <span class={["text-2xl font-bold", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
                  Metrics Intelligence
                </span>
              </div>
              <div class="ml-4">
                <span class={["text-sm", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                  3NL + NABLA Powered
                </span>
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <!-- Last Updated -->
              <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                Updated: {Calendar.strftime(@last_updated, "%H:%M:%S")}
              </span>
              
    <!-- Refresh Button -->
              <button
                phx-click="refresh"
                class={[
                  "p-2 rounded-lg transition-colors",
                  @dark_mode && "hover:bg-gray-700 text-gray-300",
                  !@dark_mode && "hover:bg-gray-100 text-gray-600"
                ]}
                disabled={@loading}
              >
                <svg class={["w-5 h-5", @loading && "animate-spin"]} fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
              </button>
              
    <!-- Dark Mode Toggle -->
              <button
                phx-click="toggle_dark_mode"
                class={[
                  "p-2 rounded-lg transition-colors",
                  @dark_mode && "hover:bg-gray-700 text-yellow-400",
                  !@dark_mode && "hover:bg-gray-100 text-gray-600"
                ]}
              >
                <%= if @dark_mode do %>
                  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M10 2a1 1 0 011 1v1a1 1 0 11-2 0V3a1 1 0 011-1zm4 8a4 4 0 11-8 0 4 4 0 018 0zm-.464 4.95l.707.707a1 1 0 001.414-1.414l-.707-.707a1 1 0 00-1.414 1.414zm2.12-10.607a1 1 0 010 1.414l-.706.707a1 1 0 11-1.414-1.414l.707-.707a1 1 0 011.414 0zM17 11a1 1 0 100-2h-1a1 1 0 100 2h1zm-7 4a1 1 0 011 1v1a1 1 0 11-2 0v-1a1 1 0 011-1zM5.05 6.464A1 1 0 106.465 5.05l-.708-.707a1 1 0 00-1.414 1.414l.707.707zm1.414 8.486l-.707.707a1 1 0 01-1.414-1.414l.707-.707a1 1 0 011.414 1.414zM4 11a1 1 0 100-2H3a1 1 0 000 2h1z"
                      clip-rule="evenodd"
                    />
                  </svg>
                <% else %>
                  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                    <path d="M17.293 13.293A8 8 0 016.707 2.707a8.001 8.001 0 1010.586 10.586z" />
                  </svg>
                <% end %>
              </button>
            </div>
          </div>
        </div>
      </header>
      
    <!-- Error Banner -->
      <%= if @error do %>
        <div class="bg-red-500 text-white px-4 py-3">
          <div class="max-w-7xl mx-auto flex items-center justify-between">
            <span>{@error}</span>
            <button phx-click="clear_error" class="text-white hover:text-red-100">
              <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
              </svg>
            </button>
          </div>
        </div>
      <% end %>

      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Query Interface -->
        <.query_interface
          query_input={@query_input}
          suggestions={@suggestions}
          query_result={@query_result}
          query_history={@query_history}
          dark_mode={@dark_mode}
          loading={@loading}
        />
        
    <!-- Metric Selector -->
        <.metric_selector
          available_metrics={@available_metrics}
          selected_metric={@selected_metric}
          dark_mode={@dark_mode}
        />
        
    <!-- Analysis Results Grid -->
        <%= if @selected_metric do %>
          <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mt-8">
            <!-- 3NL Intelligence Panel -->
            <.three_nl_panel
              three_nl_state={@three_nl_state}
              dark_mode={@dark_mode}
              loading={@loading}
            />
            
    <!-- NABLA Epistemic Panel -->
            <.nabla_panel
              nabla_state={@nabla_state}
              dark_mode={@dark_mode}
              loading={@loading}
            />
          </div>
          
    <!-- Detailed Analysis -->
          <%= if @analysis_result do %>
            <.analysis_details
              analysis={@analysis_result}
              dark_mode={@dark_mode}
            />
          <% end %>
        <% else %>
          <.empty_state dark_mode={@dark_mode} />
        <% end %>
      </main>
    </div>
    """
  end

  ## Components

  attr :query_input, :string, required: true
  attr :suggestions, :list, required: true
  attr :query_result, :any, required: true
  attr :query_history, :list, required: true
  attr :dark_mode, :boolean, required: true
  attr :loading, :boolean, required: true

  defp query_interface(assigns) do
    ~H"""
    <div class={["rounded-xl p-6 mb-6 transition-colors", @dark_mode && "bg-gray-800", !@dark_mode && "bg-white shadow-lg"]}>
      <h2 class={["text-lg font-semibold mb-4", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
        AI-Powered Metric Query
      </h2>

      <form phx-submit="submit_query" class="relative">
        <div class="flex gap-4">
          <div class="flex-1 relative">
            <input
              type="text"
              name="query"
              value={@query_input}
              phx-keyup="update_query_input"
              phx-debounce={300}
              placeholder="Ask about your metrics... (e.g., 'Why is latency increasing?')"
              class={[
                "w-full px-4 py-3 rounded-lg border transition-colors focus:ring-2 focus:ring-blue-500 focus:border-transparent",
                @dark_mode && "bg-gray-700 border-gray-600 text-white placeholder-gray-400",
                !@dark_mode && "bg-gray-50 border-gray-300 text-gray-900 placeholder-gray-500"
              ]}
            />
            
    <!-- Autocomplete Suggestions -->
            <%= if @suggestions != [] do %>
              <div class={[
                "absolute z-10 w-full mt-1 rounded-lg border max-h-60 overflow-auto",
                @dark_mode && "bg-gray-700 border-gray-600",
                !@dark_mode && "bg-white border-gray-200 shadow-lg"
              ]}>
                <%= for suggestion <- @suggestions do %>
                  <button
                    type="button"
                    phx-click="apply_suggestion"
                    phx-value-suggestion={suggestion}
                    class={[
                      "w-full px-4 py-2 text-left transition-colors",
                      @dark_mode && "hover:bg-gray-600 text-gray-200",
                      !@dark_mode && "hover:bg-gray-100 text-gray-700"
                    ]}
                  >
                    {suggestion}
                  </button>
                <% end %>
              </div>
            <% end %>
          </div>

          <button
            type="submit"
            disabled={@loading}
            class={[
              "px-6 py-3 rounded-lg font-medium transition-all",
              "bg-gradient-to-r from-blue-500 to-purple-600 hover:from-blue-600 hover:to-purple-700",
              "text-white shadow-lg hover:shadow-xl",
              @loading && "opacity-50 cursor-not-allowed"
            ]}
          >
            <%= if @loading do %>
              <svg class="w-5 h-5 animate-spin" fill="none" viewBox="0 0 24 24">
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
            <% else %>
              Ask
            <% end %>
          </button>
        </div>
      </form>
      
    <!-- Query Result -->
      <%= if @query_result do %>
        <div class={["mt-4 p-4 rounded-lg", @dark_mode && "bg-gray-700", !@dark_mode && "bg-blue-50"]}>
          <div class="flex items-start gap-3">
            <div class={[
              "flex-shrink-0 w-8 h-8 rounded-full flex items-center justify-center",
              @dark_mode && "bg-blue-600",
              !@dark_mode && "bg-blue-500"
            ]}>
              <svg class="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
            </div>
            <div class="flex-1">
              <p class={["text-sm", @dark_mode && "text-gray-200", !@dark_mode && "text-gray-700"]}>
                {@query_result.answer}
              </p>
              <div class="mt-2 flex items-center gap-4">
                <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                  Confidence: {Float.round(@query_result.confidence * 100, 1)}%
                </span>
                <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                  Intent: {@query_result.intent}
                </span>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Query History -->
      <%= if @query_history != [] do %>
        <div class="mt-4">
          <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
            Recent queries:
          </span>
          <div class="flex flex-wrap gap-2 mt-2">
            <%= for query <- Enum.take(@query_history, 5) do %>
              <button
                phx-click="submit_query"
                phx-value-query={query}
                class={[
                  "px-3 py-1 rounded-full text-xs transition-colors",
                  @dark_mode && "bg-gray-700 text-gray-300 hover:bg-gray-600",
                  !@dark_mode && "bg-gray-200 text-gray-600 hover:bg-gray-300"
                ]}
              >
                {query}
              </button>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  attr :available_metrics, :list, required: true
  attr :selected_metric, :any, required: true
  attr :dark_mode, :boolean, required: true

  defp metric_selector(assigns) do
    ~H"""
    <div class={["rounded-xl p-6 transition-colors", @dark_mode && "bg-gray-800", !@dark_mode && "bg-white shadow-lg"]}>
      <h2 class={["text-lg font-semibold mb-4", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
        Select Metric for Analysis
      </h2>

      <div class="flex flex-wrap gap-3">
        <%= for metric <- @available_metrics do %>
          <button
            phx-click="select_metric"
            phx-value-metric={metric}
            class={[
              "px-4 py-2 rounded-lg font-medium transition-all",
              @selected_metric == metric && "bg-gradient-to-r from-blue-500 to-purple-600 text-white shadow-lg",
              @selected_metric != metric && @dark_mode && "bg-gray-700 text-gray-300 hover:bg-gray-600",
              @selected_metric != metric && !@dark_mode && "bg-gray-100 text-gray-700 hover:bg-gray-200"
            ]}
          >
            {humanize_metric(metric)}
          </button>
        <% end %>

        <%= if @available_metrics == [] do %>
          <span class={["text-sm", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
            No metrics available. Start collecting data to see metrics here.
          </span>
        <% end %>
      </div>
    </div>
    """
  end

  attr :three_nl_state, :any, required: true
  attr :dark_mode, :boolean, required: true
  attr :loading, :boolean, required: true

  defp three_nl_panel(assigns) do
    ~H"""
    <div class={["rounded-xl p-6 transition-colors", @dark_mode && "bg-gray-800", !@dark_mode && "bg-white shadow-lg"]}>
      <div class="flex items-center justify-between mb-4">
        <h3 class={["text-lg font-semibold", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
          3NL Intelligence
        </h3>
        <span class={[
          "text-xs px-2 py-1 rounded-full",
          @dark_mode && "bg-purple-900 text-purple-300",
          !@dark_mode && "bg-purple-100 text-purple-700"
        ]}>
          3 Layers Active
        </span>
      </div>

      <%= if @loading do %>
        <.loading_skeleton dark_mode={@dark_mode} />
      <% else %>
        <%= if @three_nl_state do %>
          <!-- Layer Status -->
          <div class="space-y-4">
            <!-- L1 Logic -->
            <div class={["p-4 rounded-lg", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-50"]}>
              <div class="flex items-center gap-2 mb-2">
                <div class="w-3 h-3 rounded-full bg-blue-500"></div>
                <span class={["font-medium", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>L1 Logic</span>
                <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                  Pattern Matching
                </span>
              </div>
              <%= if @three_nl_state.l1 do %>
                <div class={["text-sm", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
                  <p>Patterns detected: {length(@three_nl_state.l1.patterns || [])}</p>
                  <p>Rules triggered: {length(@three_nl_state.l1.rules || [])}</p>
                </div>
              <% end %>
            </div>
            
    <!-- L2 Neural -->
            <div class={["p-4 rounded-lg", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-50"]}>
              <div class="flex items-center gap-2 mb-2">
                <div class="w-3 h-3 rounded-full bg-green-500"></div>
                <span class={["font-medium", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>L2 Neural</span>
                <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                  ML Analysis
                </span>
              </div>
              <%= if @three_nl_state.l2 do %>
                <div class={["text-sm", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
                  <p>Anomalies detected: {length(@three_nl_state.l2.anomalies || [])}</p>
                  <p>Forecast confidence: {Float.round((@three_nl_state.l2.forecast_confidence || 0) * 100, 1)}%</p>
                </div>
              <% end %>
            </div>
            
    <!-- L3 Linguistic -->
            <div class={["p-4 rounded-lg", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-50"]}>
              <div class="flex items-center gap-2 mb-2">
                <div class="w-3 h-3 rounded-full bg-yellow-500"></div>
                <span class={["font-medium", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
                  L3 Linguistic
                </span>
                <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                  NLP Insights
                </span>
              </div>
              <%= if @three_nl_state.l3 do %>
                <div class={["text-sm", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
                  <%= for insight <- Enum.take(@three_nl_state.l3.insights || [], 2) do %>
                    <p class="mb-1">{insight}</p>
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Overall Confidence -->
          <div class="mt-4 pt-4 border-t border-gray-600">
            <div class="flex items-center justify-between">
              <span class={["text-sm", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
                Overall Confidence
              </span>
              <span class={["font-mono font-bold", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
                {Float.round((@three_nl_state.overall_confidence || 0) * 100, 1)}%
              </span>
            </div>
            <div class={["w-full h-2 rounded-full mt-2", @dark_mode && "bg-gray-600", !@dark_mode && "bg-gray-200"]}>
              <div
                class="h-2 rounded-full bg-gradient-to-r from-blue-500 to-purple-600 transition-all duration-500"
                style={"width: #{(@three_nl_state.overall_confidence || 0) * 100}%"}
              >
              </div>
            </div>
          </div>
        <% else %>
          <.no_data_state dark_mode={@dark_mode} message="No 3NL analysis available" />
        <% end %>
      <% end %>
    </div>
    """
  end

  attr :nabla_state, :any, required: true
  attr :dark_mode, :boolean, required: true
  attr :loading, :boolean, required: true

  defp nabla_panel(assigns) do
    ~H"""
    <div class={["rounded-xl p-6 transition-colors", @dark_mode && "bg-gray-800", !@dark_mode && "bg-white shadow-lg"]}>
      <div class="flex items-center justify-between mb-4">
        <h3 class={["text-lg font-semibold", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
          NABLA Epistemic Status
        </h3>
        <span class={[
          "text-xs px-2 py-1 rounded-full",
          @dark_mode && "bg-green-900 text-green-300",
          !@dark_mode && "bg-green-100 text-green-700"
        ]}>
          Certainty Engine
        </span>
      </div>

      <%= if @loading do %>
        <.loading_skeleton dark_mode={@dark_mode} />
      <% else %>
        <%= if @nabla_state do %>
          <!-- Epistemic State -->
          <div class={["p-4 rounded-lg mb-4", epistemic_state_bg(@nabla_state.epistemic_state, @dark_mode)]}>
            <div class="flex items-center gap-3">
              <.epistemic_icon state={@nabla_state.epistemic_state} />
              <div>
                <span class={["font-medium", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
                  {format_epistemic_state(@nabla_state.epistemic_state)}
                </span>
                <p class={["text-xs mt-1", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
                  {epistemic_state_description(@nabla_state.epistemic_state)}
                </p>
              </div>
            </div>
          </div>
          
    <!-- Uncertainty Breakdown -->
          <div class="space-y-3">
            <h4 class={["text-sm font-medium", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-700"]}>
              Uncertainty Breakdown
            </h4>

            <.uncertainty_bar
              label="Epistemic (Knowledge)"
              value={@nabla_state.uncertainty.epistemic}
              color="blue"
              dark_mode={@dark_mode}
            />

            <.uncertainty_bar
              label="Aleatoric (Data Noise)"
              value={@nabla_state.uncertainty.aleatoric}
              color="purple"
              dark_mode={@dark_mode}
            />

            <.uncertainty_bar
              label="Total Uncertainty"
              value={@nabla_state.uncertainty.total}
              color="red"
              dark_mode={@dark_mode}
            />
          </div>
          
    <!-- Gradient Direction -->
          <%= if @nabla_state.gradient do %>
            <div class={["mt-4 p-4 rounded-lg", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-50"]}>
              <h4 class={["text-sm font-medium mb-2", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-700"]}>
                Improvement Gradient
              </h4>
              <div class="flex items-center gap-2">
                <.gradient_arrow direction={@nabla_state.gradient.direction} />
                <span class={["text-sm", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
                  {format_gradient(@nabla_state.gradient)}
                </span>
              </div>
            </div>
          <% end %>
          
    <!-- Axiom Compliance -->
          <%= if @nabla_state.axiom_compliance do %>
            <div class="mt-4 pt-4 border-t border-gray-600">
              <h4 class={["text-sm font-medium mb-2", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-700"]}>
                Axiom Compliance
              </h4>
              <div class="flex flex-wrap gap-2">
                <%= for {axiom, status} <- @nabla_state.axiom_compliance do %>
                  <span class={[
                    "px-2 py-1 rounded text-xs",
                    status && @dark_mode && "bg-green-900 text-green-300",
                    status && !@dark_mode && "bg-green-100 text-green-700",
                    !status && @dark_mode && "bg-red-900 text-red-300",
                    !status && !@dark_mode && "bg-red-100 text-red-700"
                  ]}>
                    {format_axiom(axiom)}
                  </span>
                <% end %>
              </div>
            </div>
          <% end %>
        <% else %>
          <.no_data_state dark_mode={@dark_mode} message="No NABLA analysis available" />
        <% end %>
      <% end %>
    </div>
    """
  end

  attr :analysis, :any, required: true
  attr :dark_mode, :boolean, required: true

  defp analysis_details(assigns) do
    ~H"""
    <div class={["rounded-xl p-6 mt-6 transition-colors", @dark_mode && "bg-gray-800", !@dark_mode && "bg-white shadow-lg"]}>
      <h3 class={["text-lg font-semibold mb-4", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
        Detailed Analysis
      </h3>

      <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
        <.metric_stat_card
          label="Mean Value"
          value={format_number(@analysis.mean.value)}
          ci_lower={format_number(@analysis.mean.ci_lower)}
          ci_upper={format_number(@analysis.mean.ci_upper)}
          dark_mode={@dark_mode}
        />
        <.metric_stat_card
          label="Median"
          value={format_number(@analysis.median)}
          dark_mode={@dark_mode}
        />
        <.metric_stat_card
          label="Std Deviation"
          value={format_number(@analysis.std_dev)}
          dark_mode={@dark_mode}
        />
        <.metric_stat_card
          label="Sample Size"
          value={@analysis.sample_size}
          dark_mode={@dark_mode}
        />
      </div>
      
    <!-- Recommendations -->
      <%= if @analysis.recommendations && @analysis.recommendations != [] do %>
        <div class="mt-6">
          <h4 class={["text-sm font-medium mb-3", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-700"]}>
            Recommendations
          </h4>
          <ul class="space-y-2">
            <%= for recommendation <- @analysis.recommendations do %>
              <li class="flex items-start gap-2">
                <svg class="w-5 h-5 text-green-500 flex-shrink-0 mt-0.5" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class={["text-sm", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
                  {recommendation}
                </span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
    </div>
    """
  end

  attr :dark_mode, :boolean, required: true

  defp empty_state(assigns) do
    ~H"""
    <div class={["rounded-xl p-12 text-center mt-8", @dark_mode && "bg-gray-800", !@dark_mode && "bg-white shadow-lg"]}>
      <svg
        class={["w-16 h-16 mx-auto mb-4", @dark_mode && "text-gray-600", !@dark_mode && "text-gray-300"]}
        fill="none"
        stroke="currentColor"
        viewBox="0 0 24 24"
      >
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="1.5"
          d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
        />
      </svg>
      <h3 class={["text-lg font-medium mb-2", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
        Select a Metric to Begin
      </h3>
      <p class={["text-sm", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
        Choose a metric from above or ask a question to start your analysis journey.
      </p>
    </div>
    """
  end

  attr :dark_mode, :boolean, required: true

  defp loading_skeleton(assigns) do
    ~H"""
    <div class="animate-pulse space-y-3">
      <div class={["h-4 rounded w-3/4", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-200"]}></div>
      <div class={["h-4 rounded w-1/2", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-200"]}></div>
      <div class={["h-4 rounded w-5/6", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-200"]}></div>
    </div>
    """
  end

  attr :dark_mode, :boolean, required: true
  attr :message, :string, required: true

  defp no_data_state(assigns) do
    ~H"""
    <div class={["text-center py-8", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
      <svg class="w-12 h-12 mx-auto mb-3 opacity-50" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path
          stroke-linecap="round"
          stroke-linejoin="round"
          stroke-width="1.5"
          d="M20 13V6a2 2 0 00-2-2H6a2 2 0 00-2 2v7m16 0v5a2 2 0 01-2 2H6a2 2 0 01-2-2v-5m16 0h-2.586a1 1 0 00-.707.293l-2.414 2.414a1 1 0 01-.707.293h-3.172a1 1 0 01-.707-.293l-2.414-2.414A1 1 0 006.586 13H4"
        />
      </svg>
      <p class="text-sm">{@message}</p>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :float, required: true
  attr :color, :string, required: true
  attr :dark_mode, :boolean, required: true

  defp uncertainty_bar(assigns) do
    color_class =
      case assigns.color do
        "blue" -> "from-blue-400 to-blue-600"
        "purple" -> "from-purple-400 to-purple-600"
        "red" -> "from-red-400 to-red-600"
        _ -> "from-gray-400 to-gray-600"
      end

    assigns = assign(assigns, :color_class, color_class)

    ~H"""
    <div>
      <div class="flex items-center justify-between mb-1">
        <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
          {@label}
        </span>
        <span class={["text-xs font-mono", @dark_mode && "text-gray-300", !@dark_mode && "text-gray-600"]}>
          {Float.round(@value * 100, 1)}%
        </span>
      </div>
      <div class={["w-full h-1.5 rounded-full", @dark_mode && "bg-gray-600", !@dark_mode && "bg-gray-200"]}>
        <div
          class={"h-1.5 rounded-full bg-gradient-to-r #{@color_class} transition-all duration-500"}
          style={"width: #{@value * 100}%"}
        >
        </div>
      </div>
    </div>
    """
  end

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :ci_lower, :any, default: nil
  attr :ci_upper, :any, default: nil
  attr :dark_mode, :boolean, required: true

  defp metric_stat_card(assigns) do
    ~H"""
    <div class={["p-4 rounded-lg", @dark_mode && "bg-gray-700", !@dark_mode && "bg-gray-50"]}>
      <span class={["text-xs", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
        {@label}
      </span>
      <p class={["text-xl font-bold mt-1", @dark_mode && "text-white", !@dark_mode && "text-gray-900"]}>
        {@value}
      </p>
      <%= if @ci_lower && @ci_upper do %>
        <p class={["text-xs mt-1", @dark_mode && "text-gray-400", !@dark_mode && "text-gray-500"]}>
          CI: [{@ci_lower}, {@ci_upper}]
        </p>
      <% end %>
    </div>
    """
  end

  attr :state, :atom, required: true

  defp epistemic_icon(assigns) do
    ~H"""
    <%= case @state do %>
      <% :confident -> %>
        <div class="w-10 h-10 rounded-full bg-green-500 flex items-center justify-center">
          <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
              clip-rule="evenodd"
            />
          </svg>
        </div>
      <% :uncertain -> %>
        <div class="w-10 h-10 rounded-full bg-yellow-500 flex items-center justify-center">
          <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-8-3a1 1 0 00-.867.5 1 1 0 11-1.731-1A3 3 0 0113 8a3.001 3.001 0 01-2 2.83V11a1 1 0 11-2 0v-1a1 1 0 011-1 1 1 0 100-2zm0 8a1 1 0 100-2 1 1 0 000 2z"
              clip-rule="evenodd"
            />
          </svg>
        </div>
      <% :unknown -> %>
        <div class="w-10 h-10 rounded-full bg-gray-500 flex items-center justify-center">
          <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7 4a1 1 0 11-2 0 1 1 0 012 0zm-1-9a1 1 0 00-1 1v4a1 1 0 102 0V6a1 1 0 00-1-1z"
              clip-rule="evenodd"
            />
          </svg>
        </div>
      <% :conflicted -> %>
        <div class="w-10 h-10 rounded-full bg-red-500 flex items-center justify-center">
          <svg class="w-6 h-6 text-white" fill="currentColor" viewBox="0 0 20 20">
            <path
              fill-rule="evenodd"
              d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
              clip-rule="evenodd"
            />
          </svg>
        </div>
      <% _ -> %>
        <div class="w-10 h-10 rounded-full bg-gray-500 flex items-center justify-center">
          <svg class="w-6 h-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M8.228 9c.549-1.165 2.03-2 3.772-2 2.21 0 4 1.343 4 3 0 1.4-1.278 2.575-3.006 2.907-.542.104-.994.54-.994 1.093m0 3h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
        </div>
    <% end %>
    """
  end

  attr :direction, :atom, required: true

  defp gradient_arrow(assigns) do
    ~H"""
    <%= case @direction do %>
      <% :decrease -> %>
        <svg class="w-6 h-6 text-green-500 transform rotate-180" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M7 11l5-5m0 0l5 5m-5-5v12" />
        </svg>
      <% :stable -> %>
        <svg class="w-6 h-6 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 12h14" />
        </svg>
      <% :maintain -> %>
        <svg class="w-6 h-6 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 13l4 4L19 7" />
        </svg>
      <% _ -> %>
        <svg class="w-6 h-6 text-yellow-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M8.228 9c.549-1.165 2.03-2 3.772-2 2.21 0 4 1.343 4 3 0 1.4-1.278 2.575-3.006 2.907-.542.104-.994.54-.994 1.093m0 3h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
          />
        </svg>
    <% end %>
    """
  end

  ## Helper Functions

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp get_available_metrics do
    case HistoryManager.get_all_metrics_summary() do
      {:ok, summary} -> Map.keys(summary)
      _ -> []
    end
  rescue
    _ -> []
  end

  defp perform_full_analysis(metric_name) do
    with {:ok, history} <- HistoryManager.get_recent_history(metric_name, limit: 100),
         {:ok, nabla_result} <- NablaInfinityEngine.analyze_with_uncertainty(metric_name, history),
         {:ok, three_nl_result} <- ThreeNLEngine.analyze(metric_name, history) do
      {:ok,
       %{
         analysis: nabla_result,
         nabla: %{
           epistemic_state: nabla_result.epistemic_state,
           uncertainty: nabla_result.uncertainty,
           gradient: nabla_result.gradient,
           axiom_compliance: nabla_result.axiom_compliance,
           beliefs: nabla_result.beliefs
         },
         three_nl: %{
           overall_confidence: three_nl_result.overall_confidence,
           l1: extract_l1_findings(three_nl_result),
           l2: extract_l2_findings(three_nl_result),
           l3: extract_l3_findings(three_nl_result)
         }
       }}
    end
  rescue
    e -> {:error, e}
  end

  defp process_natural_language_query(query) do
    ThreeNLEngine.query(query)
  rescue
    e -> {:error, e}
  end

  defp extract_l1_findings(%{layer_results: results}) do
    case Enum.find(results, &(&1.layer == :l1_logic)) do
      nil -> nil
      result -> result.findings
    end
  end

  defp extract_l1_findings(_), do: nil

  defp extract_l2_findings(%{layer_results: results}) do
    case Enum.find(results, &(&1.layer == :l2_neural)) do
      nil ->
        nil

      result ->
        %{
          anomalies: result.findings.anomalies || [],
          forecast_confidence: List.first(result.findings.forecast || [])[:confidence] || 0
        }
    end
  end

  defp extract_l2_findings(_), do: nil

  defp extract_l3_findings(%{layer_results: results}) do
    case Enum.find(results, &(&1.layer == :l3_linguistic)) do
      nil -> nil
      result -> %{insights: result.findings.insights || []}
    end
  end

  defp extract_l3_findings(_), do: nil

  defp generate_suggestions(query, _available_metrics) when byte_size(query) < 2 do
    []
  end

  defp generate_suggestions(query, available_metrics) do
    query_lower = String.downcase(query)

    base_suggestions = [
      "Why is latency increasing?",
      "What's the current throughput status?",
      "Are there any anomalies in error rate?",
      "How is memory usage trending?",
      "Compare latency and throughput"
    ]

    metric_suggestions = Enum.map(available_metrics, &"Analyze #{humanize_metric(&1)}")

    all_suggestions = base_suggestions ++ metric_suggestions

    all_suggestions
    |> Enum.filter(&String.contains?(String.downcase(&1), query_lower))
    |> Enum.take(5)
  end

  defp humanize_metric(name) when is_atom(name), do: name |> Atom.to_string() |> humanize_metric()

  defp humanize_metric(name) when is_binary(name) do
    name
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_number(value) when is_float(value), do: value |> Float.round(2) |> to_string()
  defp format_number(value) when is_integer(value), do: to_string(value)
  defp format_number(value), do: inspect(value)

  defp format_epistemic_state(:confident), do: "Confident"
  defp format_epistemic_state(:uncertain), do: "Uncertain"
  defp format_epistemic_state(:unknown), do: "Unknown"
  defp format_epistemic_state(:conflicted), do: "Conflicted"
  defp format_epistemic_state(state), do: to_string(state)

  defp epistemic_state_description(:confident), do: "High confidence in current beliefs based on strong evidence"
  defp epistemic_state_description(:uncertain), do: "Moderate uncertainty; more data would improve confidence"
  defp epistemic_state_description(:unknown), do: "Insufficient data for belief formation"
  defp epistemic_state_description(:conflicted), do: "Contradictory evidence present; requires investigation"
  defp epistemic_state_description(_), do: "Status unknown"

  defp epistemic_state_bg(:confident, true), do: "bg-green-900/50"
  defp epistemic_state_bg(:confident, false), do: "bg-green-100"
  defp epistemic_state_bg(:uncertain, true), do: "bg-yellow-900/50"
  defp epistemic_state_bg(:uncertain, false), do: "bg-yellow-100"
  defp epistemic_state_bg(:unknown, true), do: "bg-gray-700"
  defp epistemic_state_bg(:unknown, false), do: "bg-gray-100"
  defp epistemic_state_bg(:conflicted, true), do: "bg-red-900/50"
  defp epistemic_state_bg(:conflicted, false), do: "bg-red-100"
  defp epistemic_state_bg(_, true), do: "bg-gray-700"
  defp epistemic_state_bg(_, false), do: "bg-gray-100"

  defp format_gradient(%{direction: direction, recommended_action: action}) do
    "#{format_gradient_direction(direction)} - #{action}"
  end

  defp format_gradient(_), do: "Analysis in progress"

  defp format_gradient_direction(:concerning_increase), do: "Concerning increase detected"
  defp format_gradient_direction(:slight_increase), do: "Slight upward trend"
  defp format_gradient_direction(:improving_decrease), do: "Improving (decreasing)"
  defp format_gradient_direction(:slight_decrease), do: "Slight downward trend"
  defp format_gradient_direction(:stable), do: "Stable"
  defp format_gradient_direction(dir), do: to_string(dir)

  defp format_axiom(:signal_plurality), do: "Signal Plurality"
  defp format_axiom(:time_decay), do: "Time Decay"
  defp format_axiom(:provenance_mandatory), do: "Provenance"
  defp format_axiom(:unknown_valid), do: "Unknown Valid"
  defp format_axiom(axiom), do: axiom |> to_string() |> String.replace("_", " ") |> String.capitalize()
end
