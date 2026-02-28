defmodule PrismaticApiWeb do
  @moduledoc """
  The web entrypoint for PrismaticAPI controllers.

  This module defines the basic controller structure for the REST API
  application.
  """

  def controller do
    quote do
      use Phoenix.Controller, formats: [:json]

      import Plug.Conn
      alias PrismaticApi.Discovery.Registry
    end
  end

  @doc """
  When used, dispatch to the appropriate controller/view/etc.
  """
  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
