defmodule PrismaticWeb.RoutingContext do
  @moduledoc """
  Unified routing context protocol for active state detection.

  Centralizes all active state detection logic used by navigation components
  (sidebar, topbar, cross-domain, breadcrumbs, quick links). Provides a single
  source of truth for determining which navigation item is currently active.

  ## Detection Strategy (Priority Order)

  1. **Page atom match**: `Map.get(assigns, :current_page)` checked against a list of page atoms
  2. **URI prefix match**: Current URI checked against href prefix string(s)
  3. **Conn fallback**: `conn.request_path` for initial dead renders (non-LiveView)

  ## URI Resolution Sources (Priority Order)

  1. `Map.get(assigns, :current_uri)` - Set by LiveView `handle_params` or `SocialMetaHook`
  2. `Map.get(assigns, :current_route)` - Set by `SocialMetaHook` on mount
  3. `Map.get(assigns, :conn).request_path` - Available during initial dead render

  ## Usage

      # Single link active detection
      RoutingContext.active?(assigns, "/dashboard", [:dashboard])

      # Section active detection (any child route)
      RoutingContext.section_active?(assigns, ["/hub/osint", "/osint"], [:osint, :osint_analyze])

      # Generate aria-current attribute
      aria_current={RoutingContext.aria_current(assigns, "/dashboard", [:dashboard])}

      # Get resolved current URI
      RoutingContext.current_uri(assigns)

      # Get current page atom
      RoutingContext.current_page(assigns)

  ## Integration with Navigation Components

  All navigation components in `PrismaticWeb.Components.Navigation` and
  `PrismaticWeb.Layouts` delegate to this module for active state detection.
  """

  @doc """
  Determines if a navigation link is active.

  Checks the `current_page` assign against the given `page_atoms` list first.
  Falls back to URI prefix matching if no page atom match is found.

  ## Parameters

    * `assigns` - The component assigns map (must contain routing context)
    * `href_prefix` - The URL path prefix to match against (e.g., "/dashboard")
    * `page_atoms` - List of page atoms that should match (e.g., `[:dashboard, :home]`)

  ## Returns

  `true` if the current page/URI matches, `false` otherwise.

  ## Examples

      iex> assigns = %{current_page: :dashboard}
      iex> RoutingContext.active?(assigns, "/dashboard", [:dashboard])
      true

      iex> assigns = %{current_uri: "/hub/osint/analyze"}
      iex> RoutingContext.active?(assigns, "/hub/osint", [:osint])
      true

      iex> assigns = %{current_page: :dashboard}
      iex> RoutingContext.active?(assigns, "/settings", [:settings])
      false

  """
  @spec active?(map(), String.t(), list(atom())) :: boolean()
  def active?(assigns, href_prefix, page_atoms) do
    page_atom_match?(assigns, page_atoms) ||
      uri_prefix_match?(assigns, href_prefix)
  end

  @doc """
  Determines if any route in a navigation section is active.

  Used for collapsible sidebar groups to determine whether the group
  should be expanded. Checks multiple href prefixes.

  ## Parameters

    * `assigns` - The component assigns map
    * `href_prefixes` - List of URL path prefixes to match against
    * `page_atoms` - List of page atoms for all routes in the section

  ## Returns

  `true` if any child route in the section is active.

  ## Examples

      iex> assigns = %{current_page: :osint_analyze}
      iex> RoutingContext.section_active?(assigns, ["/hub/osint"], [:osint, :osint_analyze, :osint_cases])
      true

  """
  @spec section_active?(map(), list(String.t()), list(atom())) :: boolean()
  def section_active?(assigns, href_prefixes, page_atoms) do
    page_atom_match?(assigns, page_atoms) ||
      uri_any_prefix_match?(assigns, href_prefixes)
  end

  @doc """
  Resolves the current URI from assigns using the standard priority chain.

  Returns the current URI string or an empty string if none is available.

  ## Resolution Priority

  1. `Map.get(assigns, :current_uri)` - Set by LiveView or SocialMetaHook
  2. `Map.get(assigns, :current_route)` - Set by SocialMetaHook
  3. `Map.get(assigns, :conn).request_path` - Initial dead render fallback

  ## Examples

      iex> RoutingContext.current_uri(%{current_uri: "/dashboard"})
      "/dashboard"

      iex> RoutingContext.current_uri(%{conn: %{request_path: "/home"}})
      "/home"

      iex> RoutingContext.current_uri(%{})
      ""

  """
  @spec current_uri(map()) :: String.t()
  def current_uri(assigns) do
    Map.get(assigns, :current_uri) ||
      Map.get(assigns, :current_route) ||
      extract_conn_path(assigns) ||
      ""
  end

  @doc """
  Returns the current page atom from assigns, or nil if not set.

  ## Examples

      iex> RoutingContext.current_page(%{current_page: :dashboard})
      :dashboard

      iex> RoutingContext.current_page(%{})
      nil

  """
  @spec current_page(map()) :: atom() | nil
  def current_page(assigns), do: Map.get(assigns, :current_page)

  @doc """
  Generates the `aria-current` attribute value for accessibility.

  Returns `"page"` if the link is active, `nil` otherwise.
  When used in HEEx templates, `nil` values are not rendered as attributes.

  ## Examples

      iex> assigns = %{current_page: :dashboard}
      iex> RoutingContext.aria_current(assigns, "/dashboard", [:dashboard])
      "page"

      iex> assigns = %{current_page: :settings}
      iex> RoutingContext.aria_current(assigns, "/dashboard", [:dashboard])
      nil

  ## Usage in HEEx

      <.link navigate={~p"/dashboard"} aria-current={RoutingContext.aria_current(assigns, "/dashboard", [:dashboard])}>
        Dashboard
      </.link>

  """
  @spec aria_current(map(), String.t(), list(atom())) :: String.t() | nil
  def aria_current(assigns, href_prefix, page_atoms) do
    if active?(assigns, href_prefix, page_atoms), do: "page"
  end

  @doc """
  Generates the `aria-current` attribute for section-level active state.

  Returns `"true"` if any route in the section is active, `nil` otherwise.
  Useful for collapsible navigation groups.

  ## Examples

      <button aria-current={RoutingContext.aria_current_section(assigns, ["/hub/osint"], [:osint, :osint_analyze])}>
        OSINT
      </button>

  """
  @spec aria_current_section(map(), list(String.t()), list(atom())) :: String.t() | nil
  def aria_current_section(assigns, href_prefixes, page_atoms) do
    if section_active?(assigns, href_prefixes, page_atoms), do: "true"
  end

  @doc """
  Matches the current URI against a list of prefix-to-atom mappings.

  Returns the atom for the first matching prefix, or nil.
  Useful for determining which section/category the current page belongs to.

  ## Examples

      iex> prefixes = [{"/hub/osint", :osint}, {"/hub/dd", :dd}, {"/labs", :labs}]
      iex> RoutingContext.match_section(%{current_uri: "/hub/osint/analyze"}, prefixes)
      :osint

      iex> RoutingContext.match_section(%{current_uri: "/settings"}, [{"/hub/osint", :osint}])
      nil

  """
  @spec match_section(map(), list({String.t(), atom()})) :: atom() | nil
  def match_section(assigns, prefix_mappings) do
    uri = current_uri(assigns)

    if is_binary(uri) && uri != "" do
      Enum.find_value(prefix_mappings, fn {prefix, section} ->
        if String.starts_with?(uri, prefix), do: section
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  @spec page_atom_match?(map(), list(atom())) :: boolean()
  defp page_atom_match?(assigns, page_atoms) do
    current = Map.get(assigns, :current_page)
    current != nil && current in page_atoms
  end

  @spec uri_prefix_match?(map(), String.t()) :: boolean()
  defp uri_prefix_match?(assigns, href_prefix) do
    uri = current_uri(assigns)
    is_binary(uri) && uri != "" && String.starts_with?(uri, href_prefix)
  end

  @spec uri_any_prefix_match?(map(), list(String.t())) :: boolean()
  defp uri_any_prefix_match?(assigns, href_prefixes) do
    uri = current_uri(assigns)

    is_binary(uri) && uri != "" &&
      Enum.any?(href_prefixes, &String.starts_with?(uri, &1))
  end

  @spec extract_conn_path(map()) :: String.t() | nil
  defp extract_conn_path(%{conn: %{request_path: path}}) when is_binary(path), do: path
  defp extract_conn_path(_assigns), do: nil
end
