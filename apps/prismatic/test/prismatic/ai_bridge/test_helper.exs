# Test helper for the standalone AIBridge harness (scratchpad/aibridge_harness).
#
# The umbrella's own `mix test` requires only `apps/prismatic/test/test_helper.exs`
# and never this nested file, so it is inert for normal runs. It exists so the
# `Prismatic.AIBridge` vertical-slice tests can be compiled and executed in
# isolation against the real source files without a full-umbrella compile.
ExUnit.start()
