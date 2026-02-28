# Helper function to parse test tags from environment
parse_test_tags = fn ->
  case System.get_env("TEST_TAGS") do
    nil ->
      []

    tags ->
      tags
      |> String.split(",")
      |> Enum.map(&String.to_atom/1)
      |> Enum.map(&{&1, true})
  end
end

# Configure ExUnit
ExUnit.start(
  capture_log: true,
  trace: System.get_env("TRACE") == "true",
  slowest: 10,
  exclude: [:skip, :pending, :db_required],
  include: parse_test_tags.()
)

# Note: Vision tests don't require database, using mocks instead
# Ecto Sandbox setup is skipped for vision tests

# Load support files
Code.require_file("support/factory.ex", __DIR__)
Code.require_file("support/mocks.ex", __DIR__)
Code.require_file("support/fixtures/auth_fixtures.ex", __DIR__)
Code.require_file("support/fixtures/workspace_fixtures.ex", __DIR__)

# Configure Mox
Application.ensure_all_started(:mox)

# Set global test mode
Application.put_env(:sparkline, :test_mode, true)

# Configure test timeouts
if System.get_env("CI") do
  ExUnit.configure(timeout: 120_000, assert_receive_timeout: 5_000)
else
  ExUnit.configure(timeout: 60_000, assert_receive_timeout: 2_000)
end

# Print test configuration
IO.puts("\n" <> IO.ANSI.cyan() <> "Test Configuration:" <> IO.ANSI.reset())
IO.puts("  Environment: #{Mix.env()}")
IO.puts("  Async: manual")
IO.puts("  Tags: #{inspect(parse_test_tags.())}")
IO.puts("")
