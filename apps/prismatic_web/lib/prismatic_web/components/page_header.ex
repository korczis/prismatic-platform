defmodule PrismaticWeb.Components.PageHeader do
  @moduledoc """
  Standardized Flowbite page header component.

  This component follows Flowbite design system principles and provides
  consistent styling across all LiveViews.
  """
  use Phoenix.Component

  import PrismaticWeb.Components.SyncButton
  import PrismaticWeb.Components.TypographyComponents

  @doc """
  Renders a standardized Flowbite page header.

  ## Examples

      <.page_header
        title="🔍 Email Investigation Hub"
        subtitle="Comprehensive email intelligence gathering and analysis platform" />

      <.page_header
        title="🛡️ System Health"
        subtitle="Real-time monitoring and performance metrics"
        class="mb-6" />

      <.page_header
        title="EU OSINT Providers"
        subtitle="27,000+ European intelligence sources"
        show_sync={true}
        syncing={@syncing}
        sync_progress={@sync_progress} />

      <.page_header subtitle="Manage your agents">
        <:title_content>
          <.icon name="hero-cpu-chip" class="w-6 h-6 inline-block mr-2" /> LLM Hub
        </:title_content>
      </.page_header>
  """
  attr :title, :string,
    default: nil,
    doc: "the page title with optional emoji/icon (use :title_content slot for components)"

  attr :subtitle, :string, default: nil, doc: "the page subtitle/description"
  attr :show_sync, :boolean, default: false, doc: "show sync button in header"
  attr :syncing, :boolean, default: false, doc: "whether sync is in progress"
  attr :sync_progress, :map, default: nil, doc: "sync progress data"
  attr :class, :string, default: "mb-8", doc: "additional CSS classes for the container"
  attr :rest, :global, doc: "additional HTML attributes"

  # WARNING: Only declared slots should be passed to this component.
  # Passing undeclared slots will result in runtime errors (e.g., Phoenix.HTML.Safe.List).
  slot :title_content, doc: "optional slot for title with HEEx markup (overrides title attribute)"
  slot :actions, doc: "optional slot for right-aligned header actions (buttons, links, etc.)"

  @spec page_header(term()) :: term()
  def page_header(assigns) do
    ~H"""
    <div
      class={[
        "bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6",
        @class
      ]}
      {@rest}
    >
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <.heading level={1} class="mb-2">
            <%= if @title_content != [] do %>
              {render_slot(@title_content)}
            <% else %>
              {@title}
            <% end %>
          </.heading>
          <.body_text :if={@subtitle} color={:secondary} class="mt-0">
            {@subtitle}
          </.body_text>
        </div>

        <div class="flex items-center gap-2">
          <%= if @actions != [] do %>
            {render_slot(@actions)}
          <% end %>
          <.sync_button
            :if={@show_sync}
            syncing={@syncing}
            progress={@sync_progress}
            on_click="start_sync"
            class="ml-4"
          />
        </div>
      </div>
    </div>
    """
  end
end
