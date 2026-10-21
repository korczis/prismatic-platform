# 🚀 BUILD ACCELERATION: Optimized parallel test execution
ExUnit.start(
  # Enable maximum parallelism - utilize all CPU cores
  max_cases: System.schedulers_online() * 2,
  # Optimize for large test suites
  timeout: 60_000,
  # Better test reporting
  formatters: [ExUnit.CLIFormatter],
  # Capture logs for debugging
  capture_log: true,
  # Why (#2111): the :integration tests call the MCP tools that spawn a child `mix test`
  # (claude.test_check, claude.coverage_report, test_run). Run them on purpose with
  # `mix test --include integration`, never as a side effect of the default suite.
  exclude: [:integration]
)
