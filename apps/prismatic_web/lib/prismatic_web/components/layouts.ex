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
  # ---------------------------------------------------------------------------

  @sidebar_link_base "flex items-center p-2 rounded-lg transition-colors duration-150 group"
  @sidebar_link_active "text-white bg-white/10 font-medium"
  @sidebar_link_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  @sidebar_collapse_base "flex items-center w-full p-2 text-base rounded-lg transition-colors duration-150 group"

  @sidebar_sublink_base "flex items-center w-full p-2 pl-11 text-sm rounded-lg transition-colors duration-150"
  @sidebar_sublink_active "text-white bg-white/10 font-medium"
  @sidebar_sublink_inactive "text-gray-400 hover:text-white hover:bg-white/5"

  @doc """
  Returns CSS classes for a top-level sidebar navigation link.

  Checks `assigns[:current_page]` against the given `page_atoms` list,
  falling back to URI prefix matching via `assigns[:current_uri]`.
  """
  @spec sidebar_link_classes(map(), String.t(), list(atom())) :: String.t()
  def sidebar_link_classes(assigns, href_prefix, page_atoms) do
    if sidebar_active?(assigns, href_prefix, page_atoms) do
      "#{@sidebar_link_base} #{@sidebar_link_active}"
    else
      "#{@sidebar_link_base} #{@sidebar_link_inactive}"
    end
  end

  @doc """
  Returns CSS classes for a collapsible sidebar group button.

  Highlights the button when any child route in the section is active.
  """
  @spec sidebar_collapse_button_classes(map(), list(String.t()), list(atom())) :: String.t()
  def sidebar_collapse_button_classes(assigns, href_prefixes, page_atoms) do
    if sidebar_section_active?(assigns, href_prefixes, page_atoms) do
      "#{@sidebar_collapse_base} #{@sidebar_link_active}"
    else
      "#{@sidebar_collapse_base} #{@sidebar_link_inactive}"
    end
  end

  @doc """
  Returns CSS classes for a collapsible sidebar submenu container.

  Shows the submenu (removes `hidden`) when the section is active.
  """
  @spec sidebar_submenu_classes(map(), list(String.t()), list(atom())) :: String.t()
  def sidebar_submenu_classes(assigns, href_prefixes, page_atoms) do
    if sidebar_section_active?(assigns, href_prefixes, page_atoms) do
      "py-1 space-y-1"
    else
      "hidden py-1 space-y-1"
    end
  end

  @doc """
  Returns CSS classes for a sidebar sub-link inside a collapsible group.
  """
  @spec sidebar_sublink_classes(map(), String.t(), list(atom())) :: String.t()
  def sidebar_sublink_classes(assigns, href, page_atoms) do
    if sidebar_active?(assigns, href, page_atoms) do
      "#{@sidebar_sublink_base} #{@sidebar_sublink_active}"
    else
      "#{@sidebar_sublink_base} #{@sidebar_sublink_inactive}"
    end
  end

  # Determines if a sidebar link is active by checking the current_page assign
  # against a list of matching page atoms, or by checking the current URI against
  # a path prefix. Falls back to current_route (from SocialMetaHook) and
  # conn.request_path for initial page renders.
  @spec sidebar_active?(map(), String.t(), list(atom())) :: boolean()
  defp sidebar_active?(assigns, href_prefix, page_atoms) do
    current_page = assigns[:current_page]

    if current_page && current_page in page_atoms do
      true
    else
      uri = resolve_current_uri(assigns)

      is_binary(uri) && uri != "" &&
        String.starts_with?(uri, href_prefix)
    end
  end

  # Determines if a sidebar section (collapsible group) should be expanded.
  # Checks if any child route under the section is currently active.
  @spec sidebar_section_active?(map(), list(String.t()), list(atom())) :: boolean()
  defp sidebar_section_active?(assigns, href_prefixes, page_atoms) do
    current_page = assigns[:current_page]

    if current_page && current_page in page_atoms do
      true
    else
      uri = resolve_current_uri(assigns)

      is_binary(uri) && uri != "" &&
        Enum.any?(href_prefixes, &String.starts_with?(uri, &1))
    end
  end

  # Resolves the current URI from multiple possible sources in priority order:
  # 1. current_uri (set by SocialMetaHook or LiveView mount)
  # 2. current_route (set by SocialMetaHook)
  # 3. conn.request_path (available during initial dead render)
  @spec resolve_current_uri(map()) :: String.t()
  defp resolve_current_uri(assigns) do
    assigns[:current_uri] ||
      assigns[:current_route] ||
      extract_conn_path(assigns) ||
      ""
  end

  @spec extract_conn_path(map()) :: String.t() | nil
  defp extract_conn_path(%{conn: %{request_path: path}}) when is_binary(path), do: path
  defp extract_conn_path(_assigns), do: nil

  # ---------------------------------------------------------------------------
  # Platform Quick Links Helpers
  # Detects the active quick-link section from the current URI so that
  # PlatformQuickLinks can be rendered consistently in the app layout.
  # ---------------------------------------------------------------------------

  @quick_link_prefixes [
    {"/labs", :labs},
    {"/hub/academy", :academy},
    {"/hub/ide", :ide},
    {"/hub/dd", :dd},
    {"/hub/llm", :llm},
    {"/hub/prompts", :prompts},
    {"/hub/agents", :agents},
    {"/hub/analytics", :analytics},
    {"/hub/blackboard", :blackboard},
    {"/swaggerui", :api}
  ]

  @doc """
  Determines the active PlatformQuickLinks section from the current URI.

  Returns the matching section atom (e.g. `:dd`, `:labs`) or `nil` if no
  quick-link section matches the current route.
  """
  @spec active_quick_link(map()) :: atom() | nil
  def active_quick_link(assigns) do
    uri = resolve_current_uri(assigns)

    if is_binary(uri) && uri != "" do
      Enum.find_value(@quick_link_prefixes, fn {prefix, section} ->
        if String.starts_with?(uri, prefix), do: section
      end)
    end
  end
end
