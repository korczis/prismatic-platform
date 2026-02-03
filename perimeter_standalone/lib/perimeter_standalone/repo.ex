defmodule PerimeterStandalone.Repo do
  @moduledoc """
  Ecto repository for Perimeter Standalone database operations.

  Handles all database interactions for the standalone perimeter application.
  """

  use Ecto.Repo,
    otp_app: :prismatic_perimeter_web,
    adapter: Ecto.Adapters.Postgres
end