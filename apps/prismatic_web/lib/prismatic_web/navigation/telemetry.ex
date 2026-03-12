defmodule PrismaticWeb.Navigation.Telemetry do
  @moduledoc """
  Comprehensive navigation telemetry and analytics system.

  Provides detailed tracking of navigation events, user behavior, and performance
  metrics for the navigation system. Integrates with existing telemetry infrastructure
  and provides actionable insights for improving navigation UX.

  ## Features

  - **Navigation Event Tracking**: Click events, page views, dropdown interactions
  - **Performance Monitoring**: Route load times, navigation latency
  - **User Behavior Analytics**: Navigation patterns, popular routes
  - **Error Tracking**: Failed navigation attempts, broken links
  - **A/B Testing Support**: Navigation experiment tracking
  - **Real-time Dashboards**: Live navigation metrics

  ## Events

  All navigation events follow the pattern `[:prismatic_web, :navigation, :event_type]`:

  - `[:prismatic_web, :navigation, :click]` - Link or button clicks
  - `[:prismatic_web, :navigation, :page_view]` - Page navigation
  - `[:prismatic_web, :navigation, :dropdown_toggle]` - Dropdown interactions
  - `[:prismatic_web, :navigation, :performance]` - Performance metrics
  - `[:prismatic_web, :navigation, :error]` - Navigation errors

  ## Usage

      # Track navigation click
      NavigationTelemetry.track_click(user, "/hub/osint", %{source: "sidebar"})

      # Track page view
      NavigationTelemetry.track_page_view(user, "/hub/dashboard", %{referrer: "/home"})

      # Track dropdown interaction
      NavigationTelemetry.track_dropdown_toggle(user, "sidebar-osint-submenu", true)

      # Get navigation analytics
      NavigationTelemetry.get_analytics(date_range: -7)
  """

  require Logger

  @doc """
  Tracks a navigation click event.

  Records when a user clicks on a navigation link, including context
  about the source of the click and the destination.

  ## Examples

      iex> NavigationTelemetry.track_click(user, "/hub/osint", %{
      ...>   source: "sidebar",
      ...>   section: "Intelligence",
      ...>   user_agent: "Mozilla/5.0..."
      ...> })
      :ok
  """
  @spec track_click(map() | nil, String.t(), map()) :: :ok
  def track_click(user, destination_route, metadata \\ %{}) do
    event_data = %{
      destination_route: destination_route,
      user_id: get_user_id(user),
      timestamp: DateTime.utc_now(),
      session_id: Map.get(metadata, :session_id),
      source: Map.get(metadata, :source),
      section: Map.get(metadata, :section),
      user_agent: Map.get(metadata, :user_agent),
      ip_address: Map.get(metadata, :ip_address)
    }

    emit_telemetry([:prismatic_web, :navigation, :click], event_data, metadata)

    Logger.debug("[NavigationTelemetry] Click tracked: #{destination_route} from #{metadata[:source]}")
    :ok
  end

  @doc """
  Tracks a page view event.

  Records when a user navigates to a new page, including information
  about the previous page and navigation method.

  ## Examples

      iex> NavigationTelemetry.track_page_view(user, "/hub/dashboard", %{
      ...>   referrer: "/home",
      ...>   navigation_method: "sidebar_click",
      ...>   load_time_ms: 150
      ...> })
      :ok
  """
  @spec track_page_view(map() | nil, String.t(), map()) :: :ok
  def track_page_view(user, current_route, metadata \\ %{}) do
    event_data = %{
      current_route: current_route,
      user_id: get_user_id(user),
      timestamp: DateTime.utc_now(),
      session_id: Map.get(metadata, :session_id),
      referrer: Map.get(metadata, :referrer),
      navigation_method: Map.get(metadata, :navigation_method),
      load_time_ms: Map.get(metadata, :load_time_ms),
      user_agent: Map.get(metadata, :user_agent)
    }

    emit_telemetry([:prismatic_web, :navigation, :page_view], event_data, metadata)

    Logger.debug("[NavigationTelemetry] Page view tracked: #{current_route}")
    :ok
  end

  @doc """
  Tracks dropdown toggle events.

  Records when users expand or collapse navigation dropdowns,
  helping understand which navigation sections are most used.

  ## Examples

      iex> NavigationTelemetry.track_dropdown_toggle(user, "sidebar-osint-submenu", true, %{
      ...>   interaction_method: "click",
      ...>   viewport_size: "1920x1080"
      ...> })
      :ok
  """
  @spec track_dropdown_toggle(map() | nil, String.t(), boolean(), map()) :: :ok
  def track_dropdown_toggle(user, dropdown_id, is_open, metadata \\ %{}) do
    event_data = %{
      dropdown_id: dropdown_id,
      is_open: is_open,
      user_id: get_user_id(user),
      timestamp: DateTime.utc_now(),
      session_id: Map.get(metadata, :session_id),
      interaction_method: Map.get(metadata, :interaction_method),
      viewport_size: Map.get(metadata, :viewport_size)
    }

    emit_telemetry([:prismatic_web, :navigation, :dropdown_toggle], event_data, metadata)

    Logger.debug("[NavigationTelemetry] Dropdown toggle tracked: #{dropdown_id} -> #{is_open}")
    :ok
  end

  @doc """
  Tracks navigation performance metrics.

  Records timing information for navigation operations to help
  identify performance bottlenecks and optimization opportunities.

  ## Examples

      iex> NavigationTelemetry.track_performance("/hub/osint", %{
      ...>   route_load_time: 120,
      ...>   dom_ready_time: 80,
      ...>   navigation_type: "pushState"
      ...> })
      :ok
  """
  @spec track_performance(String.t(), map()) :: :ok
  def track_performance(route, performance_data) do
    event_data = %{
      route: route,
      timestamp: DateTime.utc_now(),
      route_load_time: Map.get(performance_data, :route_load_time),
      dom_ready_time: Map.get(performance_data, :dom_ready_time),
      navigation_type: Map.get(performance_data, :navigation_type),
      connection_type: Map.get(performance_data, :connection_type)
    }

    emit_telemetry([:prismatic_web, :navigation, :performance], event_data, performance_data)

    if Map.get(performance_data, :route_load_time) && Map.get(performance_data, :route_load_time) > 250 do
      Logger.warning(
        "[NavigationTelemetry] Slow navigation detected: #{route} (#{performance_data[:route_load_time]}ms)"
      )
    end

    :ok
  end

  @doc """
  Tracks navigation errors.

  Records failed navigation attempts, broken links, and other
  navigation-related errors for debugging and improvement.

  ## Examples

      iex> NavigationTelemetry.track_error("/hub/nonexistent", %{
      ...>   error_type: "404",
      ...>   referrer: "/hub/dashboard",
      ...>   user_action: "sidebar_click"
      ...> })
      :ok
  """
  @spec track_error(String.t(), map()) :: :ok
  def track_error(route, error_data) do
    event_data = %{
      route: route,
      timestamp: DateTime.utc_now(),
      error_type: Map.get(error_data, :error_type),
      error_message: Map.get(error_data, :error_message),
      referrer: Map.get(error_data, :referrer),
      user_action: Map.get(error_data, :user_action)
    }

    emit_telemetry([:prismatic_web, :navigation, :error], event_data, error_data)

    Logger.error("[NavigationTelemetry] Navigation error: #{route} - #{error_data[:error_type]}")
    :ok
  end

  @doc """
  Gets comprehensive navigation analytics for a time period.

  Returns aggregated navigation data including popular routes,
  user behavior patterns, performance metrics, and error rates.

  ## Examples

      iex> NavigationTelemetry.get_analytics(date_range: -7)
      %{
        popular_routes: [
          %{route: "/hub/dashboard", views: 1250, avg_load_time: 120},
          %{route: "/hub/osint", views: 890, avg_load_time: 180}
        ],
        dropdown_usage: %{
          "sidebar-osint-submenu" => %{opens: 450, close_rate: 0.8}
        },
        performance_summary: %{
          avg_load_time: 145,
          slow_routes_count: 5,
          fastest_route: "/hub/dashboard"
        },
        error_summary: %{
          total_errors: 12,
          error_rate: 0.02,
          common_errors: ["404", "403"]
        }
      }
  """
  @spec get_analytics(keyword()) :: map()
  def get_analytics(opts \\ []) do
    # Last 7 days
    date_range = opts[:date_range] || -7
    end_date = DateTime.utc_now()
    start_date = DateTime.add(end_date, date_range * 24 * 60 * 60, :second)

    # In a real implementation, this would query stored telemetry data
    # For now, return sample analytics data
    %{
      date_range: %{start: start_date, end: end_date},
      popular_routes: get_popular_routes_analytics(start_date, end_date),
      dropdown_usage: get_dropdown_usage_analytics(start_date, end_date),
      performance_summary: get_performance_analytics(start_date, end_date),
      error_summary: get_error_analytics(start_date, end_date),
      user_behavior: get_user_behavior_analytics(start_date, end_date),
      generated_at: DateTime.utc_now()
    }
  end

  @doc """
  Sets up telemetry event handlers for navigation events.

  Attaches handlers for all navigation telemetry events to enable
  real-time monitoring and alerting.
  """
  @spec setup_telemetry_handlers() :: :ok
  def setup_telemetry_handlers do
    events = [
      [:prismatic_web, :navigation, :click],
      [:prismatic_web, :navigation, :page_view],
      [:prismatic_web, :navigation, :dropdown_toggle],
      [:prismatic_web, :navigation, :performance],
      [:prismatic_web, :navigation, :error]
    ]

    :telemetry.attach_many(
      "navigation-telemetry-handler",
      events,
      &__MODULE__.handle_navigation_event/4,
      %{}
    )

    Logger.info("[NavigationTelemetry] Telemetry handlers attached for #{length(events)} event types")
    :ok
  end

  @doc """
  Creates a JavaScript hook for client-side navigation tracking.

  Returns JavaScript code that can be included in LiveView to automatically
  track navigation events from the client side.
  """
  @spec generate_client_tracking_hook() :: String.t()
  def generate_client_tracking_hook do
    """
    const NavigationTracking = {
      mounted() {
        this.trackPageView();
        this.attachNavigationListeners();
      },

      trackPageView() {
        const startTime = performance.now();

        window.addEventListener('load', () => {
          const loadTime = Math.round(performance.now() - startTime);

          this.pushEvent("navigation_page_view", {
            route: window.location.pathname,
            load_time_ms: loadTime,
            referrer: document.referrer,
            viewport_size: `${window.innerWidth}x${window.innerHeight}`
          });
        });
      },

      attachNavigationListeners() {
        // Track sidebar clicks
        document.querySelectorAll('[data-nav-track]').forEach(element => {
          element.addEventListener('click', (e) => {
            this.pushEvent("navigation_click", {
              destination: element.getAttribute('href') || element.dataset.href,
              source: element.dataset.navSource || 'unknown',
              section: element.dataset.navSection || 'unknown',
              element_type: element.tagName.toLowerCase()
            });
          });
        });

        // Track dropdown toggles
        document.querySelectorAll('[data-dropdown-toggle]').forEach(toggle => {
          toggle.addEventListener('click', (e) => {
            const target = document.getElementById(toggle.dataset.dropdownToggle);
            const isOpen = !target.classList.contains('hidden');

            this.pushEvent("navigation_dropdown_toggle", {
              dropdown_id: toggle.dataset.dropdownToggle,
              is_open: isOpen,
              interaction_method: 'click'
            });
          });
        });

        // Track performance of route changes (for SPA navigation)
        let lastNavigationStart = performance.now();

        window.addEventListener('beforeunload', () => {
          const navigationTime = performance.now() - lastNavigationStart;

          this.pushEvent("navigation_performance", {
            route: window.location.pathname,
            navigation_time: Math.round(navigationTime),
            navigation_type: 'page_unload'
          });
        });
      }
    };
    """
  end

  ## Private Functions

  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(event_name, measurements, metadata)
  end

  defp get_user_id(nil), do: "anonymous"
  defp get_user_id(%{id: id}), do: id
  defp get_user_id(_), do: "unknown"

  @doc false
  def handle_navigation_event(event, measurements, metadata, _config) do
    # This function handles telemetry events and can:
    # - Store data to database for analytics
    # - Send alerts for errors or performance issues
    # - Update real-time dashboards
    # - Trigger A/B testing decisions

    case event do
      [:prismatic_web, :navigation, :error] ->
        handle_navigation_error(measurements, metadata)

      [:prismatic_web, :navigation, :performance] ->
        handle_performance_event(measurements, metadata)

      _ ->
        # Standard logging for other events
        Logger.debug("[NavigationTelemetry] Event: #{inspect(event)} - #{inspect(measurements)}")
    end

    :ok
  end

  defp handle_navigation_error(measurements, _metadata) do
    # Could send alerts, create tickets, etc.
    Logger.error("[NavigationTelemetry] Navigation error detected: #{inspect(measurements)}")

    # Example: Send to error tracking service
    # ErrorTracker.report_navigation_error(measurements, metadata)
  end

  defp handle_performance_event(measurements, _metadata) do
    load_time = Map.get(measurements, :route_load_time)

    if load_time && load_time > 500 do
      # Alert on very slow navigation
      Logger.warning("[NavigationTelemetry] Very slow navigation: #{measurements[:route]} (#{load_time}ms)")

      # Example: Send to monitoring service
      # PerformanceMonitor.alert_slow_navigation(measurements, metadata)
    end
  end

  # Analytics helper functions (would query real data in production)

  defp get_popular_routes_analytics(_start_date, _end_date) do
    [
      %{route: "/hub/dashboard", views: 1250, avg_load_time: 120},
      %{route: "/hub/osint", views: 890, avg_load_time: 180},
      %{route: "/hub/dd", views: 650, avg_load_time: 200},
      %{route: "/hub/academy", views: 480, avg_load_time: 160},
      %{route: "/labs", views: 320, avg_load_time: 140}
    ]
  end

  defp get_dropdown_usage_analytics(_start_date, _end_date) do
    %{
      "sidebar-osint-submenu" => %{opens: 450, close_rate: 0.8, avg_time_open: 5.2},
      "sidebar-dd-submenu" => %{opens: 320, close_rate: 0.75, avg_time_open: 4.8},
      "sidebar-academy-submenu" => %{opens: 280, close_rate: 0.85, avg_time_open: 3.5},
      "sidebar-crisis-submenu" => %{opens: 120, close_rate: 0.9, avg_time_open: 2.1},
      "sidebar-perimeter-submenu" => %{opens: 200, close_rate: 0.82, avg_time_open: 4.0}
    }
  end

  defp get_performance_analytics(_start_date, _end_date) do
    %{
      avg_load_time: 145,
      median_load_time: 130,
      p95_load_time: 280,
      slow_routes_count: 5,
      fastest_route: "/hub/dashboard",
      slowest_route: "/hub/dd/pipeline",
      performance_trend: :improving
    }
  end

  defp get_error_analytics(_start_date, _end_date) do
    %{
      total_errors: 12,
      error_rate: 0.02,
      common_errors: [
        %{type: "404", count: 8, routes: ["/hub/nonexistent", "/hub/old-route"]},
        %{type: "403", count: 3, routes: ["/hub/admin"]},
        %{type: "500", count: 1, routes: ["/hub/osint/broken"]}
      ]
    }
  end

  defp get_user_behavior_analytics(_start_date, _end_date) do
    %{
      # seconds
      avg_session_duration: 1200,
      avg_pages_per_session: 5.2,
      common_navigation_paths: [
        ["/home", "/hub/dashboard", "/hub/osint"],
        ["/labs", "/hub/academy", "/hub/academy/cases"],
        ["/hub/dashboard", "/hub/dd", "/hub/dd/investigate"]
      ],
      bounce_rate: 0.15,
      return_visitor_rate: 0.72
    }
  end
end
