ExUnit.start(
  max_cases: System.schedulers_online() * 2,
  timeout: 60_000,
  formatters: [ExUnit.CLIFormatter],
  capture_log: true
)
