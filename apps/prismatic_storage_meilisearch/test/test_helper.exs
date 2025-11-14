# Configure ExUnit
ExUnit.start(
  exclude: [:integration],
  formatters: [ExUnit.CLIFormatter],
  max_cases: System.schedulers_online() * 2,
  timeout: 60_000
)

# Load all test support files
Code.require_file("support/meilisearch_bypass.ex", __DIR__)
Code.require_file("support/test_data.ex", __DIR__)
Code.require_file("support/assertions.ex", __DIR__)
