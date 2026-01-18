ExUnit.start()

# Support files are automatically compiled via elixirc_paths in mix.exs
# No need to manually require them

# Set sandbox mode for database tests
Ecto.Adapters.SQL.Sandbox.mode(PrismaticHawkeye.Repo, :manual)
