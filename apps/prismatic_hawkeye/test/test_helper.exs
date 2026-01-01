ExUnit.start()

# Load test support files
Code.require_file("support/data_case.ex", __DIR__)

# Set sandbox mode for database tests
Ecto.Adapters.SQL.Sandbox.mode(PrismaticHawkeye.Repo, :manual)
