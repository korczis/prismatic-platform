defmodule PrismaticUI.Components do
  @moduledoc """
  Main component module that re-exports all PrismaticUI components for easy importing.

  This module provides a unified interface to all PrismaticUI components,
  allowing developers to import everything with a single `use` or `import` statement.

  ## Usage

      defmodule MyAppWeb.MyLive do
        use MyAppWeb, :live_view
        import PrismaticUI.Components

        def render(assigns) do
          ~H\"\"\"
          <.advanced_table rows={@data} />
          <.chart_container type="line" data={@chart_data} />
          <.status_badge status={:active} />
          \"\"\"
        end
      end

  ## Available Components

  All components from the following modules are available:

  - Charts: `chart_container/1`, `line_chart/1`, `bar_chart/1`, `pie_chart/1`
  - Tables: `advanced_table/1`, `simple_table/1`, `data_table/1`
  - Forms: `enhanced_input/1`, `search_input/1`, `filter_select/1`
  - Navigation: `sidebar/1`, `breadcrumbs/1`, `tab_navigation/1`
  - Status: `status_badge/1`, `health_indicator/1`, `progress_bar/1`
  - Modals: `modal/1`, `confirmation_modal/1`, `drawer/1`
  - Loading: `skeleton_loader/1`, `loading_spinner/1`, `shimmer/1`
  """

  # Re-export all component functions from sub-modules
  defdelegate chart_container(assigns), to: PrismaticUI.Components.Charts
  defdelegate line_chart(assigns), to: PrismaticUI.Components.Charts
  defdelegate bar_chart(assigns), to: PrismaticUI.Components.Charts
  defdelegate pie_chart(assigns), to: PrismaticUI.Components.Charts

  defdelegate advanced_table(assigns), to: PrismaticUI.Components.Tables
  defdelegate simple_table(assigns), to: PrismaticUI.Components.Tables
  defdelegate data_table(assigns), to: PrismaticUI.Components.Tables

  defdelegate timeline(assigns), to: PrismaticUI.Components.Timelines
  defdelegate investigation_timeline(assigns), to: PrismaticUI.Components.Timelines
  defdelegate event_timeline(assigns), to: PrismaticUI.Components.Timelines

  defdelegate risk_gauge(assigns), to: PrismaticUI.Components.Gauges
  defdelegate progress_gauge(assigns), to: PrismaticUI.Components.Gauges
  defdelegate confidence_gauge(assigns), to: PrismaticUI.Components.Gauges

  defdelegate enhanced_input(assigns), to: PrismaticUI.Components.Forms
  defdelegate search_input(assigns), to: PrismaticUI.Components.Search
  defdelegate filter_select(assigns), to: PrismaticUI.Components.Filters

  defdelegate sidebar(assigns), to: PrismaticUI.Components.Navigation
  defdelegate breadcrumbs(assigns), to: PrismaticUI.Components.Breadcrumbs
  defdelegate tab_navigation(assigns), to: PrismaticUI.Components.Navigation

  defdelegate status_badge(assigns), to: PrismaticUI.Components.Status
  defdelegate health_indicator(assigns), to: PrismaticUI.Components.Status
  defdelegate agent_avatar(assigns), to: PrismaticUI.Components.Agents

  defdelegate toast_notification(assigns), to: PrismaticUI.Components.Feedback
  defdelegate progress_bar(assigns), to: PrismaticUI.Components.Feedback

  defdelegate skeleton_loader(assigns), to: PrismaticUI.Components.Loading
  defdelegate loading_spinner(assigns), to: PrismaticUI.Components.Loading
  defdelegate shimmer(assigns), to: PrismaticUI.Components.Loading

  defdelegate modal(assigns), to: PrismaticUI.Components.Modals
  defdelegate confirmation_modal(assigns), to: PrismaticUI.Components.Modals
  defdelegate drawer(assigns), to: PrismaticUI.Components.Drawers

  defdelegate investigation_card(assigns), to: PrismaticUI.Components.Investigation
  defdelegate evidence_card(assigns), to: PrismaticUI.Components.Evidence

  @doc """
  Macro for using PrismaticUI components in a Phoenix LiveView or component.

  This adds the necessary imports and aliases for using PrismaticUI components.
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticUI.Components
      alias PrismaticUI.Components.{
        Charts,
        Tables,
        Timelines,
        Gauges,
        Forms,
        Search,
        Filters,
        Navigation,
        Breadcrumbs,
        Sidebar,
        Feedback,
        Status,
        Loading,
        Modals,
        Drawers,
        Investigation,
        Agents,
        Evidence
      }
    end
  end

  @doc """
  Returns a list of all available component functions with their arities.
  """
  @spec component_functions() :: [{atom(), non_neg_integer()}]
  def component_functions do
    [
      # Charts
      {:chart_container, 1},
      {:line_chart, 1},
      {:bar_chart, 1},
      {:pie_chart, 1},

      # Tables
      {:advanced_table, 1},
      {:simple_table, 1},
      {:data_table, 1},

      # Timelines
      {:timeline, 1},
      {:investigation_timeline, 1},
      {:event_timeline, 1},

      # Gauges
      {:risk_gauge, 1},
      {:progress_gauge, 1},
      {:confidence_gauge, 1},

      # Forms & Input
      {:enhanced_input, 1},
      {:search_input, 1},
      {:filter_select, 1},

      # Navigation
      {:sidebar, 1},
      {:breadcrumbs, 1},
      {:tab_navigation, 1},

      # Status & Feedback
      {:status_badge, 1},
      {:health_indicator, 1},
      {:agent_avatar, 1},
      {:toast_notification, 1},
      {:progress_bar, 1},

      # Loading States
      {:skeleton_loader, 1},
      {:loading_spinner, 1},
      {:shimmer, 1},

      # Modals & Overlays
      {:modal, 1},
      {:confirmation_modal, 1},
      {:drawer, 1},

      # Investigation & Intelligence
      {:investigation_card, 1},
      {:evidence_card, 1}
    ]
  end

  @doc """
  Returns theme configuration for dark mode components.
  """
  @spec theme_config() :: map()
  def theme_config do
    %{
      colors: %{
        background: "bg-gray-950",
        border: "border-white/5",
        text: %{
          primary: "text-white",
          secondary: "text-gray-400",
          muted: "text-gray-500"
        },
        status: %{
          success: "text-green-400",
          warning: "text-yellow-400",
          error: "text-red-400",
          info: "text-blue-400"
        }
      },
      spacing: %{
        card_padding: "p-6",
        section_margin: "mb-6",
        input_padding: "px-3 py-2"
      },
      borders: %{
        radius: "rounded-lg",
        width: "border"
      }
    }
  end
end