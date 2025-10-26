# Quality Gates Whitelist Configuration
#
# This file defines exemptions for static analysis quality gates.
# All exemptions MUST be justified with comments.
#
# Review Schedule: Quarterly (every 3 months)
# Last Review: 2025-10-19
# Next Review: 2026-01-19

import Config

# ============================================================================
# STRING.TO_ATOM WHITELIST
# ============================================================================
# Locations where String.to_atom/1 is safe to use (compile-time only)

config :quality_gates, :atom_whitelist,
  locations: [
    # Configuration files (compile-time evaluation)
    "config/**/*.exs",

    # Test support infrastructure (test-time only)
    "test/support/**/*.ex",
    "test/factories/**/*.ex",
    "test/fixtures/**/*.ex",

    # Database migrations (one-time execution, reviewed)
    "priv/repo/migrations/**/*.exs",

    # Mix tasks (developer tools, not production)
    "lib/mix/tasks/**/*.ex"
  ],
  justification: """
  These locations are safe for String.to_atom/1 because:
  1. Configuration: Evaluated at compile-time with static strings
  2. Tests: Not exposed to production traffic
  3. Migrations: One-time execution, manually reviewed
  4. Mix tasks: Developer tools, not exposed to user input
  """

config :quality_gates, :audit,
  # ============================================================================
  # PROCESS.SLEEP WHITELIST
  # ============================================================================
  # Locations where Process.sleep/1 is allowed (test code only)
  log_violations: true,
  log_exemptions: true,
  retention_days: 90,
  audit_log_path: "quality_gates_audit.log"

config :quality_gates, :emergency,
  # Emergency disable via environment variable
  disabled_by_env: System.get_env("QUALITY_GATES_DISABLED") == "true",

  # Emergency contact
  on_call_pagerduty: System.get_env("PAGERDUTY_ESCALATION_POLICY"),

  # Status page
  status_page_url: System.get_env("STATUS_PAGE_URL"),

  # Incident response channel
  slack_incident_channel: "#incident-response"

config :quality_gates, :guard_whitelist,
  patterns: [
    # Type checks
    ~r/when\s+is_atom\(/,
    ~r/when\s+is_binary\(/,
    ~r/when\s+is_integer\(/,
    ~r/when\s+is_float\(/,
    ~r/when\s+is_number\(/,
    ~r/when\s+is_map\(/,
    ~r/when\s+is_list\(/,
    ~r/when\s+is_tuple\(/,
    # ============================================================================
    # GUARD FUNCTION WHITELIST
    # ============================================================================
    # Allowed guard expressions (BIFs only)
    ~r/when\s+is_boolean\(/,
    ~r/when\s+is_nil\(/,

    # Binary operations
    ~r/when\s+byte_size\(/,
    ~r/when\s+bit_size\(/,

    # Map operations
    ~r/when\s+map_size\(/,

    # Tuple operations
    ~r/when\s+tuple_size\(/,

    # List operations
    ~r/when\s+length\(/,
    ~r/when\s+hd\(/,
    ~r/when\s+tl\(/,

    # Arithmetic and comparisons (always allowed)
    ~r/when\s+\w+\s*[<>=!]=?\s*/,
    ~r/when\s+\w+\s*[\+\-\*\/]\s*/
  ],
  justification: """
  Only Built-In Functions (BIFs) are allowed in guards.
  Custom functions (including Decimal.*) cause compilation failures.

  See: https://hexdocs.pm/elixir/guards.html
  """

config :quality_gates, :quality_score_weights,
  memory_safety_violation: 10,
  # String.to_atom in production
  timing_violation: 5,
  # Process.sleep in lib/
  guard_violation: 8,
  # Function calls in guards
  todo_violation: 2,
  # Improperly formatted TODOs
  # Compiler warnings
  compilation_warning: 3

config :quality_gates, :sleep_whitelist,
  locations: [
    # Test files (acceptable for test synchronization)
    "test/**/*_test.exs",
    "test/**/*_test.ex",

    # Test support (test helpers may need sleep for setup)
    "test/support/**/*.ex",

    # ============================================================================

    # Integration tests (may need delays for external services)
    # TODO FORMAT WHITELIST
    # ============================================================================
    # TODO format requirements and limits

    "test/integration/**/*.exs"
  ],
  justification: """
  Process.sleep is acceptable in tests for:
  1. Synchronization with asynchronous operations
  2. Waiting for external service responses
  3. Testing time-dependent behavior

  NEVER acceptable in lib/ directories (production code).
  """

config :quality_gates, :static_analysis,
  # Enable/disable specific gates
  gates: %{
    memory_safety: true,
    timing_patterns: true,
    guard_functions: true,
    todo_format: true,
    compilation_warnings: true,
    credo_strict: true
  },

  # Performance tuning
  # ============================================================================
  # TEMPORARY EXEMPTIONS
  # ============================================================================
  # Files temporarily exempted from specific gates (with expiration)

  parallel_checks: true,
  max_check_duration_seconds: 300,

  # Reporting
  generate_json_report: true,
  generate_markdown_report: true,
  report_path: "_build/quality_gates/"

config :quality_gates, :temporary_exemptions,
  entries: [
    # Example:
    # %{
    #   file: "lib/legacy/old_code.ex",
    #   gate: :string_to_atom,
    #   reason: "Legacy code refactor scheduled",
    #   ticket: "PLAT-456",
    #   expires: ~D[2025-12-31]
    # }
  ],
  justification: """
  Temporary exemptions should be rare and time-limited.
  All exemptions MUST have:
  1. Specific file path
  2. Specific gate being exempted
  3. Clear reason
  4. Tracking ticket
  5. Expiration date

  Expired exemptions are automatically removed during quarterly review.
  """

config :quality_gates, :todo_whitelist,
  max_per_file: 5,
  max_platform_wide: 50,
  required_format: ~r/# TODO\([A-Z]+-\d+\):/,
  # ============================================================================
  # QUALITY SCORE WEIGHTS
  exemptions: [
    # No exemptions currently
    # ============================================================================
    # Add files that need temporary TODO format exemption
    # How much each violation type impacts quality score

    # Example: "legacy/old_module.ex"
  ],
  justification: """
  All TODOs must:
  1. Include ticket reference: TODO(PLAT-123)
  2. Have brief description after colon
  3. Optional: Include [priority:level] tag

  Format: # TODO(TICKET-123): Description [priority:high]
  """

# Target quality score: >= 95/100 (Excellent)
# Minimum quality score: >= 80/100 (Acceptable)
# Below 80: Blocks merge

# ============================================================================
# STATIC ANALYSIS TOOL CONFIGURATION
# ============================================================================

# ============================================================================
# EMERGENCY PROCEDURES
# ============================================================================

# ============================================================================
# AUDIT TRAIL
# ============================================================================

# ============================================================================
# WHITELIST REVIEW LOG
# ============================================================================
# Track all whitelist changes and reviews

# 2025-10-19: Initial whitelist created
#   - Added standard compile-time exemptions (config/, test/, migrations/)
#   - No production code exemptions
#   - Next review: 2026-01-19
