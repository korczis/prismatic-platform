# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticIrPvmWebWeb.PageController do
  @moduledoc """
  Handles landing page requests for the IR/PVM web interface.
  """
  use PrismaticIrPvmWebWeb, :controller

  @doc """
  Renders the IR/PVM landing page.
  """
  @spec home(term(), term()) :: term()
  def home(conn, _params) do
    render(conn, :home, layout: false)
  end
end
