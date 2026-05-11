defmodule PrismaticWeb.DashboardComponents.Pipeline do
  @moduledoc """
  SVG-based pipeline visualization components for execution DAG / flow.

  Used by orchestrate, agents, autoheal dashboards to render multi-step
  flows where each step has a status (pending/running/success/error/skipped).

  ## Components

    * `pipeline_step/1` — single step node with icon, label, status, optional metric
    * `pipeline_flow/1` — horizontal flow container that lays out steps with connectors

  ## Why SVG (not Cytoscape)

  Per D6 decision: SVG for P0 dashboards because:
  - Static layout (steps left-to-right, no force-directed positioning needed)
  - Pure server-render — zero JS for static flows
  - No bundle cost
  - Cytoscape reserved for true graphs (mycelial, agent dependencies, evidence)

  Live status updates use `phx-update="stream"` on the wrapper plus targeted
  CSS class swaps via `assign(socket, ...)`. No hook needed.

  ## Usage

      <.pipeline_flow id="orchestrate-pipeline">
        <:step status={:success} label="Plan" metric="42ms" />
        <:step status={:success} label="Execute" metric="218ms" />
        <:step status={:running} label="Validate" metric="..." />
        <:step status={:pending} label="Report" />
      </.pipeline_flow>

  ## Tokens

  All colors come from `PrismaticWeb.DashboardTheme.status_color/1`.
  No inline hex literals.
  """

  use Phoenix.Component

  alias PrismaticWeb.DashboardTheme

  @statuses ~w(pending running success error skipped)a

  attr :status, :atom, default: :pending, values: @statuses
  attr :label, :string, required: true
  attr :metric, :string, default: nil
  attr :icon, :string, default: nil
  attr :class, :string, default: ""

  @spec pipeline_step(map()) :: Phoenix.LiveView.Rendered.t()
  def pipeline_step(assigns) do
    assigns = assign(assigns, :color, status_color(assigns.status))

    ~H"""
    <div class={["flex flex-col items-center min-w-[6rem] gap-1", @class]}>
      <div
        class={[
          "w-12 h-12 rounded-full flex items-center justify-center",
          "border-2 transition-colors duration-200",
          step_bg_class(@status)
        ]}
        style={"border-color: #{@color};"}
        role="img"
        aria-label={"#{@label}: #{@status}"}
      >
        <span class="text-xs font-semibold" style={"color: #{@color};"}>
          {step_glyph(@status)}
        </span>
      </div>
      <span class="text-xs font-medium text-gray-300 text-center max-w-[6rem] truncate">
        {@label}
      </span>
      <span :if={@metric} class="text-[10px] text-gray-500 font-mono">
        {@metric}
      </span>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :class, :string, default: ""

  slot :step, required: true do
    attr :status, :atom, values: [:pending, :running, :success, :error, :skipped]
    attr :label, :string, required: true
    attr :metric, :string
    attr :icon, :string
  end

  @spec pipeline_flow(map()) :: Phoenix.LiveView.Rendered.t()
  def pipeline_flow(assigns) do
    ~H"""
    <div
      id={@id}
      class={["flex items-start gap-2 overflow-x-auto py-4 px-2", @class]}
      role="list"
      aria-label="Pipeline flow"
    >
      <%= for {step, index} <- Enum.with_index(@step) do %>
        <div role="listitem" class="flex items-start gap-2">
          <.pipeline_step
            status={step[:status] || :pending}
            label={step.label}
            metric={step[:metric]}
            icon={step[:icon]}
          />
          <%= if index < length(@step) - 1 do %>
            <div
              class="flex items-center pt-6"
              aria-hidden="true"
            >
              <div
                class="w-8 h-px"
                style={"background: #{connector_color(step[:status] || :pending)};"}
              >
              </div>
            </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp status_color(:pending), do: DashboardTheme.status_color(:neutral)
  defp status_color(:running), do: DashboardTheme.status_color(:info)
  defp status_color(:success), do: DashboardTheme.status_color(:healthy)
  defp status_color(:error), do: DashboardTheme.status_color(:critical)
  defp status_color(:skipped), do: DashboardTheme.status_color(:neutral)

  defp step_bg_class(:running), do: "bg-white/5 animate-pulse"
  defp step_bg_class(_), do: "bg-white/5"

  defp step_glyph(:success), do: "✓"
  defp step_glyph(:error), do: "✗"
  defp step_glyph(:running), do: "▶"
  defp step_glyph(:skipped), do: "⊘"
  defp step_glyph(_), do: "○"

  defp connector_color(:success), do: DashboardTheme.status_color(:healthy)
  defp connector_color(:error), do: DashboardTheme.status_color(:critical)
  defp connector_color(_), do: "rgba(255, 255, 255, 0.1)"
end
