defmodule PrismaticHawkeyeWeb do
  @moduledoc """
  PrismaticHawkeyeWeb is the dedicated web application for Hawkeye Visitor Intelligence.

  This application provides the web layer for Hawkeye including:
  - Landing page and authentication
  - Real-time analytics dashboards
  - Session replay and visitor tracking UI
  - Privacy-compliant visitor intelligence interface
  - Billing and subscription management UI

  This application is deliberately isolated from PrismaticWeb to enable:
  - Independent deployment and scaling
  - Dedicated endpoint and router configuration
  - Product-focused web architecture
  - Separate session and authentication namespace
  """

  @doc false
  @spec router() :: term()
  def router do
    quote do
      use Phoenix.Router, helpers: false

      import Phoenix.Controller
      import Phoenix.LiveView.Router

      # Import common connection and controller functions
      import Plug.Conn
    end
  end

  @doc false
  @spec channel() :: term()
  def channel do
    quote do
      use Phoenix.Channel
    end
  end

  @doc false
  @spec controller() :: term()
  def controller do
    quote do
      use Phoenix.Controller,
        formats: [:html, :json],
        layouts: [html: PrismaticHawkeyeWeb.Layouts]

      import Plug.Conn

      unquote(verified_routes())
    end
  end

  @doc false
  @spec live_view() :: term()
  def live_view do
    quote do
      use Phoenix.LiveView,
        layout: {PrismaticHawkeyeWeb.Layouts, :app}

      unquote(html_helpers())
    end
  end

  @doc false
  @spec live_component() :: term()
  def live_component do
    quote do
      use Phoenix.LiveComponent

      unquote(html_helpers())
    end
  end

  @doc false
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
      # HTML escaping functionality
      import Phoenix.HTML
      # Core UI components and translation
      import PrismaticHawkeyeWeb.CoreComponents

      # Shortcut for generating JS commands
      alias Phoenix.LiveView.JS

      # Routes generation with the ~p sigil
      unquote(verified_routes())
    end
  end

  @doc false
  @spec verified_routes() :: term()
  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: PrismaticHawkeyeWeb.Endpoint,
        router: PrismaticHawkeyeWeb.Router,
        statics: PrismaticHawkeyeWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end

  @doc "Returns the list of static asset paths served by the endpoint."
  def static_paths, do: ~w(assets fonts images favicon.ico robots.txt)
end
