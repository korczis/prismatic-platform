# Quality Gates Whitelist Configuration
# Locations where specific patterns are allowed despite general prohibition

import Config

# Whitelisted String.to_atom locations
# Only these locations can use String.to_atom/1
config :quality_gates, :atom_whitelist, [
  ~r{^config/.*\.exs$},
  ~r{^test/support/.*\.ex$},
  ~r{^priv/repo/migrations/.*\.exs$}
]

# Allowed guard functions (BIFs only)
# These are the ONLY function patterns allowed in guards
config :quality_gates, :guard_whitelist, [
  # Type checks
  ~r/when is_atom\(/,
  ~r/when is_binary\(/,
  ~r/when is_bitstring\(/,
  ~r/when is_boolean\(/,
  ~r/when is_float\(/,
  ~r/when is_function\(/,
  ~r/when is_integer\(/,
  ~r/when is_list\(/,
  ~r/when is_map\(/,
  ~r/when is_number\(/,
  ~r/when is_pid\(/,
  ~r/when is_port\(/,
  ~r/when is_reference\(/,
  ~r/when is_tuple\(/,

  # Comparisons
  ~r/when .* == /,
  ~r/when .* != /,
  ~r/when .* === /,
  ~r/when .* !== /,
  ~r/when .* > /,
  ~r/when .* < /,
  ~r/when .* >= /,
  ~r/when .* <= /,

  # Size checks
  ~r/when byte_size\(/,
  ~r/when map_size\(/,
  ~r/when tuple_size\(/,

  # List operations
  ~r/when hd\(/,
  ~r/when tl\(/,

  # Membership
  ~r/when .* in \[/,
  ~r/when .* in @/
]

# Quality score thresholds
config :quality_gates, :score_thresholds,
  excellent: 95,
  good: 85,
  acceptable: 75,
  poor: 60

# Whitelisted Process.sleep locations
# Only test files can use Process.sleep/1
config :quality_gates, :sleep_whitelist, [
  ~r{^test/.*_test\.exs$},
  ~r{^apps/.*/test/.*_test\.exs$}
]

# TODO(PLAT-1000): format requirements - enforces proper ticket references and priority levels [priority:low]
# TODO(PLAT-1001): # Required format: # TODO(TICKET-123): Description [priority:level] [priority:low]
# Valid priorities: low, medium, high, critical
config :quality_gates, :todo_format,
  # TODO(PLAT-1002): pattern: ~r/# TODO\([A-Z]+-\d+\):.+\[priority:(low|medium|high|critical)\]/, [priority:critical]
  required_ticket: true,
  required_priority: true

# TODO(PLAT-1003): limits - maximum allowed TODOs per file and platform-wide [priority:low]
config :quality_gates, :todo_limits,
  per_file: 5,
  platform_wide: 50
