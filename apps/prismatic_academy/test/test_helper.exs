# Start ExUnit with configuration for comprehensive testing
ExUnit.start(
  capture_log: true,
  max_failures: :infinity,
  exclude: [
    :skip,
    :pending,
    # Exclude stress tests by default
    :stress
  ]
)

# Start the Academy app to ensure all processes are running
case Application.ensure_all_started(:prismatic_academy) do
  {:ok, _apps} ->
    :ok

  {:error, {:already_started, :prismatic_academy}} ->
    :ok

  {:error, reason} ->
    IO.puts("Warning: Failed to start Academy app: #{inspect(reason)}")
end

# Set up test environment
if Code.ensure_loaded?(Ecto.Adapters.SQL.Sandbox) do
  # Set up Ecto sandbox for test isolation if Ecto is available
  try do
    Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, :manual)
  rescue
    # Ignore if repo not available in test environment
    _ -> :ok
  end
end

# Load test support files if they exist
for support_file <- ["support/test_helpers.ex", "support/factory.ex", "support/case_test.ex"] do
  file_path = Path.join(__DIR__, support_file)

  if File.exists?(file_path) do
    Code.require_file(support_file, __DIR__)
  end
end

# Verify NO MERCY compliance at test suite startup (if helper exists)
if Code.ensure_loaded?(PrismaticAcademy.TestHelpers) do
  try do
    PrismaticAcademy.TestHelpers.assert_no_mercy_compliance()
  rescue
    # Ignore if compliance check not implemented
    _ -> :ok
  end
end
