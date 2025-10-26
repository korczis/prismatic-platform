# .dialyzer_ignore.exs
# Dialyzer warnings to ignore - use sparingly and document reasons

[
  # Ignore warnings from third-party dependencies that we can't control
  ~r/.*deps\/.*\.beam$/,

  # Phoenix framework internals
  ~r/.*phoenix.*\.beam$/,
  ~r/.*plug.*\.beam$/,

  # Ecto framework internals
  ~r/.*ecto.*\.beam$/,

  # LiveView framework internals
  ~r/.*phoenix_live_view.*\.beam$/,

  # Common OTP patterns that Dialyzer struggles with
  {:warn_return_no_exit, :_},
  {:warn_matching, :_},

  # Test-related modules (we accept some type looseness in tests)
  ~r/.*_test\.beam$/,
  ~r/.*test_helper\.beam$/,
  ~r/.*factory\.beam$/,
  ~r/.*support.*\.beam$/,

  # Migration files (often have dynamic content)
  ~r/.*migrations.*\.beam$/,

  # Development-only modules
  ~r/.*dev\.beam$/,
  ~r/.*development.*\.beam$/,

  # Specific known issues that are safe to ignore:

  # Phoenix.Router macro-generated functions
  {:warn_return_no_exit, {:phoenix_router, :_, :_}},

  # Ecto Schema macro-generated functions
  {:warn_return_no_exit, {:ecto_schema, :_, :_}},

  # LiveView mount/3 callbacks (often have pattern matching that confuses Dialyzer)
  {:warn_return_no_exit, {:phoenix_live_view, :mount, 3}},

  # GenServer callbacks (OTP patterns)
  {:warn_return_no_exit, {:gen_server, :_, :_}},

  # Supervisor callbacks
  {:warn_return_no_exit, {:supervisor, :_, :_}},

  # Application callbacks
  {:warn_return_no_exit, {:application, :_, :_}}
]

# Guidelines for adding new ignores:
#
# 1. NEVER ignore warnings from your own application code unless absolutely necessary
# 2. Always document WHY you're ignoring a warning
# 3. Use specific patterns rather than broad wildcards when possible
# 4. Periodically review this file and remove outdated ignores
# 5. Consider fixing the underlying issue instead of ignoring
#
# Example of a well-documented ignore:
# # Temporary ignore for known issue in external library
# # TODO(PLAT-1100): Remove when library fixes type specs in v2.1.0 [priority:high, misc]
# {:warn_contract_types, {SomeLibrary, :problematic_function, 2}},