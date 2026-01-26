# Test helper for PrismaticMycelialNx
ExUnit.start()

# Configure ExUnit
ExUnit.configure(
  exclude: [:skip, :benchmark],
  formatters: [ExUnit.CLIFormatter],
  max_failures: :infinity,
  timeout: 60_000
)

# Optional: Configure property test settings
if Code.ensure_loaded?(ExUnitProperties) do
  Application.put_env(:stream_data, :max_runs, 100)
end
