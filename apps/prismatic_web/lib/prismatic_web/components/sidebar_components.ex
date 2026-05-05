defmodule PrismaticWeb.Components.SidebarComponents do
  @moduledoc """
  Sidebar navigation components for the Flowbite app shell layout.

  Provides modular, reusable sidebar components that use Flowbite's
  `data-collapse-toggle` pattern for dropdowns and delegate all active
  state detection to `PrismaticWeb.RoutingContext`.

  ## Components

  - `sidebar_section/1` - Section wrapper with title header
  - `sidebar_link/1` - Top-level navigation link (icon + label)
  - `sidebar_dropdown/1` - Collapsible group (Flowbite toggle + submenu)
  - `sidebar_sublink/1` - Submenu item link
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents, only: [icon: 1]

  alias Phoenix.LiveView.Rendered
  alias PrismaticWeb.RoutingContext

  # ---------------------------------------------------------------------------
  # CSS Constants
  # ---------------------------------------------------------------------------

  @sidebar_section_header "px-3 text-xs font-semibold uppercase tracking-wider text-gray-400 mb-2"

  # Promo-aligned palette (per FLLM design-system audit 2026-05-05, restored 2026-05-06):
  # chrome stays neutral white/gray with brutalist accents — red is reserved
  # for hero/brand accent, indigo dropped from sidebar to match promo nav
  # at sites/promo/templates/macros/navigation.html.
  @link_base "flex items-center gap-3 p-2.5 rounded-lg transition-all duration-200 group"
  @link_active "text-white bg-white/10 ring-1 ring-white/15 font-medium"
  @link_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  @collapse_base "flex items-center w-full p-2.5 text-base rounded-lg transition-all duration-200 group"

  @sublink_base "flex items-center w-full p-2 pl-11 text-sm rounded-lg transition-all duration-200"
  @sublink_active "text-white bg-white/10 font-medium border-l-2 border-red-500 -ml-px"
  @sublink_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  # Pre-compute combined class strings at compile time to eliminate per-render
  # `"#{base} #{state}"` interpolation across 37+ sidebar entries. Phoenix LV's
  # diff optimizer tracks these as static strings → smaller diff payload.
  @link_active_full @link_base <> " " <> @link_active
  @link_inactive_full @link_base <> " " <> @link_inactive
  @collapse_active_full @collapse_base <> " " <> @link_active
  @collapse_inactive_full @collapse_base <> " " <> @link_inactive
  @sublink_active_full @sublink_base <> " " <> @sublink_active
  @sublink_inactive_full @sublink_base <> " " <> @sublink_inactive

  # ---------------------------------------------------------------------------
  # sidebar_section/1
  # ---------------------------------------------------------------------------

  attr :title, :string, required: true
  slot :inner_block, required: true

  @doc "Renders a sidebar navigation section with title and collapsible content."
  @spec sidebar_section(map()) :: Rendered.t()
  def sidebar_section(assigns) do
    assigns = assign(assigns, :header_classes, @sidebar_section_header)

    ~H"""
    <div class="mb-4">
      <span class={@header_classes}>
        {@title}
      </span>
      <ul class="mt-2 space-y-1">
        {render_slot(@inner_block)}
      </ul>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # sidebar_link/1
  # ---------------------------------------------------------------------------

  attr :href, :string, required: true
  attr :icon, :string, required: true
  attr :href_prefix, :string, default: nil
  attr :page_atoms, :list, required: true
  slot :inner_block, required: true

  @doc "Renders a sidebar navigation link with icon, label, and active state."
  @spec sidebar_link(map()) :: Rendered.t()
  def sidebar_link(assigns) do
    prefix = assigns[:href_prefix] || assigns.href

    classes =
      if RoutingContext.active?(assigns, prefix, assigns.page_atoms) do
        @link_active_full
      else
        @link_inactive_full
      end

    assigns = assign(assigns, :computed_classes, classes)

    ~H"""
    <li>
      <.link navigate={@href} class={@computed_classes}>
        <.icon name={@icon} class="w-5 h-5" />
        <span class="ms-3">{render_slot(@inner_block)}</span>
      </.link>
    </li>
    """
  end

  # ---------------------------------------------------------------------------
  # sidebar_dropdown/1
  # ---------------------------------------------------------------------------

  attr :title, :string, required: true
  attr :icon, :string, required: true
  attr :id, :string, required: true
  attr :href_prefixes, :list, required: true
  attr :page_atoms, :list, required: true
  slot :inner_block, required: true

  @doc "Renders a collapsible sidebar dropdown menu with Flowbite toggle."
  @spec sidebar_dropdown(map()) :: Rendered.t()
  def sidebar_dropdown(assigns) do
    section_active? = RoutingContext.section_active?(assigns, assigns.href_prefixes, assigns.page_atoms)

    button_classes =
      if section_active? do
        @collapse_active_full
      else
        @collapse_inactive_full
      end

    submenu_classes =
      if section_active? do
        "py-1 space-y-1"
      else
        "hidden py-1 space-y-1"
      end

    assigns =
      assigns
      |> assign(:button_classes, button_classes)
      |> assign(:submenu_classes, submenu_classes)

    ~H"""
    <li>
      <button
        type="button"
        class={@button_classes}
        aria-controls={@id}
        data-collapse-toggle={@id}
      >
        <.icon name={@icon} class="w-5 h-5" />
        <span class="flex-1 ms-3 text-left whitespace-nowrap">{@title}</span>
        <svg class="w-3 h-3" aria-hidden="true" fill="none" viewBox="0 0 10 6">
          <path
            stroke="currentColor"
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="m1 1 4 4 4-4"
          />
        </svg>
      </button>
      <ul id={@id} class={@submenu_classes}>
        {render_slot(@inner_block)}
      </ul>
    </li>
    """
  end

  # ---------------------------------------------------------------------------
  # sidebar_sublink/1
  # ---------------------------------------------------------------------------

  attr :href, :string, required: true
  attr :href_prefix, :string, default: nil
  attr :page_atoms, :list, required: true
  attr :icon, :string, default: nil
  slot :inner_block, required: true

  @doc "Renders a sidebar sub-link within a dropdown menu."
  @spec sidebar_sublink(map()) :: Rendered.t()
  def sidebar_sublink(assigns) do
    prefix = assigns[:href_prefix] || assigns.href

    classes =
      if RoutingContext.active?(assigns, prefix, assigns.page_atoms) do
        @sublink_active_full
      else
        @sublink_inactive_full
      end

    assigns = assign(assigns, :computed_classes, classes)

    ~H"""
    <li>
      <.link navigate={@href} class={@computed_classes}>
        <.icon :if={@icon} name={@icon} class="w-4 h-4" />
        {render_slot(@inner_block)}
      </.link>
    </li>
    """
  end
end
