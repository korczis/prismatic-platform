# Multi-Layer Fallback Architect Skill

**Skill ID**: `multi-layer-fallback-architect`
**Version**: 1.0.0
**Status**: ACTIVE
**Authority**: SUPREME COMMAND
**Created**: 2026-03-12
**Classification**: L3 (Publicly Shareable)

---

## Mission

Design and implement comprehensive multi-layer fallback architectures that ensure graceful degradation and maintain professional user experiences under all error conditions, following ARCHER SUPREME standards and NMND doctrine.

---

## Capabilities

### Architecture Design
- **Fallback Chain Analysis**: Systematic identification of required fallback layers
- **Dependency Mapping**: Complete system dependency analysis and failure mode identification
- **Graceful Degradation**: Design patterns for maintaining functionality during failures
- **Error Recovery**: Comprehensive error recovery and system restoration strategies

### Implementation Patterns
- **Backend Fallback Chains**: Primary → Secondary → Cache → Demo → Static patterns
- **Frontend Resilience**: UI components with comprehensive error boundaries
- **Data Layer Fallbacks**: Database → Cache → Sample → Static data chains
- **Service Mesh Patterns**: Microservice fallback and circuit breaker implementations

### Monitoring & Observability
- **Fallback Telemetry**: Comprehensive monitoring of fallback activations
- **Performance Tracking**: Impact analysis of fallback implementations
- **Health Checks**: Automated validation of fallback layer availability
- **Recovery Metrics**: Measurement of system recovery times and success rates

---

## Fallback Architecture Framework

### Core Principles
```elixir
defmodule FallbackArchitect.Principles do
  @moduledoc """
  Core principles for multi-layer fallback architecture design.

  1. Never leave users with empty screens or error messages
  2. Each layer should provide meaningful value
  3. Fallbacks should be indistinguishable from primary functionality
  4. Recovery should be automatic and transparent
  5. Performance degradation should be graceful and minimal
  """

  @type fallback_layer :: :primary | :secondary | :cache | :sample | :demo | :static
  @type fallback_strategy :: :immediate | :delayed | :background | :user_triggered
  @type quality_level :: :production | :degraded | :demonstration | :minimal

  @doc """
  Define fallback chain for a given service or component.
  """
  def define_fallback_chain(component, requirements) do
    %{
      component: component,
      layers: determine_layers(component, requirements),
      strategies: determine_strategies(component, requirements),
      quality_thresholds: define_quality_thresholds(requirements),
      recovery_procedures: define_recovery_procedures(component),
      monitoring: define_monitoring_requirements(component)
    }
  end
end
```

### Layer Implementation Patterns
```elixir
defmodule FallbackArchitect.LayerPatterns do
  @moduledoc """
  Standard implementation patterns for each fallback layer.
  """

  @doc """
  Implement comprehensive fallback chain for data services.
  """
  def implement_data_service_fallback(service_module, config) do
    quote do
      def get_data(params, context \\ %{}) do
        # Layer 1: Primary backend service
        case unquote(service_module).fetch_from_primary(params) do
          {:ok, data} ->
            track_fallback_usage(:primary, params, context)
            {:ok, enrich_data(data, :primary)}

          {:error, :service_unavailable} ->
            # Layer 2: Secondary/backup service
            get_from_secondary(params, context)

          {:error, :rate_limited} ->
            # Layer 3: Cached data
            get_from_cache(params, context)

          {:error, :timeout} ->
            # Layer 4: Background fetch + immediate fallback
            start_background_fetch(params, context)
            get_from_cache(params, context)

          {:error, _reason} ->
            # Layer 5: Demo data generation
            get_professional_demo_data(params, context)
        end
      end

      defp get_from_secondary(params, context) do
        case unquote(service_module).fetch_from_secondary(params) do
          {:ok, data} ->
            # Cache for future use
            cache_data(params, data)
            track_fallback_usage(:secondary, params, context)
            {:ok, enrich_data(data, :secondary)}

          {:error, _reason} ->
            # Fall through to cache layer
            get_from_cache(params, context)
        end
      end

      defp get_from_cache(params, context) do
        case CacheManager.get(params) do
          {:hit, data} ->
            track_fallback_usage(:cache, params, context)
            {:ok, enrich_data(data, :cache)}

          :miss ->
            # Fall through to demo data
            get_professional_demo_data(params, context)
        end
      end

      defp get_professional_demo_data(params, context) do
        case ProfessionalDemoDataGenerator.generate(params, context) do
          {:ok, demo_data} ->
            track_fallback_usage(:demo, params, context)
            {:ok, enrich_data(demo_data, :demo)}

          {:error, _reason} ->
            # Ultimate fallback - static data
            get_static_fallback_data(params, context)
        end
      end

      defp get_static_fallback_data(params, context) do
        track_fallback_usage(:static, params, context)
        static_data = %{
          message: "Service temporarily unavailable",
          data: generate_minimal_response(params),
          quality_level: :minimal,
          fallback_active: true,
          timestamp: DateTime.utc_now()
        }
        {:ok, enrich_data(static_data, :static)}
      end

      defp enrich_data(data, layer) do
        Map.merge(data, %{
          fallback_layer: layer,
          data_freshness: determine_freshness(layer),
          quality_indicator: determine_quality(layer),
          recovery_eta: estimate_recovery_time(layer)
        })
      end
    end
  end
end
```

### LiveView Fallback Patterns
```elixir
defmodule FallbackArchitect.LiveViewPatterns do
  @moduledoc """
  Comprehensive LiveView fallback and error boundary patterns.
  """

  @doc """
  Implement resilient LiveView component with comprehensive error handling.
  """
  defmacro resilient_liveview(opts \\ []) do
    quote do
      use Phoenix.LiveView

      @fallback_data_ttl unquote(opts[:fallback_ttl] || 30_000)

      def mount(params, session, socket) do
        socket =
          socket
          |> assign(:loading, true)
          |> assign(:error_state, nil)
          |> assign(:fallback_active, false)
          |> assign(:data_quality, :unknown)

        # Start async data loading with comprehensive error handling
        socket = start_async(socket, :load_primary_data, {params, session})

        {:ok, socket}
      end

      def handle_async(:load_primary_data, {:ok, data}, socket) do
        socket =
          socket
          |> assign(:loading, false)
          |> assign(:data, data)
          |> assign(:data_quality, :primary)
          |> assign(:fallback_active, false)

        {:noreply, socket}
      end

      def handle_async(:load_primary_data, {:exit, reason}, socket) do
        # Primary data load failed, activate fallback chain
        handle_data_load_failure(reason, socket)
      end

      def handle_info({:fallback_data_ready, data}, socket) do
        socket =
          socket
          |> assign(:loading, false)
          |> assign(:data, data)
          |> assign(:data_quality, data.quality_level)
          |> assign(:fallback_active, true)
          |> assign(:error_state, nil)

        {:noreply, socket}
      end

      def handle_info(:retry_primary_data, socket) do
        # Automatic retry of primary data source
        socket =
          socket
          |> assign(:loading, true)
          |> start_async(:load_primary_data, get_retry_params(socket))

        {:noreply, socket}
      end

      defp handle_data_load_failure(reason, socket) do
        # Log the failure for monitoring
        track_fallback_activation(reason, socket.assigns)

        # Start fallback data loading
        fallback_task = start_fallback_data_load(socket.assigns)

        # Show loading state with fallback indicator
        socket =
          socket
          |> assign(:loading, true)
          |> assign(:fallback_active, true)
          |> assign(:error_state, categorize_error(reason))

        # Schedule automatic retry of primary source
        schedule_primary_retry(socket)

        {:noreply, socket}
      end

      defp start_fallback_data_load(assigns) do
        Task.start(fn ->
          case load_fallback_data(assigns) do
            {:ok, data} ->
              send(self(), {:fallback_data_ready, data})

            {:error, reason} ->
              # Even fallback failed, use static data
              static_data = generate_static_fallback(assigns)
              send(self(), {:fallback_data_ready, static_data})
          end
        end)
      end

      defp load_fallback_data(assigns) do
        # Implement fallback chain
        with {:error, _} <- load_from_cache(assigns),
             {:error, _} <- load_professional_demo_data(assigns) do
          {:ok, generate_static_fallback(assigns)}
        end
      end
    end
  end
end
```

### API Endpoint Fallback Patterns
```elixir
defmodule FallbackArchitect.APIPatterns do
  @moduledoc """
  Comprehensive API endpoint fallback patterns with graceful degradation.
  """

  @doc """
  Implement resilient API endpoint with multi-layer fallbacks.
  """
  defmacro resilient_api_endpoint(path, handler_module, opts \\ []) do
    quote do
      def unquote(:"handle_#{String.replace(path, "/", "_")}")(conn, params) do
        context = build_request_context(conn, params)

        case execute_with_fallbacks(unquote(handler_module), params, context) do
          {:ok, data} ->
            conn
            |> put_resp_header("x-data-source", data.metadata.source)
            |> put_resp_header("x-fallback-active", to_string(data.metadata.fallback_active))
            |> json(data)

          {:error, reason} ->
            # Ultimate fallback - error response with helpful information
            fallback_response = generate_error_fallback(reason, context)

            conn
            |> put_status(:service_unavailable)
            |> put_resp_header("x-fallback-active", "true")
            |> put_resp_header("retry-after", "60")
            |> json(fallback_response)
        end
      end

      defp execute_with_fallbacks(handler_module, params, context) do
        # Layer 1: Primary handler
        case apply(handler_module, :handle_request, [params, context]) do
          {:ok, data} ->
            {:ok, enrich_response(data, :primary)}

          {:error, :service_unavailable} ->
            # Layer 2: Cached response
            execute_cache_fallback(params, context)

          {:error, :rate_limited} ->
            # Layer 3: Rate-limited response with demo data
            execute_demo_fallback(params, context, :rate_limited)

          {:error, :timeout} ->
            # Layer 4: Async processing + immediate response
            start_background_processing(params, context)
            execute_demo_fallback(params, context, :timeout)

          {:error, reason} ->
            # Layer 5: Generic error fallback
            execute_demo_fallback(params, context, reason)
        end
      end

      defp execute_cache_fallback(params, context) do
        case ResponseCache.get(params) do
          {:hit, cached_data} ->
            {:ok, enrich_response(cached_data, :cache)}

          :miss ->
            execute_demo_fallback(params, context, :cache_miss)
        end
      end

      defp execute_demo_fallback(params, context, reason) do
        case ProfessionalDemoDataGenerator.generate_api_response(params, context) do
          {:ok, demo_data} ->
            # Cache the demo data for consistency
            ResponseCache.put(params, demo_data, ttl: 300)
            {:ok, enrich_response(demo_data, :demo)}

          {:error, _} ->
            {:error, reason}
        end
      end

      defp enrich_response(data, source) do
        metadata = %{
          source: source,
          fallback_active: source != :primary,
          timestamp: DateTime.utc_now(),
          quality_level: determine_quality_level(source),
          cache_ttl: determine_cache_ttl(source)
        }

        %{data: data, metadata: metadata}
      end
    end
  end
end
```

---

## Circuit Breaker Integration

### Advanced Circuit Breaker Pattern
```elixir
defmodule FallbackArchitect.CircuitBreaker do
  @moduledoc """
  Advanced circuit breaker with intelligent fallback selection.
  """

  use GenServer

  @type circuit_state :: :closed | :open | :half_open
  @type fallback_mode :: :cache | :demo | :static | :degraded

  def start_link(service_name, opts \\ []) do
    GenServer.start_link(__MODULE__, {service_name, opts}, name: via_name(service_name))
  end

  def call(service_name, request_fun, fallback_chain \\ []) do
    GenServer.call(via_name(service_name), {:execute, request_fun, fallback_chain})
  end

  def handle_call({:execute, request_fun, fallback_chain}, _from, state) do
    case state.circuit_state do
      :closed ->
        # Circuit is closed, attempt primary request
        execute_with_monitoring(request_fun, fallback_chain, state)

      :open ->
        # Circuit is open, use fallback immediately
        result = execute_fallback_chain(fallback_chain, state)
        {:reply, result, state}

      :half_open ->
        # Circuit is half-open, attempt primary with immediate fallback on failure
        execute_half_open_request(request_fun, fallback_chain, state)
    end
  end

  defp execute_with_monitoring(request_fun, fallback_chain, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      result = request_fun.()
      end_time = System.monotonic_time(:millisecond)

      # Update success metrics
      new_state = record_success(state, end_time - start_time)
      {:reply, {:ok, result}, new_state}
    rescue
      error ->
        # Primary request failed, activate fallback
        new_state = record_failure(state, error)
        fallback_result = execute_fallback_chain(fallback_chain, new_state)
        {:reply, fallback_result, new_state}
    end
  end

  defp execute_fallback_chain([], _state) do
    {:error, :no_fallback_available}
  end

  defp execute_fallback_chain([fallback | remaining], state) do
    case execute_fallback(fallback, state) do
      {:ok, result} ->
        {:ok, enrich_with_fallback_metadata(result, fallback.type)}

      {:error, _reason} ->
        execute_fallback_chain(remaining, state)
    end
  end

  defp execute_fallback(fallback, state) do
    case fallback.type do
      :cache ->
        CacheManager.get(fallback.key)

      :demo ->
        ProfessionalDemoDataGenerator.generate(fallback.params, fallback.context)

      :static ->
        {:ok, fallback.static_data}

      :degraded ->
        execute_degraded_service(fallback.degraded_handler, fallback.params)
    end
  end
end
```

### Health Check Integration
```elixir
defmodule FallbackArchitect.HealthMonitor do
  @moduledoc """
  Comprehensive health monitoring for fallback system components.
  """

  use GenServer

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def check_fallback_health(component) do
    GenServer.call(__MODULE__, {:health_check, component})
  end

  def get_fallback_status do
    GenServer.call(__MODULE__, :get_status)
  end

  def handle_call({:health_check, component}, _from, state) do
    health_result = perform_health_check(component)
    new_state = update_health_state(state, component, health_result)
    {:reply, health_result, new_state}
  end

  defp perform_health_check(component) do
    checks = [
      check_component_availability(component),
      check_response_times(component),
      check_error_rates(component),
      check_resource_usage(component),
      check_fallback_readiness(component)
    ]

    overall_health = calculate_overall_health(checks)

    %{
      component: component,
      status: overall_health.status,
      checks: checks,
      timestamp: DateTime.utc_now(),
      recommendations: generate_health_recommendations(checks)
    }
  end

  defp check_fallback_readiness(component) do
    case component.type do
      :cache ->
        check_cache_availability(component)

      :demo_generator ->
        check_demo_generator_performance(component)

      :static ->
        check_static_data_availability(component)

      :external_service ->
        check_external_service_connectivity(component)
    end
  end
end
```

---

## Performance Optimization

### Async Fallback Loading
```elixir
defmodule FallbackArchitect.AsyncLoader do
  @moduledoc """
  Asynchronous loading strategies for fallback data preparation.
  """

  def preload_fallback_data(component, strategy \\ :eager) do
    case strategy do
      :eager ->
        # Load all fallback layers immediately
        preload_all_layers(component)

      :lazy ->
        # Load fallback data only when needed
        setup_lazy_loading(component)

      :predictive ->
        # Use ML to predict and preload likely needed fallbacks
        setup_predictive_loading(component)

      :background ->
        # Continuously refresh fallback data in background
        setup_background_refresh(component)
    end
  end

  defp preload_all_layers(component) do
    fallback_layers = get_fallback_layers(component)

    tasks =
      fallback_layers
      |> Enum.map(fn layer ->
        Task.async(fn ->
          {layer.name, preload_layer_data(layer)}
        end)
      end)

    results = Task.await_many(tasks, 5_000)

    store_preloaded_data(component, results)
  end

  defp setup_predictive_loading(component) do
    # Use request patterns to predict likely fallback needs
    request_patterns = analyze_request_patterns(component)

    high_probability_fallbacks =
      request_patterns
      |> identify_high_probability_scenarios()
      |> select_preload_candidates()

    preload_specific_scenarios(component, high_probability_fallbacks)
  end
end
```

### Memory Management
```elixir
defmodule FallbackArchitect.MemoryManager do
  @moduledoc """
  Efficient memory management for fallback data caching.
  """

  @max_cache_size_mb 100
  @cleanup_threshold_percentage 80

  def manage_fallback_cache(cache_name) do
    current_usage = get_cache_usage(cache_name)

    if current_usage.percentage > @cleanup_threshold_percentage do
      perform_cache_cleanup(cache_name, current_usage)
    end

    schedule_next_cleanup(cache_name)
  end

  defp perform_cache_cleanup(cache_name, usage) do
    # Use LRU strategy with priority weighting
    cleanup_strategy = determine_cleanup_strategy(usage)

    case cleanup_strategy do
      :lru ->
        remove_least_recently_used(cache_name, calculate_removal_count(usage))

      :priority_weighted ->
        remove_low_priority_items(cache_name, calculate_removal_count(usage))

      :size_based ->
        remove_largest_items(cache_name, calculate_removal_count(usage))
    end

    update_cache_metrics(cache_name)
  end

  defp calculate_removal_count(usage) do
    target_percentage = @cleanup_threshold_percentage - 20
    items_to_remove = usage.total_items * (usage.percentage - target_percentage) / 100
    max(1, round(items_to_remove))
  end
end
```

---

## Monitoring and Observability

### Fallback Metrics Collection
```elixir
defmodule FallbackArchitect.Metrics do
  @moduledoc """
  Comprehensive metrics collection for fallback system monitoring.
  """

  use Telemetry

  def track_fallback_activation(layer, component, reason, context) do
    :telemetry.execute(
      [:fallback, :activation],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      %{
        layer: layer,
        component: component,
        reason: reason,
        context: context
      }
    )
  end

  def track_fallback_performance(layer, component, duration_ms, success) do
    :telemetry.execute(
      [:fallback, :performance],
      %{duration: duration_ms, success: if(success, do: 1, else: 0)},
      %{layer: layer, component: component}
    )
  end

  def track_recovery_time(component, recovery_duration_ms) do
    :telemetry.execute(
      [:fallback, :recovery],
      %{duration: recovery_duration_ms},
      %{component: component}
    )
  end

  def generate_fallback_report(timeframe) do
    %{
      activation_frequency: calculate_activation_frequency(timeframe),
      performance_impact: calculate_performance_impact(timeframe),
      user_experience_metrics: calculate_ux_metrics(timeframe),
      system_health_indicators: calculate_health_indicators(timeframe),
      recommendations: generate_optimization_recommendations(timeframe)
    }
  end
end
```

### Dashboard Integration
```elixir
defmodule FallbackArchitect.Dashboard do
  @moduledoc """
  Real-time dashboard for fallback system monitoring and management.
  """

  use Phoenix.LiveView

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to fallback metrics
      :ok = Phoenix.PubSub.subscribe(MyApp.PubSub, "fallback:metrics")
      # Start periodic dashboard updates
      :timer.send_interval(5_000, self(), :update_dashboard)
    end

    socket =
      socket
      |> assign(:fallback_status, get_current_status())
      |> assign(:active_fallbacks, get_active_fallbacks())
      |> assign(:performance_metrics, get_performance_metrics())
      |> assign(:health_indicators, get_health_indicators())

    {:ok, socket}
  end

  def handle_info(:update_dashboard, socket) do
    socket =
      socket
      |> assign(:fallback_status, get_current_status())
      |> assign(:active_fallbacks, get_active_fallbacks())
      |> assign(:performance_metrics, get_performance_metrics())

    {:noreply, socket}
  end

  def handle_info({:fallback_activated, component, layer}, socket) do
    # Real-time fallback activation notification
    socket =
      socket
      |> put_flash(:info, "Fallback activated for #{component}: #{layer}")
      |> assign(:active_fallbacks, get_active_fallbacks())

    {:noreply, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="fallback-dashboard">
      <div class="dashboard-header">
        <h1>Fallback System Monitor</h1>
        <div class="status-indicator" class={status_class(@fallback_status.overall)}>
          <%= @fallback_status.overall %>
        </div>
      </div>

      <div class="metrics-grid">
        <div class="metric-card">
          <h3>Active Fallbacks</h3>
          <div class="active-fallbacks-list">
            <%= for fallback <- @active_fallbacks do %>
              <div class="fallback-item">
                <span class="component"><%= fallback.component %></span>
                <span class="layer"><%= fallback.layer %></span>
                <span class="duration"><%= fallback.duration %></span>
              </div>
            <% end %>
          </div>
        </div>

        <div class="metric-card">
          <h3>Performance Impact</h3>
          <canvas id="performance-chart" phx-hook="PerformanceChart" data-metrics={Jason.encode!(@performance_metrics)}></canvas>
        </div>

        <div class="metric-card">
          <h3>Health Indicators</h3>
          <div class="health-grid">
            <%= for {component, health} <- @health_indicators do %>
              <div class="health-item" class={health_class(health.status)}>
                <span class="component-name"><%= component %></span>
                <span class="health-score"><%= health.score %>%</span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
```

---

## Implementation Guidelines

### Best Practices
```yaml
best_practices:
  architecture_design:
    - fail_fast_principle: detect_failures_quickly
    - graceful_degradation: maintain_core_functionality
    - transparent_fallbacks: seamless_user_experience
    - automatic_recovery: self_healing_capabilities

  implementation:
    - comprehensive_testing: all_fallback_paths_tested
    - performance_monitoring: track_fallback_impact
    - documentation: clear_fallback_behavior_docs
    - maintainability: simple_fallback_logic

  operations:
    - proactive_monitoring: predict_fallback_needs
    - capacity_planning: ensure_fallback_resources
    - incident_response: rapid_fallback_activation
    - continuous_improvement: optimize_based_on_metrics
```

### Common Patterns
```yaml
common_patterns:
  data_services:
    - primary_backend: production_data_source
    - cache_layer: fast_access_cached_data
    - demo_data: professional_demonstration_data
    - static_fallback: minimal_but_functional_response

  user_interfaces:
    - full_functionality: complete_feature_set
    - degraded_mode: core_functionality_only
    - loading_states: professional_loading_indicators
    - error_boundaries: graceful_error_handling

  api_endpoints:
    - primary_service: full_business_logic
    - cached_responses: pre_computed_results
    - simplified_logic: reduced_functionality_mode
    - status_endpoints: health_check_responses
```

---

## Quality Assurance

### Testing Strategy
```yaml
testing_strategy:
  unit_tests:
    - fallback_logic: comprehensive_path_testing
    - error_handling: exception_scenario_coverage
    - performance: response_time_validation
    - integration: cross_layer_functionality

  integration_tests:
    - end_to_end: complete_fallback_chain_testing
    - load_testing: fallback_under_stress
    - chaos_engineering: random_failure_injection
    - recovery_testing: automatic_recovery_validation

  monitoring_tests:
    - metrics_collection: telemetry_data_validation
    - alerting: notification_system_testing
    - dashboard: real_time_display_accuracy
    - reporting: comprehensive_analytics_validation
```

### Compliance Validation
```yaml
compliance_validation:
  nmnd_doctrine:
    - zero_tolerance: no_empty_error_states
    - complete_implementation: all_fallback_paths_implemented
    - professional_quality: enterprise_grade_fallbacks
    - comprehensive_testing: 100_percent_fallback_coverage

  archer_supreme:
    - graceful_degradation: maintain_user_experience
    - automatic_recovery: self_healing_systems
    - professional_standards: production_quality_fallbacks
    - monitoring_integration: comprehensive_observability
```

---

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  authority: supreme_command
  fallback_coverage: "comprehensive"
```

---

**Never fail. Always fallback. Maintain excellence.**

*Comprehensive resilience through intelligent fallback architecture.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)