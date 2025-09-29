defmodule Prismatic.Repo do
  @moduledoc """
  Main Ecto repository for Prismatic platform database operations.

  This module provides database access layer using PostgreSQL as the backend.
  It handles all persistent data operations for the Prismatic storage system.
  """

  use Ecto.Repo,
    otp_app: :prismatic,
    adapter: Ecto.Adapters.Postgres
end
