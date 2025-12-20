ExUnit.start()

# Enable property-based testing
ExUnitProperties.enable_trace_reporting()

# Configure test coverage
ExUnit.configure(
  trace: true,
  exclude: [:skip],
  include: [focus: true],
  formatters: [ExUnit.CLIFormatter],
  timeout: 30_000  # 30 seconds for complex bifurcation analysis tests
)

# Test configuration for bifurcation detection
Application.put_env(:prismatic_bifurcation, :test_mode, true)
Application.put_env(:prismatic_bifurcation, :test_data_path, Path.join(__DIR__, "fixtures"))

# Enable detailed error reporting for mathematical operations
:erlang.system_flag(:backtrace_depth, 20)

# Random seed for reproducible property-based tests
:rand.seed(:exsplus, {1, 2, 3})