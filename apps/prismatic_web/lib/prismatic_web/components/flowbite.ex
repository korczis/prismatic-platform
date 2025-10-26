defmodule PrismaticWeb.Components.Flowbite do
  @moduledoc """
  Comprehensive Flowbite component library for Prismatic Platform.

  This module provides a unified interface to all Flowbite UI components,
  following best practices for Phoenix LiveView integration.

  ## Component Categories

  ### Data Display
  - `advanced_table/1` - Professional data tables with sorting, filtering, pagination
  - `chart_container/1` - Chart.js integration with real-time updates
  - `list_skeleton/1` - Loading skeletons for lists

  ### Feedback
  - `toast_container/1` - Toast notification system
  - `toast_item/1` - Individual toast notification
  - `connection_status/1` - Connection status indicator
  - `spinner/1` - Loading spinner

  ### Overlays
  - `drawer/1` - Slide-in drawer panels
  - `modal/1` - Centered modal dialogs
  - `confirmation_modal/1` - Confirmation dialogs
  - `loading_overlay/1` - Full-screen loading overlay

  ### Loading States
  - `table_skeleton/1` - Table loading skeleton
  - `card_skeleton/1` - Card loading skeleton
  - `chart_skeleton/1` - Chart loading skeleton
  - `shimmer/1` - Shimmer effect container

  ## Usage

      defmodule MyAppWeb.MyLive do
        use MyAppWeb, :live_view
        import PrismaticWeb.Components.Flowbite

        def render(assigns) do
          ~H\"\"\"
          <.advanced_table
            id="data-table"
            rows={@data}
            page={@page}
            per_page={20}
            total_count={@total_count}
          >
            <:col :let={row} label="Name" field="name" sortable>
              <%= row.name %>
            </:col>
          </.advanced_table>

          <.toast_container toasts={@toasts} position="top-right" />
          \"\"\"
        end
      end

  ## JavaScript Integration

  Some components require JavaScript hooks. Add to `assets/js/app.js`:

      // Chart.js hook
      import Chart from 'chart.js/auto';

      const ChartHook = {
        mounted() {
          const ctx = this.el.querySelector('canvas').getContext('2d');
          const config = JSON.parse(this.el.dataset.chartConfig);
          this.chart = new Chart(ctx, config);
        },

        updated() {
          const config = JSON.parse(this.el.dataset.chartConfig);
          this.chart.data = config.data;
          this.chart.update();
        },

        destroyed() {
          if (this.chart) this.chart.destroy();
        }
      };

      let liveSocket = new LiveSocket("/live", Socket, {
        hooks: { Chart: ChartHook },
        params: {_csrf_token: csrfToken}
      });

  ## Theming

  All components support dark mode out of the box using Tailwind's dark mode.
  Configure in `tailwind.config.js`:

      module.exports = {
        darkMode: 'class',
        // ... rest of config
      }

  ## Accessibility

  All components follow WCAG 2.1 AA accessibility guidelines:
  - Proper ARIA attributes
  - Keyboard navigation support
  - Screen reader friendly
  - Focus management
  - Color contrast compliance

  ## Performance

  Components are optimized for performance:
  - Lazy loading where appropriate
  - Efficient re-rendering with LiveView streams
  - Minimal JavaScript footprint
  - Progressive enhancement
  """

  # Re-export all component functions
  defdelegate advanced_table(assigns), to: PrismaticWeb.Components.Flowbite.AdvancedTable
  defdelegate toast_container(assigns), to: PrismaticWeb.Components.Flowbite.ToastNotification
  defdelegate toast_item(assigns), to: PrismaticWeb.Components.Flowbite.ToastNotification
  defdelegate put_toast(socket, type, message, opts \\ []), to: PrismaticWeb.Components.Flowbite.ToastNotification
  defdelegate dismiss_toast(socket, toast_id), to: PrismaticWeb.Components.Flowbite.ToastNotification
  defdelegate clear_toasts(socket), to: PrismaticWeb.Components.Flowbite.ToastNotification
  defdelegate drawer(assigns), to: PrismaticWeb.Components.Flowbite.ModalDrawer
  defdelegate modal(assigns), to: PrismaticWeb.Components.Flowbite.ModalDrawer
  defdelegate confirmation_modal(assigns), to: PrismaticWeb.Components.Flowbite.ModalDrawer
  defdelegate loading_overlay(assigns), to: PrismaticWeb.Components.Flowbite.ModalDrawer
  defdelegate table_skeleton(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate card_skeleton(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate chart_skeleton(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate list_skeleton(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate connection_status(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate spinner(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate shimmer(assigns), to: PrismaticWeb.Components.Flowbite.LoadingSkeleton
  defdelegate chart_container(assigns), to: PrismaticWeb.Components.Flowbite.ChartContainer

  @doc """
  Returns CSS classes that should be added to the application layout
  for proper Flowbite component styling.
  """
  def layout_classes do
    "antialiased bg-gray-50 dark:bg-gray-900"
  end

  @doc """
  Returns a list of required JavaScript dependencies for Flowbite components.
  """
  def javascript_dependencies do
    [
      "chart.js",
      "flowbite"
    ]
  end

  @doc """
  Returns TailwindCSS configuration suggestions for Flowbite integration.
  """
  def tailwind_config do
    """
    // tailwind.config.js
    module.exports = {
      content: [
        './js/**/*.js',
        '../lib/*_web.ex',
        '../lib/*_web/**/*.*ex',
        './node_modules/flowbite/**/*.js'
      ],
      darkMode: 'class',
      theme: {
        extend: {
          colors: {
            primary: {
              50: '#eef2ff',
              100: '#e0e7ff',
              200: '#c7d2fe',
              300: '#a5b4fc',
              400: '#818cf8',
              500: '#6366f1',
              600: '#4f46e5',
              700: '#4338ca',
              800: '#3730a3',
              900: '#312e81',
            }
          },
          animation: {
            'shimmer': 'shimmer 2s infinite',
            'slide-in-right': 'slide-in-right 0.3s ease-out',
          },
          keyframes: {
            shimmer: {
              '0%': { transform: 'translateX(-100%)' },
              '100%': { transform: 'translateX(100%)' },
            },
            'slide-in-right': {
              '0%': { transform: 'translateX(100%)', opacity: '0' },
              '100%': { transform: 'translateX(0)', opacity: '1' },
            },
          },
        },
      },
      plugins: [
        require('flowbite/plugin')
      ],
    }
    """
  end

  @doc """
  Returns example JavaScript hook implementations for Chart.js integration.
  """
  def chart_hook_example do
    """
    // assets/js/hooks/chart_hook.js
    import Chart from 'chart.js/auto';

    const ChartHook = {
      mounted() {
        this.initChart();

        // Listen for chart updates from server
        this.handleEvent("update_chart", ({data, labels}) => {
          this.updateChart(data, labels);
        });

        // Listen for chart refresh
        this.handleEvent("refresh_chart", () => {
          this.refreshChart();
        });
      },

      initChart() {
        const canvas = this.el.querySelector('canvas');
        if (!canvas) return;

        const ctx = canvas.getContext('2d');
        const config = JSON.parse(this.el.dataset.chartConfig);

        // Create chart instance
        this.chart = new Chart(ctx, config);
      },

      updateChart(data, labels) {
        if (!this.chart) return;

        // Update labels if provided
        if (labels) {
          this.chart.data.labels = labels;
        }

        // Update data for all datasets
        if (data) {
          if (Array.isArray(data)) {
            // Single dataset
            this.chart.data.datasets[0].data = data;
          } else {
            // Multiple datasets
            data.forEach((dataset, index) => {
              if (this.chart.data.datasets[index]) {
                this.chart.data.datasets[index].data = dataset;
              }
            });
          }
        }

        // Smooth update animation
        this.chart.update('active');
      },

      refreshChart() {
        if (!this.chart) return;
        this.chart.update('none');
      },

      destroyed() {
        if (this.chart) {
          this.chart.destroy();
          this.chart = null;
        }
      }
    };

    export default ChartHook;
    """
  end
end
