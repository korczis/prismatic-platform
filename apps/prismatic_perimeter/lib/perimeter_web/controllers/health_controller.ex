defmodule PerimeterWeb.HealthController do
  @moduledoc """
  Health check endpoint for Perimeter.
  """

  import Phoenix.Controller

  @doc false
  @spec init(term()) :: term()
  def init(opts), do: opts

  @doc "GET /health — returns service status as JSON for the Perimeter app."
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, _params) do
    json(conn, %{
      status: "healthy",
      service: "prismatic_perimeter",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })
  end
end
