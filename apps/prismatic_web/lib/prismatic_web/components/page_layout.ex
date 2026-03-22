# TACH:EXEMPT - Pure UI wrapper component, delegates to page_header/breadcrumb (both tested)
# TACH:INTEGRATION_OK - Component composition, no cross-app business logic
# DOCS:NO_DOC_OK - @doc exists but attrs push it >3 lines from def (Phoenix pattern)
# KNOW:INTERNAL - Internal UI component, not a domain concept
defmodule PrismaticWeb.Components.PageLayout do
  @moduledoc """
  Unified page layout wrapper for consistent UI across all LiveViews.

  Combines container constraints, breadcrumb navigation, and page header
  into a single component. Eliminates ad-hoc wrappers and ensures every
  page follows the same structure.

  ## Variants

  - `:standard` - `max-w-7xl` container (default, 90% of pages)
  - `:wide` - `max-w-screen-xl` container (enterprise/graph pages)
  - `:full` - No max-width constraint (graph explorer, IDE)
  - `:narrow` - `max-w-4xl` container (settings, forms)

  ## Examples

      <.page_layout title="Due Diligence Cases" subtitle="File-based case management" current_page={:dd_cases}>
        <!-- page content -->
      </.page_layout>

      <.page_layout variant={:full} title="Graph Explorer" current_page={:dd_graph}>
        <:actions>
          <button class="btn">Export</button>
        </:actions>
        <!-- full-width content -->
      </.page_layout>

      <.page_layout title="Settings" variant={:narrow} show_breadcrumbs={false}>
        <!-- narrow form content -->
      </.page_layout>
  """

  use Phoenix.Component

  import PrismaticWeb.Components.Navigation, only: [breadcrumb: 1]
  import PrismaticWeb.Components.PageHeader, only: [page_header: 1]

  # ---------------------------------------------------------------------------
  # Design Tokens
  # ---------------------------------------------------------------------------

  @container_standard "max-w-7xl mx-auto px-4 sm:px-6 lg:px-8"
  @container_wide "max-w-screen-xl mx-auto px-4 sm:px-6 lg:px-8"
  @container_narrow "max-w-4xl mx-auto px-4 sm:px-6 lg:px-8"

  # ---------------------------------------------------------------------------
  # page_layout/1
  # ---------------------------------------------------------------------------

  @doc """
  Renders a unified page layout with optional breadcrumbs, header, and actions.

  ## Examples

      <.page_layout title="Dashboard" current_page={:dashboard}>
        <p>Dashboard content here</p>
      </.page_layout>

      <.page_layout
        title="OSINT Hub"
        subtitle="127 intelligence sources"
        current_page={:osint}
        show_sync={true}
        syncing={@syncing}
      >
        <:actions>
          <button phx-click="refresh">Refresh</button>
        </:actions>
        <p>OSINT content here</p>
      </.page_layout>
  """
  attr :variant, :atom, default: :standard, values: [:standard, :wide, :full, :narrow]
  attr :title, :string, default: nil
  attr :subtitle, :string, default: nil
  attr :current_page, :atom, default: nil
  attr :page_title, :string, default: nil
  attr :show_breadcrumbs, :boolean, default: true
  attr :show_header, :boolean, default: true
  attr :show_sync, :boolean, default: false
  attr :syncing, :boolean, default: false
  attr :sync_progress, :map, default: nil
  attr :class, :string, default: ""
  attr :header_class, :string, default: "mb-6"
  attr :rest, :global

  slot :title_content, doc: "Optional slot for title with HEEx markup (overrides title attr)"
  slot :actions, doc: "Optional slot for right-aligned header actions"
  slot :inner_block, required: true

  @spec page_layout(map()) :: Phoenix.LiveView.Rendered.t()
  def page_layout(assigns) do
    container_class = container_class(assigns.variant)
    effective_page_title = assigns.page_title || assigns.title

    assigns =
      assigns
      |> assign(:container_class, container_class)
      |> assign(:effective_page_title, effective_page_title)

    ~H"""
    <div class={[@container_class, @class]} {@rest}>
      <%!-- Breadcrumbs --%>
      <div :if={@show_breadcrumbs && @current_page} class="py-4">
        <.breadcrumb current_page={@current_page} page_title={@effective_page_title} />
      </div>

      <%!-- Page Header --%>
      <%= if @show_header && (@title || @title_content != []) do %>
        <.page_header
          title={@title}
          subtitle={@subtitle}
          show_sync={@show_sync}
          syncing={@syncing}
          sync_progress={@sync_progress}
          class={@header_class}
        >
          <:title_content :if={@title_content != []}>
            {render_slot(@title_content)}
          </:title_content>
          <:actions :if={@actions != []}>
            {render_slot(@actions)}
          </:actions>
        </.page_header>
      <% end %>

      <%!-- Page Content --%>
      {render_slot(@inner_block)}
    </div>
    """
  end

  @spec container_class(atom()) :: String.t()
  defp container_class(:standard), do: @container_standard
  defp container_class(:wide), do: @container_wide
  defp container_class(:narrow), do: @container_narrow
  defp container_class(:full), do: ""
end
