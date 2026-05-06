defmodule PrismaticIrPvmWebWeb do
  @moduledoc """
  The entrypoint for defining your web interface, such
  as controllers, components, channels, and so on.

  This can be used in your application as:

      use PrismaticIrPvmWebWeb, :controller
      use PrismaticIrPvmWebWeb, :html

  The definitions below will be executed for every controller,
  component, etc, so keep them short and clean, focused
  on imports, uses and aliases.

  Do NOT define functions inside the quoted expressions
  below. Instead, define additional modules and import
  those modules here.
  """

  def static_paths, do: ~w(assets fonts images favicon.ico robots.txt)

  @doc false
  @spec router() :: term()
  def router do
    quote do
      use Phoenix.Router, helpers: false

      import Phoenix.Controller
      import Phoenix.LiveView.Router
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
        layouts: [html: PrismaticIrPvmWebWeb.Layouts]

      import Plug.Conn
      import PrismaticIrPvmWebWeb.Gettext

      unquote(verified_routes())
    end
  end

  @doc false
  @spec live_view() :: term()
  def live_view do
    quote do
      use Phoenix.LiveView,
        layout: {PrismaticIrPvmWebWeb.Layouts, :app}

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

      import Phoenix.Controller,
        only: [get_csrf_token: 0, view_module: 1, view_template: 1]

      unquote(html_helpers())
    end
  end

  defp html_helpers do
    quote do
      use Gettext, backend: PrismaticIrPvmWebWeb.Gettext

      import Phoenix.HTML
      import PrismaticIrPvmWebWeb.CoreComponents

      alias Phoenix.LiveView.JS

      unquote(verified_routes())
    end
  end

  @doc false
  @spec verified_routes() :: term()
  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: PrismaticIrPvmWebWeb.Endpoint,
        router: PrismaticIrPvmWebWeb.Router,
        statics: PrismaticIrPvmWebWeb.static_paths()
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
