# Hygiene Scanner Whitelist Configuration
#
# This file defines exceptions to static hygiene rules for legitimate use cases.
# All whitelisted locations must have documented justification.

%{
  # String.to_atom whitelist
  # Justification: Safe in config files, test helpers, and migration scripts
  string_to_atom: [
    "config/",
    "test/support/",
    "test/test_helper.exs",
    "priv/repo/migrations/",
    # Mix tasks legitimately convert CLI args to atoms
    "lib/mix/tasks/",
    "apps/*/lib/mix/tasks/"
  ],

  # Process.sleep whitelist
  # Justification: Acceptable in test files for timing control
  process_sleep: [
    "test/",
    "apps/*/test/",
    # Mocks and stubs may simulate delays
    "_test.exs",
    "/mock/",
    "/stub/"
  ],

  # Decimal.* in guards whitelist
  # Justification: Currently no legitimate use cases (guards must use BIFs only)
  decimal_guard: [],

  # Malformed TODO whitelist
  # Justification: Documentation files and examples may have informal TODOs
  malformed_todo: [
    ~r/\.md$/,
    ~r/examples?\//,
    ~r/docs?\//
  ]
}
