defmodule PrismaticDarkWeb.Plugs.APIEducationalContext do
  @moduledoc """
  Plug for adding educational context to API requests.

  Adds educational headers and metadata to all API responses.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    conn
    |> put_resp_header("x-educational-simulation", "true")
    |> put_resp_header("x-synthetic-data", "[SYNTHETIC-EDUCATIONAL-DATA]")
    |> put_resp_header("x-privacy-notice", "Educational simulation - synthetic data only")
    |> put_resp_header("x-surveillance-warning", "NOT FOR REAL SURVEILLANCE")
    |> assign(:educational_mode, true)
  end
end
