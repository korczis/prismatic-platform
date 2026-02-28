defmodule HawkeyeWeb do
  @moduledoc """
  The entrypoint for defining your web interface for HAWKEYE mode, for
  use in particular routes, controllers, and so on.

  This module provides the namespace separation required by ARCHER SUPREME
  separation phase 1-5, ensuring HawkeyeWeb.* modules are completely
  isolated from PrismaticWeb.*.

  When used, it defines common functionality required by LiveViews,
  controllers, and other web modules for the HAWKEYE visitor intelligence platform.
  """

  def static_paths, do: ~w(assets fonts images favicon.ico robots.txt)

  def router do
    quote do
      use Phoenix.Router

      import Phoenix.Controller
      import Phoenix.LiveView.Router
      import Plug.Conn
    end
  end

  def channel do
    quote do
      use Phoenix.Channel

      import PrismaticWeb.Gettext
    end
  end

  def controller do
    quote do
      use Phoenix.Controller,
        formats: [:html, :json],
        layouts: [html: PrismaticWeb.Layouts]

      import Plug.Conn
      import PrismaticWeb.Gettext

      unquote(verified_routes())
    end
  end

  def live_view do
    quote do
      use Phoenix.LiveView,
        layout: {PrismaticWeb.Layouts, :app}

      unquote(html_helpers())
    end
  end

  def live_component do
    quote do
      use Phoenix.LiveComponent

      unquote(html_helpers())
    end
  end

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
      import PrismaticWeb.CoreComponents
      import PrismaticWeb.Gettext

      # Shortcut for generating JS commands
      alias Phoenix.LiveView.JS

      # Routes generation with the Router.Helpers
      unquote(verified_routes())
    end
  end

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: PrismaticWeb.Endpoint,
        router: PrismaticWeb.Router,
        statics: HawkeyeWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
