ExUnit.start()

# Enable property-based testing (if available)
if Code.ensure_loaded?(ExUnitProperties) do
  # ExUnitProperties.enable_trace_reporting() is not available in all versions
  :ok
end

# Configure test coverage
ExUnit.configure(
  exclude: [:skip, :property, :skip_hash_issue],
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
