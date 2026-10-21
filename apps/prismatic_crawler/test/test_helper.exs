# 🚀 BUILD ACCELERATION: Optimized parallel test execution
ExUnit.start(
  # Enable maximum parallelism - utilize all CPU cores
  max_cases: System.schedulers_online() * 2,
  # Optimize for large test suites
  timeout: 60_000,
  # Better test reporting
  formatters: [ExUnit.CLIFormatter],
  # Capture logs for debugging
  capture_log: true
)

# Offline one-shot HTTP server shared by the Finch client tests (#2095).
Code.require_file("support/one_shot_http.exs", __DIR__)
