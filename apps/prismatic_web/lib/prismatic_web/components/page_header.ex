defmodule PrismaticWeb.Components.PageHeader do
  @moduledoc """
  Standardized Flowbite page header component.

  This component follows Flowbite design system principles and provides
  consistent styling across all LiveViews.
  """
  use Phoenix.Component

  import PrismaticWeb.Components.SyncButton
  import PrismaticWeb.Components.TypographyComponents
  import PrismaticWeb.CoreComponents, only: [icon: 1]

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

  attr :breadcrumb_items, :list,
    default: [],
    doc:
      "ordered list of %{label, href} maps. Last item is rendered as current (no link). Hidden on screens <sm by default."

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
        "bg-gray-950 shadow-lg rounded-lg border border-white/5 p-6",
        @class
      ]}
      {@rest}
    >
      <%= if @breadcrumb_items != [] do %>
        <nav aria-label="breadcrumb" class="hidden sm:block mb-3">
          <ol class="flex flex-wrap items-center gap-1.5 text-xs text-gray-400">
            <%= for {item, idx} <- Enum.with_index(@breadcrumb_items) do %>
              <li class="flex items-center gap-1.5">
                <%= if idx > 0 do %>
                  <.icon name="hero-chevron-right" class="w-3 h-3 text-gray-600" />
                <% end %>
                <%= if idx == length(@breadcrumb_items) - 1 do %>
                  <span aria-current="page" class="text-gray-200 font-medium">{item.label}</span>
                <% else %>
                  <.link navigate={item.href} class="hover:text-white transition-colors">
                    {item.label}
                  </.link>
                <% end %>
              </li>
            <% end %>
          </ol>
        </nav>
      <% end %>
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
