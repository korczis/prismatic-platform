defmodule PerimeterWeb.HealthController do
  @moduledoc """
  Health check endpoint for Perimeter.
  """

  import Plug.Conn
  import Phoenix.Controller

  def init(opts), do: opts

  def index(conn, _params) do
    json(conn, %{
      status: "healthy",
      service: "prismatic_perimeter",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end
end
