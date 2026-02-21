defmodule PrismaticHawkeye.Repo do
  @moduledoc """
  Ecto Repository for Hawkeye Visitor Intelligence.

  Dedicated database identity for Hawkeye operations to prevent
  database drift and maintain strict separation from main Prismatic.

  ## Database Names
  - Development: `hawkeye_dev`
  - Test: `hawkeye_test`
  - Production: `hawkeye_prod`

  ## Critical Requirements
  - NEVER share database with main Prismatic system
  - Database sanity checks on boot (PRISMATIC_MODE=hawkeye)
  - Isolated schema and migration management
  """

  use Ecto.Repo,
    otp_app: :prismatic_hawkeye,
    adapter: Ecto.Adapters.Postgres

  @doc """
  Verifies database identity matches expected environment.

  Returns the current database name for sanity checking.
  """
  def verify_database_identity do
    query = "SELECT current_database() as db_name"

    case __MODULE__.query(query, []) do
      {:ok, %{rows: [[db_name]]}} ->
        {:ok, db_name}

      {:error, reason} ->
        {:error, {:database_query_failed, reason}}
    end
  end
end
