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
    <div>
      <%!-- User flash messages: top-right stacking toasts --%>
      <div
        id={@id}
        aria-live="polite"
        class="fixed right-4 flex flex-col gap-2 pointer-events-none"
        style="top: calc(4rem + 1rem); z-index: var(--z-toast);"
      >
        <.flash kind={:info} flash={@flash} />
        <.flash kind={:error} flash={@flash} />
      </div>

      <%!--
        Connection status: single compact bottom-center pill (Flowbite toast pattern).
        Anchored bottom so it never covers the header/hero. Both client- and
        server-error states share one element — only one `.phx-*-error` class is
        ever active, so the messages can never stack/garble. Mobile-first: full
        width minus gutters on small screens, auto width from `sm:`.
      --%>
      <.connection_status />
    </div>
    """
  end

  @doc """
  Compact, bottom-anchored LiveView connection indicator.

  Shown via the `phx-disconnected`/`phx-connected` bindings only after LiveView
  flags a real `.phx-client-error`/`.phx-server-error` state (transient reconnects
  during navigation do not trigger it). Single-line Flowbite-style pill that never
  overlaps page chrome.
  """
  @spec connection_status(term()) :: term()
  def connection_status(assigns) do
    ~H"""
    <div
      id="connection-status"
      role="status"
      aria-live="polite"
      hidden
      phx-disconnected={
        show(".phx-client-error #connection-status, .phx-server-error #connection-status")
        |> JS.remove_attribute("hidden")
      }
      phx-connected={hide("#connection-status") |> JS.set_attribute({"hidden", ""})}
      class="fixed inset-x-0 bottom-4 flex justify-center px-4 pointer-events-none"
      style="z-index: var(--z-toast);"
    >
      <div class="pointer-events-auto flex items-center gap-2.5 rounded-full bg-gray-900 border border-amber-500/40 px-4 py-2 shadow-xl text-sm text-amber-200">
        <.icon name="hero-arrow-path" class="size-4 shrink-0 motion-safe:animate-spin text-amber-400" />
        <span class="font-medium">{gettext("Reconnecting…")}</span>
      </div>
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
  # Sidebar Navigation
  # Active state CSS classes handled by PrismaticWeb.Components.SidebarComponents
  # which delegates to PrismaticWeb.RoutingContext for all detection logic.
  # Legacy helper functions removed - use SC.sidebar_link/1 etc. directly.
  # ---------------------------------------------------------------------------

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

  # ---------------------------------------------------------------------------
  # Sidebar CSS Classes Helpers
  # Compute Tailwind classes for sidebar navigation based on active state.
  # Active state determined by: current_page atom match OR current_uri prefix match.
  # ---------------------------------------------------------------------------

  @doc """
  Sidebar link CSS classes — main navigation items.

  Returns active classes (text-white, bg-indigo-600/20, font-medium) when the
  link path is active (by page atom or URI prefix), or inactive classes
  (text-gray-400, hover:text-white, hover:bg-white/8) otherwise.

  ## Examples

      iex> assigns = %{current_page: :dashboard}
      iex> Layouts.sidebar_link_classes(assigns, "/dashboard", [:dashboard])
      "flex items-center rounded-lg transition-all text-white bg-indigo-600/20 font-medium"

      iex> assigns = %{current_page: :settings}
      iex> Layouts.sidebar_link_classes(assigns, "/dashboard", [:dashboard])
      "flex items-center rounded-lg transition-all text-gray-400 hover:text-white hover:bg-white/8"
  """
  @spec sidebar_link_classes(map(), String.t(), list(atom())) :: String.t()
  def sidebar_link_classes(assigns, path, page_atoms) do
    active? = is_active?(assigns, path, page_atoms)
    base_classes = "flex items-center rounded-lg transition-all"

    if active? do
      "#{base_classes} text-white bg-indigo-600/20 font-medium"
    else
      "#{base_classes} text-gray-400 hover:text-white hover:bg-white/8"
    end
  end

  @doc """
  Sidebar collapse button CSS classes — button that toggles submenu visibility.

  Returns active classes when ANY of the href_list paths match OR ANY of the
  page_atoms match the current page. Inactive otherwise.

  ## Examples

      iex> assigns = %{current_page: :dd}
      iex> Layouts.sidebar_collapse_button_classes(assigns, ["/hub/dd"], [:dd])
      "flex items-center rounded-lg transition-all text-white bg-indigo-600/20 font-medium"
  """
  @spec sidebar_collapse_button_classes(map(), list(String.t()), list(atom())) :: String.t()
  def sidebar_collapse_button_classes(assigns, href_list, page_atoms) do
    active? = is_active_any?(assigns, href_list, page_atoms)
    base_classes = "flex items-center rounded-lg transition-all"

    if active? do
      "#{base_classes} text-white bg-indigo-600/20 font-medium"
    else
      "#{base_classes} text-gray-400 hover:text-white hover:bg-white/8"
    end
  end

  @doc """
  Sidebar submenu CSS classes — container for child navigation items.

  Returns `py-1 space-y-1` (no hidden) when the submenu section is active,
  or `hidden py-1 space-y-1` when inactive.

  ## Examples

      iex> assigns = %{current_page: :dd}
      iex> Layouts.sidebar_submenu_classes(assigns, ["/hub/dd"], [:dd])
      "py-1 space-y-1"

      iex> assigns = %{current_page: :settings}
      iex> Layouts.sidebar_submenu_classes(assigns, ["/hub/dd"], [:dd])
      "hidden py-1 space-y-1"
  """
  @spec sidebar_submenu_classes(map(), list(String.t()), list(atom())) :: String.t()
  def sidebar_submenu_classes(assigns, href_list, page_atoms) do
    active? = is_active_any?(assigns, href_list, page_atoms)

    if active? do
      "py-1 space-y-1"
    else
      "hidden py-1 space-y-1"
    end
  end

  @doc """
  Sidebar sublink CSS classes — items within a collapsed submenu.

  Returns active classes (text-white, bg-white/10) when the sublink path is
  active, or inactive classes (text-gray-400, hover:text-white) otherwise.
  Always includes base classes (pl-11, text-sm).

  ## Examples

      iex> assigns = %{current_page: :dd_cases}
      iex> Layouts.sidebar_sublink_classes(assigns, "/hub/dd/cases", [:dd_cases])
      "pl-11 text-sm text-white bg-white/10"

      iex> assigns = %{current_page: :dd}
      iex> Layouts.sidebar_sublink_classes(assigns, "/hub/dd/cases", [:dd_cases])
      "pl-11 text-sm text-gray-400 hover:text-white"
  """
  @spec sidebar_sublink_classes(map(), String.t(), list(atom())) :: String.t()
  def sidebar_sublink_classes(assigns, path, page_atoms) do
    active? = is_active?(assigns, path, page_atoms)
    base_classes = "pl-11 text-sm"

    if active? do
      "#{base_classes} text-white bg-white/10"
    else
      "#{base_classes} text-gray-400 hover:text-white"
    end
  end

  # ---------------------------------------------------------------------------
  # Active State Detection Helpers (Private)
  # ---------------------------------------------------------------------------

  defp is_active?(assigns, path, page_atoms) do
    match_by_page_atom?(assigns, page_atoms) or match_by_uri_prefix?(assigns, path)
  end

  defp is_active_any?(assigns, href_list, page_atoms) do
    match_by_page_atom?(assigns, page_atoms) or match_by_uri_prefix_any?(assigns, href_list)
  end

  defp match_by_page_atom?(assigns, page_atoms) when is_list(page_atoms) and page_atoms != [] do
    current_page = Map.get(assigns, :current_page)
    current_page in page_atoms
  end

  defp match_by_page_atom?(_assigns, _page_atoms), do: false

  defp match_by_uri_prefix?(assigns, path) when is_binary(path) and byte_size(path) > 0 do
    current_uri = Map.get(assigns, :current_uri, "")
    is_binary(current_uri) and String.starts_with?(current_uri, path)
  end

  defp match_by_uri_prefix?(_assigns, _path), do: false

  defp match_by_uri_prefix_any?(assigns, href_list) when is_list(href_list) and href_list != [] do
    Enum.any?(href_list, &match_by_uri_prefix?(assigns, &1))
  end

  defp match_by_uri_prefix_any?(_assigns, _href_list), do: false
end
