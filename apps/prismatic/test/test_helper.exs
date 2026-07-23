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
  # :live_network tests hit real external services (e.g. ares.gov.cz) and
  # must not gate CI's 100%-coverage run on third-party uptime/rate limits.
  exclude: [:live_network]
)
