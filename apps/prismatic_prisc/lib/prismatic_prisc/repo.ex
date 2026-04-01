defmodule PrismaticPrisc.Repo do
  @moduledoc """
  Ecto Repo for PriSC database operations.

  Uses the shared Prismatic database configuration with a dedicated
  schema prefix for PriSC tables.

  ## Configuration

      config :prismatic_prisc, PrismaticPrisc.Repo,
        database: "prismatic_prisc_#{Mix.env()}",
        username: "postgres",
        password: "postgres", # SEAL:HARDCODED_OK
        hostname: "localhost",
        pool_size: 10

  ## Migration

      mix ecto.migrate -r PrismaticPrisc.Repo

  """

  use Ecto.Repo,
    otp_app: :prismatic_prisc,
    adapter: Ecto.Adapters.Postgres
end
