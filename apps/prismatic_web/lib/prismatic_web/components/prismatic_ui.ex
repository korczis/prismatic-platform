# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Function component aggregator
# OTEL:NO_LOGGING_OK - UI primitives, no business logic
defmodule PrismaticWeb.Components.PrismaticUI do
  @moduledoc """
  Foundational visual component library for the Prismatic cognitive
  operating system.

  This module aggregates the building blocks defined under
  `PrismaticWeb.Components.PrismaticUI.*` so that a LiveView can pull the
  full grammar in with a single `import`:

      defmodule MyAppWeb.SomeLive do
        use PrismaticWeb, :live_view
        import PrismaticWeb.Components.PrismaticUI

        def render(assigns) do
          ~H\"\"\"
          <.prismatic_shell title="Dashboard">
            <.prismatic_panel title="Latency">
              <.metric_chip label="p95" value={42} unit="ms" tone={:good} />
            </.prismatic_panel>
          </.prismatic_shell>
          \"\"\"
        end
      end

  ## Components exported

    * `prismatic_shell/1` — top-level dark dashboard canvas
    * `prismatic_panel/1` — glass panel frame with header / loading / empty
    * `metric_chip/1` — labelled numeric/string value with tone + trend
    * `status_pill/1` — small status badge with optional pulse
    * `signal_meter/1` — horizontal 0..100 progress / confidence bar
    * `doctrine_badge/1` — uppercase doctrine badge (e.g. "GRAPH NATIVE")
    * `empty_visualization_frame/1` — placeholder for Chart.js / Cytoscape /
      p5 / three / generic graph hooks

  All components accept a free-form `:class` attribute and `:rest` global
  attributes so they can be composed inside higher-level dashboards
  without leaking style escape hatches.
  """

  defmacro __using__(_opts) do
    quote do
      import PrismaticWeb.Components.PrismaticUI.Panel
      import PrismaticWeb.Components.PrismaticUI.Primitives
      import PrismaticWeb.Components.PrismaticUI.Shell
      import PrismaticWeb.Components.PrismaticUI.VisualFrame
    end
  end

  # Re-import on plain `import` callers as well by delegating through
  # function definitions. Phoenix.Component functions cannot be aliased
  # transparently — the `__using__/1` macro above is the recommended path.
  defdelegate prismatic_shell(assigns), to: PrismaticWeb.Components.PrismaticUI.Shell
  defdelegate prismatic_panel(assigns), to: PrismaticWeb.Components.PrismaticUI.Panel
  defdelegate metric_chip(assigns), to: PrismaticWeb.Components.PrismaticUI.Primitives
  defdelegate status_pill(assigns), to: PrismaticWeb.Components.PrismaticUI.Primitives
  defdelegate signal_meter(assigns), to: PrismaticWeb.Components.PrismaticUI.Primitives
  defdelegate doctrine_badge(assigns), to: PrismaticWeb.Components.PrismaticUI.Primitives

  defdelegate empty_visualization_frame(assigns),
    to: PrismaticWeb.Components.PrismaticUI.VisualFrame
end
