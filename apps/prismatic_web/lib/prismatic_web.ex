# TACH:EXEMPT - Module definition/macro file, no business logic to test
# OTEL:EXEMPT - Macro definition module, no runtime operations to instrument
# KNOW:INTERNAL - Internal framework module, not a domain concept
defmodule PrismaticWeb do
  @moduledoc """
  The entrypoint for defining your web interface, such
  as controllers, components, channels, and so on.

  This can be used in your application as:

      use PrismaticWeb, :controller
      use PrismaticWeb, :html

  The definitions below will be executed for every controller,
  component, etc, so keep them short and clean, focused
  on imports, uses and aliases.

  Do NOT define functions inside the quoted expressions
  below. Instead, define additional modules and import
  those modules here.
  """

  def static_paths, do: ~w(assets fonts images favicon.ico robots.txt)

  @spec router() :: term()
  def router do
    quote do
      use Phoenix.Router, helpers: false

      import Phoenix.Controller
      import Phoenix.LiveView.Router

      # Import common connection and controller functions to use in pipelines
      import Plug.Conn
    end
  end

  @spec channel() :: term()
  def channel do
    quote do
      use Phoenix.Channel
    end
  end

  @spec controller() :: term()
  def controller do
    quote do
      use Phoenix.Controller, formats: [:html, :json]
      use Gettext, backend: PrismaticWeb.Gettext

      import Plug.Conn

      unquote(verified_routes())
    end
  end

  @spec live_view() :: term()
  def live_view do
    quote do
      use Phoenix.LiveView,
        layout: {PrismaticWeb.Layouts, :app}

      on_mount {PrismaticWeb.AuthHooks, :mount_current_user}

      @before_compile PrismaticWeb

      unquote(html_helpers())
    end
  end

  @spec public_live_view() :: term()
  def public_live_view do
    quote do
      # `layout: false` because landing.html.heex is the *root* layout (set
      # per live_session in router.ex:261) and is a full <!DOCTYPE><html><body>
      # document. Setting it ALSO as the inner layout caused Phoenix to nest
      # landing.html.heex inside itself, producing two <html><body> wrappers,
      # double LiveSocket binding ("DOM element already bound to a view"),
      # and Three.js/Chart.js hooks executing twice.
      use Phoenix.LiveView,
        layout: false

      on_mount {PrismaticWeb.AuthHooks, :mount_current_user}

      @before_compile PrismaticWeb

      unquote(html_helpers())
    end
  end

  # Global PagePerformance hook (app.html.heex) pushes RUM metrics from every page;
  # appended last so concrete handle_event/3 clauses still match first.
  defmacro __before_compile__(_env) do
    quote do
      def handle_event("page_performance", _params, socket), do: {:noreply, socket}
    end
  end

  @spec live_component() :: term()
  def live_component do
    quote do
      use Phoenix.LiveComponent

      unquote(html_helpers())
    end
  end

  @spec html() :: term()
  def html do
    quote do
      use Phoenix.Component

      # Import convenience functions from controllers
      import Phoenix.Controller,
        only: [get_csrf_token: 0, view_module: 1, view_template: 1]

      # Include general helpers for rendering HTML
      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      # Translation
      use Gettext, backend: PrismaticWeb.Gettext

      # HTML escaping functionality
      import Phoenix.HTML
      import PrismaticWeb.Components.CommandPalette
      import PrismaticWeb.Components.DegradedModeBanner
      import PrismaticWeb.Components.Footer
      import PrismaticWeb.Components.HeroSection
      import PrismaticWeb.Components.InspectPanel
      import PrismaticWeb.Components.Navigation
      import PrismaticWeb.Components.PageChrome, only: [page_chrome: 1]
      import PrismaticWeb.Components.PageHeader
      import PrismaticWeb.Components.PageShell, only: [page_shell: 1]
      import PrismaticWeb.Components.PlatformQuickLinks
      import PrismaticWeb.Components.Tabs
      import PrismaticWeb.Components.TypographyComponents
      import PrismaticWeb.Components.UIComponents

      # Core UI components and layouts
      import PrismaticWeb.CoreComponents

      # Common modules used in templates
      alias Phoenix.LiveView.JS
      alias PrismaticWeb.Layouts

      # Routes generation with the ~p sigil
      unquote(verified_routes())
    end
  end

  @spec verified_routes() :: term()
  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: PrismaticWeb.Endpoint,
        router: PrismaticWeb.Router,
        statics: PrismaticWeb.static_paths()
    end
  end

  @spec view() :: term()
  def view do
    quote do
      use Phoenix.Component
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
