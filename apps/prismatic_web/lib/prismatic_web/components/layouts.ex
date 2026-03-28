# TACH:PROPERTY_OK - Phoenix layout module, not a pure function module
# TACH:INTEGRATION_OK - Template rendering tested via LiveView integration tests
defmodule PrismaticWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.

  Includes sidebar navigation helper functions for the Flowbite app shell
  layout used in `app.html.heex`.
  """
  use PrismaticWeb, :html

  # Embed all files in layouts/* within this module.
  # This creates functions like app/1 and root/1 from the template files.
  alias PrismaticWeb.Components.SidebarComponents, as: SC
  alias PrismaticWeb.RoutingContext

  @dev_routes Application.compile_env(:prismatic_web, :dev_routes, false)

  @doc """
  Returns whether dev routes are enabled (compile-time constant).

  ## Examples

      iex> is_boolean(PrismaticWeb.Layouts.dev_routes?())
      true
  """
  @spec dev_routes?() :: boolean()
  def dev_routes?, do: @dev_routes

  embed_templates "layouts/*"

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  @spec flash_group(term()) :: term()
  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  @spec theme_toggle(term()) :: term()
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Sidebar Navigation Helpers
  # Used by app.html.heex to compute active states for the Flowbite sidebar.
  # All active state detection delegates to PrismaticWeb.RoutingContext.
  # ---------------------------------------------------------------------------

  @sidebar_link_base "flex items-center gap-3 p-2.5 rounded-lg transition-all duration-200 group"
  @sidebar_link_active "text-white bg-indigo-600/20 ring-1 ring-indigo-500/20 font-medium"
  @sidebar_link_inactive "text-gray-400 hover:text-white hover:bg-white/10"

  @sidebar_collapse_base "flex items-center w-full p-2.5 text-base rounded-lg transition-all duration-200 group"

  @sidebar_sublink_base "flex items-center w-full p-2 pl-11 text-sm rounded-lg transition-all duration-200"
  @sidebar_sublink_active "text-white bg-white/10 font-medium border-l-2 border-indigo-500 -ml-px"
  @sidebar_sublink_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  @doc """
  Returns CSS classes for a top-level sidebar navigation link.

  Delegates active state detection to `PrismaticWeb.RoutingContext.active?/3`.
  """
  @spec sidebar_link_classes(map(), String.t(), list(atom())) :: String.t()
  def sidebar_link_classes(assigns, href_prefix, page_atoms) do
    if RoutingContext.active?(assigns, href_prefix, page_atoms) do
      "#{@sidebar_link_base} #{@sidebar_link_active}"
    else
      "#{@sidebar_link_base} #{@sidebar_link_inactive}"
    end
  end

  @doc """
  Returns CSS classes for a collapsible sidebar group button.

  Delegates active state detection to `PrismaticWeb.RoutingContext.section_active?/3`.
  """
  @spec sidebar_collapse_button_classes(map(), list(String.t()), list(atom())) :: String.t()
  def sidebar_collapse_button_classes(assigns, href_prefixes, page_atoms) do
    if RoutingContext.section_active?(assigns, href_prefixes, page_atoms) do
      "#{@sidebar_collapse_base} #{@sidebar_link_active}"
    else
      "#{@sidebar_collapse_base} #{@sidebar_link_inactive}"
    end
  end

  @doc """
  Returns CSS classes for a collapsible sidebar submenu container.

  Shows the submenu (removes `hidden`) when the section is active.
  Delegates to `PrismaticWeb.RoutingContext.section_active?/3`.
  """
  @spec sidebar_submenu_classes(map(), list(String.t()), list(atom())) :: String.t()
  def sidebar_submenu_classes(assigns, href_prefixes, page_atoms) do
    if RoutingContext.section_active?(assigns, href_prefixes, page_atoms) do
      "py-1 space-y-1"
    else
      "hidden py-1 space-y-1"
    end
  end

  @doc """
  Returns CSS classes for a sidebar sub-link inside a collapsible group.

  Delegates active state detection to `PrismaticWeb.RoutingContext.active?/3`.
  """
  @spec sidebar_sublink_classes(map(), String.t(), list(atom())) :: String.t()
  def sidebar_sublink_classes(assigns, href, page_atoms) do
    if RoutingContext.active?(assigns, href, page_atoms) do
      "#{@sidebar_sublink_base} #{@sidebar_sublink_active}"
    else
      "#{@sidebar_sublink_base} #{@sidebar_sublink_inactive}"
    end
  end

  # ---------------------------------------------------------------------------
  # Platform Quick Links Helpers
  # Detects the active quick-link section from the current URI so that
  # PlatformQuickLinks can be rendered consistently in the app layout.
  # ---------------------------------------------------------------------------

  @quick_link_prefixes [
    {"/hub/osint", :osint},
    {"/hub/dd", :dd},
    {"/hub/academy", :academy},
    {"/hub/perimeter", :perimeter},
    {"/hub/agents", :agents},
    {"/hub/llm", :llm},
    {"/hub/prompts", :prompts},
    {"/hub/ide", :ide},
    {"/hub/analytics", :analytics},
    {"/hub/blackboard", :blackboard},
    {"/hub/mcp", :mcp},
    {"/hub/observability", :observability},
    {"/hub/telemetry", :telemetry},
    {"/hub/ops", :ops},
    {"/hub/mycelial", :mycelial},
    {"/hub/glossary", :glossary},
    {"/hub/kernel", :kernel},
    {"/dev", :dev},
    {"/swaggerui", :api}
  ]

  @doc """
  Determines the active PlatformQuickLinks section from the current URI.

  Delegates URI resolution to `PrismaticWeb.RoutingContext.match_section/2`.
  Returns the matching section atom (e.g. `:dd`, `:labs`) or `nil`.
  """
  @spec active_quick_link(map()) :: atom() | nil
  def active_quick_link(assigns) do
    RoutingContext.match_section(assigns, @quick_link_prefixes)
  end
end
