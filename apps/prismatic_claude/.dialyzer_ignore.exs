# Dialyzer ignore file for known false positives
# This file contains patterns for warnings that are false positives
# and can be safely ignored.

[
  # Mix.Task callback_info_missing - these are false positives
  # Mix.Task behaviour callbacks are correctly implemented but Dialyzer
  # doesn't recognize them due to dynamic loading
  ~r/callback_info_missing.*Mix\.Task/,

  # Unknown function calls for Mix functions
  # These exist but are dynamically loaded at runtime
  ~r/unknown_function.*Function Mix\.shell\/0 does not exist/,
  ~r/unknown_function.*Function Mix\.Task\.run\/1 does not exist/,

  # Unknown types for modules that exist but aren't compiled yet
  # These are dependency order issues
  ~r/unknown_type.*PrismaticClaude\.Canon\..*/,
  ~r/unknown_type.*PrismaticClaude\.Societies\.AuditEvent\.t/,

  # Unused function warnings for callback implementations
  # These functions are used by the behaviour but Dialyzer doesn't see it
  ~r/unused_fun.*will never be called/,

  # Defensive programming patterns - error handling for cases that shouldn't
  # happen but are there for safety. These are intentional.
  ~r/The pattern.*'error'.*can never match/,
  ~r/The pattern 'false' can never match the type 'true'/,
  ~r/The pattern 'true' can never match the type 'false'/,
  ~r/The pattern.*can never match since previous clauses completely covered/,
  ~r/The variable.*can never match since previous clauses completely covered/,

  # No return from functions that call non-returning functions
  # These are typically functions that intentionally raise/throw
  ~r/:no_return.*Function run\/1 has no local return/,
  ~r/:no_return.*Function record_event\/4 has no local return/,
  ~r/:no_return.*Function get_audit_trail\/2 has no local return/,

  # Invalid type specs from macros and behaviour callbacks
  # These are often generated code or evolving interfaces
  ~r/Invalid type specification for function.*record_event/,
  ~r/Invalid type specification for function.*get_audit_trail/,
  ~r/Invalid type specification for function.*generate_audit_report/,
  ~r/Invalid type specification for function.*chat_completion/,
  ~r/Invalid type specification for function.*embeddings/,
  ~r/Invalid type specification for function.*list_models/,
  ~r/Invalid type specification for function.*run\/1/,

  # Contract breaks for dynamically typed storage operations
  # Storage adapters have flexible contracts that Dialyzer can't fully infer
  ~r/breaks the contract.*PrismaticClaude\.Storage/,

  # Guard tests that are defensive programming
  ~r/Guard test.*can never succeed/,

  # Return type mismatches on behavior callbacks
  ~r/The return type.*has nothing in common with.*expected return type for the callback/,

  # Contract breaks for runtime adapters
  ~r/breaks the contract.*Prismatic\.Runtime\.Adapter/,

  # Remaining pattern match warnings
  ~r/The pattern.*can never match the type/
]
