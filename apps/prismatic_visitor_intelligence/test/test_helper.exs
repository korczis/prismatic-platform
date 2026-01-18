# Support files are automatically compiled via elixirc_paths in mix.exs
# Initialize ETS tables for tests
PrismaticVisitorIntelligence.Test.ETSHelper.init_tables()

ExUnit.start(exclude: [:skip, :integration, :slow, :skip_unless_ets])
