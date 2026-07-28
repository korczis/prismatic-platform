defmodule TestRepo do
  @moduledoc """
  Ecto repo used by prismatic_storage_ecto's unit and property tests.

  Configured in config/test.exs under `:prismatic_storage_ecto, TestRepo`
  and started by `PrismaticStorageEcto.Application` in the `:test` env.
  """

  use Ecto.Repo,
    otp_app: :prismatic_storage_ecto,
    adapter: Ecto.Adapters.Postgres
end
