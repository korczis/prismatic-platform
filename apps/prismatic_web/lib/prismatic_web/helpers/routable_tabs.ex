defmodule PrismaticWeb.Helpers.RoutableTabs do
  @moduledoc """
  Helper for making LiveView tabs URL-routable and SEO-friendly.

  Provides a standardized pattern for tab navigation that:
  - Persists tab state in the URL via query params
  - Survives page refresh (bookmarkable)
  - Works with browser back/forward
  - Validates tab params to prevent atom exhaustion (SEAL)
  - Integrates with `PrismaticWeb.Components.Tabs.tab_nav/1`

  ## Usage

  In your LiveView module:

      use PrismaticWeb.Helpers.RoutableTabs,
        tabs: ~w(overview details settings),
        default: "overview",
        param: "tab"

  This will:
  1. Define `handle_params/3` to read the tab from URL
  2. Define `handle_event("switch_tab", ...)` to push_patch with tab in URL
  3. Add `@tab_ids` module attribute for validation
  4. Set `@default_tab` for fallback

  In your template:

      <.tab_nav
        tabs={routable_tab_defs()}
        active_tab={@current_tab}
      />

      <%= case @current_tab do %>
        <% "overview" -> %> <.overview_panel {assigns} />
        <% "details" -> %> <.details_panel {assigns} />
      <% end %>

  ## Options

    * `:tabs` - List of tab ID strings (required)
    * `:default` - Default tab ID (defaults to first tab)
    * `:param` - URL query param name (defaults to "tab")
    * `:assign` - Socket assign key (defaults to :current_tab)

  ## SEO Benefits

  Each tab becomes a unique URL that search engines can index:
  - `/hub/my-page?tab=overview`
  - `/hub/my-page?tab=details`
  - `/hub/my-page?tab=settings`
  """

  @doc """
  Extracts the current tab from params with validation and fallback.

  Returns the validated tab string or the default if invalid/missing.

  ## Examples

      iex> extract_tab(%{"tab" => "overview"}, ~w(overview details), "overview")
      "overview"

      iex> extract_tab(%{"tab" => "invalid"}, ~w(overview details), "overview")
      "overview"

      iex> extract_tab(%{}, ~w(overview details), "overview")
      "overview"
  """
  @spec extract_tab(map(), list(String.t()), String.t(), String.t()) :: String.t()
  def extract_tab(params, valid_tabs, default_tab, param_name \\ "tab") do
    tab = Map.get(params, param_name, default_tab)

    if tab in valid_tabs do
      tab
    else
      default_tab
    end
  end

  @doc """
  Builds the URL path with tab query parameter for push_patch.

  ## Examples

      iex> tab_path("/hub/my-page", "details")
      "/hub/my-page?tab=details"

      iex> tab_path("/hub/my-page", "details", "section")
      "/hub/my-page?section=details"
  """
  @spec tab_path(String.t(), String.t(), String.t()) :: String.t()
  def tab_path(base_path, tab, param_name \\ "tab") do
    "#{base_path}?#{param_name}=#{tab}"
  end

  defmacro __using__(opts) do
    tabs = Keyword.fetch!(opts, :tabs)
    default = Keyword.get(opts, :default, List.first(tabs))
    param = Keyword.get(opts, :param, "tab")
    assign_key = Keyword.get(opts, :assign, :current_tab)

    quote do
      @tab_ids unquote(tabs)
      @default_tab unquote(default)
      @tab_param unquote(param)
      @tab_assign unquote(assign_key)

      @doc false
      def handle_params(params, uri, socket) do
        tab =
          PrismaticWeb.Helpers.RoutableTabs.extract_tab(
            params,
            @tab_ids,
            @default_tab,
            @tab_param
          )

        {:noreply, Phoenix.Component.assign(socket, unquote(assign_key), tab)}
      end

      @doc false
      def handle_event("switch_tab", %{"tab" => tab}, socket) when tab in @tab_ids do
        path =
          Phoenix.LiveView.Utils.get_connect_info(socket, :request_path) ||
            socket.assigns[:current_path] || "/"

        base = URI.parse(path).path || path

        {:noreply,
         socket
         |> Phoenix.Component.assign(unquote(assign_key), tab)
         |> Phoenix.LiveView.push_patch(to: PrismaticWeb.Helpers.RoutableTabs.tab_path(base, tab, @tab_param))}
      end

      def handle_event("switch_tab", _params, socket) do
        {:noreply, socket}
      end

      defoverridable handle_params: 3, handle_event: 3
    end
  end
end
